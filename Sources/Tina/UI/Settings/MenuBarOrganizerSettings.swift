// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct MenuBarOrganizerSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var organizer = MenuBarOrganizer.shared
    @ObservedObject private var audit = ShortcutRegistrationAudit.shared
    @AppStorage(DefaultsKey.menuBarOrganizerEnabled) private var enabled = false
    @AppStorage(DefaultsKey.menuBarOrganizerFloatingBar) private var floatingBar = false
    @AppStorage(DefaultsKey.menuBarOrganizerShortcutEnabled) private var shortcutEnabled = false

    private let role = GlobalShortcutRole.menuBarOrganizer
    private var text: MenuBarOrganizerStrings { MenuBarOrganizerStrings(l10n.language) }

    var body: some View {
        SettingsCard {
            SettingsRow(symbol: "menubar.arrow.up.rectangle", title: text.title,
                        caption: caption) {
                Toggle(text.title, isOn: $enabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(!enabled && !MenuBarOrganizerLayout.supportsNativeLayout)
            }
            if let issue = organizer.issue {
                Label(message(for: issue), systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if enabled, organizer.isEnabled {
                HStack {
                    Button(text.showAll) { organizer.showAll(reason: "user_settings_show_all") }
                        .disabled(organizer.mode == .all)
                    if organizer.mode == .normalHidden {
                        Button(text.showHidden) { organizer.toggleHidden(reason: "user_settings_toggle") }
                    } else {
                        Button(text.hideBoth) { organizer.hideBoth(reason: "user_settings_hide_both") }
                    }
                }
                Divider()
                MenuBarOrganizerLayoutEditor()
                Divider()
                MenuBarOrganizerControlIconRow()
                Divider()
                SettingsRow(symbol: "rectangle.topthird.inset.filled", title: text.floatingBar,
                            caption: text.floatingBarHint) {
                    Toggle(text.floatingBar, isOn: $floatingBar)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                if floatingBar {
                    PermissionRow(kind: .accessibility)
                    PermissionRow(kind: .screenRecording)
                }
                Divider()
                Toggle(text.shortcut, isOn: $shortcutEnabled)
                ShortcutPreferenceRow(role: role, isEnabled: shortcutEnabled, label: text.shortcut,
                                      registrationFailed: audit.isFailed(role.storageKey),
                                      additionalConflict: { shortcut in
                    guard AppFeature.windowLayout.isAvailable else { return nil }
                    return WindowLayoutService.shared.shortcutConflictTitle(shortcut, excluding: nil)
                }) {
                    organizer.syncWithPreferences()
                }
            } else if !organizer.savedLayout.isEmpty {
                Label(String(format: text.layoutSavedCountFormat, organizer.savedLayout.totalItemCount),
                      systemImage: "tray.full")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, settingsRowTextInset)
            }
        }
    }

    private var caption: String? {
        if !MenuBarOrganizerLayout.supportsNativeLayout { return text.unsupportedSystem }
        return enabled ? text.instructions : nil
    }

    private func message(for issue: MenuBarOrganizerIssue) -> String {
        switch issue {
        case .checkSystemAllowance: return text.checkSystemAllowance
        case .placement: return text.placement
        }
    }
}

/// Lets the user choose the organizer's own toggle icon (arrows, ellipsis, dot,
/// or any SF Symbol by name) using the same gallery + popover pattern as Tina's
/// menu bar icon picker.
private struct MenuBarOrganizerControlIconRow: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.menuBarOrganizerControlIcon) private var savedIcon = ""
    @State private var typingName = false

    private static let presets = MenuBarOrganizerControlIcon.allCases.filter {
        NSImage(systemSymbolName: $0.symbolName(collapsed: true), accessibilityDescription: nil) != nil
    }

    private var text: MenuBarOrganizerStrings { MenuBarOrganizerStrings(l10n.language) }

    var body: some View {
        let selectedPreset = MenuBarOrganizerControlIcon.preset(for: savedIcon)
        let customName = MenuBarOrganizerControlIcon.customSymbolName(for: savedIcon)
        VStack(alignment: .leading, spacing: 10) {
            SettingsRow(symbol: "chevron.left.2", title: text.controlIconTitle,
                        caption: text.controlIconCaption) {
                EmptyView()
            }
            FlowLayoutLite(spacing: 6) {
                ForEach(Self.presets) { preset in
                    cell(selected: selectedPreset == preset) {
                        savedIcon = preset.rawValue
                    } label: {
                        presetImage(for: preset)
                    }
                    .help(preset == .chevron ? text.controlIconReset : preset.symbolName(collapsed: true))
                    .accessibilityLabel(preset == .chevron ? text.controlIconReset : preset.symbolName(collapsed: true))
                }
                cell(selected: !customName.isEmpty) {
                    typingName = true
                } label: {
                    let drawable = !customName.isEmpty
                        && NSImage(systemSymbolName: customName, accessibilityDescription: nil) != nil
                    Image(systemName: drawable ? customName : "plus")
                }
                .help(customName.isEmpty ? text.controlIconOther : customName)
                .accessibilityLabel(text.controlIconOther)
                .popover(isPresented: $typingName, arrowEdge: .bottom) {
                    MenuBarOrganizerControlIconNameField()
                }
            }
            .padding(.leading, settingsRowTextInset)
        }
    }

    @ViewBuilder
    private func presetImage(for preset: MenuBarOrganizerControlIcon) -> some View {
        let symbol = preset.symbolName(collapsed: true)
        switch preset {
        case .dot:
            Image(systemName: symbol)
                .font(.system(size: 7, weight: .bold))
        case .diamond:
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
        default:
            Image(systemName: symbol)
        }
    }

    private func cell<Label: View>(selected: Bool, action: @escaping () -> Void,
                                   @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label()
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 34, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(selected ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor.opacity(0.75) : Color.secondary.opacity(0.13),
                                      lineWidth: selected ? 1.2 : 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct MenuBarOrganizerControlIconNameField: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DefaultsKey.menuBarOrganizerControlIcon) private var savedIcon = ""
    @State private var draft = ""
    @State private var openingValue = ""
    @FocusState private var focused: Bool

    private var text: MenuBarOrganizerStrings { MenuBarOrganizerStrings(l10n.language) }
    private var generalText: GeneralSettingsStrings { FeatureStrings.generalSettings(l10n.language) }

    var body: some View {
        let name = MenuBarOrganizerControlIcon.sanitized(draft)
        let isPreset = MenuBarOrganizerControlIcon.preset(for: name) != nil
        let validSymbol = isPreset || NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        VStack(alignment: .leading, spacing: 8) {
            Text(text.controlIconOther)
                .font(.headline)
            HStack(spacing: 6) {
                TextField(text.controlIconOther, text: $draft, prompt: Text(verbatim: "ellipsis"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .onSubmit { dismiss() }
                Button {
                    draft = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(text.controlIconReset)
                .accessibilityLabel(text.controlIconReset)
                .opacity(draft.isEmpty ? 0 : 1)
                .disabled(draft.isEmpty)
                .accessibilityHidden(draft.isEmpty)
            }
            Text(text.controlIconOtherCaption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !name.isEmpty, !validSymbol {
                Text(generalText.menuBarIconUnknown)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 280)
        .onAppear {
            openingValue = MenuBarOrganizerControlIcon.sanitized(savedIcon)
            draft = MenuBarOrganizerControlIcon.customSymbolName(for: openingValue)
            DispatchQueue.main.async { focused = true }
        }
        .onChange(of: draft) { _, newValue in
            let sanitized = MenuBarOrganizerControlIcon.sanitized(newValue)
            let kept: String
            if sanitized.isEmpty {
                kept = ""
            } else if MenuBarOrganizerControlIcon.preset(for: sanitized) != nil
                        || NSImage(systemSymbolName: sanitized, accessibilityDescription: nil) != nil {
                kept = sanitized
            } else {
                kept = openingValue
            }
            if kept != savedIcon { savedIcon = kept }
        }
    }
}
