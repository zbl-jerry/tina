// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation
import os

/// Lightweight performance tracer combining Apple's `OSSignposter` (visible in
/// Instruments with near-zero cost when detached) with automatic slow-operation
/// logging and a tiny, fixed-memory rolling stats table.
///
/// Normal fast operations allocate zero heap memory and write nothing to disk.
/// Only operations exceeding their `thresholdMs` emit a rate-limited `.warning`
/// (or `.error` at 4× threshold).
enum AppPerf {
    struct OperationStats: Sendable {
        var count: Int = 0
        var slowCount: Int = 0
        var lastMs: Double = 0
        var maxMs: Double = 0
        var emaMs: Double = 0
    }

    struct Span {
        let category: AppLogCategory
        let name: StaticString
        let thresholdMs: Double
        let startedNsec: UInt64
        let signposter: OSSignposter
        let signpostState: OSSignpostIntervalState
        let context: String?
        fileprivate let mainOperationToken: UInt64?
        fileprivate var ended = false

        @discardableResult
        mutating func end(extra: String? = nil) -> Double {
            end(extraIfSlow: { extra })
        }

        /// Evaluates `extraIfSlow` only when the span exceeds `thresholdMs`,
        /// keeping fast hot paths allocation-free while allowing rich breakdown
        /// context on slow operations.
        @discardableResult
        mutating func end(extraIfSlow: () -> String?) -> Double {
            guard !ended else { return 0 }
            ended = true
            let elapsedNsec = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) &- startedNsec
            let elapsedMs = Double(elapsedNsec) / 1_000_000.0
            signposter.endInterval(name, signpostState)
            let opName = String(describing: name)
            let isSlow = thresholdMs > 0 && elapsedMs >= thresholdMs
            let resolvedContext = isSlow ? (extraIfSlow() ?? context) : nil
            AppPerf.recordCompletion(category: category,
                                     operation: opName,
                                     elapsedMs: elapsedMs,
                                     thresholdMs: thresholdMs,
                                     context: resolvedContext,
                                     mainOperationToken: mainOperationToken)
            return elapsedMs
        }
    }

    /// Lightweight per-stage duration recorder for multi-step spans (e.g.
    /// `SystemMonitor.sample`). Only records stages meeting `minStageMs`, so
    /// fast iterations stay allocation-free while slow runs reveal the culprit.
    struct StageBreakdown {
        private struct Entry {
            let name: StaticString
            let elapsedMs: Double
        }

        private let minStageMs: Double
        private var entries: [Entry] = []

        init(minStageMs: Double = 5) {
            self.minStageMs = minStageMs
        }

        mutating func measure<T>(_ name: StaticString, _ body: () throws -> T) rethrows -> T {
            let start = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
            defer {
                let elapsedMs = Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW) &- start) / 1_000_000.0
                record(name, elapsedMs: elapsedMs)
            }
            return try body()
        }

        mutating func record(_ name: StaticString, elapsedMs: Double) {
            if elapsedMs >= minStageMs {
                entries.append(Entry(name: name, elapsedMs: elapsedMs))
            }
        }

        func summary(limit: Int = 4) -> String? {
            guard !entries.isEmpty else { return nil }
            let top = entries
                .sorted { $0.elapsedMs > $1.elapsedMs }
                .prefix(max(1, limit))
            return top.map { entry in
                String(format: "%@:%.0fms",
                       locale: Locale(identifier: "en_US_POSIX"),
                       String(describing: entry.name),
                       entry.elapsedMs)
            }.joined(separator: ",")
        }
    }

    private struct ActiveMainOperation {
        let token: UInt64
        let label: String
    }

    private struct CompletedMainOperation {
        let label: String
        let elapsedMs: Double
    }

    struct MainOperationAttribution: Equatable, Sendable {
        let key: String
        let display: String
    }

    private struct State {
        var signposters: [AppLogCategory: OSSignposter] = [:]
        var stats: [String: OperationStats] = [:]
        var activeMainOperations: [ActiveMainOperation] = []
        var slowestMainOperationInTurn: CompletedMainOperation?
        var nextMainOperationToken: UInt64 = 0
    }

    private static let maxTrackedOperations = 128
    private static let lock = OSAllocatedUnfairLock(initialState: State())

    static func begin(_ category: AppLogCategory,
                      _ name: StaticString,
                      thresholdMs: Double,
                      context: String? = nil,
                      tracksMainOperation: Bool = true) -> Span {
        let signposter = signposter(for: category)
        let id = signposter.makeSignpostID()
        let state = signposter.beginInterval(name, id: id)
        var mainOperationToken: UInt64?
        if tracksMainOperation && Thread.isMainThread {
            let label = "\(category.rawValue).\(name)"
            mainOperationToken = lock.withLock { state in
                state.nextMainOperationToken &+= 1
                let token = state.nextMainOperationToken
                state.activeMainOperations.append(ActiveMainOperation(token: token, label: label))
                return token
            }
        }
        return Span(
            category: category,
            name: name,
            thresholdMs: thresholdMs,
            startedNsec: clock_gettime_nsec_np(CLOCK_UPTIME_RAW),
            signposter: signposter,
            signpostState: state,
            context: context,
            mainOperationToken: mainOperationToken
        )
    }

    @discardableResult
    static func measure<T>(_ category: AppLogCategory,
                           _ name: StaticString,
                           thresholdMs: Double,
                           context: String? = nil,
                           _ body: () throws -> T) rethrows -> T {
        var span = begin(category, name, thresholdMs: thresholdMs, context: context)
        defer { span.end() }
        return try body()
    }

    @discardableResult
    static func measureAsync<T>(_ category: AppLogCategory,
                                _ name: StaticString,
                                thresholdMs: Double,
                                context: String? = nil,
                                _ body: () async throws -> T) async rethrows -> T {
        var span = begin(category, name, thresholdMs: thresholdMs, context: context)
        defer { span.end() }
        return try await body()
    }

    /// Emits a zero-duration signpost event (e.g. lifecycle milestone).
    static func emitEvent(_ category: AppLogCategory, _ name: StaticString) {
        signposter(for: category).emitEvent(name)
    }

    /// Innermost operation that began on the main thread, used as a breadcrumb
    /// when the main-thread hitch observer records a slow run-loop turn.
    /// Ending an inner span restores the outer one; spans ended off-main still
    /// remove their own token instead of leaving a stale breadcrumb behind.
    static var currentMainOperation: String? {
        lock.withLock { $0.activeMainOperations.last?.label }
    }

    /// Resets per-turn completed-operation attribution at `.afterWaiting` so
    /// `.beforeWaiting` only attributes a hitch to work from the current turn.
    static func beginMainRunLoopTurn() {
        lock.withLock { $0.slowestMainOperationInTurn = nil }
    }

    /// A completed span must last a meaningful share of the hitch to explain
    /// it; otherwise an unrelated short span (often 0 ms, e.g. an instant
    /// switcher inventory refresh) hides the real blocker behind a misleading
    /// `op=` in the watchdog line.
    private static let minimumAttributedSpanMs: Double = 40
    private static let attributedHitchFraction: Double = 0.25

    /// Best main-thread operation attribution for a watchdog hitch reported at
    /// `.beforeWaiting`: prefers any still-active span, otherwise falls back to
    /// the longest completed main-thread span from the current run-loop turn
    /// when it lasted at least a quarter of the hitch (and at least 40 ms).
    static func watchdogMainOperation(hitchMs: Double) -> MainOperationAttribution? {
        lock.withLock { state in
            if let active = state.activeMainOperations.last?.label {
                return MainOperationAttribution(key: active, display: active)
            }
            guard let completed = state.slowestMainOperationInTurn else { return nil }
            let minimumMs = max(Self.minimumAttributedSpanMs,
                                hitchMs * Self.attributedHitchFraction)
            guard completed.elapsedMs >= minimumMs else { return nil }
            let roundedMs = Int(completed.elapsedMs.rounded())
            return MainOperationAttribution(
                key: completed.label,
                display: "\(completed.label)(\(roundedMs)ms)"
            )
        }
    }

    static func snapshotStats() -> [String: OperationStats] {
        lock.withLock { $0.stats }
    }

    /// Formats a compact one-line summary of the slowest recorded operations.
    static func summaryLine(limit: Int = 5) -> String {
        let snapshot = snapshotStats()
        let ranked = snapshot
            .filter { $0.value.slowCount > 0 || $0.value.maxMs >= 50 }
            .sorted {
                if $0.value.slowCount != $1.value.slowCount { return $0.value.slowCount > $1.value.slowCount }
                return $0.value.maxMs > $1.value.maxMs
            }
            .prefix(max(1, limit))
        guard !ranked.isEmpty else { return "none" }
        return ranked.map { key, s in
            String(format: "%@(n=%d,slow=%d,max=%.0fms)",
                   locale: Locale(identifier: "en_US_POSIX"),
                   key, s.count, s.slowCount, s.maxMs)
        }.joined(separator: " ")
    }

    static func resetStats() {
        lock.withLock {
            $0.stats.removeAll()
            $0.activeMainOperations.removeAll()
            $0.slowestMainOperationInTurn = nil
        }
    }

    private static func signposter(for category: AppLogCategory) -> OSSignposter {
        lock.withLock { state in
            if let existing = state.signposters[category] {
                return existing
            }
            let created = OSSignposter(subsystem: AppLog.subsystem, category: category.rawValue)
            state.signposters[category] = created
            return created
        }
    }

    private static func recordCompletion(category: AppLogCategory,
                                         operation: String,
                                         elapsedMs: Double,
                                         thresholdMs: Double,
                                         context: String?,
                                         mainOperationToken: UInt64?) {
        let key = "\(category.rawValue).\(operation)"
        let isSlow = thresholdMs > 0 && elapsedMs >= thresholdMs

        lock.withLock { state in
            if let mainOperationToken {
                state.activeMainOperations.removeAll { $0.token == mainOperationToken }
                if let current = state.slowestMainOperationInTurn {
                    if elapsedMs > current.elapsedMs {
                        state.slowestMainOperationInTurn = CompletedMainOperation(label: key, elapsedMs: elapsedMs)
                    }
                } else {
                    state.slowestMainOperationInTurn = CompletedMainOperation(label: key, elapsedMs: elapsedMs)
                }
            }
            if state.stats[key] == nil, state.stats.count >= maxTrackedOperations {
                // Keep memory bounded; drop an operation with zero slow hits.
                if let drop = state.stats.first(where: { $0.value.slowCount == 0 })?.key {
                    state.stats.removeValue(forKey: drop)
                }
            }
            var entry = state.stats[key] ?? OperationStats()
            entry.count += 1
            if isSlow { entry.slowCount += 1 }
            entry.lastMs = elapsedMs
            entry.maxMs = max(entry.maxMs, elapsedMs)
            entry.emaMs = entry.count == 1 ? elapsedMs : (entry.emaMs * 0.8 + elapsedMs * 0.2)
            state.stats[key] = entry
        }

        guard isSlow else { return }
        let suffix = context.map { " \($0)" } ?? ""
        let message = String(
            format: "slow_op=%@ elapsed=%.1fms threshold=%.0fms%@",
            locale: Locale(identifier: "en_US_POSIX"),
            operation, elapsedMs, thresholdMs, suffix
        )
        if elapsedMs >= thresholdMs * 4.0 {
            AppLog.error(category, message, rateLimitKey: "slow:\(operation)", interval: 10)
        } else {
            AppLog.warning(category, message, rateLimitKey: "slow:\(operation)", interval: 15)
        }
    }
}

/// Shared, zero-coupling registry for volatile in-memory caches that should
/// shed entries when `RuntimeWatchdog` receives kernel memory pressure.
/// Caches register lazily inside their own initializer so unused features pay
/// zero startup or memory cost.
enum AppMemoryPressure {
    private struct Entry {
        let id: String
        let handler: @Sendable (Bool) -> Void
    }

    private static let lock = OSAllocatedUnfairLock(initialState: [Entry]())

    static func register(id: String, handler: @escaping @Sendable (_ isCritical: Bool) -> Void) {
        lock.withLock { entries in
            entries.removeAll { $0.id == id }
            entries.append(Entry(id: id, handler: handler))
        }
    }

    private final class WeakCacheBox<K: AnyObject, V: AnyObject>: @unchecked Sendable {
        weak var cache: NSCache<K, V>?
        init(_ cache: NSCache<K, V>) { self.cache = cache }
    }

    /// Registers an `NSCache` (thread-safe per Foundation) to purge under
    /// kernel memory pressure without retaining instance-scoped caches.
    static func register<K: AnyObject, V: AnyObject>(cache: NSCache<K, V>, id: String) {
        let box = WeakCacheBox(cache)
        register(id: id) { _ in
            box.cache?.removeAllObjects()
        }
    }

    @discardableResult
    static func dispatch(isCritical: Bool) -> Int {
        let snapshot = lock.withLock { $0 }
        for entry in snapshot {
            entry.handler(isCritical)
        }
        return snapshot.count
    }

    static func resetForTesting() {
        lock.withLock { $0.removeAll() }
    }
}
