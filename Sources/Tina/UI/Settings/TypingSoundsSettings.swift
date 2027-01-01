// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct TypingSoundsSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @AppStorage(DefaultsKey.typingSoundsEnabled) private var enabled = false
    @AppStorage(DefaultsKey.typingSoundsShortcutEnabled) private var shortcutEnabled = false
    @AppStorage(DefaultsKey.typingSoundsModifiers) private var playModifiers = false
    @AppStorage(DefaultsKey.typingSoundsMouse) private var playMouse = false
    @AppStorage(DefaultsKey.typingSoundsPauseOnMedia) private var pauseOnMedia = false
    @AppStorage(DefaultsKey.typingSoundsShowStatus) private var showStatus = false
    @AppStorage(DefaultsKey.typingSoundsVolume) private var volume = 0.5
    @AppStorage(DefaultsKey.typingSoundsKeyboardVolume) private var keyboardVolume = 1.0
    @AppStorage(DefaultsKey.typingSoundsMouseVolume) private var mouseVolume = 1.0
    @AppStorage(DefaultsKey.typingSoundsOutputUID) private var outputUID = ""
    @AppStorage(DefaultsKey.typingSoundsKeyboardPackID) private var keyboardPackID = ""
    @AppStorage(DefaultsKey.typingSoundsMousePackID) private var mousePackID = ""
    @State private var excludedApps: [String] = Self.savedExclusions
    @State private var devices: [TypingSoundOutputDevice] = []
    @State private var importedPacks: [TypingSoundPack] = []
    @State private var packToRemove: TypingSoundPack?
    @State private var isConfirmingRemoval = false
    @State private var isImporting = false
    @State private var packError: PackError?

    private enum PackError { case importing, removing }

    private var strings: TypingSoundStrings { TypingSoundStrings(l10n.language) }
    private var available: Bool { features.isAvailable(.typingSounds) }

    var body: some View {
        SettingsCard {
            SettingsRow(symbol: "keyboard", title: strings.title, caption: strings.description) {
                Toggle(strings.title, isOn: permissions.accessibility ? $enabled : .constant(false))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(!permissions.accessibility)
            }
            if available, !permissions.accessibility {
                PermissionRow(kind: .accessibility)
            }

            Divider()
            volumeControls
            outputPicker

            Divider()
            HStack {
                Toggle(TypingSoundStrings.shortcutToggle(l10n.language), isOn: $shortcutEnabled)
                    .disabled(!permissions.accessibility)
                Spacer()
                Button(l10n.s.shortcutsPageTitle) {
                    SettingsRouter.shared.request(FeatureSettingsDestination(.shortcuts), targetFeature: .typingSounds)
                }
            }
            Toggle(strings.modifierKeys, isOn: $playModifiers)
            Toggle(strings.mouseClicks, isOn: $playMouse)
            Toggle(strings.pauseOnMedia, isOn: $pauseOnMedia)
            Toggle(strings.showStatus, isOn: $showStatus)
            AppBundleList(title: strings.excludedApps,
                          caption: strings.exclusionHint,
                          addTitle: l10n.s.autoQuitAddApp,
                          removeLabel: l10n.s.actionRemove,
                          bundleIDs: excludedApps,
                          reachesEveryApp: true,
                          onAdd: { saveExclusions(excludedApps + [$0]) },
                          onRemove: { id in saveExclusions(excludedApps.filter { $0 != id }) })

            Divider()
            packControls
        }
        .disabled(!available)
        .onAppear {
            refreshSettings()
        }
        .onChange(of: available) { _, _ in refreshSettings() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if available { refreshDevices() }
        }
        .onReceive(NotificationCenter.default.publisher(for: TypingSoundPlayback.outputDevicesDidChange)) { _ in
            if available { refreshDevices() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)) { _ in
                let saved = Self.savedExclusions
                if saved != excludedApps { excludedApps = saved }
            }
    }

    private var volumeControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            volumeSlider(strings.masterVolume, value: $volume, fallback: 0.5)
            volumeSlider(strings.keyboardVolume, value: $keyboardVolume, fallback: 1)
            volumeSlider(strings.mouseVolume, value: $mouseVolume, fallback: 1)
                .disabled(!playMouse)
        }
    }

    private func volumeSlider(_ title: String, value: Binding<Double>, fallback: Double) -> some View {
        let level = Binding(
            get: { value.wrappedValue.isFinite ? min(max(value.wrappedValue, 0), 1) : fallback },
            set: { value.wrappedValue = $0 }
        )
        return HStack(spacing: 8) {
            Slider(value: level, in: 0...1) { Text(title) }
            Text(level.wrappedValue, format: .percent.precision(.fractionLength(0))
                .locale(l10n.language.formattingLocale()))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(minWidth: 45, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }

    private var outputPicker: some View {
        SettingsMenuRow(symbol: "speaker.wave.2", title: strings.output, selection: $outputUID) {
            Text(strings.followSystem).tag("")
            if !outputUID.isEmpty, !devices.contains(where: { $0.uid == outputUID }) {
                Text(strings.outputDisconnected).tag(outputUID)
            }
            ForEach(devices, id: \.uid) { device in
                Text(device.name).tag(device.uid)
            }
        }
    }

    private var packControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            packPicker(strings.keyboardPack, symbol: "keyboard", category: .keyboard, selection: $keyboardPackID)
            packPicker(strings.mousePack, symbol: "computermouse", category: .mouse, selection: $mousePackID)

            HStack(spacing: 8) {
                Button(strings.importPack) { chooseImportFolder() }
                    .disabled(isImporting)
                if isImporting {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(strings.importPack)
                }
            }
            Text(strings.importHint)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(importedPacks) { pack in
                HStack(spacing: 8) {
                    Image(systemName: pack.category == .keyboard ? "keyboard" : "computermouse")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(pack.name).lineLimit(1)
                    Spacer(minLength: 8)
                    Button {
                        packToRemove = pack
                        isConfirmingRemoval = true
                    } label: {
                        Image(systemName: "minus.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(l10n.s.actionRemove)
                    .help(l10n.s.actionRemove)
                    .disabled(isImporting)
                }
            }

            if let packError {
                Text(packError == .importing ? strings.importFailed : strings.removeFailed)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .confirmationDialog(strings.removePack, isPresented: $isConfirmingRemoval, titleVisibility: .visible,
                            presenting: packToRemove) { pack in
            Button(l10n.s.actionRemove, role: .destructive) { removePack(pack.id) }
            Button(l10n.s.cutCancel, role: .cancel) {}
        } message: { _ in
            Text(strings.removeHint)
        }
    }

    private func packPicker(_ title: String, symbol: String, category: TypingSoundPack.Category,
                            selection: Binding<String>) -> some View {
        let choices = importedPacks.filter { $0.category == category }
        let current = Binding(
            get: { choices.contains { $0.id == selection.wrappedValue } ? selection.wrappedValue : "" },
            set: { selection.wrappedValue = $0 }
        )
        return SettingsMenuRow(symbol: symbol, title: title, selection: current) {
            Text(strings.builtInPack).tag("")
            ForEach(choices) { pack in
                Text(pack.name).tag(pack.id)
            }
        }
    }

    private static var savedExclusions: [String] {
        let saved = UserDefaults.standard.stringArray(forKey: DefaultsKey.typingSoundsExcludedApps) ?? []
        return Defaults.sanitizedBundleIdentifierList(saved).filter {
            !MouseAppExceptionSupport.isExecutablePathIdentity($0)
        }
    }

    private func saveExclusions(_ appIDs: [String]) {
        excludedApps = Defaults.sanitizedBundleIdentifierList(appIDs)
        UserDefaults.standard.set(excludedApps, forKey: DefaultsKey.typingSoundsExcludedApps)
    }

    private func refreshDevices() {
        let next = TypingSoundPlayback.outputDevices()
        if next != devices { devices = next }
    }

    private func refreshSettings() {
        guard available else { return }
        refreshDevices()
        readPacks()
        excludedApps = Self.savedExclusions
    }

    private func readPacks() {
        importedPacks = TypingSoundPackStore().packs().filter { !$0.isBuiltIn }.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }

    private func chooseImportFolder() {
        guard available, !isImporting else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.prompt = strings.importPack
        panel.message = strings.importHint
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        isImporting = true
        packError = nil
        Task {
            let succeeded = await Task.detached(priority: .userInitiated) {
                let scoped = folder.startAccessingSecurityScopedResource()
                defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
                return (try? TypingSoundPackStore().importPack(from: folder)) != nil
            }.value
            isImporting = false
            if succeeded {
                readPacks()
                if available { TypingSoundService.shared.refreshPacks() }
            } else {
                packError = .importing
            }
        }
    }

    private func removePack(_ id: String) {
        guard available else { return }
        defer {
            readPacks()
            TypingSoundService.shared.refreshPacks()
        }
        do {
            try TypingSoundPackStore().removePack(id: id)
            if keyboardPackID == id { keyboardPackID = "" }
            if mousePackID == id { mousePackID = "" }
            packError = nil
        } catch {
            packError = .removing
        }
    }
}
