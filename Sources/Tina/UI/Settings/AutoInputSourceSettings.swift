// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Compact automatic input source page: main switch, collapsible switch
/// indicator HUD settings, global defaults, per-app rules, exclusions, and
/// rules import/export.
struct AutoInputSourceSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var service = AutoInputSourceService.shared
    @ObservedObject private var secureInput = SecureInputMonitor.shared

    @AppStorage(DefaultsKey.autoInputSourceEnabled) private var enabled = false
    @AppStorage(DefaultsKey.autoInputSourceIndicatorEnabled) private var indicatorEnabled = false
    @AppStorage(DefaultsKey.autoInputSourceIndicatorOnlyOnChange) private var indicatorOnlyOnChange = true
    @AppStorage(DefaultsKey.autoInputSourceIndicatorPreferCaret) private var indicatorPreferCaret = true
    @AppStorage(DefaultsKey.autoInputSourceIndicatorCaretOnly) private var indicatorCaretOnly = false
    @AppStorage(DefaultsKey.autoInputSourceIndicatorDuration) private var indicatorDuration =
        AutoInputSourceIndicatorDuration.one.rawValue
    @AppStorage(DefaultsKey.autoInputSourceIndicatorCaretPlacement) private var indicatorCaretPlacement =
        AutoInputSourceCaretPlacement.above.rawValue
    @AppStorage(DefaultsKey.autoInputSourceIndicatorWindowPosition) private var indicatorWindowPosition =
        AutoInputSourceWindowPosition.screen.rawValue
    @AppStorage(DefaultsKey.autoInputSourceIndicatorStyle) private var indicatorStyle =
        AutoInputSourceIndicatorStyle.iconAndText.rawValue
    @AppStorage(DefaultsKey.autoInputSourceIndicatorSize) private var indicatorSize =
        AutoInputSourceIndicatorSize.normal.rawValue

    @State private var showingRulePicker = false
    @State private var showingExclusionPicker = false
    @State private var pendingImport: AutoInputSourceConfiguration?
    @State private var fileMessage: String?
    @State private var fileMessageIsError = false

    private var strings: AutoInputSourceStrings { FeatureStrings.autoInputSource(l10n.language) }

    var body: some View {
        Form {
            Section {
                Toggle(strings.enabledLabel, isOn: $enabled)
            }

            if (enabled || indicatorEnabled), secureInput.holder != .off {
                Section { SecureInputRow() }
            }

            indicatorSection

            Section(strings.globalTitle) {
                behaviorRow(strings.firstActivationLabel,
                            behavior: service.configuration.global.firstActivation,
                            allowFollowGlobal: false) { behavior in
                    service.updateGlobal(firstActivation: true, behavior: behavior)
                }
                behaviorRow(strings.reactivationLabel,
                            behavior: service.configuration.global.reactivation,
                            allowFollowGlobal: false) { behavior in
                    service.updateGlobal(firstActivation: false, behavior: behavior)
                }
            }
            .disabled(!enabled)

            Section {
                if service.configuration.rules.isEmpty {
                    Text(strings.noRules)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(service.configuration.rules) { rule in
                        ruleRow(rule)
                    }
                }
            } header: {
                sectionHeader(strings.rulesTitle, buttonTitle: strings.addApp) {
                    showingRulePicker = true
                }
            }
            .disabled(!enabled)

            Section {
                if service.configuration.excludedBundleIDs.isEmpty {
                    Text(strings.noExclusions)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(service.configuration.excludedBundleIDs, id: \.self) { bundleID in
                        HStack(spacing: 8) {
                            Image(nsImage: InstalledApps.icon(for: bundleID))
                                .resizable().frame(width: 18, height: 18)
                            Text(InstalledApps.name(for: bundleID)).lineLimit(1)
                            Spacer()
                            Button {
                                service.removeExclusion(bundleID: bundleID)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(strings.removeApp)
                        }
                    }
                }
            } header: {
                sectionHeader(strings.neverSwitchTitle, buttonTitle: strings.addApp) {
                    showingExclusionPicker = true
                }
            }
            .disabled(!enabled)

            Section {
                LabeledContent(strings.fileTitle) {
                    HStack(spacing: 8) {
                        Button(strings.exportJSON, action: exportRules)
                        Button(strings.importJSON, action: chooseRulesToImport)
                    }
                    .controlSize(.small)
                }
                if let fileMessage {
                    Text(fileMessage)
                        .font(.caption)
                        .foregroundStyle(fileMessageIsError ? Color.orange : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .formStyle(.grouped)
        .observesSecureInput(isActive: enabled || indicatorEnabled)
        .onAppear { service.reload() }
        .onChange(of: enabled) { _, _ in service.syncWithPreferences() }
        .onChange(of: indicatorEnabled) { _, on in
            service.syncWithPreferences()
            if on { service.previewIndicator() }
        }
        .onChange(of: indicatorDuration) { _, _ in service.previewIndicator() }
        .onChange(of: indicatorWindowPosition) { _, _ in service.previewIndicator() }
        .onChange(of: indicatorStyle) { _, _ in service.previewIndicator() }
        .onChange(of: indicatorSize) { _, _ in service.previewIndicator() }
        .sheet(isPresented: $showingRulePicker) {
            AppPickerView(canBrowseApplications: true) {
                showingRulePicker = false
            } onSelect: { url in
                showingRulePicker = false
                guard let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
                service.addRule(bundleID: bundleID, appName: InstalledApps.name(for: bundleID))
            } onSelectApp: { app in
                showingRulePicker = false
                guard let bundleID = app.bundleID else { return }
                service.addRule(bundleID: bundleID, appName: app.name)
            } loadApps: {
                InstalledApps.installedBundleApplications(
                    excluding: Set(service.configuration.rules.map(\.bundleID)),
                    includeRunningApplications: true)
            }
        }
        .sheet(isPresented: $showingExclusionPicker) {
            AppPickerView(canBrowseApplications: true) {
                showingExclusionPicker = false
            } onSelect: { url in
                showingExclusionPicker = false
                guard let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
                service.addExclusion(bundleID: bundleID)
            } onSelectApp: { app in
                showingExclusionPicker = false
                guard let bundleID = app.bundleID else { return }
                service.addExclusion(bundleID: bundleID)
            } loadApps: {
                InstalledApps.installedBundleApplications(
                    excluding: Set(service.configuration.excludedBundleIDs),
                    includeRunningApplications: true)
            }
        }
        .alert(strings.importConfirmTitle,
               isPresented: Binding(get: { pendingImport != nil },
                                    set: { if !$0 { pendingImport = nil } })) {
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingImport = nil }
            Button(strings.importConfirmAction) {
                if let pendingImport {
                    service.replaceConfiguration(with: pendingImport)
                    fileMessage = String(format: strings.importSuccessFormat,
                                         pendingImport.rules.count)
                    fileMessageIsError = false
                }
                pendingImport = nil
            }
        } message: {
            Text(strings.importConfirmMessage)
        }
    }

    // MARK: - Indicator Section

    private var indicatorSection: some View {
        Section(strings.indicatorTitle) {
            Toggle(strings.indicatorEnabled, isOn: $indicatorEnabled)

            if indicatorEnabled {
                Toggle(strings.indicatorOnlyOnChange, isOn: $indicatorOnlyOnChange)
                Toggle(strings.indicatorPreferCaret, isOn: $indicatorPreferCaret)
                Toggle(strings.indicatorCaretOnly, isOn: $indicatorCaretOnly)

                if (indicatorPreferCaret || indicatorCaretOnly) && !permissions.accessibility {
                    HStack(spacing: 8) {
                        Image(systemName: "hand.raised")
                            .foregroundStyle(.orange)
                        Text(strings.indicatorAccessibilityNeeded)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button(l10n.s.uninstallerFDAGrant) {
                            permissions.requestAccessibility()
                            permissions.openAccessibilitySettings()
                        }
                        .controlSize(.small)
                    }
                }

                Picker(strings.indicatorDuration, selection: $indicatorDuration) {
                    ForEach(AutoInputSourceIndicatorDuration.allCases) { option in
                        Text(String(format: strings.indicatorDurationFormat, option.rawValue))
                            .tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker(strings.indicatorCaretPlacement, selection: $indicatorCaretPlacement) {
                    Text(strings.indicatorCaretAbove).tag(AutoInputSourceCaretPlacement.above.rawValue)
                    Text(strings.indicatorCaretBelow).tag(AutoInputSourceCaretPlacement.below.rawValue)
                    Text(strings.indicatorCaretRight).tag(AutoInputSourceCaretPlacement.right.rawValue)
                }
                .pickerStyle(.segmented)
                .disabled(!indicatorPreferCaret && !indicatorCaretOnly)

                Picker(strings.indicatorWindowPosition, selection: $indicatorWindowPosition) {
                    Text(strings.indicatorPositionScreen).tag(AutoInputSourceWindowPosition.screen.rawValue)
                    Text(strings.indicatorPositionMouse).tag(AutoInputSourceWindowPosition.mouse.rawValue)
                }
                .pickerStyle(.segmented)
                .disabled(indicatorCaretOnly)

                Picker(strings.indicatorStyle, selection: $indicatorStyle) {
                    Text(strings.indicatorStyleIconAndText).tag(AutoInputSourceIndicatorStyle.iconAndText.rawValue)
                    Text(strings.indicatorStyleIconOnly).tag(AutoInputSourceIndicatorStyle.iconOnly.rawValue)
                    Text(strings.indicatorStyleTextOnly).tag(AutoInputSourceIndicatorStyle.textOnly.rawValue)
                }
                .pickerStyle(.segmented)

                Picker(strings.indicatorSize, selection: $indicatorSize) {
                    Text(strings.indicatorSizeNormal).tag(AutoInputSourceIndicatorSize.normal.rawValue)
                    Text(strings.indicatorSizeMedium).tag(AutoInputSourceIndicatorSize.medium.rawValue)
                    Text(strings.indicatorSizeLarge).tag(AutoInputSourceIndicatorSize.large.rawValue)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    // MARK: - Rows

    private func sectionHeader(_ title: String, buttonTitle: String,
                               action: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button(action: action) {
                Label(buttonTitle, systemImage: "plus")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
        }
    }

    private func ruleRow(_ rule: AutoInputSourceRule) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: InstalledApps.icon(for: rule.bundleID))
                    .resizable().frame(width: 18, height: 18)
                Text(InstalledApps.name(for: rule.bundleID)).lineLimit(1)
                if InstalledApps.url(for: rule.bundleID) == nil {
                    Text(strings.ruleMissingApp)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 8)
                Button {
                    service.removeRule(bundleID: rule.bundleID)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.removeApp)
            }
            behaviorRow(strings.firstActivationLabel,
                        behavior: rule.timings.firstActivation,
                        allowFollowGlobal: true) { behavior in
                service.updateRule(bundleID: rule.bundleID, firstActivation: true,
                                   behavior: behavior)
            }
            behaviorRow(strings.reactivationLabel,
                        behavior: rule.timings.reactivation,
                        allowFollowGlobal: true) { behavior in
                service.updateRule(bundleID: rule.bundleID, firstActivation: false,
                                   behavior: behavior)
            }
        }
        .padding(.vertical, 1)
    }

    private func behaviorRow(_ title: String,
                             behavior: AutoInputSourceBehavior,
                             allowFollowGlobal: Bool,
                             onChange: @escaping (AutoInputSourceBehavior) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            BehaviorMenu(behavior: behavior,
                         allowFollowGlobal: allowFollowGlobal,
                         sources: service.sources,
                         strings: strings,
                         onChange: onChange)
        }
    }

    // MARK: - Rules file

    private func exportRules() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "tina-auto-input-source.json"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try service.exportData().write(to: url, options: .atomic)
            fileMessage = "\(strings.exportJSON): \(url.lastPathComponent)"
            fileMessageIsError = false
            QuickToolHUD.show(icon: "checkmark.circle.fill", message: url.lastPathComponent)
        } catch {
            fileMessage = strings.exportFailed
            fileMessageIsError = true
        }
    }

    private func chooseRulesToImport() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            fileMessage = strings.importUnreadable
            fileMessageIsError = true
            return
        }
        switch AutoInputSourceSupport.importConfiguration(from: data) {
        case .success(let configuration):
            pendingImport = configuration
        case .failure(let failure):
            fileMessage = message(for: failure)
            fileMessageIsError = true
        }
    }

    private func message(for failure: AutoInputSourceSupport.ImportFailure) -> String {
        switch failure {
        case .unreadable: return strings.importUnreadable
        case .unsupportedFormat: return strings.importUnsupported
        case .newerVersion: return strings.importNewer
        }
    }
}

/// The behavior picker shared by the global default and every app rule. Input
/// sources come last under a divider, because a source name is a different
/// kind of answer from the three policies above it.
private struct BehaviorMenu: View {
    let behavior: AutoInputSourceBehavior
    let allowFollowGlobal: Bool
    let sources: [AutoInputSourceOption]
    let strings: AutoInputSourceStrings
    let onChange: (AutoInputSourceBehavior) -> Void

    var body: some View {
        Menu {
            if allowFollowGlobal {
                Button(strings.behaviorFollowGlobal) {
                    onChange(.followGlobal)
                }
                Divider()
            }
            Button(strings.behaviorRememberLast) { onChange(.rememberLast) }
            Button(strings.behaviorNoSwitch) { onChange(.noSwitch) }
            if !sources.isEmpty {
                Divider()
                ForEach(sources) { source in
                    Button {
                        onChange(.fixed(source.id))
                    } label: {
                        if behavior.fixedSourceID == source.id {
                            Label(source.name, systemImage: "checkmark")
                        } else {
                            Text(source.name)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(displayName)
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help(strings.chooseFixedSource)
    }

    private var displayName: String {
        switch behavior.kind {
        case .followGlobal:
            return strings.behaviorFollowGlobal
        case .rememberLast:
            return strings.behaviorRememberLast
        case .noSwitch:
            return strings.behaviorNoSwitch
        case .fixed:
            guard let id = behavior.fixedSourceID else { return strings.sourceFallback }
            return sources.first { $0.id == id }?.name ?? strings.sourceFallback
        }
    }
}
