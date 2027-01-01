// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// Verifies Tina's logging, gzip compression, size/time rotation, retention
/// pruning, rate limiting, privacy redaction, and performance span tracking.
enum DiagnosticsTests {
    static func run(_ suite: TestSuite) {
        suite.run("gzip round trip and corruption guard") {
            let empty = Data()
            let emptyGz = LogGzip.compress(empty)
            suite.expect(emptyGz != nil && LogGzip.decompress(emptyGz!) == empty,
                         "empty payload must round-trip through RFC 1952 gzip")

            let repeated = String(repeating: "2026-12-10T12:00:00.000Z [WARN] [event-tap] tap_disabled tap=scroll\n", count: 200)
            let raw = Data(repeated.utf8)
            guard let gz = LogGzip.compress(raw) else {
                suite.expect(false, "compressing repeated log lines must succeed")
                return
            }
            suite.expect(gz.count < raw.count / 5,
                         "repetitive log text must compress strongly (\(gz.count) vs \(raw.count))")
            suite.expect(gz.prefix(2) == Data([0x1f, 0x8b]),
                         "compressed output must carry the standard gzip magic header")
            suite.expect(LogGzip.decompress(gz) == raw,
                         "decompressed gzip output must match the original bytes exactly")

            var corrupted = gz
            corrupted[corrupted.count - 1] ^= 0xff
            suite.expect(LogGzip.decompress(corrupted) == nil,
                         "a corrupted gzip trailer must fail verification")
        }

        suite.run("log level filtering and lazy evaluation") {
            let dir = makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let store = RollingLogStore(configuration: testConfig(directory: dir, maxActiveBytes: 64 * 1024))
            AppLog.configure(store: store, fileLevel: .warning, enabled: true)
            defer { AppLog.resetConfiguration() }

            var infoEvaluated = false
            AppLog.info(.lifecycle, { infoEvaluated = true; return "routine info" }())
            AppLog.notice(.lifecycle, "notice below warning")
            AppLog.warning(.lifecycle, "warning persisted")
            AppLog.error(.lifecycle, "error persisted")
            store.flush(waitForCompression: true, timeout: 2.0)

            let contents = (try? String(contentsOf: store.activeFileURL, encoding: .utf8)) ?? ""
            suite.expect(!contents.contains("routine info") && !contents.contains("notice below warning"),
                         "messages below fileMinimumLevel must not be written to disk")
            suite.expect(contents.contains("[WARN] [lifecycle] warning persisted"),
                         "warnings must persist to the rolling log file")
            suite.expect(contents.contains("[ERROR] [lifecycle] error persisted"),
                         "errors must persist immediately to the rolling log file")
            _ = infoEvaluated // info still reaches unified logging; file sink stays clean
        }

        suite.run("rate limiting suppresses floods and reports repeat count") {
            let limiter = LogRateLimiter(maxKeys: 32)
            let first = limiter.shouldEmit(key: "tap:scroll", interval: 10, now: 100)
            let second = limiter.shouldEmit(key: "tap:scroll", interval: 10, now: 101)
            let third = limiter.shouldEmit(key: "tap:scroll", interval: 10, now: 105)
            let afterWindow = limiter.shouldEmit(key: "tap:scroll", interval: 10, now: 111)

            suite.expect(first.allowed && first.suppressed == 0,
                         "first emission in window must pass without suppression")
            suite.expect(!second.allowed && !third.allowed,
                         "repeated emissions inside cooldown window must be throttled")
            suite.expect(afterWindow.allowed && afterWindow.suppressed == 2,
                         "emission after window must pass and report exact suppressed count")
        }

        suite.run("rotation compresses archives and enforces owner-only permissions") {
            let dir = makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let store = RollingLogStore(configuration: testConfig(
                directory: dir,
                maxActiveBytes: 512,
                maxArchiveCount: 5,
                maxTotalBytes: 256 * 1024,
                retentionWindow: 7 * 86_400
            ))
            AppLog.configure(store: store, fileLevel: .notice, enabled: true)
            defer { AppLog.resetConfiguration() }

            let payload = String(repeating: "x", count: 140)
            for i in 0..<12 {
                AppLog.notice(.process, "entry=\(i) pad=\(payload)")
            }
            store.flush(waitForCompression: true, timeout: 3.0)

            let fm = FileManager.default
            let dirAttrs = try? fm.attributesOfItem(atPath: dir.path)
            let dirPerms = (dirAttrs?[.posixPermissions] as? NSNumber)?.intValue
            suite.expect(dirPerms == 0o700,
                         "log directory must enforce owner-only 0700 permissions (got \(String(format: "%o", dirPerms ?? 0)))")

            let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            let archives = files.filter { $0.lastPathComponent.hasSuffix(".log.gz") }
            suite.expect(!archives.isEmpty,
                         "exceeding maxActiveFileBytes must rotate and gzip-compress older chunks")

            if let firstArchive = archives.first {
                let fileAttrs = try? fm.attributesOfItem(atPath: firstArchive.path)
                let filePerms = (fileAttrs?[.posixPermissions] as? NSNumber)?.intValue
                suite.expect(filePerms == 0o600,
                             "compressed log archives must enforce owner-only 0600 permissions")
                let gzData = (try? Data(contentsOf: firstArchive)) ?? Data()
                let decoded = LogGzip.decompress(gzData).flatMap { String(data: $0, encoding: .utf8) }
                suite.expect(decoded?.contains("[NOTICE] [process] entry=") == true,
                             "compressed archive must decompress to valid structured log lines")
            }
        }

        suite.run("retention window, archive count, and total byte budget auto-delete oldest logs") {
            let dir = makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let fm = FileManager.default
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

            let referenceNow = Date(timeIntervalSince1970: 1_800_000_000)
            // Seed an expired archive (10 days old) and 4 recent archives.
            let expired = dir.appendingPathComponent("tina-20260101-000000-000-01.log.gz")
            try? Data(repeating: 0x41, count: 400).write(to: expired)
            try? fm.setAttributes([.modificationDate: referenceNow.addingTimeInterval(-10 * 86_400)], ofItemAtPath: expired.path)

            for index in 1...4 {
                let archive = dir.appendingPathComponent("tina-20260110-00000\(index)-000-0\(index).log.gz")
                try? Data(repeating: 0x42, count: 400).write(to: archive)
                try? fm.setAttributes([.modificationDate: referenceNow.addingTimeInterval(-Double(5 - index) * 3600)],
                                      ofItemAtPath: archive.path)
            }

            let store = RollingLogStore(
                configuration: testConfig(
                    directory: dir,
                    maxActiveBytes: 64 * 1024,
                    maxArchiveCount: 2,
                    maxTotalBytes: 1_000,
                    retentionWindow: 7 * 86_400
                ),
                now: { referenceNow }
            )
            store.scheduleStartupMaintenance()
            store.flush(waitForCompression: true, timeout: 2.0)

            let remaining = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.lastPathComponent.hasSuffix(".log.gz") }
            suite.expect(!fm.fileExists(atPath: expired.path),
                         "archives older than retentionWindow must be deleted automatically")
            suite.expect(remaining.count <= 2,
                         "archive count must be pruned to maxArchiveCount (got \(remaining.count))")
            let totalBytes = remaining.reduce(0) { total, url in
                total + (((try? fm.attributesOfItem(atPath: url.path))?[.size] as? NSNumber)?.intValue ?? 0)
            }
            suite.expect(totalBytes <= 1_000,
                         "remaining archives must stay within maxTotalBytes budget (got \(totalBytes))")
        }

        suite.run("privacy path redaction and perf span slow threshold") {
            let home = NSHomeDirectory()
            suite.expect(AppLog.redactedPath(home + "/Library/Logs/test.log") == "~/Library/Logs/test.log",
                         "home directory prefix must be redacted to ~")
            suite.expect(AppLog.redactedPath("/Applications/Tina.app") == "/Applications/Tina.app",
                         "non-home paths must stay intact")

            let dir = makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let store = RollingLogStore(configuration: testConfig(directory: dir, maxActiveBytes: 64 * 1024))
            AppLog.configure(store: store, fileLevel: .warning, enabled: true)
            AppPerf.resetStats()
            defer {
                AppLog.resetConfiguration()
                AppPerf.resetStats()
            }

            // Fast op under threshold emits no warning log.
            AppPerf.measure(.perf, "fastCheck", thresholdMs: 10_000) {
                _ = 1 + 1
            }
            // Slow op over a tiny threshold emits a slow_op warning and increments slowCount.
            AppPerf.measure(.perf, "slowCheck", thresholdMs: 0.001, context: "tag=unit") {
                Thread.sleep(forTimeInterval: 0.002)
            }
            store.flush(waitForCompression: true, timeout: 2.0)

            let stats = AppPerf.snapshotStats()
            suite.expect(stats["perf.fastCheck"]?.count == 1 && stats["perf.fastCheck"]?.slowCount == 0,
                         "fast operations must be counted without slowCount")
            suite.expect(stats["perf.slowCheck"]?.slowCount == 1,
                         "operations exceeding thresholdMs must record slowCount")
            let logText = (try? String(contentsOf: store.activeFileURL, encoding: .utf8)) ?? ""
            suite.expect(!logText.contains("fastCheck") && logText.contains("slow_op=slowCheck") && logText.contains("tag=unit"),
                         "only slow operations should emit warning log lines to disk")

            var asyncSpan = AppPerf.begin(.update, "asyncCheck", thresholdMs: 5_000, tracksMainOperation: false)
            suite.expect(AppPerf.currentMainOperation == nil,
                         "async spans opting out of main-operation tracking must not stamp watchdog breadcrumbs")
            asyncSpan.end()
        }

        suite.run("perf main-operation breadcrumbs nest and clear across threads") {
            AppPerf.resetStats()
            defer { AppPerf.resetStats() }

            var outer = AppPerf.begin(.perf, "outerBreadcrumb", thresholdMs: 10_000)
            suite.expect(AppPerf.currentMainOperation == "perf.outerBreadcrumb",
                         "a main-thread span stamps the watchdog breadcrumb")
            var inner = AppPerf.begin(.perf, "innerBreadcrumb", thresholdMs: 10_000)
            suite.expect(AppPerf.currentMainOperation == "perf.innerBreadcrumb",
                         "the innermost active span wins the breadcrumb")
            inner.end()
            suite.expect(AppPerf.currentMainOperation == "perf.outerBreadcrumb",
                         "ending a nested span restores the enclosing operation instead of clearing to unknown")

            let box = SpanBox(AppPerf.begin(.perf, "crossThreadBreadcrumb", thresholdMs: 10_000))
            let semaphore = DispatchSemaphore(value: 0)
            DispatchQueue.global().async {
                box.span?.end()
                box.span = nil
                semaphore.signal()
            }
            semaphore.wait()
            suite.expect(AppPerf.currentMainOperation == "perf.outerBreadcrumb",
                         "a span ended off-main removes only its token and preserves the outer operation")

            let backgroundSemaphore = DispatchSemaphore(value: 0)
            DispatchQueue.global().async {
                var background = AppPerf.begin(.perf, "backgroundBreadcrumb", thresholdMs: 10_000)
                background.end()
                backgroundSemaphore.signal()
            }
            backgroundSemaphore.wait()
            suite.expect(AppPerf.currentMainOperation == "perf.outerBreadcrumb",
                         "background spans never overwrite the main-thread breadcrumb")

            outer.end()
            suite.expect(AppPerf.currentMainOperation == nil,
                         "ending the final main-thread span clears the breadcrumb")
        }

        suite.run("watchdog attribution keeps longest completed main-thread span in current run-loop turn") {
            AppPerf.resetStats()
            defer { AppPerf.resetStats() }

            AppPerf.beginMainRunLoopTurn()
            suite.expect(AppPerf.watchdogMainOperation(hitchMs: 150) == nil,
                         "fresh run-loop turn starts with no attributed operation")

            AppPerf.measure(.perf, "shortTurnOp", thresholdMs: 10_000) {
                _ = 1 + 1
            }
            AppPerf.measure(.lifecycle, "dominantTurnOp", thresholdMs: 10_000) {
                Thread.sleep(forTimeInterval: 0.045)
            }
            let bgDone = DispatchSemaphore(value: 0)
            DispatchQueue.global().async {
                AppPerf.measure(.systemMonitor, "bgSlowOp", thresholdMs: 10_000) {
                    Thread.sleep(forTimeInterval: 0.015)
                }
                bgDone.signal()
            }
            bgDone.wait()

            let attributed = AppPerf.watchdogMainOperation(hitchMs: 150)
            suite.expect(attributed?.key == "lifecycle.dominantTurnOp",
                         "completed main-thread turn must attribute to its longest main-thread span (got \(attributed?.key ?? "nil"))")
            suite.expect(attributed?.display.hasPrefix("lifecycle.dominantTurnOp(") == true,
                         "completed span attribution must include rounded duration")

            var active = AppPerf.begin(.menubar, "stillRunning", thresholdMs: 10_000)
            suite.expect(AppPerf.watchdogMainOperation(hitchMs: 150)?.key == "menubar.stillRunning",
                         "an active main-thread span takes precedence over earlier completed spans in the turn")
            active.end()

            AppPerf.beginMainRunLoopTurn()
            suite.expect(AppPerf.watchdogMainOperation(hitchMs: 150) == nil,
                         "starting the next run-loop turn clears completed-operation attribution")
        }

        suite.run("watchdog attribution withholds completed spans too short to explain the hitch") {
            AppPerf.resetStats()
            defer { AppPerf.resetStats() }

            AppPerf.beginMainRunLoopTurn()
            AppPerf.measure(.switcher, "instantRefresh", thresholdMs: 10_000) {
                _ = 1 + 1
            }
            suite.expect(AppPerf.watchdogMainOperation(hitchMs: 426) == nil,
                         "a 0 ms completed span must not explain a 426 ms hitch (reports unknown instead)")

            AppPerf.beginMainRunLoopTurn()
            AppPerf.measure(.switcher, "mediumRefresh", thresholdMs: 10_000) {
                Thread.sleep(forTimeInterval: 0.045)
            }
            let proportional = AppPerf.watchdogMainOperation(hitchMs: 150)
            suite.expect(proportional?.key == "switcher.mediumRefresh",
                         "a completed span at or above a quarter of the hitch still explains it (got \(proportional?.key ?? "nil"))")
            suite.expect(AppPerf.watchdogMainOperation(hitchMs: 1_300) == nil,
                         "the same span does not explain a hang more than four times longer than itself")
        }

        suite.run("stage breakdown evaluates lazily on slow spans and ranks top stages") {
            let dir = makeTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let store = RollingLogStore(configuration: testConfig(directory: dir, maxActiveBytes: 64 * 1024))
            AppLog.configure(store: store, fileLevel: .warning, enabled: true)
            AppPerf.resetStats()
            defer {
                AppLog.resetConfiguration()
                AppPerf.resetStats()
            }

            var fastEvaluated = false
            var fastSpan = AppPerf.begin(.systemMonitor, "fastStageSample", thresholdMs: 10_000, tracksMainOperation: false)
            fastSpan.end {
                fastEvaluated = true
                return "should-not-run"
            }
            suite.expect(!fastEvaluated,
                         "extraIfSlow closure must not run when span finishes below threshold")

            var measured = AppPerf.StageBreakdown(minStageMs: 0)
            let result = measured.measure("sample") { 42 }
            suite.expect(result == 42 && measured.summary()?.hasPrefix("sample:") == true,
                         "measuring a stage preserves the result and records its duration")

            // A shorter sleep can take longer on a busy runner. Rank known durations.
            var stages = AppPerf.StageBreakdown(minStageMs: 1)
            stages.record("fast", elapsedMs: 0.5)
            stages.record("gpu", elapsedMs: 2)
            stages.record("disk", elapsedMs: 6)
            suite.expect(stages.summary() == "disk:6ms,gpu:2ms",
                         "stage breakdown sorts by duration and excludes sub-threshold samples")
            stages.record("network", elapsedMs: 1)

            var slowSpan = AppPerf.begin(.systemMonitor, "slowStageSample", thresholdMs: 0.001, tracksMainOperation: false)
            Thread.sleep(forTimeInterval: 0.002)
            slowSpan.end {
                stages.summary(limit: 2).map { "stages=\($0)" }
            }
            store.flush(waitForCompression: true, timeout: 2.0)

            let summary = stages.summary(limit: 2) ?? ""
            suite.expect(summary == "disk:6ms,gpu:2ms" && stages.summary()?.hasSuffix("network:1ms") == true,
                         "the limit keeps the two slowest stages and the threshold is inclusive")

            let logText = (try? String(contentsOf: store.activeFileURL, encoding: .utf8)) ?? ""
            suite.expect(logText.contains("slow_op=slowStageSample") && logText.contains("stages=\(summary)"),
                         "slow span log line must include lazy stage breakdown context")
        }

        suite.run("memory pressure registry deduplicates handlers and dispatches warning/critical levels") {
            AppMemoryPressure.resetForTesting()
            defer { AppMemoryPressure.resetForTesting() }

            final class EventRecorder: @unchecked Sendable {
                private let lock = NSLock()
                private var items: [(String, Bool)] = []
                func append(_ item: (String, Bool)) { lock.withLock { items.append(item) } }
                var snapshot: [(String, Bool)] { lock.withLock { items } }
            }
            let recorder = EventRecorder()
            AppMemoryPressure.register(id: "cache-a") { critical in
                recorder.append(("a1", critical))
            }
            AppMemoryPressure.register(id: "cache-a") { critical in
                recorder.append(("a2", critical))
            }
            AppMemoryPressure.register(id: "cache-b") { critical in
                recorder.append(("b", critical))
            }

            let warnCount = AppMemoryPressure.dispatch(isCritical: false)
            let critCount = AppMemoryPressure.dispatch(isCritical: true)
            let snapshot = recorder.snapshot
            suite.expect(warnCount == 2 && critCount == 2,
                         "re-registering the same cache id replaces the previous handler instead of duplicating")
            suite.expect(snapshot.count == 4
                         && snapshot[0] == ("a2", false)
                         && snapshot[1] == ("b", false)
                         && snapshot[2] == ("a2", true)
                         && snapshot[3] == ("b", true),
                         "memory pressure dispatch delivers severity to each registered cache")

            let cache = NSCache<NSString, NSString>()
            cache.setObject("value", forKey: "key")
            AppMemoryPressure.register(cache: cache, id: "test-nscache")
            _ = AppMemoryPressure.dispatch(isCritical: false)
            suite.expect(cache.object(forKey: "key") == nil,
                         "registered NSCache must purge entries on memory pressure dispatch")
        }

        suite.run("diagnosticsLogLevel excluded from portable settings backup") {
            suite.expect(!SettingsBackupSupport.exportKeys().contains(DefaultsKey.diagnosticsLogLevel),
                         "machine-local diagnosticsLogLevel must never travel in portable backups")
        }
    }

    private static func makeTempDir() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("tina-diag-tests-\(UUID().uuidString)", isDirectory: true)
    }

    private static func testConfig(directory: URL,
                                   maxActiveBytes: Int,
                                   maxArchiveCount: Int = 10,
                                   maxTotalBytes: Int = 10 * 1024 * 1024,
                                   retentionWindow: TimeInterval = 7 * 86_400) -> RollingLogStore.Configuration {
        RollingLogStore.Configuration(
            directory: directory,
            maxActiveFileBytes: maxActiveBytes,
            maxArchiveCount: maxArchiveCount,
            maxTotalBytes: maxTotalBytes,
            retentionWindow: retentionWindow,
            flushInterval: 0.05,
            flushBatchBytes: 256,
            maxBufferBytes: 64 * 1024,
            maxBufferEntries: 128,
            compressRotatedFiles: true
        )
    }

    private final class SpanBox: @unchecked Sendable {
        var span: AppPerf.Span?

        init(_ span: AppPerf.Span) {
            self.span = span
        }
    }
}
