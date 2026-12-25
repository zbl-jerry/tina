// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import Darwin
import Foundation

/// Zero-idle-wakeup runtime health monitor for macOS menu bar apps:
///
/// 1. **Main-thread hitch detector** via a `CFRunLoopObserver` on the main
///    run loop (`.afterWaiting` → `.beforeWaiting`). Unlike polling watchdogs,
///    it spawns no background thread and causes **zero CPU wakeups when idle**;
///    cost per active turn is a single monotonic clock read (~25 ns).
/// 2. **Kernel memory-pressure monitor** via `DispatchSource.makeMemoryPressureSource`
///    (purely event-driven, zero polling). Logs physical footprint and top slow
///    operations when macOS signals `.warning` or `.critical`.
/// 3. **Sleep/wake awareness**: pauses hitch attribution across system sleep
///    so wake transitions are never misreported as main-thread stalls.
final class RuntimeWatchdog {
    static let shared = RuntimeWatchdog()

    static let warningHitchMs: Double = 250
    static let severeHitchMs: Double = 1_000

    private var runLoopObserver: CFRunLoopObserver?
    private var nestedModeObserver: CFRunLoopObserver?
    private var memoryPressureSource: DispatchSourceMemoryPressure?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    private var started = false
    private var asleep = false
    private var turnStartedNsec: UInt64 = 0
    private var lastWakeNsec: UInt64 = 0
    private var hitchCount: Int = 0
    private var maxHitchMs: Double = 0
    private var eventTapTimeoutCount: Int = 0

    private init() {}

    func start() {
        guard !started else { return }
        started = true
        installRunLoopObserver()
        installMemoryPressureMonitor()
        installSleepObservers()
    }

    func stop() {
        guard started else { return }
        started = false
        if let observer = runLoopObserver {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .defaultMode)
            runLoopObserver = nil
        }
        if let observer = nestedModeObserver {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            nestedModeObserver = nil
        }
        if let source = memoryPressureSource {
            source.cancel()
            memoryPressureSource = nil
        }
        let center = NSWorkspace.shared.notificationCenter
        if let sleepObserver { center.removeObserver(sleepObserver) }
        if let wakeObserver { center.removeObserver(wakeObserver) }
        sleepObserver = nil
        wakeObserver = nil
        turnStartedNsec = 0
    }

    func recordEventTapTimeout() {
        eventTapTimeoutCount += 1
    }

    /// Logs one concise session health summary at key lifecycle checkpoints
    /// (startup healthy mark, memory pressure, clean shutdown).
    func logHealthSummary(stage: String, startupMs: Double? = nil) {
        let footprintMB = Self.currentPhysicalFootprintMB()
        let footprintText = footprintMB.map {
            String(format: "%.1fMB", locale: Locale(identifier: "en_US_POSIX"), $0)
        } ?? "n/a"
        let startupText = startupMs.map {
            String(format: " startup=%.1fms", locale: Locale(identifier: "en_US_POSIX"), $0)
        } ?? ""
        let maxHitchText = String(format: "%.0fms", locale: Locale(identifier: "en_US_POSIX"), maxHitchMs)
        let topSlow = AppPerf.summaryLine(limit: 4)
        AppLog.notice(
            .watchdog,
            "health stage=\(stage)\(startupText) phys=\(footprintText) hitches=\(hitchCount) maxHitch=\(maxHitchText) tapTimeouts=\(eventTapTimeoutCount) slowOps=[\(topSlow)]"
        )
    }

    /// Reads this process's real `phys_footprint` in MiB (same metric Activity Monitor shows).
    static func currentPhysicalFootprintMB() -> Double? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr: kern_return_t = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return nil }
        return Double(info.phys_footprint) / (1024.0 * 1024.0)
    }

    // MARK: - Private

    private func installRunLoopObserver() {
        let activities: CFRunLoopActivity = [.afterWaiting, .beforeWaiting]
        let observer = CFRunLoopObserverCreateWithHandler(
            kCFAllocatorDefault,
            activities.rawValue,
            true,
            0
        ) { [weak self] _, activity in
            self?.handleRunLoopActivity(activity)
        }
        if let observer {
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .defaultMode)
            runLoopObserver = observer
        }

        // Entering a nested AppKit tracking/modal mode (e.g. open NSMenu,
        // window drag, NSOpenPanel) runs interactively inside a default-mode
        // event callback; discard the outer turn start so user menu/drag time
        // is never misreported as a main-thread hang.
        let modeObserver = CFRunLoopObserverCreateWithHandler(
            kCFAllocatorDefault,
            CFRunLoopActivity.entry.rawValue,
            true,
            0
        ) { [weak self] _, _ in
            guard let mode = CFRunLoopCopyCurrentMode(CFRunLoopGetMain()),
                  mode != CFRunLoopMode.defaultMode else { return }
            self?.turnStartedNsec = 0
        }
        if let modeObserver {
            CFRunLoopAddObserver(CFRunLoopGetMain(), modeObserver, .commonModes)
            nestedModeObserver = modeObserver
        }
    }

    private func handleRunLoopActivity(_ activity: CFRunLoopActivity) {
        let now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        if activity == .afterWaiting {
            turnStartedNsec = now
            AppPerf.beginMainRunLoopTurn()
            return
        }
        guard activity == .beforeWaiting, turnStartedNsec > 0 else { return }
        let elapsedNsec = now &- turnStartedNsec
        turnStartedNsec = 0
        guard !asleep else { return }
        // Ignore the first 2 seconds immediately after wake while macOS resumes threads.
        if lastWakeNsec > 0, (now &- lastWakeNsec) < 2_000_000_000 { return }

        let elapsedMs = Double(elapsedNsec) / 1_000_000.0
        guard elapsedMs >= Self.warningHitchMs else { return }

        hitchCount += 1
        if elapsedMs > maxHitchMs { maxHitchMs = elapsedMs }
        let attribution = AppPerf.watchdogMainOperation(hitchMs: elapsedMs)
        let op = attribution?.display ?? "unknown"
        let rateKey = attribution?.key ?? "unknown"
        let formatted = String(format: "%.1fms", locale: Locale(identifier: "en_US_POSIX"), elapsedMs)
        if elapsedMs >= Self.severeHitchMs {
            AppLog.error(.watchdog,
                         "main_thread_hang elapsed=\(formatted) mode=default op=\(op) count=\(hitchCount)",
                         rateLimitKey: "hang:\(rateKey)",
                         interval: 10)
        } else {
            AppLog.warning(.watchdog,
                           "main_thread_hitch elapsed=\(formatted) mode=default op=\(op) count=\(hitchCount)",
                           rateLimitKey: "hitch:\(rateKey)",
                           interval: 15)
        }
    }

    private func installMemoryPressureMonitor() {
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self, weak source] in
            guard let source else { return }
            let event = source.data
            let isCritical = event.contains(.critical)
            let level = isCritical ? "critical" : "warning"
            let purged = AppMemoryPressure.dispatch(isCritical: isCritical)
            let footprintMB = Self.currentPhysicalFootprintMB()
            let footprintText = footprintMB.map {
                String(format: "%.1fMB", locale: Locale(identifier: "en_US_POSIX"), $0)
            } ?? "n/a"
            let topSlow = AppPerf.summaryLine(limit: 4)
            if isCritical {
                AppLog.error(.watchdog,
                             "memory_pressure level=\(level) phys=\(footprintText) purgedCaches=\(purged) slowOps=[\(topSlow)]",
                             rateLimitKey: "mem-critical",
                             interval: 30)
            } else {
                AppLog.warning(.watchdog,
                               "memory_pressure level=\(level) phys=\(footprintText) purgedCaches=\(purged) slowOps=[\(topSlow)]",
                               rateLimitKey: "mem-warning",
                               interval: 60)
            }
            _ = self
        }
        source.resume()
        memoryPressureSource = source
    }

    private func installSleepObservers() {
        let center = NSWorkspace.shared.notificationCenter
        sleepObserver = center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.asleep = true
            self?.turnStartedNsec = 0
            AppLog.notice(.lifecycle, "system_will_sleep")
            AppLog.flush(timeout: 0.3)
        }
        wakeObserver = center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.asleep = false
            self?.lastWakeNsec = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
            self?.turnStartedNsec = 0
            AppLog.notice(.lifecycle, "system_did_wake")
        }
    }
}
