// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// Runs the System section's production breakdown refresh with a counting
/// process sampler and queues that run their work at once.
enum SystemSectionBreakdownTests {
    enum Queue {
        enum QoS { case utility }
        static let main = Worker()
        static func global(qos: QoS) -> Worker { main }
        struct Worker { func async(execute work: () -> Void) { work() } }
    }
    final class ProcessUsageService {
        static let shared = ProcessUsageService()
        var calls: [BreakdownKind] = []
        var rows = ["app"]
        var cached: [String]?
        func top(_ kind: BreakdownKind, limit: Int, sampleInterval: TimeInterval,
                 cpuPercentage: Double?, gpuPercentage: Double?) -> [String] {
            calls.append(kind)
            return rows
        }
        func cachedTop(_ kind: BreakdownKind, limit: Int) -> [String]? { cached }
    }
    class Fixture {
        typealias DispatchQueue = Queue
        struct Snapshot { var cpuUsage: Double?; var gpuUsage: Double? }
        struct Monitor { var snapshot = Snapshot() }
        let monitor = Monitor()
        let breakdownLimit = 15
        let percentageSampleInterval: TimeInterval = 2
        var expanded: BreakdownKind?
        var sysCPUCores = true
        var cpuAppsExpanded = true
        var breakdownRows: [String] = []
        var breakdownIsLoading = false
        var lastBreakdownRefresh = Date.distantPast
    }

    static func run(_ suite: TestSuite) {
        checkEmptyProcessText(suite)
        defer {
            ProcessUsageService.shared.calls = []
            ProcessUsageService.shared.rows = ["app"]
            ProcessUsageService.shared.cached = nil
        }
        let section = Section()
        section.expanded = .cpu
        section.refreshBreakdown()
        suite.expect(ProcessUsageService.shared.calls == [.cpu] && section.breakdownRows == ["app"],
                     "an open CPU apps list samples processes")
        section.cpuAppsExpanded = false
        section.refreshBreakdown()
        suite.expect(ProcessUsageService.shared.calls == [.cpu], "a folded CPU apps list skips the process refresh")
        section.expanded = .gpu
        section.refreshBreakdown()
        suite.expect(ProcessUsageService.shared.calls == [.cpu, .gpu],
                     "folding the CPU apps list does not stop other breakdowns")
        section.expanded = .cpu
        section.sysCPUCores = false
        section.refreshBreakdown()
        suite.expect(ProcessUsageService.shared.calls == [.cpu, .gpu, .cpu],
                     "without per-core bars the CPU apps list has no fold and keeps sampling processes")
        section.sysCPUCores = true
        section.cpuAppsExpanded = false
        section.breakdownRows = ["stale"]
        ProcessUsageService.shared.rows = []
        section.toggleCPUApps()
        suite.expect(section.cpuAppsExpanded && section.breakdownRows.isEmpty,
                     "reopening the folded CPU apps list never shows rows kept while it was folded")
    }

    private static func checkEmptyProcessText(_ suite: TestSuite) {
        for language in AppLanguage.allCases {
            let strings = Strings.localized(language)
            for kind in [BreakdownKind.cpu, .gpu, .memory, .network, .energy] {
                suite.expect(kind.emptyProcessText(isLoading: true, language: language) == strings.breakdownMeasuring,
                             "\(language) \(kind) shows measuring while sampling")
            }
            suite.expect(BreakdownKind.network.emptyProcessText(isLoading: false, language: language) == strings.networkAppsIdle,
                         "\(language) preserves network inactivity")
            suite.expect(BreakdownKind.energy.emptyProcessText(isLoading: false, language: language) == strings.energyAppsIdle,
                         "\(language) preserves energy inactivity")
            for kind in [BreakdownKind.cpu, .gpu, .memory] {
                let text = kind.emptyProcessText(isLoading: false, language: language)
                suite.expect(!text.isEmpty && ![strings.breakdownMeasuring, strings.energyAppsIdle, strings.networkAppsIdle].contains(text),
                             "\(language) \(kind) reports missing process data after sampling")
                if language == .zhHans {
                    suite.expect(text == "暂无进程数据", "\(kind) shows the Simplified Chinese empty state")
                }
            }
        }
    }
}
