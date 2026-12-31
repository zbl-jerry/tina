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
    @AppStorage(DefaultsKey.localSendReceivePolicy) private var policy = "confirm"
    @AppStorage(DefaultsKey.localSendTextAutoCopy) private var autoCopy = false
    @AppStorage(DefaultsKey.localSendPINEnabled) private var pinEnabled = false
    @AppStorage(DefaultsKey.localSendUseHTTP) private var useHTTP = false
    @State private var recipient: LocalSendDestination?
    @State private var editingPIN = false
    @State private var pin = ""
    @State private var host = ""
    @State private var port = "53317"
    @State private var probedHost = ""
    @State private var confirmingClear = false
    @State private var confirmingReset = false
    @State private var nameDraft = ""
    private static let hostName = Host.current().localizedName ?? "Mac"
    @FocusState private var editingName: Bool

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private var address: String { host.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var validPIN: Bool {
        (4...6).contains(pin.utf8.count) && pin.utf8.allSatisfy { (48...57).contains($0) }
    }

    var body: some View {
        Form {
            Section {
                Toggle(text(.enabled), isOn: $enabled)
                Text(text(.subtitle)).font(.caption).foregroundStyle(.secondary)
                Toggle(text(.showInPanel), isOn: $showInPanel)
                LocalSendStatusBadge()
                if enabled {
                    Label("Finder · " + text(.sendViaLocalSend), systemImage: "menubar.arrow.up.rectangle")
                        .modifier(FinderNewFileExtensionNotice())
                }
                if service.status == .identityError || service.status == .storageError {
                    Button(text(.retry)) { service.syncWithPreferences() }
                }
                if enabled, let failure = service.failure,
                   !(failure == .storage && service.receiving?.state == .failed(.storage)) {
                    Text(text(failure.displayKey)).foregroundStyle(.orange)
                }
            }
            nearbyDevices
            deviceSettings
            receiveSettings
            if !useHTTP && !service.trusted.isEmpty { trustedDevices }
            manualDevices
            advancedSettings
            diagnostics
        }
        .formStyle(.grouped)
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
            else { recipient = nil }
        }
        .onChange(of: enabled) { _, value in
            if !value {
                editingPIN = false
                pin = ""
            }
            service.syncWithPreferences()
        }
        .onChange(of: useHTTP) { _, _ in
            editingPIN = false
            pin = ""
            probedHost = ""
            service.syncWithPreferences()
        }
        .onChange(of: showInPanel) { _, _ in service.syncWithPreferences() }
        .onChange(of: name) { _, value in
            nameDraft = value
            service.syncWithPreferences()
        }
        .onChange(of: folder) { _, _ in service.syncWithPreferences() }
        .onChange(of: policy) { _, _ in service.syncWithPreferences() }
        .onChange(of: autoCopy) { _, _ in service.syncWithPreferences() }
        .onChange(of: pinEnabled) { _, _ in
            editingPIN = false
            pin = ""
            service.syncWithPreferences()
        }
        .onChange(of: service.pinVersion) { _, _ in
            editingPIN = false
            pin = ""
        }
    }

    private var advancedSettings: some View {
        let blockedByPIN = !useHTTP && (pinEnabled || service.pinSaved)
        return Section(l10n.s.tabAdvanced) {
            Toggle(text(.useHTTP), isOn: $useHTTP)
                .disabled(blockedByPIN || service.pending != nil || service.sending?.state.active == true ||
                          service.receiving?.state.active == true)
            if blockedByPIN {
                Text(text(.disablePINFirst)).foregroundStyle(.orange)
            }
            Label(text(.httpWarning), systemImage: "exclamationmark.triangle")
                .foregroundStyle(useHTTP ? Color.orange : Color.secondary)
            Text(text(.httpHelp)).font(.caption).foregroundStyle(.secondary)
            if !useHTTP {
                if !service.fingerprint.isEmpty {
                    let compact = service.fingerprint.count > 24
                        ? "\(service.fingerprint.prefix(16))…\(service.fingerprint.suffix(8))"
                        : service.fingerprint
                    LabeledContent(text(.fingerprint)) {
                        HStack(spacing: 6) {
                            Text(compact).font(.caption.monospaced()).help(service.fingerprint).textSelection(.enabled)
                            Button(text(.copy), systemImage: "doc.on.doc") {
                                service.copy(service.fingerprint)
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .help(text(.copy))
                        }
                    }
                }
                Button(text(.resetIdentity), role: .destructive) { confirmingReset = true }
                    .disabled(!enabled)
                    .alert(text(.resetIdentity), isPresented: $confirmingReset) {
                        Button(text(.resetIdentity), role: .destructive) { service.resetIdentity() }
                        Button(text(.cancel), role: .cancel) {}
                    } message: { Text(text(.resetWarning)) }
            }
        }
    }

    private var deviceSettings: some View {
        Section {
            TextField(text(.deviceName), text: $nameDraft, prompt: Text(Self.hostName))
                .focused($editingName)
                .onAppear { nameDraft = name }
                .onSubmit { saveName() }
                .onChange(of: editingName) { _, focused in if !focused { saveName() } }
                .onDisappear { saveName() }
            LabeledContent(text(.saveFolder)) {
                Text(folder.isEmpty ? URL.downloadsDirectory.path : folder)
                    .lineLimit(2).truncationMode(.middle).textSelection(.enabled)
                Button(text(.chooseFolder)) {
                    let picker = NSOpenPanel()
                    picker.canChooseFiles = false
                    picker.canChooseDirectories = true
                    picker.canCreateDirectories = true
                    if picker.runModal() == .OK, let url = picker.url { folder = url.path }
                }
                if !folder.isEmpty { Button(text(.clear)) { folder = "" } }
            }
            if enabled, service.receiving?.state == .failed(.storage) {
                Label(text(.storage), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        }
    }

    private func saveName() {
        nameDraft = LocalSendSupport.deviceName(nameDraft)
        name = nameDraft
    }

    private var receiveSettings: some View {
        Section(text(.policy)) {
            if useHTTP {
                Text(text(.confirm))
            } else {
                Picker(text(.policy), selection: $policy) {
                    Text(text(.confirm)).tag("confirm")
                    Text(text(.trustedAutoAccept)).tag("trustedAutoAccept")
                }
                if policy == "trustedAutoAccept" {
                    Text(text(.policyHelp)).font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(text(.autoCopy), isOn: $autoCopy)
            if !useHTTP {
                // The service commits the enabled flag together with the saved PIN.
                Toggle(text(.requirePIN), isOn: Binding(get: { pinEnabled || editingPIN }, set: { value in
                    editingPIN = value
                    pin = ""
                    if !value && pinEnabled { service.setPIN(nil) }
                }))
                if pinEnabled || editingPIN {
                    HStack {
                        SecureField(text(.pin), text: $pin)
                        if service.pinSaved && pin.isEmpty {
                            Label(text(.saved), systemImage: "checkmark.circle").foregroundStyle(.secondary)
                        }
                        Button(text(.savePIN)) {
                            service.setPIN(pin)
                            pin = ""
                        }.disabled(!validPIN)
                    }
                    Text(text(pin.isEmpty || validPIN ? .pinHelp : .invalidPIN)).font(.caption).foregroundStyle(.secondary)
                }
            }
        }.disabled(!enabled)
    }

    private var nearbyDevices: some View {
        Section(text(.nearby)) {
            LocalSendSearchControls()
            ForEach(service.devices) { device in
                let trusted = service.trusted.contains { $0.id == device.id }
                VStack(alignment: .leading, spacing: 7) {
                    LocalSendDeviceLabel(device: device, trusted: trusted)
                    HStack(spacing: 8) {
                        if !useHTTP && device.transport == .https && !trusted {
                            Button(text(.trust), systemImage: "checkmark.shield") { service.trust(device.id) }
                                .help(device.fingerprint)
                        }
                        Spacer(minLength: 0)
                        Group {
                            Button(text(.sendFiles), systemImage: "doc") {
                                recipient = LocalSendDestination(device: device, textMode: false)
                            }
                            Button(text(.sendText), systemImage: "text.bubble") {
                                recipient = LocalSendDestination(device: device, textMode: true)
                            }
                        }.disabled(service.sending?.state.active == true)
                    }
                    .controlSize(.small)
                    .disabled(!device.online || !service.ready)
                }
                .padding(.vertical, 3)
            }
            if service.ready, !service.devices.contains(where: \.online), case .finished = service.search {
                Text(text(.troubleshooting)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var trustedDevices: some View {
        Section(text(.trustedDevices)) {
            ForEach(service.trusted) { device in
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill").foregroundStyle(.green)
                    peer(device.alias, device.fingerprint)
                    Spacer()
                    Text(device.addedAt, style: .date).foregroundStyle(.secondary)
                    Button(text(.remove), role: .destructive) { service.untrust(device.id) }
                }
            }
        }
    }

    private func peer(_ alias: String, _ fingerprint: String) -> some View {
        VStack(alignment: .leading) {
            Text(alias).lineLimit(1)
            Text(String(fingerprint.prefix(16))).font(.caption.monospaced()).foregroundStyle(.secondary)
                .help(fingerprint).textSelection(.enabled)
        }
    }

    private var manualDevices: some View {
        Section(text(.manualDevices) + (useHTTP ? " · HTTP" : " · HTTPS")) {
            if service.status == .storageError && LocalSendPreferences(defaults: .standard).invalidManualRecords {
                let title = text(.clear) + " · " + text(.manualDevices) + (useHTTP ? " (HTTP)" : " (HTTPS)")
                Button(title, role: .destructive) { confirmingClear = true }
                    .confirmationDialog(title, isPresented: $confirmingClear, titleVisibility: .visible) {
                        Button(text(.clear), role: .destructive) { service.clearInvalidManualDevices() }
                        Button(text(.cancel), role: .cancel) {}
                    }
            }
            HStack {
                TextField(text(.address), text: $host)
                TextField(text(.port), text: $port).frame(width: 110)
                Button(text(.probe)) {
                    if let port = Int(port) { probedHost = address; service.probe(host: address, port: port) }
                }.disabled(service.isProbing || !LocalSendSupport.validHost(address) || !(1...65535).contains(Int(port) ?? 0))
                if service.isProbing { ProgressView().controlSize(.small) }
            }.disabled(!enabled)
            if enabled, let candidate = service.candidate, probedHost == address,
               candidate.address.port == Int(port) {
                HStack {
                    peer(candidate.alias, candidate.fingerprint)
                    Text(candidate.address.label).font(.caption)
                    Spacer()
                    Button(text(.add)) { service.addManual() }
                }
            }
            ForEach(service.manual) { device in
                HStack {
                    peer(device.alias, device.fingerprint)
                    Spacer()
                    Text(device.address.label).foregroundStyle(.secondary)
                    Button(text(.remove), role: .destructive) { service.removeManual(device.id) }
                }
            }
        }
    }

    private var diagnostics: some View {
        Section {
            if #available(macOS 15, *) {
                LabeledContent(text(.localNetwork)) {
                    switch service.networkStatus {
                    case .unknown: Text(text(.networkUnknown))
                    case .available: Text(text(.networkAvailable))
                    case .likelyDenied: Text(text(.networkDenied)).foregroundStyle(.orange)
                    }
                    Button(text(.openSettings)) { Permissions.shared.openLocalNetworkSettings() }
                }
                Text(text(.networkDescription)).font(.caption).foregroundStyle(.secondary)
            }
            Text(text(.troubleshooting)).font(.caption).foregroundStyle(.secondary)
            Text(text(.privacy)).font(.caption).foregroundStyle(.secondary)
        }
    }
}
