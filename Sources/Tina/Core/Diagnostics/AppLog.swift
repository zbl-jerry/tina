// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Darwin
import Foundation
import os

/// Severity levels shared between Apple's unified log (`os.Logger`) and the
/// local rolling compressed file sink.
enum AppLogLevel: Int, Comparable, CaseIterable, Sendable {
    case debug = 0
    case info = 1
    case notice = 2
    case warning = 3
    case error = 4
    case fault = 5

    static func < (lhs: AppLogLevel, rhs: AppLogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var tag: String {
        switch self {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .notice: return "NOTICE"
        case .warning: return "WARN"
        case .error: return "ERROR"
        case .fault: return "FAULT"
        }
    }

    var osLogType: OSLogType {
        switch self {
        case .debug: return .debug
        case .info: return .info
        case .notice: return .default
        case .warning: return .default
        case .error: return .error
        case .fault: return .fault
        }
    }

    init?(name: String) {
        switch name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "debug": self = .debug
        case "info": self = .info
        case "notice", "default": self = .notice
        case "warn", "warning": self = .warning
        case "error": self = .error
        case "fault", "critical": self = .fault
        default: return nil
        }
    }
}

/// Stable categories covering every critical subsystem in Tina.
enum AppLogCategory: String, CaseIterable, Sendable {
    case lifecycle
    case features
    case permissions
    case menubar
    case menuBarLayout = "MenuBarOrganizerLayout"
    case menuBarFloatingBar = "MenuBarFloatingBar"
    case eventTap = "event-tap"
    case shortcuts
    case process
    case storage
    case backup
    case display
    case displayPresets = "display-presets"
    case keepAwake = "keep-awake"
    case fanControl = "FanControl"
    case chargeLimit = "ChargeLimit"
    case spacesOrder = "spaces-order"
    case windowCapture = "window-capture"
    case switcher
    case notch
    case audio
    case clipboard
    case shelf
    case recorder
    case agentUsage = "agent-usage"
    case systemMonitor = "system-monitor"
    case update
    case cleaner
    case uninstaller
    case finder
    case localSend = "local-send"
    case notifications
    case totpHotkeys = "totp-hotkeys"
    case windowLayout = "window-layout"
    case windowPinning = "window-pinning"
    case dockPreview = "dock-preview"
    case commandBar = "command-bar"
    case homebrew
    case hosts
    case appUpdates = "app-updates"
    case launchItems = "launch-items"
    case appRepair = "app-repair"
    case automation
    case media
    case quickTools = "quick-tools"
    case wallpaper
    case launchpad
    case portManager = "port-manager"
    case killProcess = "kill-process"
    case bluetooth
    case macSettings = "mac-settings"
    case managedDownloads = "managed-downloads"
    case diskImageInstaller = "disk-image-installer"
    case usageStats = "usage-stats"
    case autoInputSource = "auto-input-source"
    case mouse
    case keyboard
    case radialMenu = "radial-menu"
    case snippets
    case quitProtection = "quit-protection"
    case feedback
    case perf
    case watchdog
}

/// Sliding-window deduplicator so a failing sensor, disconnected display, or
/// stuck window-server tap can never flood disk or CPU with identical lines.
final class LogRateLimiter: @unchecked Sendable {
    private struct Entry {
        var lastEmittedAt: TimeInterval
        var suppressedCount: Int
    }

    private let lock = OSAllocatedUnfairLock(initialState: [String: Entry]())
    private let maxKeys: Int

    init(maxKeys: Int = 256) {
        self.maxKeys = max(16, maxKeys)
    }

    /// Returns `(allowed: true, suppressed: N)` when the event should emit now
    /// (with `N` repeats suppressed since the previous emission), or
    /// `(allowed: false, suppressed: 0)` when throttled.
    func shouldEmit(key: String, interval: TimeInterval, now: TimeInterval) -> (allowed: Bool, suppressed: Int) {
        guard interval > 0 else { return (true, 0) }
        return lock.withLock { entries in
            if let existing = entries[key] {
                if now - existing.lastEmittedAt < interval {
                    entries[key] = Entry(lastEmittedAt: existing.lastEmittedAt,
                                         suppressedCount: existing.suppressedCount + 1)
                    return (false, 0)
                }
                let suppressed = existing.suppressedCount
                entries[key] = Entry(lastEmittedAt: now, suppressedCount: 0)
                return (true, suppressed)
            }
            if entries.count >= maxKeys {
                // Evict stale entries first to keep memory strictly bounded.
                let cutoff = now - max(interval, 60)
                entries = entries.filter { $0.value.lastEmittedAt >= cutoff }
                if entries.count >= maxKeys, let oldestKey = entries.min(by: { $0.value.lastEmittedAt < $1.value.lastEmittedAt })?.key {
                    entries.removeValue(forKey: oldestKey)
                }
            }
            entries[key] = Entry(lastEmittedAt: now, suppressedCount: 0)
            return (true, 0)
        }
    }

    func reset() {
        lock.withLock { $0.removeAll() }
    }
}

/// Local, owner-only, buffered, rotating and gzip-compressing log file sink.
///
/// Designed for zero main-thread I/O and negligible disk/CPU/memory overhead:
/// - Writes are batched in a bounded in-memory buffer and flushed on a serial
///   `.utility` queue every `flushInterval` seconds, when the buffer reaches
///   `flushBatchBytes`, or immediately on `.error`/`.fault`.
/// - Active file rotates when exceeding `maxActiveFileBytes` or across UTC day
///   boundaries. Rotated files compress asynchronously on `.background` QoS
///   into standard `.log.gz` archives.
/// - Archives older than `retentionWindow`, beyond `maxArchiveCount`, or over
///   `maxTotalBytes` are automatically pruned.
/// - Directory (`0o700`) and files (`0o600`) stay strictly owner-only.
final class RollingLogStore: @unchecked Sendable {
    struct Configuration: Sendable {
        let directory: URL
        let maxActiveFileBytes: Int
        let maxArchiveCount: Int
        let maxTotalBytes: Int
        let retentionWindow: TimeInterval
        let flushInterval: TimeInterval
        let flushBatchBytes: Int
        let maxBufferBytes: Int
        let maxBufferEntries: Int
        let compressRotatedFiles: Bool

        static func defaultConfiguration(for directory: URL) -> Configuration {
            Configuration(
                directory: directory,
                maxActiveFileBytes: 2 * 1024 * 1024,       // 2 MB active file
                maxArchiveCount: 10,                        // up to 10 compressed archives
                maxTotalBytes: 10 * 1024 * 1024,            // 10 MB total budget
                retentionWindow: 7 * 24 * 60 * 60,          // 7-day rolling window
                flushInterval: 3.0,                         // coalesce writes over 3s
                flushBatchBytes: 16 * 1024,                 // early flush at 16 KB
                maxBufferBytes: 64 * 1024,                  // hard 64 KB RAM cap
                maxBufferEntries: 128,                      // hard line cap
                compressRotatedFiles: true
            )
        }
    }

    struct PendingEntry {
        let level: AppLogLevel
        let line: Data
    }

    private struct BufferState {
        var entries: [PendingEntry] = []
        var bytes: Int = 0
        var droppedCount: Int = 0
        var flushScheduled: Bool = false
    }

    static let activeFileName = "tina-current.log"
    private static let archivePrefix = "tina-"
    private static let directoryPermissions = 0o700
    private static let filePermissions = 0o600

    let configuration: Configuration

    private let ioQueue = DispatchQueue(label: "com.tina.diagnostics.log-io", qos: .utility)
    private let compressionQueue = DispatchQueue(label: "com.tina.diagnostics.log-compress", qos: .background)
    private let bufferLock = OSAllocatedUnfairLock(initialState: BufferState())
    private let now: () -> Date
    private var fileHandle: FileHandle?
    private var currentFileSize: Int = 0
    private var currentDayStamp: String?
    private var directoryPrepared = false
    private var rotationSequence: Int = 0

    init(configuration: Configuration, now: @escaping () -> Date = Date.init) {
        self.configuration = configuration
        self.now = now
    }

    /// Standard macOS log folder: `~/Library/Logs/<bundle id>`, nil outside a real app bundle
    /// (so headless unit tests never touch the user's real logs unless configured explicitly).
    static func defaultDirectoryURL() -> URL? {
        guard let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty,
              let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else {
            return nil
        }
        return library
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent(bundleID, isDirectory: true)
    }

    var activeFileURL: URL {
        configuration.directory.appendingPathComponent(Self.activeFileName, isDirectory: false)
    }

    /// Enqueues one formatted line without blocking the caller.
    func append(level: AppLogLevel, line: String) {
        let data = Data((line + "\n").utf8)
        let shouldFlushNow: Bool
        let shouldScheduleDelayed: Bool

        (shouldFlushNow, shouldScheduleDelayed) = bufferLock.withLock { state in
            while (state.bytes + data.count > configuration.maxBufferBytes
                   || state.entries.count >= configuration.maxBufferEntries),
                  !state.entries.isEmpty {
                // Shed the lowest-severity oldest entry first so errors survive bursts.
                if let dropIndex = state.entries.indices.min(by: { state.entries[$0].level < state.entries[$1].level }) {
                    let removed = state.entries.remove(at: dropIndex)
                    state.bytes -= removed.line.count
                    state.droppedCount += 1
                } else {
                    break
                }
            }
            if data.count <= configuration.maxBufferBytes {
                state.entries.append(PendingEntry(level: level, line: data))
                state.bytes += data.count
            } else {
                state.droppedCount += 1
            }

            let immediate = level >= .error || state.bytes >= configuration.flushBatchBytes
            if immediate {
                state.flushScheduled = true
                return (true, false)
            }
            if !state.flushScheduled {
                state.flushScheduled = true
                return (false, true)
            }
            return (false, false)
        }

        if shouldFlushNow {
            ioQueue.async { [weak self] in
                self?.drainBufferToDisk()
            }
        } else if shouldScheduleDelayed {
            ioQueue.asyncAfter(deadline: .now() + configuration.flushInterval) { [weak self] in
                self?.drainBufferToDisk()
            }
        }
    }

    /// Runs initial retention cleanup off the main thread once after startup.
    func scheduleStartupMaintenance() {
        ioQueue.async { [weak self] in
            self?.pruneOldArchives()
        }
    }

    /// Flushes buffered log lines (and optionally waits for pending compression
    /// in tests or shutdown). Bounded by `timeout` so shutdown can never hang.
    func flush(waitForCompression: Bool = false, timeout: TimeInterval = 1.0) {
        let ioDone = DispatchSemaphore(value: 0)
        ioQueue.async { [weak self] in
            self?.drainBufferToDisk()
            ioDone.signal()
        }
        _ = ioDone.wait(timeout: .now() + max(0.05, timeout))

        if waitForCompression {
            let compressDone = DispatchSemaphore(value: 0)
            compressionQueue.async {
                compressDone.signal()
            }
            _ = compressDone.wait(timeout: .now() + max(0.05, timeout))
            let pruneDone = DispatchSemaphore(value: 0)
            ioQueue.async { [weak self] in
                self?.pruneOldArchives()
                pruneDone.signal()
            }
            _ = pruneDone.wait(timeout: .now() + max(0.05, timeout))
        }
    }

    /// Forces rotation and pruning immediately (used by tests or explicit log export).
    func rotateNow(waitForCompression: Bool = false) {
        let done = DispatchSemaphore(value: 0)
        ioQueue.async { [weak self] in
            self?.drainBufferToDisk()
            self?.rotateActiveFileIfNeeded(force: true)
            done.signal()
        }
        _ = done.wait(timeout: .now() + 2.0)
        if waitForCompression {
            flush(waitForCompression: true, timeout: 5.0)
        }
    }

    /// Closes open file descriptor cleanly on app termination after flushing.
    func close(timeout: TimeInterval = 0.75) {
        let done = DispatchSemaphore(value: 0)
        ioQueue.async { [weak self] in
            self?.drainBufferToDisk()
            try? self?.fileHandle?.close()
            self?.fileHandle = nil
            done.signal()
        }
        _ = done.wait(timeout: .now() + max(0.05, timeout))
    }

    // MARK: - Private I/O (ioQueue only)

    private func drainBufferToDisk() {
        let (entries, dropped): ([PendingEntry], Int) = bufferLock.withLock { state in
            let batch = state.entries
            let drops = state.droppedCount
            state.entries.removeAll(keepingCapacity: true)
            state.bytes = 0
            state.droppedCount = 0
            state.flushScheduled = false
            return (batch, drops)
        }
        guard !entries.isEmpty || dropped > 0 else { return }

        var payload = Data()
        payload.reserveCapacity(entries.reduce(0) { $0 + $1.line.count } + (dropped > 0 ? 96 : 0))
        for entry in entries {
            payload.append(entry.line)
        }
        if dropped > 0 {
            let notice = "\(AppLog.formatTimestamp(now())) [WARN] [lifecycle] log_buffer_dropped count=\(dropped)\n"
            payload.append(Data(notice.utf8))
        }

        writePayload(payload)
    }

    private func writePayload(_ payload: Data) {
        guard ensureDirectoryExists() else { return }

        let today = Self.dayStamp(now())
        if let existingDay = currentDayStamp, existingDay != today, currentFileSize > 0 {
            rotateActiveFileIfNeeded(force: true)
        }

        guard let handle = openActiveFileIfNeeded(dayStamp: today) else { return }
        do {
            try handle.write(contentsOf: payload)
            currentFileSize += payload.count
            if currentFileSize >= configuration.maxActiveFileBytes {
                rotateActiveFileIfNeeded(force: true)
            }
        } catch {
            // Reopen lazily on next flush if the file descriptor became invalid.
            try? fileHandle?.close()
            fileHandle = nil
            currentFileSize = 0
        }
    }

    private func ensureDirectoryExists() -> Bool {
        let fm = FileManager.default
        if directoryPrepared, fm.fileExists(atPath: configuration.directory.path) {
            return true
        }
        do {
            try fm.createDirectory(at: configuration.directory,
                                   withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: Self.directoryPermissions])
            try? fm.setAttributes([.posixPermissions: Self.directoryPermissions],
                                  ofItemAtPath: configuration.directory.path)
            directoryPrepared = true
            return true
        } catch {
            directoryPrepared = false
            return false
        }
    }

    private func openActiveFileIfNeeded(dayStamp: String) -> FileHandle? {
        let fm = FileManager.default
        let path = activeFileURL.path
        if let handle = fileHandle {
            if fm.fileExists(atPath: path) {
                return handle
            }
            try? handle.close()
            fileHandle = nil
            currentFileSize = 0
        }

        if !fm.fileExists(atPath: path) {
            guard fm.createFile(atPath: path,
                                contents: nil,
                                attributes: [.posixPermissions: Self.filePermissions]) else {
                return nil
            }
            currentFileSize = 0
            currentDayStamp = dayStamp
        } else {
            try? fm.setAttributes([.posixPermissions: Self.filePermissions], ofItemAtPath: path)
            let attrs = try? fm.attributesOfItem(atPath: path)
            currentFileSize = (attrs?[.size] as? NSNumber)?.intValue ?? 0
            if let modified = attrs?[.modificationDate] as? Date {
                currentDayStamp = Self.dayStamp(modified)
            } else {
                currentDayStamp = dayStamp
            }
            if let existingDay = currentDayStamp, existingDay != dayStamp, currentFileSize > 0 {
                rotateActiveFileIfNeeded(force: true)
                return openActiveFileIfNeeded(dayStamp: dayStamp)
            }
        }

        guard let handle = try? FileHandle(forWritingTo: activeFileURL) else { return nil }
        _ = try? handle.seekToEnd()
        fileHandle = handle
        return handle
    }

    private func rotateActiveFileIfNeeded(force: Bool) {
        let fm = FileManager.default
        let activePath = activeFileURL.path
        guard fm.fileExists(atPath: activePath) else { return }
        if !force && currentFileSize < configuration.maxActiveFileBytes { return }

        try? fileHandle?.close()
        fileHandle = nil

        let size = ((try? fm.attributesOfItem(atPath: activePath))?[.size] as? NSNumber)?.intValue ?? currentFileSize
        currentFileSize = 0
        currentDayStamp = Self.dayStamp(now())
        guard size > 0 else { return }

        rotationSequence &+= 1
        let stamp = Self.rotationFileStamp(now(), sequence: rotationSequence)
        let rotatedURL = configuration.directory.appendingPathComponent("\(Self.archivePrefix)\(stamp).log", isDirectory: false)
        do {
            try fm.moveItem(at: activeFileURL, to: rotatedURL)
            try? fm.setAttributes([.posixPermissions: Self.filePermissions], ofItemAtPath: rotatedURL.path)
        } catch {
            return
        }

        if configuration.compressRotatedFiles {
            let dir = configuration.directory
            compressionQueue.async { [weak self] in
                Self.compressRotatedFile(at: rotatedURL, in: dir)
                self?.ioQueue.async { [weak self] in
                    self?.pruneOldArchives()
                }
            }
        } else {
            pruneOldArchives()
        }
    }

    private static func compressRotatedFile(at rawURL: URL, in directory: URL) {
        let fm = FileManager.default
        guard let rawData = try? Data(contentsOf: rawURL, options: .mappedIfSafe),
              let gzData = LogGzip.compress(rawData) else {
            return
        }
        let gzURL = URL(fileURLWithPath: rawURL.path + ".gz")
        let tempURL = directory.appendingPathComponent(".\(gzURL.lastPathComponent).tmp", isDirectory: false)
        do {
            try gzData.write(to: tempURL, options: .atomic)
            try? fm.setAttributes([.posixPermissions: filePermissions], ofItemAtPath: tempURL.path)
            if fm.fileExists(atPath: gzURL.path) {
                try? fm.removeItem(at: gzURL)
            }
            try fm.moveItem(at: tempURL, to: gzURL)
            try? fm.setAttributes([.posixPermissions: filePermissions], ofItemAtPath: gzURL.path)
            // Preserve the rotated file's modification timestamp so retention checks remain exact.
            if let attrs = try? fm.attributesOfItem(atPath: rawURL.path),
               let mtime = attrs[.modificationDate] as? Date {
                try? fm.setAttributes([.modificationDate: mtime], ofItemAtPath: gzURL.path)
            }
            try? fm.removeItem(at: rawURL)
        } catch {
            try? fm.removeItem(at: tempURL)
        }
    }

    /// Removes expired archives beyond `retentionWindow`, then trims oldest
    /// archives until both `maxArchiveCount` and `maxTotalBytes` are satisfied.
    private func pruneOldArchives() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: configuration.directory.path),
              let urls = try? fm.contentsOfDirectory(
                  at: configuration.directory,
                  includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey],
                  options: [.skipsSubdirectoryDescendants]
              ) else {
            return
        }

        let cutoff = now().addingTimeInterval(-configuration.retentionWindow)
        var activeBytes = 0
        struct ArchiveMeta {
            let url: URL
            let modified: Date
            let size: Int
        }
        var archives: [ArchiveMeta] = []

        for url in urls {
            let name = url.lastPathComponent
            if name.hasPrefix(".") && name.hasSuffix(".tmp") {
                if let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
                   let mod = vals.contentModificationDate, mod < now().addingTimeInterval(-300) {
                    try? fm.removeItem(at: url)
                }
                continue
            }
            guard let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]),
                  vals.isRegularFile == true else { continue }
            let size = vals.fileSize ?? 0
            if name == Self.activeFileName {
                activeBytes = size
                continue
            }
            guard name.hasPrefix(Self.archivePrefix),
                  name.hasSuffix(".log.gz") || name.hasSuffix(".log") else { continue }
            let modified = vals.contentModificationDate ?? .distantPast
            if modified < cutoff {
                try? fm.removeItem(at: url)
            } else {
                archives.append(ArchiveMeta(url: url, modified: modified, size: size))
            }
        }

        // Oldest first so we always drop the oldest archives to stay inside limits.
        archives.sort {
            if $0.modified != $1.modified { return $0.modified < $1.modified }
            return $0.url.lastPathComponent < $1.url.lastPathComponent
        }

        var totalBytes = activeBytes + archives.reduce(0) { $0 + $1.size }
        var remaining = archives.count
        for archive in archives {
            let overCount = remaining > configuration.maxArchiveCount
            let overBytes = totalBytes > configuration.maxTotalBytes
            guard overCount || overBytes else { break }
            try? fm.removeItem(at: archive.url)
            totalBytes -= archive.size
            remaining -= 1
        }
    }

    private static func dayStamp(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func rotationFileStamp(_ date: Date, sequence: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: date)
        let ms = (c.nanosecond ?? 0) / 1_000_000
        return String(format: "%04d%02d%02d-%02d%02d%02d-%03d-%02d",
                      c.year ?? 0, c.month ?? 0, c.day ?? 0,
                      c.hour ?? 0, c.minute ?? 0, c.second ?? 0,
                      ms, sequence % 100)
    }
}

/// Central logging facade for Tina:
/// 1. Always emits to macOS Unified Logging (`os.Logger`) under the app's
///    actual bundle identifier (`com.tina.utils` or `com.tina.utils.dev`).
/// 2. Persists structured entries at or above `fileMinimumLevel` to the
///    owner-only, buffered, gzip-rotating `RollingLogStore` under
///    `~/Library/Logs/<bundleID>/`.
/// 3. Evaluates message closures lazily (`@autoclosure`) and supports
///    built-in rate limiting so hot paths have near-zero overhead.
enum AppLog {
    /// Machine-local preference key controlling persisted file log verbosity.
    /// Excluded from portable settings backups in `SettingsBackupSupport`.
    static let logLevelDefaultsKey = "diagnosticsLogLevel"

    static var subsystem: String {
        Bundle.main.bundleIdentifier ?? "com.tina.utils"
    }

    private struct RuntimeState {
        var loggers: [AppLogCategory: Logger] = [:]
        var fileLevelOverride: AppLogLevel?
        var storeOverride: RollingLogStore?
        var fileSinkEnabled: Bool = true
    }

    private static let stateLock = OSAllocatedUnfairLock(initialState: RuntimeState())
    private static let rateLimiter = LogRateLimiter()

    /// Lazily initialized default store; nil outside a real app bundle.
    private static let defaultStore: RollingLogStore? = {
        guard let dir = RollingLogStore.defaultDirectoryURL() else { return nil }
        return RollingLogStore(configuration: .defaultConfiguration(for: dir))
    }()

    /// Default persisted file level: `.notice` in Release (zero routine noise
    /// on disk), `.info` in Developer builds. Overridable via `TINA_LOG_LEVEL`
    /// env var or `UserDefaults` `diagnosticsLogLevel`.
    static var defaultFileLevel: AppLogLevel {
        if let env = ProcessInfo.processInfo.environment["TINA_LOG_LEVEL"],
           let parsed = AppLogLevel(name: env) {
            return parsed
        }
        if let stored = UserDefaults.standard.string(forKey: logLevelDefaultsKey),
           let parsed = AppLogLevel(name: stored) {
            return parsed
        }
        #if TINA_DEVELOPMENT
        return .info
        #else
        return .notice
        #endif
    }

    static var fileMinimumLevel: AppLogLevel {
        get {
            stateLock.withLock { $0.fileLevelOverride } ?? defaultFileLevel
        }
        set {
            stateLock.withLock { $0.fileLevelOverride = newValue }
        }
    }

    static var activeStore: RollingLogStore? {
        stateLock.withLock { state in
            guard state.fileSinkEnabled else { return nil }
            return state.storeOverride ?? defaultStore
        }
    }

    static var logDirectoryURL: URL? {
        activeStore?.configuration.directory
    }

    static func configure(store: RollingLogStore?, fileLevel: AppLogLevel? = nil, enabled: Bool = true) {
        stateLock.withLock { state in
            state.storeOverride = store
            state.fileLevelOverride = fileLevel
            state.fileSinkEnabled = enabled
        }
    }

    static func resetConfiguration() {
        stateLock.withLock { state in
            state.storeOverride = nil
            state.fileLevelOverride = nil
            state.fileSinkEnabled = true
        }
        rateLimiter.reset()
    }

    static func startMaintenance() {
        activeStore?.scheduleStartupMaintenance()
    }

    static func flush(waitForCompression: Bool = false, timeout: TimeInterval = 1.0) {
        activeStore?.flush(waitForCompression: waitForCompression, timeout: timeout)
    }

    static func shutdown() {
        activeStore?.close(timeout: 0.75)
    }

    // MARK: - Logging APIs

    static func debug(_ category: AppLogCategory, _ message: @autoclosure () -> String,
                      rateLimitKey: String? = nil, interval: TimeInterval = 0) {
        emit(level: .debug, category: category, message: message, rateLimitKey: rateLimitKey, interval: interval)
    }

    static func info(_ category: AppLogCategory, _ message: @autoclosure () -> String,
                     rateLimitKey: String? = nil, interval: TimeInterval = 0) {
        emit(level: .info, category: category, message: message, rateLimitKey: rateLimitKey, interval: interval)
    }

    static func notice(_ category: AppLogCategory, _ message: @autoclosure () -> String,
                       rateLimitKey: String? = nil, interval: TimeInterval = 0) {
        emit(level: .notice, category: category, message: message, rateLimitKey: rateLimitKey, interval: interval)
    }

    static func warning(_ category: AppLogCategory, _ message: @autoclosure () -> String,
                        rateLimitKey: String? = nil, interval: TimeInterval = 0) {
        emit(level: .warning, category: category, message: message, rateLimitKey: rateLimitKey, interval: interval)
    }

    static func error(_ category: AppLogCategory, _ message: @autoclosure () -> String,
                      rateLimitKey: String? = nil, interval: TimeInterval = 0) {
        emit(level: .error, category: category, message: message, rateLimitKey: rateLimitKey, interval: interval)
    }

    static func fault(_ category: AppLogCategory, _ message: @autoclosure () -> String,
                      rateLimitKey: String? = nil, interval: TimeInterval = 0) {
        emit(level: .fault, category: category, message: message, rateLimitKey: rateLimitKey, interval: interval)
    }

    static func eventTapInstallFailed(_ name: String, reason: String = "port_creation_refused") {
        error(.eventTap,
              "tap_install_failed tap=\(name) reason=\(reason)",
              rateLimitKey: "install:\(name):\(reason)",
              interval: 30)
    }

    static func eventTapTimeout(_ name: String, rearmed: Bool = true) {
        warning(.eventTap,
                "tap_disabled tap=\(name) reason=timeout action=\(rearmed ? "rearmed" : "stopped")",
                rateLimitKey: "timeout:\(name)",
                interval: 15)
    }

    static func eventTapDisabled(_ name: String, type: CGEventType, rearmed: Bool = true) {
        guard type == .tapDisabledByTimeout else { return }
        eventTapTimeout(name, rearmed: rearmed)
    }

    private static func emit(level: AppLogLevel,
                             category: AppLogCategory,
                             message: () -> String,
                             rateLimitKey: String?,
                             interval: TimeInterval) {
        let store = activeStore
        let writesToFile = store != nil && level >= fileMinimumLevel

        #if !TINA_DEVELOPMENT
        // In release builds, skip building `.debug` strings completely unless
        // the user explicitly raised file logging to `.debug`.
        if level == .debug && !writesToFile {
            return
        }
        #endif

        var suppressed = 0
        if let key = rateLimitKey, interval > 0 {
            let decision = rateLimiter.shouldEmit(key: "\(category.rawValue):\(key)",
                                                  interval: interval,
                                                  now: monotonicSeconds())
            guard decision.allowed else { return }
            suppressed = decision.suppressed
        }

        let rawText = message()
        let text = suppressed > 0 ? "\(rawText) (suppressed=\(suppressed))" : rawText

        let osLogger = logger(for: category)
        switch level {
        case .debug:
            osLogger.debug("\(text, privacy: .public)")
        case .info:
            osLogger.info("\(text, privacy: .public)")
        case .notice:
            osLogger.notice("\(text, privacy: .public)")
        case .warning:
            osLogger.warning("\(text, privacy: .public)")
        case .error:
            osLogger.error("\(text, privacy: .public)")
        case .fault:
            osLogger.fault("\(text, privacy: .public)")
        }

        if writesToFile, let store {
            let sanitized = sanitizeSingleLine(text)
            let formatted = "\(formatTimestamp(Date())) [\(level.tag)] [\(category.rawValue)] \(sanitized)"
            store.append(level: level, line: formatted)
        }
    }

    private static func logger(for category: AppLogCategory) -> Logger {
        stateLock.withLock { state in
            if let existing = state.loggers[category] {
                return existing
            }
            let created = Logger(subsystem: subsystem, category: category.rawValue)
            state.loggers[category] = created
            return created
        }
    }

    // MARK: - Formatting & Privacy Helpers

    /// Replaces the current user's home directory prefix with `~` so local
    /// usernames stay out of diagnostic logs.
    static func redactedPath(_ path: String) -> String {
        let home = NSHomeDirectory()
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    static func redactedPath(_ url: URL) -> String {
        redactedPath(url.path)
    }

    /// Formats an `Error` concisely as `Domain(code): localizedDescription`
    /// without leaking huge underlying userInfo dictionaries.
    static func errorSummary(_ error: Error) -> String {
        let nsError = error as NSError
        let desc = sanitizeSingleLine(redactedPath(nsError.localizedDescription))
        return "\(nsError.domain)(\(nsError.code)): \(desc)"
    }

    static func formatMilliseconds(_ seconds: TimeInterval) -> String {
        String(format: "%.1fms", locale: Locale(identifier: "en_US_POSIX"), seconds * 1000.0)
    }

    static func formatTimestamp(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: date)
        let ms = (c.nanosecond ?? 0) / 1_000_000
        return String(format: "%04d-%02d-%02dT%02d:%02d:%02d.%03dZ",
                      c.year ?? 0, c.month ?? 0, c.day ?? 0,
                      c.hour ?? 0, c.minute ?? 0, c.second ?? 0, ms)
    }

    static func monotonicSeconds() -> TimeInterval {
        Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1_000_000_000.0
    }

    private static func sanitizeSingleLine(_ text: String) -> String {
        guard text.contains("\n") || text.contains("\r") else { return text }
        return text
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }
}
