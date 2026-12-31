// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Combine
import SwiftUI

/// Reactive persistence wrapper for pinned Settings destinations (`DefaultsKey.settingsPinnedItems`).
final class SettingsPinStore: ObservableObject {
    static let shared = SettingsPinStore()

    @Published private(set) var rawPins: [String]
    @Published private(set) var limitNoticeShown = false
    private var noticeTask: DispatchWorkItem?
    private var observer: AnyCancellable?

    private init() {
        rawPins = SettingsPinSupport.sanitized(
            UserDefaults.standard.stringArray(forKey: DefaultsKey.settingsPinnedItems) ?? []
        )
        observer = NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reload()
            }
    }

    func reload() {
        let updated = SettingsPinSupport.sanitized(
            UserDefaults.standard.stringArray(forKey: DefaultsKey.settingsPinnedItems) ?? []
        )
        if updated != rawPins {
            rawPins = updated
        }
    }

    func isPinned(_ pin: SettingsPin) -> Bool {
        rawPins.contains(pin.storageValue)
    }

    func toggle(_ pin: SettingsPin) {
        let outcome = SettingsPinSupport.toggle(pin, in: rawPins)
        if outcome.limitReached {
            showLimitNotice()
            return
        }
        save(outcome.pins)
    }

    func move(fromOffsets: IndexSet, toOffset: Int) {
        save(SettingsPinSupport.move(fromOffsets: fromOffsets, toOffset: toOffset, in: rawPins))
    }

    func moveVisible(fromOffsets: IndexSet, toOffset: Int, visibleValues: [String]) {
        save(SettingsPinSupport.moveVisible(fromOffsets: fromOffsets,
                                            toOffset: toOffset,
                                            visibleValues: visibleValues,
                                            in: rawPins))
    }

    func moveVisible(_ pin: SettingsPin, by delta: Int, visibleValues: [String]) {
        save(SettingsPinSupport.moveVisible(pin, by: delta, visibleValues: visibleValues, in: rawPins))
    }

    private func save(_ pins: [String]) {
        rawPins = pins
        UserDefaults.standard.set(pins, forKey: DefaultsKey.settingsPinnedItems)
    }

    private func showLimitNotice() {
        noticeTask?.cancel()
        limitNoticeShown = true
        let task = DispatchWorkItem { [weak self] in
            self?.limitNoticeShown = false
        }
        noticeTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: task)
    }
}

private func isFeatureEngaged(_ feature: AppFeature) -> Bool {
    guard feature.isAvailable else { return false }
    let keys = feature.enabledKeys
    if keys.isEmpty { return true }
    return keys.contains { UserDefaults.standard.bool(forKey: $0) }
}

private func isAnyFeatureEngaged(_ features: [AppFeature]) -> Bool {
    features.filter(\.isAvailable).contains(where: isFeatureEngaged)
}

// MARK: - Workspace Hub (16 Management Tools)

struct WorkspaceSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @ObservedObject private var pins = SettingsPinStore.shared

    private var nav: SettingsNavigationStrings { SettingsNavigationStrings.localized(l10n.language) }
    private var hub: FeatureHubStrings { FeatureStrings.hub(l10n.language) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(nav.workspaceTitle).font(.title2.bold())
                    Text(nav.workspaceDescription)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if pins.limitNoticeShown {
                    limitBanner
                }

                ForEach(SettingsWorkspaceCatalog.Category.allCases) { category in
                    let members = SettingsWorkspaceCatalog.availableFeatures(
                        in: category, isAvailable: { features.isAvailable($0) })
                    if !members.isEmpty {
                        SettingsCard {
                            Text(categoryTitle(category)).font(.headline)
                            VStack(spacing: 0) {
                                ForEach(members, id: \.self) { feature in
                                    let pin = SettingsPinSupport.pin(for: feature.settingsDestination)
                                    let pinned = pin.map { pins.isPinned($0) } ?? false
                                    SettingsDomainLinkRow(
                                        symbol: feature.symbolName,
                                        title: feature.hubTitle(l10n.s, hub: hub),
                                        badge: feature.isBeta ? l10n.s.betaBadge : nil,
                                        caption: feature.hubDescription(hub),
                                        pin: pin,
                                        isPinned: pinned,
                                        pinHelp: pinned ? nav.unpinAction : nav.pinAction,
                                        onTogglePin: {
                                            if let pin { pins.toggle(pin) }
                                        }
                                    ) {
                                        SettingsRouter.shared.request(feature.settingsDestination,
                                                                      sidebarFeature: feature)
                                    }
                                    if feature != members.last {
                                        Divider().padding(.leading, 46)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .padding(22)
        }
    }

    private var limitBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "pin.fill")
                .foregroundStyle(Color.accentColor)
            Text(nav.pinLimitReached)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color.accentColor.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func categoryTitle(_ category: SettingsWorkspaceCatalog.Category) -> String {
        switch category {
        case .devOps: return nav.workspaceDevOps
        case .contentAutomation: return nav.workspaceContent
        case .maintenance: return nav.workspaceMaintenance
        }
    }
}

// MARK: - Sound Domain Page

struct SoundDomainSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @State private var defaultsTick = 0

    private var nav: SettingsNavigationStrings { SettingsNavigationStrings.localized(l10n.language) }
    private var hub: FeatureHubStrings { FeatureStrings.hub(l10n.language) }

    private var installedFeatures: [AppFeature] {
        SettingsDomainCatalog.soundFeatures.filter { features.isAvailable($0) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(hub.groupSound).font(.title2.bold())
                        Text(nav.soundDomainDescription)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if installedFeatures.count >= 2 {
                        let _ = defaultsTick
                        SettingsLegendCard(items: installedFeatures.map { feature in
                            SettingsLegendItem(
                                id: feature.rawValue,
                                title: feature.hubTitle(l10n.s, hub: hub),
                                isOn: isFeatureEngaged(feature)
                            ) {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    proxy.scrollTo(feature, anchor: .top)
                                }
                                if feature != .micMute {
                                    SettingsRouter.shared.request(feature.settingsDestination,
                                                                  sidebarFeature: feature)
                                }
                            }
                        })
                    }

                    if features.isAvailable(.mixer) {
                        MixerSection(settingsMode: true)
                            .settingsSectionAnchor(.mixer, cornerRadius: 16)
                            .id(AppFeature.mixer)
                    }
                    if features.isAvailable(.soundOutputSwitcher) {
                        SettingsCard(title: l10n.s.soundOutputSwitcherTitle) {
                            SoundOutputSwitcherControls()
                        }
                        .settingsSectionAnchor(.soundOutputSwitcher, cornerRadius: 16)
                        .id(AppFeature.soundOutputSwitcher)
                    }
                    if features.isAvailable(.audioPriority) {
                        SettingsCard(title: l10n.s.audioPrioritySection) {
                            AudioPriorityDisclosure(initiallyExpanded: true, showsHeader: false)
                        }
                        .settingsSectionAnchor(.audioPriority, cornerRadius: 16)
                        .id(AppFeature.audioPriority)
                    }
                    if features.isAvailable(.micMute) {
                        SoundMicMuteCard()
                            .id(AppFeature.micMute)
                    }
                    if features.isAvailable(.musicBlock) {
                        MusicBlockingSettings()
                            .settingsSectionAnchor(.musicBlocking, cornerRadius: 16)
                            .id(AppFeature.musicBlock)
                    }
                    if features.isAvailable(.captions) {
                        CaptionSettingsCard()
                            .settingsSectionAnchor(.captions, cornerRadius: 16)
                            .id(AppFeature.captions)
                    }
                    if features.isAvailable(.typingSounds) {
                        TypingSoundsSettings()
                            .settingsSectionAnchor(.typingSounds, cornerRadius: 16)
                            .id(AppFeature.typingSounds)
                    }
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .padding(22)
            }
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
                .receive(on: RunLoop.main)) { _ in
                defaultsTick &+= 1
            }
        }
    }
}

private struct SoundMicMuteCard: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var micMute = MicMuteService.shared
    @AppStorage(DefaultsKey.micMuteShortcutEnabled) private var shortcutEnabled = false
    @AppStorage(DefaultsKey.micMuteFollowCallApps) private var followCallApps = false
    @AppStorage(DefaultsKey.micMuteMenuBarIndicator) private var menuBarIndicator = false

    var body: some View {
        SettingsCard(title: l10n.s.micMuteName) {
            SettingsRow(symbol: "mic.slash", title: l10n.s.quickToolShortcutToggle,
                        caption: l10n.s.micMuteCaption) {
                Toggle(l10n.s.quickToolShortcutToggle, isOn: $shortcutEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .onChange(of: shortcutEnabled) { _, _ in
                        micMute.syncWithPreferences()
                    }
            }
            ShortcutPreferenceRow(role: .micMute, isEnabled: shortcutEnabled) {
                micMute.syncWithPreferences()
            }
            .padding(.leading, settingsRowTextInset)
            Divider()
            SettingsRow(symbol: "phone.connection", title: l10n.s.micMuteFollowCallAppsToggle,
                        caption: l10n.s.micMuteFollowCallAppsCaption) {
                Toggle(l10n.s.micMuteFollowCallAppsToggle, isOn: $followCallApps)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .onChange(of: followCallApps) { _, _ in
                        micMute.syncWithPreferences()
                    }
            }
            Divider()
            SettingsRow(symbol: "menubar.rectangle", title: l10n.s.micMuteMenuBarToggle,
                        caption: l10n.s.micMuteMenuBarCaption) {
                Toggle(l10n.s.micMuteMenuBarToggle, isOn: $menuBarIndicator)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }
    }
}

// MARK: - Multi-Page Domain Hubs (Smart zero-hop when only 1 sub-page installed)

private struct DomainSubPageEntry: Identifiable {
    let page: SettingsPage
    let symbol: String
    let title: String
    let caption: String
    let features: [AppFeature]
    var id: SettingsPage { page }
}

private struct DomainHubListView: View {
    let title: String
    let description: String
    let entries: [DomainSubPageEntry]
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var pins = SettingsPinStore.shared
    @State private var defaultsTick = 0

    private var nav: SettingsNavigationStrings { SettingsNavigationStrings.localized(l10n.language) }

    var body: some View {
        let _ = defaultsTick
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title2.bold())
                    Text(description)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                SettingsCard {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            let engaged = isAnyFeatureEngaged(entry.features)
                            let pin = SettingsPinSupport.pin(for: FeatureSettingsDestination(entry.page))
                            let pinned = pin.map { pins.isPinned($0) } ?? false
                            SettingsDomainLinkRow(
                                symbol: entry.symbol,
                                title: entry.title,
                                caption: entry.caption,
                                statusLabel: engaged ? nav.statusEnabled : nav.statusOff,
                                statusActive: engaged,
                                pin: pin,
                                isPinned: pinned,
                                pinHelp: pinned ? nav.unpinAction : nav.pinAction,
                                onTogglePin: {
                                    if let pin { pins.toggle(pin) }
                                }
                            ) {
                                SettingsRouter.shared.request(FeatureSettingsDestination(entry.page))
                            }
                            if entry.id != entries.last?.id {
                                Divider().padding(.leading, 46)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .padding(22)
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)) { _ in
            defaultsTick &+= 1
        }
    }
}

struct KeyboardDomainSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared
    @AppStorage(DefaultsKey.superKeySource) private var superKeySourceRaw =
        SuperKeySource.capsLock.rawValue

    private var nav: SettingsNavigationStrings { SettingsNavigationStrings.localized(l10n.language) }
    private var hub: FeatureHubStrings { FeatureStrings.hub(l10n.language) }

    private var entries: [DomainSubPageEntry] {
        let superIcon = SuperKeySource.sanitized(superKeySourceRaw).systemImage
        let all: [DomainSubPageEntry] = [
            DomainSubPageEntry(page: .superKey, symbol: superIcon,
                               title: FeatureStrings.superKey(l10n.language).pageTitle,
                               caption: AppFeature.superKey.hubDescription(hub),
                               features: [.superKey]),
            DomainSubPageEntry(page: .keyDebounce, symbol: "keyboard",
                               title: l10n.s.keyDebounceName,
                               caption: AppFeature.keyboardDebounce.hubDescription(hub),
                               features: [.keyboardDebounce]),
            DomainSubPageEntry(page: .layoutFix, symbol: "character.cursor.ibeam",
                               title: FeatureStrings.layoutFix(l10n.language).pageTitle,
                               caption: AppFeature.layoutFix.hubDescription(hub),
                               features: [.layoutFix]),
            DomainSubPageEntry(page: .autoInputSource, symbol: AppFeature.autoInputSource.symbolName,
                               title: FeatureStrings.autoInputSource(l10n.language).title,
                               caption: AppFeature.autoInputSource.hubDescription(hub),
                               features: [.autoInputSource]),
            DomainSubPageEntry(page: .quitProtection, symbol: "shield.lefthalf.filled",
                               title: FeatureStrings.quitProtection(l10n.language).name,
                               caption: AppFeature.quitWindowProtection.hubDescription(hub),
                               features: [.quitWindowProtection]),
        ]
        return all.filter { $0.features.contains(where: { features.isAvailable($0) }) }
    }

    var body: some View {
        let visible = entries
        if visible.count == 1 {
            singlePage(visible[0].page)
        } else {
            DomainHubListView(title: nav.keyboardDomainTitle,
                              description: nav.keyboardDomainDescription,
                              entries: visible)
        }
    }

    @ViewBuilder
    private func singlePage(_ page: SettingsPage) -> some View {
        switch page {
        case .superKey: SuperKeySettings()
        case .keyDebounce: KeyboardDebounceSettings()
        case .layoutFix: LayoutFixSettings()
        case .autoInputSource: AutoInputSourceSettings()
        case .quitProtection: QuitProtectionSettings()
        default: EmptyView()
        }
    }
}

struct WindowsDockDomainSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared

    private var nav: SettingsNavigationStrings { SettingsNavigationStrings.localized(l10n.language) }
    private var hub: FeatureHubStrings { FeatureStrings.hub(l10n.language) }

    private var entries: [DomainSubPageEntry] {
        let dockFeatures: [AppFeature] = [.dockPreview, .dockClick, .spacesOrder]
        let dockCaption = dockFeatures.filter { features.isAvailable($0) }
            .map { $0.hubTitle(l10n.s, hub: hub) }.joined(separator: " · ")
        let layoutFeatures: [AppFeature] = [.windowLayout, .windowMaximizer]
        let layoutCaption = layoutFeatures.filter { features.isAvailable($0) }
            .map { $0.hubTitle(l10n.s, hub: hub) }.joined(separator: " · ")
        let all: [DomainSubPageEntry] = [
            DomainSubPageEntry(page: .switcher, symbol: "rectangle.on.rectangle",
                               title: l10n.s.tabSwitcher,
                               caption: AppFeature.switcher.hubDescription(hub),
                               features: [.switcher]),
            DomainSubPageEntry(page: .dock, symbol: "dock.rectangle",
                               title: FeatureStrings.settingsPages(l10n.language).dockTitle,
                               caption: dockCaption,
                               features: dockFeatures),
            DomainSubPageEntry(page: .windowLayout, symbol: "rectangle.3.group",
                               title: FeatureStrings.windowLayout(l10n.language).title,
                               caption: layoutCaption,
                               features: layoutFeatures),
            DomainSubPageEntry(page: .windowPinning, symbol: "pin",
                               title: FeatureStrings.windowPinning(l10n.language).title,
                               caption: AppFeature.windowPinning.hubDescription(hub),
                               features: [.windowPinning]),
            DomainSubPageEntry(page: .launchpad, symbol: AppFeature.launchpad.symbolName,
                               title: FeatureStrings.launchpad(l10n.language).pageTitle,
                               caption: AppFeature.launchpad.hubDescription(hub),
                               features: [.launchpad]),
            DomainSubPageEntry(page: .autoQuit, symbol: "xmark.rectangle",
                               title: l10n.s.autoQuitName,
                               caption: AppFeature.autoQuit.hubDescription(hub),
                               features: [.autoQuit]),
        ]
        return all.filter { $0.features.contains(where: { features.isAvailable($0) }) }
    }

    var body: some View {
        let visible = entries
        if visible.count == 1 {
            singlePage(visible[0].page)
        } else {
            DomainHubListView(title: hub.groupWindowsDock,
                              description: nav.windowsDockDescription,
                              entries: visible)
        }
    }

    @ViewBuilder
    private func singlePage(_ page: SettingsPage) -> some View {
        switch page {
        case .switcher: SwitcherSettings()
        case .dock: DockSettings()
        case .windowLayout: WindowLayoutSettings()
        case .windowPinning: WindowPinningSettings()
        case .launchpad: LaunchpadSettings()
        case .autoQuit: AutoQuitSettings()
        default: EmptyView()
        }
    }
}

struct FilesDomainSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var features = FeatureRuntime.shared

    private var nav: SettingsNavigationStrings { SettingsNavigationStrings.localized(l10n.language) }
    private var hub: FeatureHubStrings { FeatureStrings.hub(l10n.language) }

    private var entries: [DomainSubPageEntry] {
        let clipFeatures: [AppFeature] = [.clipboardHistory, .pastePlain]
        let clipCaption = clipFeatures.filter { features.isAvailable($0) }
            .map { $0.hubTitle(l10n.s, hub: hub) }.joined(separator: " · ")
        let finderFeatures: [AppFeature] = [.finderCutPaste, .finderRename, .finderNewFile]
        let finderCaption = finderFeatures.filter { features.isAvailable($0) }
            .map { $0.hubTitle(l10n.s, hub: hub) }.joined(separator: " · ")
        let all: [DomainSubPageEntry] = [
            DomainSubPageEntry(page: .clipboard, symbol: "doc.on.clipboard",
                               title: FeatureStrings.clipboard(l10n.language).title,
                               caption: clipCaption,
                               features: clipFeatures),
            DomainSubPageEntry(page: .cutPaste, symbol: "filemenu.and.selection",
                               title: FeatureStrings.finderRename(l10n.language).pageTitle,
                               caption: finderCaption,
                               features: finderFeatures),
            DomainSubPageEntry(page: .shelf, symbol: "tray.full",
                               title: l10n.s.shelfName,
                               caption: AppFeature.shelf.hubDescription(hub),
                               features: [.shelf]),
            DomainSubPageEntry(page: .urlCleaner, symbol: "link",
                               title: l10n.s.urlCleanerName,
                               caption: AppFeature.urlCleaner.hubDescription(hub),
                               features: [.urlCleaner]),
            DomainSubPageEntry(page: .localSend, symbol: AppFeature.localSend.symbolName,
                               title: LocalSendStrings.text(.title, language: l10n.language),
                               caption: LocalSendStrings.text(.subtitle, language: l10n.language),
                               features: [.localSend]),
        ]
        return all.filter { $0.features.contains(where: { features.isAvailable($0) }) }
    }

    var body: some View {
        let visible = entries
        if visible.count == 1 {
            singlePage(visible[0].page)
        } else {
            DomainHubListView(title: hub.groupClipboardFiles,
                              description: nav.filesDomainDescription,
                              entries: visible)
        }
    }

    @ViewBuilder
    private func singlePage(_ page: SettingsPage) -> some View {
        switch page {
        case .clipboard: ClipboardSettings()
        case .cutPaste: CutPasteSettings()
        case .shelf: ShelfSettings()
        case .localSend: LocalSendSettings()
        case .urlCleaner: URLCleanerSettings()
        default: EmptyView()
        }
    }
}
