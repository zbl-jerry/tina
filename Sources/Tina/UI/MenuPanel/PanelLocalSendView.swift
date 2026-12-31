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
    var summary = false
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
        case .listening(let port):
            if summary { return service.useHTTP ? (text(.plainReceive), .orange) : (text(.readyToReceive), .green) }
            return ("\(text(.listening)) \(port) · \(service.useHTTP ? "HTTP" : "HTTPS")", service.useHTTP ? .orange : .green)
        case .sendOnly: return (text(.sendOnly), .orange)
        case .identityError: return (text(.identityError), .red)
        case .storageError: return (text(summary ? .failed : .storage), .red)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(badge.1).frame(width: 7, height: 7)
                Text(badge.0)
            }
            if #available(macOS 15, *), !summary, enabled, case .likelyDenied = service.networkStatus {
                Label(text(.networkDenied), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        }
        .font(.caption)
    }
}

struct LocalSendDestination: Identifiable {
    let device: LocalSendDevice
    let textMode: Bool
    var id: String { device.id }
}

struct LocalSendAutoSaveBadge: View {
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let label = LocalSendStrings.text(.autoSaveEnabled, language: l10n.language)
        Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.accentColor)
            .help(label).accessibilityLabel(label)
    }
}

struct LocalSendDeviceLabel: View {
    @ObservedObject private var l10n = L10n.shared
    let device: LocalSendDevice
    enum Layout { case details, panel, settings }
    var layout: Layout = .details
    var autoSave = false

    private var symbol: String {
        switch device.deviceType {
        case "mobile": "iphone"
        case "desktop": "desktopcomputer"
        case "web": "globe"
        case "headless": "terminal"
        case "server": "server.rack"
        default: "network"
        }
    }

    private var detail: String {
        let addresses = device.addresses.map(\.label).joined(separator: ", ")
        return [device.deviceModel.flatMap { $0 == device.alias ? nil : $0 }, addresses]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        let secure = device.transport == .https
        let protocolName = secure ? "HTTPS" : "HTTP"
        let status = LocalSendStrings.text(secure ? .encrypted : .unencrypted, language: l10n.language)
        let description = "\(protocolName) · \(status)"
        let label = layout == .settings ? status : (layout == .panel ? protocolName : description)
        HStack(spacing: 8) {
            Image(systemName: symbol).frame(width: 18).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(verbatim: device.alias).fontWeight(.medium).lineLimit(1).help(device.alias)
                    if autoSave { LocalSendAutoSaveBadge() }
                    if !device.online {
                        Text(LocalSendStrings.text(.offline, language: l10n.language)).foregroundStyle(.secondary)
                    }
                }
                if layout != .settings, !detail.isEmpty {
                    Text(verbatim: detail).font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle).help(detail)
                }
            }
            Spacer(minLength: 2)
            Label(label, systemImage: secure ? "lock.fill" : "lock.open.fill")
                .font(.caption.weight(.medium)).fixedSize()
                .foregroundStyle(secure ? Color.green : Color.orange)
                .help(description).accessibilityLabel(description)
        }
    }
}

struct LocalSendSearchControls: View {
    var addManually: (() -> Void)?
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private func description(_ issue: LocalSendSearchIssue) -> String {
        switch issue {
        case .noInterfaces: text(.noInterfaces)
        case .multicastFailed: text(.multicastFailed)
        case .noListener:
            // The primary listener can still receive while the other protocol has no callback port.
            if addManually == nil, case .listening = service.status {
                (service.useHTTP ? "HTTPS · " : "HTTP · ") + text(.noListener)
            } else { text(.noListener) }
        case .identity: text(.identityError)
        case .probe(let failure): text(failure.displayKey)
        }
    }

    private var searching: Bool { service.search == .searching }

    private func settingsButtons(addManually: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Button(text(.addManually), systemImage: "plus", action: addManually)
                .buttonStyle(.link).help(text(.addManually))
            Button(text(searching ? .searching : .searchDevices), systemImage: "magnifyingglass") { service.refresh() }
                .buttonStyle(.borderedProminent).disabled(!service.ready || searching)
                .help(text(searching ? .searching : .searchDevices))
        }
    }

    var body: some View {
        let count = service.devices.filter(\.online).count
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if let addManually {
                    Text(text(.nearby)).font(.headline)
                    Text(verbatim: String(count)).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(.quaternary, in: Capsule())
                    Spacer(minLength: 0)
                    ViewThatFits(in: .horizontal) {
                        settingsButtons(addManually: addManually).fixedSize()
                        settingsButtons(addManually: addManually).labelStyle(.iconOnly)
                    }
                } else {
                    if searching {
                        ProgressView().controlSize(.small)
                        Text(text(.searching))
                    } else if count > 0 {
                        Text("\(text(.foundDevices)) · \(count)")
                    } else if case .finished = service.search {
                        Text(text(.noDevices))
                    }
                    Spacer(minLength: 4)
                    Button(text(.searchDevices), systemImage: "magnifyingglass") { service.refresh() }
                        .disabled(!service.ready || searching)
                }
            }
            if #available(macOS 15, *), addManually != nil, service.networkStatus == .likelyDenied {
                HStack {
                    Label(text(.networkDenied), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    Button(text(.openSettings)) { Permissions.shared.openLocalNetworkSettings() }.buttonStyle(.link)
                }
            } else if case .finished(let issue?) = service.search {
                Label(description(issue), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            } else if addManually != nil, count == 0, case .finished = service.search {
                Text(text(.emptySearch)).foregroundStyle(.secondary)
            }
        }
    }
}

struct PanelLocalSendView: View {
    private enum ComposerMode: Hashable { case files, text }
    private enum Prefill: Equatable { case idle, reading, text, files(UUID), done }

    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.localSendEnabled) private var enabled = false
    @AppStorage(DefaultsKey.localSendDeviceName) private var configuredName = ""
    @State private var target: String?
    @State private var message = ""
    @State private var prefill: Prefill = .idle
    @State private var composerMode: ComposerMode = .files
    @State private var awaitingTextFinish = false
    @State private var targeted = false
    @State private var dropID = UUID()
    @State private var displayedDraftID: UUID?
    var standalone = false
    var recipient: LocalSendDestination? = nil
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
        if let recipient { target = recipient.id; return }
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

    // Only the two explicit device actions request a suggestion. Reading can
    // finish after a user has already edited the draft or dismissed the sheet.
    private func prefillIfNeeded(_ recipient: LocalSendDestination) {
        guard prefill == .idle, ready, recipient.device.online, service.sending?.state.active != true,
              message.isEmpty, recipient.textMode || service.draft == nil else { return }
        prefill = .reading
        LocalSendClipboard.load(recipient.textMode ? .text : .files) { value in
            guard prefill == .reading else { return }
            prefill = .done
            guard ready, service.devices.contains(where: { $0.online && $0.id == recipient.id }),
                  service.sending?.state.active != true,
                  message.isEmpty, recipient.textMode || service.draft == nil else { return }
            switch value {
            case .text(let text):
                message = text
                prefill = .text
                return
            case .files(let urls): service.stageFiles(urls, fromClipboard: true)
            case .png(let data):
                guard let capture = LocalSendPayload.capture(data) else { return }
                service.stage(capture)
            case nil: return
            }
            if let id = service.draft?.id {
                displayedDraftID = id
                prefill = .files(id)
            }
        }
    }

    private var showsClipboardLabel: Bool {
        switch prefill {
        case .text: composerMode == .text && !message.isEmpty
        case .files(let id): composerMode == .files && service.draft?.id == id && !service.bindingFiles
        default: false
        }
    }

    private var ready: Bool { service.ready }

    private var destination: LocalSendDevice? {
        service.devices.first { $0.online && $0.id == target }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let recipient {
                HStack {
                    Label(text(.sendViaLocalSend), systemImage: AppFeature.localSend.symbolName).font(.headline)
                    Spacer()
                    Button(text(.close), systemImage: "xmark.circle.fill", action: onClose)
                        .labelStyle(.iconOnly).buttonStyle(.plain).help(text(.close)).keyboardShortcut(.cancelAction)
                }
                LocalSendDeviceLabel(device: service.devices.first { $0.id == recipient.id } ?? recipient.device)
                if !service.devices.contains(where: { $0.id == recipient.id }) { Text(text(.offline)).foregroundStyle(.orange) }
                outgoing
                composer.disabled(!ready || destination == nil || service.sending?.state.active == true)
            } else {
                panelContent
            }
        }
        .font(.caption).controlSize(.small)
        .onAppear {
            if let recipient { composerMode = recipient.textMode ? .text : .files }
            else { applyDraft() }
            syncTarget()
            if let recipient { prefillIfNeeded(recipient) }
        }
        .onChange(of: composerMode) { _, mode in
            if prefill == .reading, (mode == .text) != recipient?.textMode { prefill = .done }
        }
        .onChange(of: ready, initial: true) { _, ready in
            if ready && recipient == nil { service.refresh() }
        }
        .onDisappear {
            prefill = .done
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
            if prefill == .reading { prefill = .done }
            if recipient != nil && service.draft?.external == true { onClose(); return }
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

    @ViewBuilder private var panelContent: some View {
        HStack(spacing: 8) {
            Label(text(.title), systemImage: AppFeature.localSend.symbolName).font(.headline)
            Spacer()
            Button(text(.settings), systemImage: "gearshape") { openSettings() }
                .labelStyle(.iconOnly).help(text(.settings))
            Button(text(.close), systemImage: "xmark.circle.fill") {
                service.stage(nil)
                onClose()
            }.labelStyle(.iconOnly).help(text(.close))
        }
        .buttonStyle(.plain)
        LocalSendStatusBadge()
        if enabled {
            Text(localAlias).foregroundStyle(.secondary).lineLimit(1)
            if service.trustWriteFailed { LocalSendTrustWriteError() }
            if let offer = service.pending {
                LocalSendOfferCard(offer: offer).id(offer.id).panelCard()
            }
            if let transfer = service.receiving, transfer.state != .finished, service.pending == nil {
                TransferCard(transfer: transfer, outgoing: false)
            }
            outgoing
            if ready {
                nearby
                composer.disabled(service.sending?.state.active == true)
            }
            let received = service.history.received
            if let latest = received.first {
                TransferCard(transfer: latest, outgoing: false)
                if received.count > 1 {
                    DisclosureGroup(text(.received)) {
                        ForEach(received.dropFirst()) { result in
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

    @ViewBuilder private var outgoing: some View {
        if let transfer = service.sending, recipient == nil || recipient?.id == transfer.targetID {
            TransferCard(transfer: transfer, outgoing: true)
                .id(transfer.id)
                .disabled(!ready && transfer.state != .finished && !transfer.state.active)
        }
        if let failure = service.failure, service.sending?.state != .failed(failure),
           service.receiving?.state != .failed(failure) {
            Text(text(failure.displayKey)).foregroundStyle(.orange)
        }
    }

    private var nearby: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text(.nearby)).bold()
            LocalSendSearchControls()
            if !service.devices.contains(where: \.online), case .finished = service.search {
                Text(text(.troubleshooting)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button(text(.manualDevices)) { openSettings() }
            }
            ForEach(service.devices) { device in
                let selected = target == device.id
                Button {
                    target = device.id
                } label: {
                    HStack(spacing: 6) {
                        LocalSendDeviceLabel(device: device, layout: .panel,
                                             autoSave: service.autoSaves(device))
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

    private func dropFiles(_ providers: [NSItemProvider]) -> Bool {
        guard ready, !service.bindingFiles, (1...1000).contains(providers.count) else { return false }
        if prefill == .reading { prefill = .done }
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

    private var hasFiles: Bool {
        switch service.draft?.payload {
        case .files, .screenshot: true
        case .text, nil: false
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("", selection: $composerMode) {
                    Text(text(.files)).tag(ComposerMode.files)
                    Text(text(.message)).tag(ComposerMode.text)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if showsClipboardLabel {
                    Label(text(.fromClipboard), systemImage: "doc.on.clipboard")
                        .foregroundStyle(.secondary).fixedSize()
                }
            }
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
                        let summary = !hasFolders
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
                        if prefill == .reading { prefill = .done }
                        let picker = NSOpenPanel()
                        picker.canChooseFiles = true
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
                    .disabled(destination == nil || !hasFiles)
                }
            } else {
                let input = Binding(get: { message }, set: { value in
                    // The native editor echoes its initial empty value when the sheet opens.
                    guard value != message else { return }
                    if prefill == .reading || prefill == .text { prefill = .done }
                    message = value
                })
                TextField(text(.enterText), text: input, axis: .vertical).lineLimit(2...5)
                HStack {
                    if !message.isEmpty { Button(text(.clear)) { input.wrappedValue = "" } }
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

extension LocalSendTransfer {
    func stateKey(outgoing: Bool) -> LocalSendStrings.Key {
        switch state {
        case .preparing: .preparing
        case .pendingConfirmation, .waiting: .waiting
        case .uploading: .uploading
        case .receiving: .receiving
        case .finished: outgoing ? .sendComplete : .receiveComplete
        case .cancelled: .cancelled
        case .rejected: .rejected
        case .timedOut: .timedOut
        case .failed(.pinRequired) where transport == .http: .httpPINUnavailable
        case .failed(let failure): failure.displayKey
        }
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

    private var stateKey: LocalSendStrings.Key { transfer.stateKey(outgoing: outgoing) }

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
                if !outgoing, let message = transfer.message {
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
    @State private var trust = false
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
            HStack {
                Text(offer.alias).font(.headline).lineLimit(1)
                if offer.transport == .http {
                    Text(verbatim: offer.sourceIP).foregroundStyle(.secondary).fixedSize().help(offer.fingerprint)
                }
            }
            if offer.transport == .http {
                Label(text(.httpReceiveWarning), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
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
            LocalSendAutoSaveToggle(isOn: $trust)
            HStack {
                Spacer()
                Button(text(.reject)) { service.reject(offer.id) }
                Button(text(.accept)) {
                    guard offer.deadline > Date.now else { return }
                    service.accept(offer.id, trust: trust)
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
