// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension LocalSendFailure {
    var displayKey: LocalSendStrings.Key {
        switch self {
        case .invalid: .invalid
        case .storage: .storage
        case .sourceChanged: .sourceChanged
        case .checksum: .checksum
        case .cancelled: .cancelled
        case .identityMismatch: .identityMismatch
        case .timedOut: .timedOut
        case .network: .network
        case .pinRequired: .pinRequired
        case .httpPINUnavailable: .httpPINUnavailable
        case .rejected: .rejected
        case .busy: .busy
        case .rateLimited: .rateLimited
        }
    }
}

struct LocalSendStatusBadge: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.localSendEnabled) private var enabled = false

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private var badge: (String, Color) {
        guard enabled else { return (text(.disabled), .secondary) }
        switch service.status {
        case .disabled: return (text(.disabled), .secondary)
        case .starting: return (text(.starting), .orange)
        case .listening(let port): return ("\(text(.listening)) · \(port)", .green)
        case .sendOnly: return (text(.sendOnly), .orange)
        case .identityError: return (text(.identityError), .red)
        case .storageError: return (text(.storage), .red)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(badge.1).frame(width: 7, height: 7)
                Text(badge.0)
            }
            if #available(macOS 15, *), enabled, case .likelyDenied = service.networkStatus {
                Label(text(.networkDenied), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        }
        .font(.caption)
    }
}

struct PanelLocalSendView: View {
    private enum ComposerMode: Hashable { case files, text }

    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.localSendEnabled) private var enabled = false
    @AppStorage(DefaultsKey.localSendDeviceName) private var configuredName = ""
    @State private var target: String?
    @State private var message = ""
    @State private var composerMode: ComposerMode = .files
    @State private var awaitingTextFinish = false
    @State private var targeted = false
    @State private var dropID = UUID()
    @State private var displayedDraftID: UUID?
    var standalone = false
    var onClose: () -> Void

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private var localAlias: String {
        _ = configuredName
        return LocalSendSupport.effectiveDeviceName()
    }

    private func openSettings() {
        SettingsRouter.shared.request(.localSend)
        appDelegate()?.openSettingsWindow()
    }

    private func syncTarget() {
        let online = service.devices.filter(\.online)
        if let current = target, online.contains(where: { $0.id == current }) { return }
        if online.count == 1 && service.draft?.external != true {
            target = online[0].id
        } else if target != nil {
            target = nil
        }
    }

    private func applyDraft() {
        displayedDraftID = service.draft?.id
        if service.draft?.external == true { target = nil }
        if case .text(let staged) = service.draft?.payload {
            composerMode = .text
            message = staged
            service.stage(nil)
        } else if service.draft != nil {
            composerMode = .files
            if service.draft?.external == true { message = "" }
        }
    }

    private var ready: Bool {
        guard enabled, AppFeature.localSend.isAvailable else { return false }
        switch service.status {
        case .listening, .sendOnly: return true
        default: return false
        }
    }

    private var destination: LocalSendDevice? {
        service.devices.first { $0.online && $0.id == target }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(text(.title), systemImage: AppFeature.localSend.symbolName).font(.headline)
                if enabled {
                    Text(service.useHTTP ? "HTTP" : "HTTPS")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .foregroundStyle(service.useHTTP ? Color.orange : Color.secondary)
                        .background((service.useHTTP ? Color.orange : Color.secondary).opacity(0.14), in: Capsule())
                }
                Spacer()
                Button(text(.settings), systemImage: "gearshape") { openSettings() }
                    .labelStyle(.iconOnly).help(text(.settings))
                Button(text(.close), systemImage: "xmark.circle.fill") {
                    service.stage(nil)
                    onClose()
                }.labelStyle(.iconOnly).help(text(.close))
            }
            .buttonStyle(.plain)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    LocalSendStatusBadge()
                    if enabled {
                        Text(localAlias).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail)
                    }
                }
                Spacer()
                if enabled {
                    Button(text(.refresh)) { service.refresh() }.disabled(!ready)
                }
            }
            if enabled {
                if service.useHTTP && service.pending == nil {
                    Label(text(.httpWarning), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                if let offer = service.pending {
                    LocalSendOfferCard(offer: offer).panelCard()
                }
                if let transfer = service.receiving, transfer.state != .finished, service.pending == nil {
                    TransferCard(transfer: transfer, outgoing: false)
                }
                if let transfer = service.sending {
                    TransferCard(transfer: transfer, outgoing: true)
                        .id(transfer.id)
                        .disabled(!ready && transfer.state != .finished && !transfer.state.active)
                }
                if let failure = service.failure, service.sending?.state != .failed(failure),
                   service.receiving?.state != .failed(failure) {
                    Text(text(failure.displayKey)).foregroundStyle(.orange)
                }
                if ready {
                    nearby
                    composer.disabled(service.sending?.state.active == true)
                }
                if let latest = service.inbox.results.first {
                    TransferCard(transfer: latest, outgoing: false)
                    if service.inbox.results.count > 1 {
                        DisclosureGroup(text(.received)) {
                            ForEach(service.inbox.results.dropFirst()) { result in
                                TransferCard(transfer: result, outgoing: false)
                            }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(text(.subtitle)).foregroundStyle(.secondary)
                    Button(text(.enabled)) {
                        enabled = true
                        service.syncWithPreferences()
                    }.buttonStyle(.borderedProminent)
                }.panelCard()
            }
        }
        .font(.caption).controlSize(.small)
        .onAppear {
            applyDraft()
            syncTarget()
            if ready { service.refresh() }
        }
        .onDisappear {
            dropID = UUID()
            awaitingTextFinish = false
            if let displayedDraftID, service.draft?.id == displayedDraftID,
               !MenuPanelFocus.shared.isSwitchingMetricAnchor { service.stage(nil) }
        }
        .onChange(of: service.useHTTP) { _, _ in
            target = nil
            dropID = UUID()
        }
        .onChange(of: service.devices) { _, _ in syncTarget() }
        .onChange(of: service.draft?.id) { _, _ in
            applyDraft()
            syncTarget()
        }
        .onChange(of: service.sending?.state) { _, state in
            guard awaitingTextFinish, let state, !state.active else { return }
            if state == .finished { message = "" }
            awaitingTextFinish = false
        }
        .onChange(of: enabled) { _, value in
            if !value {
                target = nil
                message = ""
                awaitingTextFinish = false
            }
        }
    }

    private var nearby: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text(.nearby)).bold()
            if service.devices.isEmpty {
                Text(text(.noDevices))
                Text(text(.troubleshooting)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button(text(.manualDevices)) { openSettings() }
            }
            ForEach(service.devices) { device in
                let selected = target == device.id
                let addressSummary = device.addresses.map(\.label).joined(separator: ", ")
                let detail = [device.deviceModel.flatMap { $0 == device.alias ? nil : $0 },
                              addressSummary.isEmpty ? nil : addressSummary]
                    .compactMap { $0 }.joined(separator: " · ")
                Button {
                    target = device.id
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: symbol(device.deviceType)).frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 4) {
                                Text(device.alias).lineLimit(1)
                                if !service.useHTTP, service.trusted.contains(where: { $0.fingerprint == device.fingerprint }) {
                                    Image(systemName: "checkmark.shield.fill").foregroundStyle(.green)
                                        .accessibilityLabel(text(.trusted))
                                }
                            }
                            if !detail.isEmpty {
                                Text(detail).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                            }
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            Circle()
                                .fill(device.online ? Color.green : Color.secondary.opacity(0.4))
                                .frame(width: 6, height: 6)
                            Text(text(device.online ? .online : .offline)).foregroundStyle(.secondary)
                        }
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    }
                    .padding(.horizontal, 6).padding(.vertical, 4)
                    .background(selected ? Color.accentColor.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(!device.online).help(device.fingerprint)
            }
        }.panelCard()
    }

    private func symbol(_ type: String?) -> String {
        switch type {
        case "mobile": "iphone"
        case "desktop": "desktopcomputer"
        case "web": "globe"
        case "headless": "terminal"
        case "server": "server.rack"
        default: "network"
        }
    }

    private func dropFiles(_ providers: [NSItemProvider]) -> Bool {
        guard ready, !service.bindingFiles, (1...1000).contains(providers.count) else { return false }
        let draftID = service.draft?.id
        let token = UUID()
        dropID = token
        let group = DispatchGroup()
        var result = [URL?](repeating: nil, count: providers.count)
        for (index, provider) in providers.enumerated() {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                let url = (item as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) } ?? item as? URL
                DispatchQueue.main.async {
                    result[index] = url
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) {
            guard ready, dropID == token, draftID == service.draft?.id, !result.contains(nil) else { return }
            service.stageFiles(result.compactMap { $0 }, appending: true)
        }
        return true
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("", selection: $composerMode) {
                Text(text(.fileCount)).tag(ComposerMode.files)
                Text(text(.message)).tag(ComposerMode.text)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if composerMode == .files {
                Label(text(.dropFiles), systemImage: "arrow.down.doc")
                    .frame(maxWidth: .infinity).padding(8)
                    .background(Color.accentColor.opacity(targeted ? 0.2 : 0.06), in: RoundedRectangle(cornerRadius: 6))
                    .onDrop(of: [.fileURL], isTargeted: $targeted, perform: dropFiles)
                if let draft = service.draft {
                    switch draft.payload {
                    case nil: ProgressView(text(.preparing))
                    case .files(let sources):
                        let totalBytes = sources.reduce(Int64(0)) { $0 + $1.size }
                        let hasFolders = sources.contains(where: \.isDirectory)
                        let summary = !hasFolders || totalBytes > 0
                            ? "\(text(.selected)) · \(sources.count) · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"
                            : "\(text(.selected)) · \(sources.count)"
                        Text(summary).bold()
                        ScrollView {
                            VStack(alignment: .leading, spacing: 3) {
                                ForEach(Array(sources.enumerated()), id: \.offset) { index, source in
                                    HStack(spacing: 5) {
                                        Image(systemName: source.isDirectory ? "folder" : "doc")
                                            .foregroundStyle(.secondary).frame(width: 14)
                                        Text(verbatim: source.url.lastPathComponent)
                                            .lineLimit(1).truncationMode(.middle)
                                        Spacer()
                                        if !source.isDirectory {
                                            Text(ByteCountFormatter.string(fromByteCount: source.size, countStyle: .file))
                                                .foregroundStyle(.secondary)
                                        }
                                        Button {
                                            service.removeDraftFile(at: index)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                        }
                                        .buttonStyle(.plain)
                                        .help(text(.remove))
                                        .accessibilityLabel(text(.remove))
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: min(CGFloat(sources.count) * 22, 110))
                    case let .screenshot(data, name):
                        LocalSendCapturePreview(data: data, name: name).id(draft.id)
                    case .text: EmptyView()
                    }
                }
                HStack {
                    Button(text(.chooseFiles)) {
                        let picker = NSOpenPanel()
                        picker.canChooseDirectories = true
                        picker.allowsMultipleSelection = true
                        NSApp.activate(ignoringOtherApps: true)
                        if picker.runModal() == .OK, ready {
                            let append: Bool
                            if case .files = service.draft?.payload { append = true } else { append = false }
                            service.stageFiles(picker.urls, appending: append)
                        }
                    }
                    if service.draft != nil { Button(text(.clear)) { service.stage(nil) } }
                    Spacer()
                    Button(text(.sendFiles)) {
                        if let destination { service.send(to: destination.id) }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(destination == nil || service.draft?.payload == nil)
                }
            } else {
                TextField(text(.enterText), text: $message, axis: .vertical).lineLimit(2...5)
                HStack {
                    if !message.isEmpty { Button(text(.clear)) { message = "" } }
                    Spacer()
                    Button(text(.sendText)) {
                        guard let destination, !message.isEmpty else { return }
                        awaitingTextFinish = true
                        service.send(to: destination.id, message: message)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(destination == nil || message.isEmpty)
                }
            }
        }.panelCard()
    }
}

private struct LocalSendCapturePreview: View {
    let data: Data
    let name: String
    @Environment(\.displayScale) private var scale
    @State private var thumbnail: NSImage?

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let thumbnail { Image(nsImage: thumbnail).resizable().scaledToFit() }
                else { Image(systemName: "photo") }
            }
            .frame(width: 72, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: name).lineLimit(1).truncationMode(.middle)
                Text(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            let image = await Task.detached(priority: .userInitiated) { [data, scale] in
                ImageThumbnailer.thumbnail(data: data, pointSize: 72, scale: scale)
            }.value
            if !Task.isCancelled { thumbnail = image }
        }
    }
}

/// Finder and capture actions still work when the status item is hidden or crowded out.
final class LocalSendStandalonePanel: NSPanel {
    private(set) static var current: LocalSendStandalonePanel?

    static func present() {
        let panel = LocalSendStandalonePanel(contentRect: NSRect(x: 0, y: 0, width: 390, height: 480),
                                            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        panel.title = LocalSendStrings.text(.title)
        panel.minSize = NSSize(width: 340, height: 260)
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentViewController = NSHostingController(rootView: ScrollView {
            PanelLocalSendView(standalone: true) { [weak panel] in panel?.close() }.padding()
        })
        panel.center()
        current = panel
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    override func close() {
        Self.current = nil
        LocalSendService.shared.stage(nil)
        super.close()
    }
}

private struct TransferCard: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var pin = ""
    let transfer: LocalSendTransfer
    let outgoing: Bool

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private var stateKey: LocalSendStrings.Key {
        switch transfer.state {
        case .preparing: .preparing
        case .pendingConfirmation, .waiting: .waiting
        case .uploading: .uploading
        case .receiving: .receiving
        case .finished: outgoing ? .sendComplete : .receiveComplete
        case .cancelled: .cancelled
        case .rejected: .rejected
        case .timedOut: .timedOut
        case .failed(.pinRequired) where service.useHTTP: .httpPINUnavailable
        case .failed(let failure): failure.displayKey
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: outgoing ? "arrow.up.circle" : "arrow.down.circle")
                Text(transfer.alias).bold().lineLimit(1)
                Spacer()
                Text(text(stateKey))
            }
            if transfer.state.active {
                if !transfer.name.isEmpty {
                    Text(transfer.name).lineLimit(1).truncationMode(.middle)
                    ProgressView(value: transfer.fileProgress)
                }
                ProgressView(value: transfer.progress) { Text(text(.transfer)) }
                HStack {
                    Text(transfer.progress, format: .percent.precision(.fractionLength(0)))
                    if (transfer.state == .uploading || transfer.state == .receiving),
                       transfer.speed.isFinite, transfer.speed > 0 {
                        let bytesPerSecond = Int64(min(transfer.speed, Double(Int64.max)))
                        Text(ByteCountFormatter.string(fromByteCount: bytesPerSecond, countStyle: .file) + "/s")
                    }
                    Spacer()
                    Button(text(.cancel)) {
                        if outgoing { service.cancelSend() } else { service.cancelReceive() }
                    }
                }
            } else if transfer.state == .finished {
                if let message = transfer.message {
                    Text(verbatim: message).lineLimit(5).textSelection(.enabled)
                    Button(text(.copy)) { service.copy(message) }
                }
                if !transfer.urls.isEmpty {
                    Button(text(.reveal)) { service.reveal(transfer) }
                }
            } else if outgoing && service.canRetry && stateKey != .httpPINUnavailable {
                HStack {
                    if stateKey == .pinRequired {
                        SecureField(text(.pin), text: $pin)
                        Button(text(.retry)) {
                            service.retry(pin: pin)
                            pin = ""
                        }.disabled(pin.isEmpty)
                    } else {
                        Button(text(.retry)) { service.retry() }
                    }
                }
            }
            if transfer.skipped > 0 { Text("\(text(.partial)) · \(transfer.skipped)").foregroundStyle(.orange) }
        }.panelCard()
    }
}

private struct LocalSendOfferCard: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.localSendEnabled) private var enabled = false
    let offer: LocalSendOffer

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(text(.receiveRequest)).bold()
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = max(0, Int(ceil(offer.deadline.timeIntervalSince(context.date))))
                    Text("\(seconds) \(text(.seconds))").monospacedDigit()
                }
            }
            Text(offer.alias).font(.headline).lineLimit(1)
            if service.useHTTP {
                Label(text(.httpWarning), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(String(offer.fingerprint.prefix(16))).monospaced().help(offer.fingerprint)
            }
            ScrollView {
                if let message = offer.message {
                    Text(verbatim: message).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(offer.files) { file in
                            Text(verbatim: file.fileName)
                            Text(file.fileType + " · " + ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }.frame(height: 100)
            if offer.message == nil {
                let totalBytes = offer.files.reduce(Int64(0)) { $0 + $1.size }
                Text("\(text(.fileCount)) · \(offer.files.count) · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))")
                Label(offer.folder.path, systemImage: "folder").lineLimit(2).truncationMode(.middle).help(offer.folder.path)
            }
            HStack {
                if !service.useHTTP {
                    if service.trusted.contains(where: { $0.fingerprint == offer.fingerprint }) {
                        Label(text(.trusted), systemImage: "checkmark.shield")
                    } else {
                        Button(text(.trust)) { service.trust(offer.fingerprint) }
                    }
                }
                Spacer()
                Button(text(.reject)) { service.reject(offer.id) }
                Button(text(.accept)) {
                    guard offer.deadline > Date.now else { return }
                    service.accept(offer.id)
                }.buttonStyle(.borderedProminent)
            }
        }
        .font(.callout).controlSize(.small)
        .disabled(!enabled || service.pending?.id != offer.id || !AppFeature.localSend.isAvailable)
    }
}

@MainActor
final class LocalSendReceivePrompt {
    static let shared = LocalSendReceivePrompt()
    private var panel: OverlayPanel?

    func show(_ offer: LocalSendOffer) {
        hide()
        guard AppFeature.localSend.isAvailable, UserDefaults.standard.bool(forKey: DefaultsKey.localSendEnabled),
              offer.deadline > Date.now, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let host = NSHostingView(rootView: LocalSendOfferCard(offer: offer).padding(16).frame(width: 380)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14)))
        let size = host.fittingSize
        let area = screen.visibleFrame
        let frame = NSRect(x: area.maxX - size.width - 16, y: area.maxY - size.height - 16,
                           width: size.width, height: size.height)
        let panel = OverlayPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.contentView = host
        self.panel = panel
        panel.orderFrontRegardless()
    }

    // The receiver owns the deadline and clears the pending offer on timeout.
    func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}
