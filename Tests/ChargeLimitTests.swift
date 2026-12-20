// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// The charge limit's decisions and SMC payloads are pure, so they are pinned
/// here without a battery, a helper or a root process.
enum ChargeLimitTests {
    private static func accessChecks(_ suite: TestSuite) {
        let started = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let access = ChargeLimitAccess {
            guard !Thread.isMainThread else { return .unavailable }
            started.signal()
            _ = release.wait(timeout: .now() + 2)
            return .enabled
        }
        func drain(until done: () -> Bool) {
            let deadline = Date().addingTimeInterval(3)
            while !done() && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
            }
        }

        var applies = 0, refreshes = 0
        func tick(_ state: ChargeLimitAccess.State = .enabled, connected: Bool = true, error: Bool = false) {
            access.keepAlive(state: state, connected: connected, hasError: error,
                             apply: { applies += 1 }, refresh: { refreshes += 1 })
        }
        for _ in 0..<120 { tick() }
        suite.expect(applies == 120 && refreshes == 0, "healthy keepalive never polls ServiceManagement")
        tick(.requiresApproval)
        tick(connected: false)
        tick(error: true)
        suite.expect(refreshes == 3, "approval, disconnect and errors require a fresh read")

        var results: [Set<ChargeLimitAccess.Reason>] = []
        func check(_ reason: ChargeLimitAccess.Reason) {
            access.check(reason) { state, reasons in
                suite.expect(Thread.isMainThread && state == .enabled, "publish the worker result on main")
                results.append(reasons)
            }
        }
        check(.refresh)
        suite.expect(started.wait(timeout: .now() + 1) == .success && results.isEmpty,
                     "a blocked status read runs off main and returns control before it finishes")
        check(.sync)
        check(.authorize)
        check(.refresh)
        tick()
        suite.expect(applies == 120 && refreshes == 3, "a pending check suppresses stale keepalive")
        release.signal()
        drain { !results.isEmpty }
        suite.expect(results == [Set([.refresh, .sync, .authorize])],
                     "one read keeps every coalesced intent, including sync's version check")

        check(.sync)
        suite.expect(started.wait(timeout: .now() + 1) == .success, "a later sync starts a new read")
        access.cancel()
        check(.refresh)
        release.signal()
        release.signal()
        drain { results.count >= 2 }
        suite.expect(results == [Set([.refresh, .sync, .authorize]), Set([.refresh])],
                     "disable and re-enable discard the earlier sync")
    }

    private static func planChecks(_ suite: TestSuite) {
        let enabledSync = ChargeLimitAccess.plan(for: .enabled, reasons: [.sync])
        suite.expect(enabledSync.replaceRegistration && enabledSync.applyLimit && enabledSync.startTimer
                        && !enabledSync.register && !enabledSync.openLoginItems && enabledSync.error == nil,
                     "a sync on an enabled helper checks replacement before applying")
        let enabledAuthorize = ChargeLimitAccess.plan(for: .enabled, reasons: [.authorize])
        suite.expect(!enabledAuthorize.replaceRegistration && enabledAuthorize.applyLimit
                        && enabledAuthorize.startTimer && enabledAuthorize.error == nil,
                     "authorization on an enabled helper keeps its historical apply-only path")
        let merged = ChargeLimitAccess.plan(for: .enabled, reasons: [.sync, .authorize])
        suite.expect(merged.replaceRegistration && merged.applyLimit && merged.startTimer,
                     "authorization merging over a sync keeps the registration replacement check")

        let approval = ChargeLimitAccess.plan(for: .requiresApproval, reasons: [.authorize])
        suite.expect(approval.openLoginItems && approval.startTimer && !approval.applyLimit,
                     "authorization opens Login Items while approval is pending")
        let approvalRefresh = ChargeLimitAccess.plan(for: .requiresApproval, reasons: [.refresh])
        suite.expect(!approvalRefresh.openLoginItems && approvalRefresh.startTimer,
                     "a passive refresh waits for approval without opening System Settings")

        let missingSync = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.sync])
        let missingAuthorize = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.authorize])
        suite.expect(missingSync.register && !missingSync.startTimer && missingAuthorize.register,
                     "sync and authorization both register an unregistered helper")
        let registered = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.registered])
        let registeredSync = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.registered, .sync])
        suite.expect(registered.startTimer && !registered.register
                        && registeredSync.startTimer && !registeredSync.register,
                     "a post-registration read waits for macOS to publish instead of registering twice")
        let missingRefresh = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.refresh])
        suite.expect(missingRefresh == ChargeLimitAccess.Plan(),
                     "a passive refresh alone neither registers nor starts a timer")

        let unavailable = ChargeLimitAccess.plan(for: .unavailable, reasons: [.refresh])
        let unsupportedFailure = ChargeLimitAccess.plan(for: .unavailable, reasons: [.registrationFailed])
        suite.expect(unavailable.error == .unsupportedHardware
                        && unsupportedFailure.error == .controlFailed,
                     "unknown status reports unsupported hardware, while a failed registration keeps controlFailed")
        let failedMissing = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.registrationFailed])
        let retrySync = ChargeLimitAccess.plan(for: .notRegistered, reasons: [.registrationFailed, .sync])
        suite.expect(failedMissing.error == .controlFailed && !failedMissing.register && !failedMissing.startTimer
                        && retrySync.register && retrySync.error == nil,
                     "a failed registration reports the error unless a coalesced sync retries it")
        let failedApproval = ChargeLimitAccess.plan(for: .requiresApproval, reasons: [.registrationFailed])
        let failedEnabled = ChargeLimitAccess.plan(for: .enabled, reasons: [.registrationFailed])
        suite.expect(failedApproval.error == .controlFailed && failedApproval.startTimer
                        && failedEnabled.error == nil && failedEnabled.applyLimit && failedEnabled.startTimer,
                     "a failed registration still applies an enabled helper and errors in every other state")
    }

    private static func firmwareChecks(_ suite: TestSuite) {
        let keys = ["bfF0", "bfD0", "bfE0"]
        suite.expect(ChargeControlKeySet.detect(hasKey: keys.contains) == .firmware, "firmware trio detected")
        for missing in keys {
            suite.expect(ChargeControlKeySet.detect { $0 != missing && keys.contains($0) } == nil,
                         "partial firmware layout rejected")
        }
        let legacyAndTrio: Set<String> = Set(keys + ["CHTE"])
        suite.expect(ChargeControlKeySet.detect(hasKey: legacyAndTrio.contains) == .firmware
                     && ChargeControlKeySet.detect(hasKey: legacyAndTrio.contains, firmwareAllowed: false)
                        == .chargingState,
                     "a gated firmware trio falls back to the legacy state key")
        let flagsAndTrio: Set<String> = Set(keys + ["CH0B", "CH0C"])
        suite.expect(ChargeControlKeySet.detect(hasKey: flagsAndTrio.contains, firmwareAllowed: false)
                        == .chargingFlags
                     && ChargeControlKeySet.detect(hasKey: keys.contains, firmwareAllowed: false) == nil,
                     "skipping firmware leaves the legacy flag pair or no control")
        let englishNotice = FeatureStrings.chargeLimit(.enUS).firmwareNotice
        for language in AppLanguage.allCases {
            let notice = FeatureStrings.chargeLimit(language).firmwareNotice
            suite.expect(!notice.isEmpty && !notice.contains("\u{2014}"),
                         "firmware notice is present in \(language.rawValue)")
            if language != .enUS && language != .ca {
                suite.expect(notice != englishNotice,
                             "firmware notice is translated in \(language.rawValue)")
            }
        }
        suite.expect(FirmwareChargeLimit.target(upper: 100, chargeToFull: false) == nil
                     && FirmwareChargeLimit.target(upper: 80, chargeToFull: true) == nil
                     && FirmwareChargeLimit.target(upper: 80, chargeToFull: false) == 80,
                     "full charge releases the firmware limit")
        suite.expect(FirmwareChargeLimit(flag: [1], upper: [80,0,0,0], lower: [75,0,0,0]) == nil
                     && FirmwareChargeLimit(flag: [2], upper: [0,0,0,80], lower: [0,0,0,75]) == nil
                     && FirmwareChargeLimit(flag: [2], upper: [80,0,0,0], lower: [80,0,0,0]) == nil,
                     "unknown states and malformed ranges fail closed")
        var values: [String: [UInt8]] = ["bfF0": [0], "bfD0": [0,0,0,0], "bfE0": [0,0,0,0]]
        var writes: [String] = []
        func read() throws -> FirmwareChargeLimit {
            guard let state = FirmwareChargeLimit(flag: values["bfF0"]!, upper: values["bfD0"]!,
                                                  lower: values["bfE0"]!) else { throw FirmwareChargeLimit.Failure.invalid }
            return state
        }
        func write(_ key: String, _ bytes: [UInt8]) {
            writes.append(key)
            values[key] = bytes
        }
        do {
            for target in [60, 80, 99] {
                writes.removeAll()
                try FirmwareChargeLimit.apply(target, write: write, read: read)
                let current = try read()
                suite.expect(current.matches(target) && current.lower == target - 5
                             && writes == ["bfF0", "bfD0", "bfE0", "bfF0"],
                             "stage and verify both thresholds before enabling")
                try FirmwareChargeLimit.apply(nil, write: write, read: read)
                suite.expect(values["bfF0"] == [0], "restore disables firmware control")
            }
        } catch { suite.expect(false, "firmware round trip failed") }
        writes.removeAll()
        do {
            try FirmwareChargeLimit.apply(80, write: { if $0 != "bfD0" { write($0, $1) } }, read: read)
            suite.expect(false, "failed threshold write must throw")
        } catch {
            suite.expect(values["bfF0"] == [0] && writes == ["bfF0", "bfE0"],
                         "never activate after failed staging")
        }
        writes.removeAll()
        do {
            try FirmwareChargeLimit.apply(101, write: write, read: read)
            suite.expect(false, "out-of-range upper must fail")
        } catch { suite.expect(writes.isEmpty, "no writes for invalid limit") }
    }

    static func run(_ suite: TestSuite) {
        firmwareChecks(suite)
        accessChecks(suite)
        planChecks(suite)
        // MARK: Percent and hysteresis

        suite.expect(ChargeLimitPolicy.sanitizedPercent(10) == 60,
                     "a limit below the supported range clamps to 60%")
        suite.expect(ChargeLimitPolicy.sanitizedPercent(120) == 100,
                     "a limit above 100% clamps to 100")
        suite.expect(ChargeLimitPolicy.sanitizedPercent(83) == 83,
                     "a supported limit is kept")
        suite.expect(ChargeLimitPolicy.lowerBound(forUpper: 80) == 75,
                     "80% resumes at 75%")
        suite.expect(ChargeLimitPolicy.lowerBound(forUpper: 60) == 60,
                     "the lower bound never falls below the supported range")
        suite.expect(ChargeLimitPolicy.lowerBound(forUpper: 100) == 95,
                     "100% resumes at 95%")

        // MARK: Decisions

        suite.expect(ChargeLimitPolicy.decision(percent: 80, upperPercent: 80,
                                                isInhibited: false,
                                                chargeToFull: false) == .inhibitCharging,
                     "at the limit, a charging Mac is inhibited")
        suite.expect(ChargeLimitPolicy.decision(percent: 80, upperPercent: 80,
                                                isInhibited: true,
                                                chargeToFull: false) == .hold,
                     "holding at the limit writes nothing")
        suite.expect(ChargeLimitPolicy.decision(percent: 77, upperPercent: 80,
                                                isInhibited: true,
                                                chargeToFull: false) == .hold,
                     "inside the hysteresis band an inhibited Mac stays inhibited")
        suite.expect(ChargeLimitPolicy.decision(percent: 77, upperPercent: 80,
                                                isInhibited: false,
                                                chargeToFull: false) == .hold,
                     "inside the hysteresis band a charging Mac keeps charging")
        suite.expect(ChargeLimitPolicy.decision(percent: 75, upperPercent: 80,
                                                isInhibited: true,
                                                chargeToFull: false) == .allowCharging,
                     "at the lower bound, charging resumes")
        suite.expect(ChargeLimitPolicy.decision(percent: 74, upperPercent: 80,
                                                isInhibited: false,
                                                chargeToFull: false) == .hold,
                     "below the bound, an already charging Mac writes nothing")
        suite.expect(ChargeLimitPolicy.decision(percent: 79, upperPercent: 100,
                                                isInhibited: false,
                                                chargeToFull: false) == .hold,
                     "a 100% limit leaves an uncharged Mac alone")
        suite.expect(ChargeLimitPolicy.decision(percent: 100, upperPercent: 100,
                                                isInhibited: false,
                                                chargeToFull: false) == .inhibitCharging,
                     "a 100% limit still stops a full charge")

        // MARK: Charge to full once

        suite.expect(ChargeLimitPolicy.decision(percent: 80, upperPercent: 80,
                                                isInhibited: true,
                                                chargeToFull: true) == .allowCharging,
                     "charge-to-full releases an inhibited Mac")
        suite.expect(ChargeLimitPolicy.decision(percent: 80, upperPercent: 80,
                                                isInhibited: false,
                                                chargeToFull: true) == .hold,
                     "charge-to-full does not write while charging")
        suite.expect(!ChargeLimitPolicy.fullChargeRequestIsDone(percent: 99,
                                                                isFullyCharged: false),
                     "the one-shot lasts until full")
        suite.expect(ChargeLimitPolicy.fullChargeRequestIsDone(percent: 100,
                                                               isFullyCharged: false),
                     "100% ends the one-shot")
        suite.expect(ChargeLimitPolicy.fullChargeRequestIsDone(percent: 80,
                                                               isFullyCharged: true),
                     "the system's charged flag ends the one-shot")

        // MARK: Key detection and payloads

        suite.expect(ChargeControlKeySet.detect { $0 == "CHTE" } == .chargingState,
                     "CHTE is preferred when present")
        suite.expect(ChargeControlKeySet.detect { $0 == "CH0B" || $0 == "CH0C" } == .chargingFlags,
                     "the older pair is used when CHTE is missing")
        suite.expect(ChargeControlKeySet.detect { $0 == "CH0B" } == nil,
                     "half of the older pair is not a control")
        suite.expect(ChargeControlKeySet.detect { _ in false } == nil,
                     "a Mac with neither layout has no charge control")

        let stateInhibit = ChargeControlKeySet.chargingState.payload(inhibit: true)
        suite.expect(stateInhibit.count == 1 && stateInhibit[0].key == "CHTE"
                        && stateInhibit[0].bytes == [0x01, 0x00, 0x00, 0x00],
                     "CHTE inhibits with a 1 in its first byte")
        let stateAllow = ChargeControlKeySet.chargingState.payload(inhibit: false)
        suite.expect(stateAllow.count == 1 && stateAllow[0].bytes == [0x00, 0x00, 0x00, 0x00],
                     "CHTE allows with all zeros")
        let pairInhibit = ChargeControlKeySet.chargingFlags.payload(inhibit: true)
        suite.expect(pairInhibit.map(\.key) == ["CH0B", "CH0C"]
                        && pairInhibit.allSatisfy { $0.bytes == [0x02] },
                     "the pair inhibits with 2, first key first")
        let pairAllow = ChargeControlKeySet.chargingFlags.payload(inhibit: false)
        suite.expect(pairAllow.allSatisfy { $0.bytes == [0x00] },
                     "the pair allows with 0")

        suite.expect(ChargeControlKeySet.chargingState.isInhibited([0x01, 0, 0, 0]) == true,
                     "a non-zero CHTE state reads as inhibited")
        suite.expect(ChargeControlKeySet.chargingState.isInhibited([0, 0, 0, 0]) == false,
                     "an all-zero CHTE state reads as charging allowed")
        suite.expect(ChargeControlKeySet.chargingState.isInhibited([0, 0]) == nil,
                     "a CHTE value of the wrong length is unknown")
        suite.expect(ChargeControlKeySet.chargingFlags.isInhibited([0x02]) == true,
                     "0x02 reads as inhibited")
        suite.expect(ChargeControlKeySet.chargingFlags.isInhibited([0x00]) == false,
                     "0x00 reads as charging allowed")
        suite.expect(ChargeControlKeySet.chargingFlags.isInhibited([0x07]) == nil,
                     "an unrecognised flag is never guessed")

        // MARK: IPC validation

        let accepted = ChargeLimitIPC.decodeConfiguration(
            try! JSONEncoder().encode(ChargeLimitConfiguration(upperPercent: 80)))
        suite.expect(accepted?.upperPercent == 80, "a supported configuration decodes")
        for invalid in [59, 101] {
            let decoded = ChargeLimitIPC.decodeConfiguration(
                try! JSONEncoder().encode(ChargeLimitConfiguration(upperPercent: invalid)))
            suite.expect(decoded == nil, "a limit outside 60-100 is rejected (\(invalid))")
        }

        let response = ChargeLimitIPC.decode(ChargeLimitIPC.encode(
            .failure(.unsupportedHardware, status: .empty)))
        suite.expect(response?.succeeded == false && response?.error == .unsupportedHardware,
                     "a failure reply round-trips")
    }
}
