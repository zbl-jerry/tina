// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct LocalSendInfo: View {
    let busy: Bool
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @StateObject private var addresses = NetworkAddressService()
    @State private var confirmingReset = false
    @Environment(\.dismiss) private var dismiss

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LocalSendStatusBadge()
            if let code = LocalSendSupport.localHashtag(from: LocalSendSupport.activeIPv4Addresses()) {
                HStack(spacing: 6) {
                    Text(verbatim: code).font(.callout.monospaced().bold())
                    Button(text(.copy), systemImage: "doc.on.doc") { service.copy(code) }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help(text(.copy))
                }
            }
            ForEach(addresses.localAddresses, id: \.self) { address in
                Text(verbatim: address).monospacedDigit().textSelection(.enabled)
            }
            if #available(macOS 15, *) {
                HStack {
                    if service.networkStatus != .likelyDenied {
                        Text(text(service.networkStatus == .available ? .networkAvailable : .networkUnknown))
                    }
                    Button(text(.openSettings)) { Permissions.shared.openLocalNetworkSettings() }.buttonStyle(.link)
                }
            }
            Button("Finder · " + text(.sendViaLocalSend), systemImage: "menubar.arrow.up.rectangle") {
                FinderNewFileService.openExtensionSettings()
            }.buttonStyle(.link).modifier(FinderNewFileExtensionNotice())
            if !service.useHTTP {
                Divider()
                if !service.fingerprint.isEmpty {
                    HStack {
                        Text(text(.fingerprint)).fontWeight(.medium)
                        Button(text(.copy), systemImage: "doc.on.doc") { service.copy(service.fingerprint) }
                            .labelStyle(.iconOnly).buttonStyle(.borderless).help(text(.copy))
                    }
                    Text(verbatim: service.fingerprint).font(.caption.monospaced()).textSelection(.enabled)
                }
                Button(text(.resetIdentity), role: .destructive) { confirmingReset = true }
                    .disabled(busy || service.status == .starting)
                    .alert(text(.resetIdentity), isPresented: $confirmingReset) {
                        Button(text(.resetIdentity), role: .destructive) { dismiss(); service.resetIdentity() }
                        Button(text(.cancel), role: .cancel) {}
                    } message: { Text(text(.resetWarning)) }
            }
            Divider()
            Text(text(.troubleshooting)).font(.caption).foregroundStyle(.secondary)
            Text(text(.privacy)).font(.caption).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 340, alignment: .leading).padding()
        .onAppear { addresses.refreshLocalAddresses() }
    }
}

struct LocalSendPINEditor: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var saving = false
    @State private var error: LocalSendFailure?

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    var body: some View {
        let valid = LocalSendPIN.isValid(pin)
        VStack(alignment: .leading, spacing: 12) {
            Text(text(.setPIN)).font(.headline)
            SecureField(text(.pin), text: $pin)
            Text(text(pin.isEmpty || valid ? .pinHelp : .invalidPIN)).font(.caption).foregroundStyle(.secondary)
            if let error { Text(text(error.displayKey)).foregroundStyle(.orange) }
            HStack {
                Spacer()
                Button(text(.cancel), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(text(.savePIN)) {
                    saving = true
                    service.setPIN(pin)
                    pin = ""
                }.keyboardShortcut(.defaultAction).disabled(!valid || !service.ready || service.useHTTP)
            }
        }
        .disabled(saving)
        .padding(20).frame(width: 340)
        .onChange(of: service.pinVersion) { _, _ in dismiss() }
        .onReceive(service.$failure) { value in
            if saving, let value { error = value; saving = false }
        }
        .onDisappear { pin = "" }
    }
}

struct LocalSendTrustedDevices: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let title = LocalSendStrings.text(.trustedDevices, language: l10n.language)
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if service.trustWriteFailed { LocalSendTrustWriteError() }
            if service.trusted.isEmpty {
                Text(LocalSendStrings.text(.noTrustedDevices)).foregroundStyle(.secondary)
                Text(LocalSendStrings.text(.nearby) + " → ⋯ → " + LocalSendStrings.text(.trustedAutoAccept))
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    ForEach(service.trusted) { device in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                LocalSendPeerInfo(name: device.alias, fingerprint: device.fingerprint)
                                if device.effectiveTransport == .http, let ip = device.httpIP {
                                    Text(verbatim: "HTTP · \(ip)").font(.caption).foregroundStyle(.orange)
                                } else {
                                    Text(verbatim: "HTTPS").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            if device.autoSave == true { LocalSendAutoSaveBadge() }
                            Spacer()
                            Text(device.addedAt, style: .date).foregroundStyle(.secondary)
                            Button(LocalSendStrings.text(.untrust), role: .destructive) { service.untrust(device.id) }
                        }.padding(.vertical, 4)
                    }
                }.frame(maxHeight: 260)
            }
            HStack {
                Spacer()
                Button(LocalSendStrings.text(.close)) { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }.padding(20).frame(width: 430)
    }
}

struct LocalSendManualDevices: View {
    @ObservedObject private var service = LocalSendService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss
    @State private var host = ""
    @State private var port = "53317"
    @State private var testedAddress = false
    @State private var confirmingClear = false

    private func text(_ key: LocalSendStrings.Key) -> String {
        LocalSendStrings.text(key, language: l10n.language)
    }

    private var address: String { host.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let title = text(.manualDevices) + (service.useHTTP ? " · HTTP" : " · HTTPS")
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if service.status == .storageError && LocalSendPreferences(defaults: .standard).invalidManualRecords {
                Button(text(.clear), role: .destructive) { confirmingClear = true }
                    .confirmationDialog(text(.clear) + " · " + title, isPresented: $confirmingClear, titleVisibility: .visible) {
                        Button(text(.clear), role: .destructive) { service.clearInvalidManualDevices() }
                        Button(text(.cancel), role: .cancel) {}
                    }
            }
            HStack {
                TextField(text(.hashtagHint), text: $host)
                TextField(text(.port), text: $port).frame(width: 72)
                if service.isProbing { ProgressView().controlSize(.small) }
                Button(text(.probe)) {
                    if let port = Int(port) {
                        testedAddress = true
                        service.probe(host: address, port: port)
                    }
                }.disabled(service.isProbing
                           || !LocalSendSupport.validManualInput(address, hasLocalIP: !LocalSendSupport.activeIPv4Addresses().isEmpty)
                           || !(1...65535).contains(Int(port) ?? 0))
            }.disabled(!service.ready)
            .onChange(of: address) { testedAddress = false }
            .onChange(of: port) { testedAddress = false }
            if testedAddress, let candidate = service.candidate {
                HStack {
                    LocalSendPeerInfo(name: candidate.alias, fingerprint: candidate.fingerprint)
                    Spacer()
                    Text(candidate.address.label).font(.caption)
                    Button(text(.add)) { service.addManual() }
                        .disabled(service.manual.contains { $0.address == candidate.address })
                }
            } else if testedAddress, let failure = service.probeFailure {
                Text(text(failure.displayKey)).foregroundStyle(.orange)
            }
            if !service.manual.isEmpty {
                ScrollView {
                    ForEach(service.manual) { device in
                        HStack {
                            LocalSendPeerInfo(name: device.alias, fingerprint: device.fingerprint)
                            Spacer()
                            Text(device.address.label).foregroundStyle(.secondary)
                            Button(text(.remove), role: .destructive) { service.removeManual(device.id) }
                        }.padding(.vertical, 4)
                    }
                }.frame(maxHeight: 240)
            }
            HStack {
                Spacer()
                Button(text(.close)) { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }.padding(20).frame(width: 460)
    }
}

private struct LocalSendPeerInfo: View {
    let name: String
    let fingerprint: String

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: name).lineLimit(1)
            Text(String(fingerprint.prefix(16))).font(.caption.monospaced()).foregroundStyle(.secondary)
                .help(fingerprint).textSelection(.enabled)
        }
    }
}
