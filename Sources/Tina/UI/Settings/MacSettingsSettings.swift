// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Saves the curated user-level macOS settings, compares them with this Mac
/// and applies only what differs. A copy of the values is kept before each
/// apply, so the last change can be undone.
struct MacSettingsSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var store = MacSettingsStore.shared
    @State private var current: [String: MacSettingValue] = [:]
    @State private var name = ""
    @State private var errorText: String?
    @State private var pendingApply: MacSettingsProfile?
    @State private var pendingDelete: MacSettingsProfile?

    private var text: MacSettingsStrings { FeatureStrings.macSettings(l10n.language) }

    var body: some View {
        Form {
            Section {
                Text(text.caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(text.current) {
                ForEach(MacSetting.allCases) { setting in
                    LabeledContent {
                        Text(displayValue(current[setting.rawValue]))
                    } label: {
                        Label(displayName(for: setting), systemImage: symbol(for: setting))
                    }
                    .font(.caption)
                    .help("\(setting.domain) · \(setting.key)")
                }
            }

            Section {
                HStack {
                    TextField(text.save, text: $name)
                    Button(text.save) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        store.save(store.capture(named: trimmed))
                        name = ""
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            if store.profiles.isEmpty {
                Section {
                    Text(text.empty)
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(store.profiles) { profile in
                    profileSection(profile)
                }
            }

            if store.canUndoLastApply {
                Section {
                    Button(text.undo) {
                        errorText = store.restoreLastApply() ? nil : text.failed
                        refresh()
                    }
                }
            }

            if let errorText {
                Section {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: refresh)
        .alert(
            pendingApply.map { "\(text.apply): \($0.name)" } ?? text.apply,
            isPresented: Binding(get: { pendingApply != nil },
                                 set: { if !$0 { pendingApply = nil } })
        ) {
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingApply = nil }
            Button(text.apply) {
                if let profile = pendingApply {
                    errorText = nil
                    if !store.apply(profile) {
                        errorText = text.failed
                    }
                    refresh()
                }
                pendingApply = nil
            }
        } message: {
            if let profile = pendingApply {
                Text(applyPreviewMessage(for: profile))
            }
        }
        .confirmationDialog(
            pendingDelete?.name ?? l10n.s.actionRemove,
            isPresented: Binding(get: { pendingDelete != nil },
                                 set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button(l10n.s.actionRemove, role: .destructive) {
                if let profile = pendingDelete { store.delete(profile.id) }
                pendingDelete = nil
            }
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingDelete = nil }
        }
    }

    private func profileSection(_ profile: MacSettingsProfile) -> some View {
        Section {
            DisclosureGroup {
                ForEach(MacSetting.allCases) { setting in
                    if let value = profile.values[setting.rawValue] {
                        LabeledContent {
                            Text(displayValue(value))
                        } label: {
                            Label(displayName(for: setting), systemImage: symbol(for: setting))
                        }
                        .font(.caption2)
                        .help("\(setting.domain) · \(setting.key)")
                    }
                }
            } label: {
                HStack {
                    Text(profile.name)
                    Spacer()
                    Button(text.apply) {
                        refresh()
                        pendingApply = profile
                    }
                    Button(role: .destructive) {
                        pendingDelete = profile
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .help(l10n.s.actionRemove)
                    .accessibilityLabel("\(l10n.s.actionRemove): \(profile.name)")
                }
            }
        }
    }

    private func refresh() {
        current = store.readCurrent()
    }

    private func displayValue(_ value: MacSettingValue?) -> String {
        guard let value else { return "—" }
        switch value {
        case .bool(let flag):
            return MacSettingsStrings.boolLabel(flag, language: l10n.language)
        case .number(let number):
            return String(number)
        case .text(let raw):
            return raw
        }
    }

    private func applyPreviewMessage(for profile: MacSettingsProfile) -> String {
        let changed = MacSetting.allCases.filter { setting in
            guard let wanted = profile.values[setting.rawValue] else { return false }
            return current[setting.rawValue] != wanted
        }
        guard !changed.isEmpty else {
            return text.caption
        }
        let lines = changed.map { setting in
            let from = displayValue(current[setting.rawValue])
            let to = displayValue(profile.values[setting.rawValue])
            return "• \(displayName(for: setting)): \(from) → \(to)"
        }
        let components = MacSettingsSupport.components(for: changed)
        var summary = lines.joined(separator: "\n")
        if !components.isEmpty {
            let names = [
                components.contains(.dock) ? "Dock" : nil,
                components.contains(.finder) ? "Finder" : nil
            ].compactMap { $0 }.joined(separator: ", ")
            summary += "\n\n↻ \(names)"
        }
        return summary
    }

    private func symbol(for setting: MacSetting) -> String {
        switch setting {
        case .dockAutoHide: return "dock.arrow.down.rectangle"
        case .dockOrientation: return "dock.rectangle"
        case .dockMinimizeEffect: return "rectangle.compress.vertical"
        case .finderShowHidden: return "eye"
        case .finderShowExtensions: return "doc.badge.ellipsis"
        case .finderShowPathBar: return "folder"
        case .keyboardRepeatRate: return "keyboard"
        case .keyboardRepeatDelay: return "timer"
        case .screenshotLocation: return "folder.badge.gearshape"
        case .screenshotFormat: return "photo"
        }
    }

    private func displayName(for setting: MacSetting) -> String {
        MacSettingsStrings.settingName(for: setting, language: l10n.language)
    }
}
