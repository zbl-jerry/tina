// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct LocalSendSettings: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.localSendEnabled) private var enabled = false
    @AppStorage(DefaultsKey.panelUtilityLocalSend) private var showInPanel = true
    @AppStorage(DefaultsKey.localSendDeviceName) private var name = ""
    @AppStorage(DefaultsKey.localSendSaveFolderPath) private var folder = ""
    @AppStorage(DefaultsKey.localSendTextAutoCopy) private var autoCopy = false
    @AppStorage(DefaultsKey.localSendPINEnabled) private var pinEnabled = false
    @AppStorage(DefaultsKey.localSendUseHTTP) private var useHTTP = false
    @AppStorage(DefaultsKey.localSendSendChecksum) private var sendChecksum = false
    @State private var recipient: LocalSendDestination?
    @State private var showingInfo = false
    @State private var showingManual = false
    @State private var showingTrusted = false
    @State private var showingAdvanced = false
    @State private var confirmingReset = false
    @State private var editingPIN = false
    @State private var blockedByPIN = false
    @State private var nameDraft = ""
    @FocusState private var editingName: Bool
    private static let hostName = Host.current().localizedName ?? "Mac"
    private static let downloadsName = FileManager.default.displayName(atPath: URL.downloadsDirectory.path)

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private var hasPIN: Bool { pinEnabled || service.pinSaved }
    private var busy: Bool {
        service.pending != nil || service.sending?.state.active == true || service.receiving?.state.active == true
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                if enabled {
                    if let failure = service.failure {
                        Label(text(failure.displayKey), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    }
                    if service.trustWriteFailed { LocalSendTrustWriteError() }
                    nearbyDevices
                    LocalSendHistoryCard()
                    preferences
                }
            }
            .padding(20)
        }
        .toggleStyle(.switch)
        .disabled(!AppFeature.localSend.isAvailable)
        .sheet(item: $recipient) { selection in
            ScrollView {
                PanelLocalSendView(standalone: true, recipient: selection) { recipient = nil }
                    .padding(18)
            }
            .frame(width: 440, height: 380)
        }
        .onChange(of: service.ready, initial: true) { _, ready in
            if ready { service.refresh() }
            else {
                recipient = nil
                editingPIN = false
                showingTrusted = false
            }
        }
        .onChange(of: enabled) { _, value in
            if !value { dismissTools() }
            service.syncWithPreferences()
        }
        .onChange(of: useHTTP) { _, _ in
            dismissTools()
            service.syncWithPreferences()
        }
        .onChange(of: showInPanel) { _, _ in service.syncWithPreferences() }
        .onChange(of: name) { _, value in
            nameDraft = value
            service.syncWithPreferences()
        }
        .onChange(of: folder) { _, _ in service.syncWithPreferences() }
        .onChange(of: autoCopy) { _, _ in service.syncWithPreferences() }
        .onChange(of: sendChecksum) { _, _ in service.syncWithPreferences() }
    }

    private func dismissTools() {
        showingInfo = false
        showingManual = false
        showingTrusted = false
        editingPIN = false
        blockedByPIN = false
        recipient = nil
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: AppFeature.localSend.symbolName)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            Text(text(.title)).font(.title2.bold())
            Spacer(minLength: 4)
            LocalSendStatusBadge(summary: true)
            if enabled {
                if service.status == .identityError || service.status == .storageError {
                    Button(text(.retry)) { service.syncWithPreferences() }
                }
                Button(text(.settings), systemImage: "ellipsis.circle") { showingInfo = true }
                    .labelStyle(.iconOnly).buttonStyle(.plain).font(.title3).foregroundStyle(.secondary)
                    .help(text(.settings))
                    .popover(isPresented: $showingInfo) { LocalSendInfo(busy: busy) }
            }
            Toggle(text(.enabled), isOn: $enabled).labelsHidden()
        }
    }

    private var nearbyDevices: some View {
        SettingsCard {
            VStack(spacing: 0) {
                LocalSendSearchControls(addManually: { showingManual = true })
                    .sheet(isPresented: $showingManual) { LocalSendManualDevices() }
                ForEach(service.devices) { device in
                    Divider().padding(.vertical, 7)
                    LocalSendNearbyRow(device: device, recipient: $recipient)
                }
            }
        }
    }

    private var preferences: some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsCard {
                VStack(alignment: .leading, spacing: 0) {
                    Text(text(.sectionGeneral)).font(.headline).padding(.bottom, 6)
                    deviceName
                    Divider()
                    saveFolder
                    Divider()
                    switchRow(.autoCopy, isOn: $autoCopy)
                    Divider()
                    switchRow(.showInPanel, isOn: $showInPanel)
                }
            }
            SettingsCard {
                VStack(alignment: .leading, spacing: 0) {
                    Text(text(.sectionSecurity)).font(.headline).padding(.bottom, 6)
                    HStack(spacing: 6) {
                        Text(text(.trustedDevices))
                        LocalSendHelp(message: text(.policyHelp))
                        Spacer()
                        Button(text(.manage)) { showingTrusted = true }.buttonStyle(.link)
                            .sheet(isPresented: $showingTrusted) { LocalSendTrustedDevices() }
                    }.frame(minHeight: 35)
                    if !useHTTP {
                        Divider()
                        switchRow(.requirePIN, help: .pinExplanation, isOn: Binding(
                            get: { hasPIN },
                            set: { requested in
                                // The service commits this switch only after the PIN is stored.
                                if requested { editingPIN = true }
                                else { service.setPIN(nil) }
                            }
                        ), action: hasPIN ? .change : nil) { editingPIN = true }
                        .disabled(!service.ready)
                        .sheet(isPresented: $editingPIN) { LocalSendPINEditor() }
                    }
                }
            }
            SettingsCard {
                DisclosureGroup(isExpanded: $showingAdvanced) {
                    VStack(spacing: 0) {
                        Divider().padding(.top, 6)
                        switchRow(.encryptedReceive, help: .encryptionHelp, isOn: Binding(
                            get: { !useHTTP },
                            set: { encrypted in
                                if !encrypted && hasPIN { blockedByPIN = true }
                                else { useHTTP = !encrypted }
                            }
                        ))
                        .disabled(busy || service.status == .starting)
                        .alert(text(.disablePINFirst), isPresented: $blockedByPIN) {
                            Button(text(.close), role: .cancel) {}
                        }
                        Divider()
                        switchRow(.sendChecksum, help: .sendChecksumHelp, isOn: $sendChecksum)
                        Divider()
                        HStack(spacing: 6) {
                            Text(text(.manualDevices))
                            Spacer()
                            Button(text(.manage)) { showingManual = true }.buttonStyle(.link)
                        }.frame(minHeight: 35)
                        if !useHTTP {
                            Divider()
                            HStack(spacing: 6) {
                                Text(text(.resetIdentity))
                                Spacer()
                                Button(text(.resetIdentity), role: .destructive) { confirmingReset = true }
                                    .disabled(busy || service.status == .starting)
                                    .alert(text(.resetIdentity), isPresented: $confirmingReset) {
                                        Button(text(.resetIdentity), role: .destructive) { service.resetIdentity() }
                                        Button(text(.cancel), role: .cancel) {}
                                    } message: { Text(text(.resetWarning)) }
                            }.frame(minHeight: 35)
                        }
                    }
                } label: {
                    Text(text(.sectionAdvanced)).font(.headline)
                }
            }
        }
    }

    private func switchRow(_ label: LocalSendStrings.Key, help: LocalSendStrings.Key? = nil,
                           isOn: Binding<Bool>, action: LocalSendStrings.Key? = nil,
                           perform: @escaping () -> Void = {}) -> some View {
        HStack(spacing: 6) {
            Text(text(label)).fixedSize(horizontal: false, vertical: true)
            if let help { LocalSendHelp(message: text(help)) }
            Spacer(minLength: 4)
            if let action { Button(text(action), action: perform).buttonStyle(.link).fixedSize().padding(.trailing, 6) }
            Toggle(text(label), isOn: isOn).labelsHidden()
        }.frame(minHeight: 35)
    }

    private var deviceName: some View {
        HStack {
            Text(text(.deviceName))
            Spacer(minLength: 12)
            TextField(text(.deviceName), text: $nameDraft, prompt: Text(Self.hostName))
                .labelsHidden().textFieldStyle(.plain).multilineTextAlignment(.trailing)
                .focused($editingName)
                .onAppear { nameDraft = name }
                .onSubmit { editingName = false }
                .onChange(of: editingName) { _, focused in if !focused { saveName() } }
                .onDisappear { if editingName { saveName() } }
            Button(text(.deviceName), systemImage: "pencil") { editingName = true }
                .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
        }.frame(minHeight: 35)
    }

    private func saveName() {
        nameDraft = LocalSendSupport.deviceName(nameDraft)
        name = nameDraft
    }

    private var saveFolder: some View {
        let url = folder.hasPrefix("/") ? URL(fileURLWithPath: folder, isDirectory: true) : .downloadsDirectory
        return HStack(spacing: 8) {
            Text(text(.saveFolder))
            Spacer(minLength: 8)
            Image(systemName: "folder.fill").foregroundStyle(.cyan)
            Text(verbatim: folder.hasPrefix("/") ? url.lastPathComponent : Self.downloadsName)
                .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(url.path)
            if !folder.isEmpty {
                Button(text(.restoreDefault), systemImage: "arrow.counterclockwise") { folder = "" }
                    .labelStyle(.iconOnly).buttonStyle(.plain).help(text(.restoreDefault))
            }
            Button(text(.change)) {
                let picker = NSOpenPanel()
                picker.canChooseFiles = false
                picker.canChooseDirectories = true
                picker.canCreateDirectories = true
                picker.directoryURL = url
                if picker.runModal() == .OK, let url = picker.url { folder = url.path }
            }
        }.frame(minHeight: 35)
    }
}

struct LocalSendTrustWriteError: View {
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let title = LocalSendStrings.text(.trustedDevices, language: l10n.language)
        let reason = LocalSendStrings.text(.storage, language: l10n.language)
        Label("\(title) · \(reason)", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
    }
}

struct LocalSendAutoSaveToggle: View {
    @Binding var isOn: Bool
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let label = LocalSendStrings.text(.trustedAutoAccept, language: l10n.language)
        HStack(spacing: 6) {
            Text(label).fixedSize(horizontal: false, vertical: true)
            LocalSendHelp(message: LocalSendStrings.text(.policyHelp, language: l10n.language))
            Spacer(minLength: 4)
            Toggle(label, isOn: $isOn).labelsHidden().toggleStyle(.switch)
        }
    }
}

private struct LocalSendHelp: View {
    let message: String
    @State private var visible = false

    var body: some View {
        Button { visible.toggle() } label: { Image(systemName: "questionmark.circle") }
            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(message)
            .popover(isPresented: $visible) {
                Text(message).fixedSize(horizontal: false, vertical: true).frame(width: 260, alignment: .leading).padding(14)
            }
    }
}

private struct LocalSendNearbyRow: View {
    let device: LocalSendDevice
    @Binding var recipient: LocalSendDestination?
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var details = false

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    var body: some View {
        HStack(spacing: 8) {
            LocalSendDeviceLabel(device: device, layout: .settings, autoSave: service.autoSaves(device))
            ViewThatFits(in: .horizontal) {
                actions.labelStyle(.titleOnly).fixedSize()
                actions.labelStyle(.iconOnly)
            }
            .disabled(!device.online || !service.ready || service.sending?.state.active == true)
            Button(device.alias, systemImage: "ellipsis.circle") { details = true }
                .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary).font(.title3)
                .help(device.alias)
                .popover(isPresented: $details) {
                    VStack(alignment: .leading, spacing: 10) {
                        LocalSendDeviceLabel(device: device)
                        Text(verbatim: device.fingerprint).font(.caption.monospaced()).textSelection(.enabled)
                        LocalSendAutoSaveToggle(isOn: Binding(
                            get: { service.autoSaves(device) },
                            set: { service.setAutoSave($0, for: device) }
                        ))
                        .disabled(!service.ready || (!device.online && !service.autoSaves(device)))
                    }.frame(width: 330, alignment: .leading).padding()
                }
        }.frame(minHeight: 24)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button(text(.sendFiles), systemImage: "doc") { recipient = LocalSendDestination(device: device, textMode: false) }
                .help(text(.sendFiles))
            Button(text(.sendText), systemImage: "text.bubble") { recipient = LocalSendDestination(device: device, textMode: true) }
                .help(text(.sendText))
        }
    }
}

private struct LocalSendHistoryCard: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var direction: LocalSendHistory.Direction?
    @State private var expanded = false
    @State private var confirmingClear = false

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    var body: some View {
        let entries = service.history.entries(for: direction)
        SettingsCard {
            VStack(alignment: .leading, spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        title.fixedSize()
                        Spacer(minLength: 6)
                        controls
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        title
                        controls
                    }
                }
                if entries.isEmpty {
                    Text(text(.historyEmpty)).font(.callout).foregroundStyle(.secondary)
                } else {
                    ForEach(entries.prefix(expanded ? entries.count : 2)) { entry in
                        Divider()
                        row(entry)
                    }
                    if entries.count > 2 {
                        Button(expanded ? text(.collapseHistory) : "\(text(.showAllHistory)) (\(entries.count))") {
                            expanded.toggle()
                        }.buttonStyle(.link).font(.callout)
                    }
                }
            }
        }
        .onChange(of: direction) { _, _ in expanded = false }
        .onChange(of: service.history.entries.isEmpty) { _, empty in
            if empty { direction = nil; expanded = false; confirmingClear = false }
        }
        .alert(text(.clearHistory), isPresented: $confirmingClear) {
            Button(text(.cancel), role: .cancel) {}
            Button(text(.clearHistory), role: .destructive) { service.clearHistory() }
        } message: { Text(text(.historyHelp)) }
    }

    private var title: some View {
        HStack(spacing: 6) {
            Text(text(.history)).font(.headline)
            LocalSendHelp(message: text(.historyHelp))
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Picker(text(.history), selection: $direction) {
                Text(text(.historyAll)).tag(LocalSendHistory.Direction?.none)
                Text(text(.historyIncoming)).tag(Optional(LocalSendHistory.Direction.incoming))
                Text(text(.historyOutgoing)).tag(Optional(LocalSendHistory.Direction.outgoing))
            }.labelsHidden().pickerStyle(.segmented).controlSize(.small).fixedSize()
            Button(text(.clearHistory), systemImage: "trash") { confirmingClear = true }
                .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                .help(text(.clearHistory)).disabled(service.history.entries.isEmpty)
        }
    }

    private func row(_ entry: LocalSendHistory.Entry) -> some View {
        let transfer = entry.transfer
        let outgoing = entry.direction == .outgoing
        let success = transfer.state == .finished
        let status = transfer.skipped > 0 && success ? "\(text(.partial)) · \(transfer.skipped)"
            : text(transfer.stateKey(outgoing: outgoing))
        let detail = summary(transfer)
        return HStack(spacing: 9) {
            Image(systemName: outgoing ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                .font(.title3).foregroundStyle(outgoing ? Color.accentColor : Color.green)
                .accessibilityLabel(text(outgoing ? .historyOutgoing : .historyIncoming))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: detail).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                HStack(spacing: 5) {
                    Text(verbatim: transfer.alias).lineLimit(1).help(transfer.alias)
                    Text(entry.date, style: .time).monospacedDigit().fixedSize()
                        .help(entry.date.formatted(date: .abbreviated, time: .standard))
                }.font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 2)
            Text(status).font(.caption).lineLimit(1).help(status)
                .foregroundStyle(success && transfer.skipped == 0 ? Color.secondary : .orange)
            if let message = transfer.message {
                Button(text(.copy), systemImage: "doc.on.doc") { service.copy(message) }.help(text(.copy))
            } else if !transfer.urls.isEmpty {
                Button(text(.reveal), systemImage: "magnifyingglass") { service.reveal(transfer) }.help(text(.reveal))
            }
        }.buttonStyle(.borderless).labelStyle(.iconOnly)
    }

    private func summary(_ transfer: LocalSendTransfer) -> String {
        if let message = transfer.message, !message.isEmpty { return message }
        if transfer.isText { return text(.message) }
        if let url = transfer.urls.first {
            let count = transfer.urls.count
            return count == 1 ? url.lastPathComponent : "\(url.lastPathComponent) +\(count - 1)"
        }
        return transfer.name.isEmpty ? text(.files) : transfer.name
    }
}
