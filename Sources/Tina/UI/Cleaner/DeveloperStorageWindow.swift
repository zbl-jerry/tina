// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI
import UniformTypeIdentifiers

/// A shared review window keeps file pickers and confirmation sheets independent
/// of the transient menu bar panel. No roots or results survive closing it.
final class DeveloperStorageWindow: NSObject, NSWindowDelegate {
    private static let shared = DeveloperStorageWindow()
    private var window: NSWindow?
    private var session: DeveloperStorageSession?

    static func open(project: URL? = nil) {
        guard AppFeature.cleaner.isAvailable else { return }
        if let window = shared.window {
            if let project, window.attachedSheet == nil, shared.session?.busy == false {
                shared.session?.select([project])
            }
            window.makeKeyAndOrderFront(nil)
        } else {
            let session = DeveloperStorageSession()
            if let project { session.select([project]) }
            let window = NSWindow(contentViewController: NSHostingController(rootView: DeveloperStorageView(session: session)))
            window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.title = DeveloperStorageStrings(L10n.shared.language).title
            window.delegate = shared
            window.setContentSize(NSSize(width: 820, height: 560))
            window.center()
            shared.session = session
            shared.window = window
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    static func close() {
        shared.window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        session?.cancel()
        session = nil
        window = nil
    }
}

private final class DeveloperStorageSession: ObservableObject {
    @Published private(set) var roots: [URL] = []
    @Published private(set) var report: DeveloperStorageReport?
    @Published private(set) var run: CleanerRun?
    @Published private var token: CleanerSupport.ScanCancellation?
    @Published var tree: DeveloperWorktree?
    @Published var selection = Set<URL>()
    @Published var cleaning = false
    var busy: Bool { token != nil }

    func select(_ folders: [URL]) {
        roots = folders
        report = nil
        run = nil
        scope(nil)
    }

    func scope(_ value: DeveloperWorktree?) {
        selection.removeAll()
        tree = value
    }

    func cancel() {
        token?.cancel()
        token = nil
    }

    func scan() {
        guard !busy, !roots.isEmpty, AppFeature.cleaner.isAvailable else { return }
        select(roots)
        let work = CleanerSupport.ScanCancellation()
        token = work
        DispatchQueue.global(qos: .userInitiated).async { [weak self, roots] in
            let report = DeveloperStorageReport.read(roots: roots, cancelled: { work.isCancelled })
            DispatchQueue.main.async {
                guard let self, self.token === work else { return }
                self.report = report
                self.token = nil
            }
        }
    }

    var chosen: [DeveloperArtifact] {
        guard let report else { return [] }
        return report.scan.items.filter {
            $0.canTrash && selection.contains($0.url) && (tree == nil || tree?.url == $0.worktree)
        }
    }

    func clean() {
        let items = chosen
        guard !busy, !items.isEmpty, AppFeature.cleaner.isAvailable else { return }
        let work = CleanerSupport.ScanCancellation()
        token = work
        cleaning = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let run = DeveloperStorageReport.clean(items, cancelled: { work.isCancelled })
            DispatchQueue.main.async {
                CleanerRunHistory.shared.record(run)
                guard let self, self.token === work else { return }
                self.select(self.roots)
                self.run = run
                self.cleaning = false
                self.token = nil
            }
        }
    }
}

private struct DeveloperStorageView: View {
    @ObservedObject var session: DeveloperStorageSession
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var usage = AgentUsageService.shared
    @ObservedObject private var runtime = FeatureRuntime.shared
    @State private var showTrees = false
    @State private var confirming = false
    @State private var notice = ""
    private var s: DeveloperStorageStrings { DeveloperStorageStrings(l10n.language) }
    private var labels: Strings { l10n.s }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(s.choose, action: choose).disabled(session.busy)
                Text(session.roots.map(\.path).joined(separator: ", "))
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    .help(session.roots.map(\.path).joined(separator: "\n"))
                Spacer()
                if session.busy {
                    ProgressView().controlSize(.small)
                    if session.cleaning {
                        Text(labels.cleanerCleaning)
                    } else {
                        Button(labels.uninstallerCancel, action: session.cancel)
                    }
                } else {
                    Button(labels.cleanerScan) {
                        showTrees = false
                        notice = ""
                        session.scan()
                    }
                    .disabled(session.roots.isEmpty)
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            Divider()
            if let report = session.report {
                results(report).disabled(session.busy)
            } else if let run = session.run {
                outcome(run)
            } else if session.busy {
                ContentUnavailableView(labels.cleanerScanning,
                                       systemImage: "folder.badge.gearshape")
            } else {
                ContentUnavailableView {
                    Label(s.title, systemImage: "folder.badge.gearshape")
                } description: {
                    Text(s.choose)
                }
            }
        }
        .frame(minWidth: 670, minHeight: 420)
        .sheet(isPresented: $confirming) { confirmation }
    }

    private func choose() {
        guard !session.busy, AppFeature.cleaner.isAvailable else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            notice = ""
            session.select(panel.urls)
        }
    }

    private func results(_ report: DeveloperStorageReport) -> some View {
        VStack(spacing: 0) {
            HStack {
                Picker("", selection: $showTrees) {
                    Text(s.projects).tag(false)
                    Text("Git Worktree (\(report.trees.count))").tag(true)
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 320)
                .onChange(of: showTrees) { _, _ in session.scope(nil); notice = "" }
                Spacer()
                if report.scan.incomplete {
                    Label(s.partial, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                if !showTrees {
                    reportButtons(report, tree: nil)
                }
            }.padding()
            if showTrees, session.tree == nil {
                repositories(report)
            } else {
                if let tree = session.tree {
                    HStack {
                        Button { session.scope(nil) } label: { Image(systemName: "chevron.left") }
                        Text(tree.url.path).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        reportButtons(report, tree: tree)
                    }.padding(.horizontal)
                }
                projects(report)
            }
            if !notice.isEmpty { Text(notice).font(.caption).padding(6) }
        }
    }

    private func repositories(_ report: DeveloperStorageReport) -> some View {
        List {
            ForEach(report.repositories, id: \.url) { group in
                Section(group.url.path) {
                    ForEach(group.trees, id: \.url) { tree in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(tree.url.path).textSelection(.enabled)
                                Spacer()
                                reveal(tree.url)
                            }
                            Text(report.treeSummary(tree, strings: s, agent: DeveloperStorageAgents.activity(for: tree.url)))
                                .font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Button(s.review) { notice = ""; session.scope(tree) }
                                Spacer()
                                reportButtons(report, tree: tree)
                            }.controlSize(.small)
                        }.padding(.vertical, 6)
                    }
                }
            }
        }
        .overlay { if report.trees.isEmpty { Text("Git Worktree · 0").foregroundStyle(.secondary) } }
    }

    private func projects(_ report: DeveloperStorageReport) -> some View {
        let groups = report.groups(in: session.tree?.url)
        let chosen = session.chosen
        return VStack(spacing: 0) {
            List {
                ForEach(groups, id: \.project) { group in
                    Section(group.project.path + " · " + DeveloperStorageReport.size(group.bytes)) {
                        ForEach(group.items, id: \.url) { item in
                            HStack {
                                Toggle(isOn: Binding(get: { session.selection.contains(item.url) }, set: { value in
                                    if value { session.selection.insert(item.url) }
                                    else { session.selection.remove(item.url) }
                                })) {
                                    artifact(item)
                                }
                                .toggleStyle(.checkbox).disabled(!item.canTrash)
                                Spacer()
                                reveal(item.url)
                            }.padding(.vertical, 4)
                        }
                    }
                }
            }
            Divider()
            HStack {
                Text(s.projects + " · " + DeveloperStorageReport.size(groups.reduce(0) { $0 + $1.bytes }))
                Spacer()
                Button(cleanTitle(chosen)) {
                    confirming = true
                }.disabled(chosen.isEmpty)
            }.padding()
        }
    }

    private func artifact(_ item: DeveloperArtifact) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.url.path).fixedSize(horizontal: false, vertical: true)
            Text(item.description(s)).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func cleanTitle(_ items: [DeveloperArtifact]) -> String {
        String(format: labels.cleanerCleanSizeFormat, DeveloperStorageReport.size(items.reduce(0) { $0 + $1.bytes }))
    }

    private var confirmation: some View {
        let chosen = session.chosen
        return VStack(alignment: .leading, spacing: 12) {
            Label(labels.cleanerCatTrash, systemImage: "trash").font(.headline)
            List(chosen, id: \.url) { artifact($0) }
            HStack {
                Button(labels.uninstallerCancel) { confirming = false }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(cleanTitle(chosen), role: .destructive) {
                    confirming = false
                    session.clean()
                }
            }
        }.padding().frame(width: 560, height: 340)
    }

    private func outcome(_ run: CleanerRun) -> some View {
        List {
            Text(String(format: labels.cleanerHistorySummaryFormat, DeveloperStorageReport.size(run.moved),
                        DeveloperStorageReport.size(run.freed), run.leftBehindCount)).font(.headline)
            ForEach(run.entries, id: \.path) { entry in
                VStack(alignment: .leading) {
                    Text(entry.path)
                    if entry.outcome == .skipped { Text(s.skipped).foregroundStyle(.orange) }
                    if entry.outcome == .failed {
                        Text(FeatureStrings.quickToggles(l10n.language).actionFailed)
                            .foregroundStyle(.red)
                    }
                }
            }
        }
    }

    private func reveal(_ url: URL) -> some View {
        Button { NSWorkspace.shared.activateFileViewerSelecting([url]) } label: {
            Image(systemName: "magnifyingglass")
        }.help(labels.cleanerRevealInFinder).buttonStyle(.borderless)
    }

    private func reportButtons(_ report: DeveloperStorageReport, tree: DeveloperWorktree?) -> some View {
        func text() -> String {
            report.text(strings: s, tree: tree, agent: tree.flatMap { DeveloperStorageAgents.activity(for: $0.url) })
        }
        return HStack {
            Button(s.copy) {
                NSPasteboard.general.clearContents()
                if NSPasteboard.general.setString(text(), forType: .string) { notice = labels.copiedToClipboard }
            }
            Button(s.export) {
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.plainText]
                panel.nameFieldStringValue = "Tina-Developer-Storage.txt"
                guard panel.runModal() == .OK, let url = panel.url else { return }
                do {
                    try text().write(to: url, atomically: true, encoding: .utf8)
                    notice = url.path
                } catch { notice = error.localizedDescription }
            }
        }.buttonStyle(.bordered)
    }
}
