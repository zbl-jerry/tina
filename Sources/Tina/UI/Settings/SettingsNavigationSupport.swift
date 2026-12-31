// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// Stable section identifiers for the V3 Settings sidebar. Stored locally in
/// `DefaultsKey.settingsCollapsedSections` (never in backups).
enum SettingsSidebarSectionID: String, CaseIterable, Hashable {
    case core
    case pinned
    case workspace
    case preferences
    case app
}

/// The 16 management / editor tools grouped in the Settings Workspace hub.
enum SettingsWorkspaceCatalog {
    enum Category: String, CaseIterable, Identifiable {
        case devOps
        case contentAutomation
        case maintenance

        var id: String { rawValue }

        var features: [AppFeature] {
            switch self {
            case .devOps:
                return [.hostsProfiles, .homebrew, .portManager, .killProcess, .launchItems]
            case .contentAutomation:
                return [.textSnippets, .automation, .totpAuthenticator, .mediaTools, .inputRemapping]
            case .maintenance:
                return [.cleaner, .uninstaller, .appUpdates, .appRepair, .macSettings, .usageStats]
            }
        }
    }

    static let allFeatures: [AppFeature] = Category.allCases.flatMap(\.features)

    static let allPages: Set<SettingsPage> = Set(allFeatures.map { $0.settingsDestination.page })

    static func contains(_ page: SettingsPage) -> Bool {
        allPages.contains(page)
    }

    static func availableFeatures(in category: Category,
                                  isAvailable: (AppFeature) -> Bool) -> [AppFeature] {
        category.features.filter(isAvailable)
    }
}

/// Domain-level feature collections aligning the V3 Settings sidebar with
/// `FeatureGroup`, eliminating per-switch sidebar explosion.
enum SettingsDomainCatalog {
    static let soundFeatures: [AppFeature] = [
        .mixer, .soundOutputSwitcher, .audioPriority, .micMute,
        .musicBlock, .captions, .typingSounds,
    ]

    static let soundAnchors: Set<SettingsSectionAnchor> = [
        .mixer, .soundOutputSwitcher, .audioPriority, .micMute,
        .musicBlocking, .captions, .typingSounds,
    ]

    static let energyFeatures: [AppFeature] = [
        .keepAwake, .brightness, .extraBrightness, .nightWarmth, .bluetoothSleep, .chargeLimit,
    ]

    static let mouseFeatures: [AppFeature] = [
        .scrollInverter, .scrollHorizontal, .scrollZoom, .focusFollowsMouse,
        .smoothScroll, .linearScroll, .scrollSpeed, .mouseAcceleration,
        .mouseNavigation, .mouseButtonShortcuts, .mouseClickDebounce, .middleClick,
    ]

    static let keyboardFeatures: [AppFeature] = [
        .superKey, .keyboardDebounce, .layoutFix, .autoInputSource, .quitWindowProtection,
    ]

    static let keyboardPages: [SettingsPage] = [
        .superKey, .keyDebounce, .layoutFix, .autoInputSource, .quitProtection,
    ]

    static let windowsDockFeatures: [AppFeature] = [
        .switcher, .dockPreview, .dockClick, .spacesOrder,
        .windowLayout, .windowMaximizer, .windowPinning, .launchpad, .autoQuit,
    ]

    static let windowsDockPages: [SettingsPage] = [
        .switcher, .dock, .windowLayout, .windowPinning, .launchpad, .autoQuit,
    ]

    static let filesFeatures: [AppFeature] = [
        .clipboardHistory, .pastePlain, .finderCutPaste, .finderRename,
        .finderNewFile, .shelf, .urlCleaner, .localSend,
    ]

    static let filesPages: [SettingsPage] = [
        .clipboard, .cutPaste, .shelf, .urlCleaner, .localSend,
    ]

    static let captureFeatures: [AppFeature] = [
        .screenshot, .screenRecorder, .screenOCR, .colorPicker,
    ]

    /// Quick Tools domain includes QuickToolsSettings plus Command Bar & Radial Menu.
    static let quickToolsFeatures: [AppFeature] = [
        .commandBar, .radialMenu, .quickLauncher, .quickToggles, .quitApps,
        .cameraPreview, .wallpaper, .scratchpad, .cleaningMode,
    ]

    static let quickToolsPages: Set<SettingsPage> = [
        .quickTools, .commandBar, .radialMenu,
    ]
}

/// Stable, portable reference to a pinned Settings destination.
/// Serialized with an explicit prefix (`page:` or `anchor:`) so future cases
/// stay backward-compatible and unknown tokens are cleanly dropped on restore.
enum SettingsPin: Hashable, Identifiable {
    case page(SettingsPage)
    case anchor(SettingsSectionAnchor)

    var id: String { storageValue }

    var storageValue: String {
        switch self {
        case .page(let page): return "page:\(page.stableIdentifier)"
        case .anchor(let anchor): return "anchor:\(anchor.rawValue)"
        }
    }

    init?(storageValue: String) {
        if storageValue.hasPrefix("page:") {
            let raw = String(storageValue.dropFirst(5))
            guard let page = SettingsPage(stableIdentifier: raw),
                  SettingsPinSupport.isPinnable(page) else { return nil }
            self = .page(page)
        } else if storageValue.hasPrefix("anchor:") {
            let raw = String(storageValue.dropFirst(7))
            guard let anchor = SettingsSectionAnchor(rawValue: raw) else { return nil }
            self = .anchor(anchor)
        } else {
            return nil
        }
    }

    var destination: FeatureSettingsDestination {
        switch self {
        case .page(let page):
            return FeatureSettingsDestination(page)
        case .anchor(let anchor):
            return FeatureSettingsDestination(anchor.page, sectionAnchor: anchor)
        }
    }

    func isAvailable(using isFeatureAvailable: (AppFeature) -> Bool) -> Bool {
        switch self {
        case .page(let page):
            if page == .quickTools {
                return SettingsDomainCatalog.quickToolsFeatures.contains(where: isFeatureAvailable)
            }
            return FeatureVisibilitySupport.isPageVisible(page, isAvailable: isFeatureAvailable)
        case .anchor(let anchor):
            return SettingsNavigationSupport.isAnchorAvailable(anchor, isAvailable: isFeatureAvailable)
        }
    }
}

/// Pure rules for managing, validating and sanitizing pinned Settings shortcuts.
enum SettingsPinSupport {
    static let maxPins = 8

    /// Pages that should never appear in Pinned because they are already fixed
    /// top-level app chrome or aggregate containers of pinned items.
    private static let nonPinnablePages: Set<SettingsPage> = [
        .features, .workspace, .general, .shortcuts, .advanced, .about,
        .releaseNotes, .support, .notchMascot,
    ]

    static func isPinnable(_ page: SettingsPage) -> Bool {
        !nonPinnablePages.contains(page)
    }

    /// Maps the currently displayed destination to its pinnable identity, or
    /// `nil` for core app chrome that already lives permanently in the sidebar.
    static func pin(for destination: FeatureSettingsDestination) -> SettingsPin? {
        if let anchor = destination.sectionAnchor {
            if anchor == .panelConfiguration { return .anchor(.panelConfiguration) }
            if SettingsDomainCatalog.soundAnchors.contains(anchor) { return .anchor(anchor) }
            if anchor.page == .energy { return .anchor(anchor) }
            if anchor == .fanControl { return .anchor(.fanControl) }
            return isPinnable(destination.page) ? .page(destination.page) : nil
        }
        return isPinnable(destination.page) ? .page(destination.page) : nil
    }

    /// Validates, deduplicates (preserving order), and caps raw persisted pin
    /// identifiers. Used both at runtime and during Settings backup import.
    static func sanitized(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for token in raw {
            guard let pin = SettingsPin(storageValue: token),
                  seen.insert(pin.storageValue).inserted else { continue }
            result.append(pin.storageValue)
            if result.count >= maxPins { break }
        }
        return result
    }

    /// Resolves currently visible pins without ever installing unavailable features.
    static func visiblePins(from raw: [String],
                            isAvailable: (AppFeature) -> Bool) -> [SettingsPin] {
        sanitized(raw)
            .compactMap(SettingsPin.init(storageValue:))
            .filter { $0.isAvailable(using: isAvailable) }
    }

    static func toggle(_ pin: SettingsPin,
                       in raw: [String]) -> (pins: [String], added: Bool, limitReached: Bool) {
        var current = sanitized(raw)
        if let index = current.firstIndex(of: pin.storageValue) {
            current.remove(at: index)
            return (current, false, false)
        }
        guard current.count < maxPins else {
            return (current, false, true)
        }
        current.append(pin.storageValue)
        return (current, true, false)
    }

    static func move(fromOffsets: IndexSet, toOffset: Int, in raw: [String]) -> [String] {
        var current = sanitized(raw)
        let moving = fromOffsets.sorted().compactMap { current.indices.contains($0) ? current[$0] : nil }
        let removedBeforeDestination = fromOffsets.filter { $0 < toOffset }.count
        for index in fromOffsets.sorted(by: >) where current.indices.contains(index) {
            current.remove(at: index)
        }
        let target = max(0, min(toOffset - removedBeforeDestination, current.count))
        current.insert(contentsOf: moving, at: target)
        return current
    }

    /// Reorders the currently visible subset of pins in-place while keeping
    /// uninstalled/hidden pinned entries intact at their slots for backup and
    /// future reinstalls.
    static func moveVisible(fromOffsets: IndexSet,
                            toOffset: Int,
                            visibleValues: [String],
                            in raw: [String]) -> [String] {
        let current = sanitized(raw)
        let visibleSet = Set(visibleValues)
        let existingVisible = current.filter { visibleSet.contains($0) }
        guard !existingVisible.isEmpty else { return current }
        let reorderedVisible = move(fromOffsets: fromOffsets, toOffset: toOffset, in: existingVisible)
        var nextVisible = reorderedVisible.makeIterator()
        return current.map { token in
            visibleSet.contains(token) ? (nextVisible.next() ?? token) : token
        }
    }

    /// Moves a pinned item up (`delta < 0`) or down (`delta > 0`) in visible
    /// order while preserving uninstalled/hidden pins in `raw`.
    static func moveVisible(_ pin: SettingsPin,
                            by delta: Int,
                            visibleValues: [String],
                            in raw: [String]) -> [String] {
        guard delta != 0 else { return sanitized(raw) }
        let current = sanitized(raw)
        let visibleSet = Set(visibleValues)
        let existingVisible = current.filter { visibleSet.contains($0) }
        guard let index = existingVisible.firstIndex(of: pin.storageValue) else { return current }
        let target = max(0, min(existingVisible.count - 1, index + delta))
        guard target != index else { return current }
        let destination = target > index ? target + 1 : target
        return moveVisible(fromOffsets: IndexSet(integer: index),
                           toOffset: destination,
                           visibleValues: existingVisible,
                           in: current)
    }
}

/// Pure navigation, reachability, and selection rules for the V3 Settings UI.
enum SettingsNavigationSupport {
    /// Checks whether a specific `SettingsSectionAnchor` is backed by an
    /// installed feature (or always-present setting such as `.panelConfiguration`).
    static func isAnchorAvailable(_ anchor: SettingsSectionAnchor,
                                  isAvailable: (AppFeature) -> Bool) -> Bool {
        switch anchor {
        case .panelConfiguration:
            return true
        case .monitorAlerts:
            return FeatureVisibilitySupport.monitorFeatures.contains(where: isAvailable)
        case .keyboardBrightnessShortcuts:
            return isAvailable(.brightness)
        case .screenshotScrolling:
            return isAvailable(.screenshot)
        case .screenQR:
            return isAvailable(.screenOCR)
        case .scrollDirection:
            return isAvailable(.scrollInverter) || isAvailable(.scrollHorizontal)
        default:
            return AppFeature.allCases.contains {
                $0.settingsDestination.sectionAnchor == anchor && isAvailable($0)
            }
        }
    }

    /// Replaces the old sidebar-row check in `ensureVisiblePage()`: a shortened
    /// V3 sidebar no longer explodes every anchor into its own row, so validity
    /// must be checked against the full reachable destination catalog.
    static func isDestinationReachable(_ destination: FeatureSettingsDestination,
                                       isAvailable: (AppFeature) -> Bool) -> Bool {
        if destination.page == .quickTools {
            guard SettingsDomainCatalog.quickToolsFeatures.contains(where: isAvailable) else {
                return false
            }
        } else if !FeatureVisibilitySupport.isPageVisible(destination.page, isAvailable: isAvailable) {
            return false
        }
        guard let anchor = destination.sectionAnchor else { return true }
        guard destination.hasValidSectionAnchor else { return false }
        return isAnchorAvailable(anchor, isAvailable: isAvailable)
    }

    /// Maps any deep-linked or drilled-in destination to the V3 sidebar item
    /// that owns it when it is not itself pinned in the Pinned section.
    static func canonicalSidebarID(for destination: FeatureSettingsDestination) -> SettingsSidebarItem.ID {
        if let anchor = destination.sectionAnchor {
            if anchor == .panelConfiguration { return .setting(.panelConfiguration) }
            if SettingsDomainCatalog.soundAnchors.contains(anchor) { return .page(.sound) }
        }
        switch destination.page {
        case .releaseNotes, .support:
            return .page(.about)
        case .notchMascot:
            return .page(.notch)
        case let page where SettingsWorkspaceCatalog.contains(page):
            return .page(.workspace)
        case let page where SettingsDomainCatalog.keyboardPages.contains(page):
            return .page(.keyboard)
        case let page where SettingsDomainCatalog.windowsDockPages.contains(page):
            return .page(.windowsDock)
        case let page where SettingsDomainCatalog.filesPages.contains(page):
            return .page(.files)
        case let page where SettingsDomainCatalog.quickToolsPages.contains(page):
            return .page(.quickTools)
        default:
            return .page(destination.page)
        }
    }

    /// Picks the sidebar row to highlight for the active destination.
    /// Pinned entries take precedence when matching the exact page or anchor;
    /// otherwise falls back to the canonical V3 domain/workspace/core row.
    static func sidebarSelection(for destination: FeatureSettingsDestination,
                                 in items: [SettingsSidebarItem]) -> SettingsSidebarItem.ID? {
        if let pin = SettingsPinSupport.pin(for: destination),
           let pinnedRow = items.first(where: { $0.id == .pinned(pin.storageValue) }) {
            return pinnedRow.id
        }
        let canonical = canonicalSidebarID(for: destination)
        if items.contains(where: { $0.id == canonical }) {
            return canonical
        }
        if items.contains(where: { $0.destination == destination }) {
            return items.first(where: { $0.destination == destination })?.id
        }
        return items.first(where: { $0.destination.page == destination.page })?.id
    }

    static func sanitizedCollapsedSections(_ raw: [String]) -> Set<String> {
        let valid = Set(SettingsSidebarSectionID.allCases.map(\.rawValue))
        // Core always stays expanded so users can never hide Features/General.
        return Set(raw.filter { valid.contains($0) && $0 != SettingsSidebarSectionID.core.rawValue })
    }

    /// Compact V3 domain-oriented sidebar (17 rows at full 98-feature install,
    /// 9 rows on the Essential preset), with optional user-pinned shortcuts and
    /// a dedicated Workspace hub for management tools.
    static func v3SidebarSections(_ s: Strings,
                                  language: AppLanguage,
                                  superKeySource: SuperKeySource = .capsLock,
                                  pinnedStorageValues: [String] = [],
                                  isAvailable: (AppFeature) -> Bool) -> [SettingsSidebarSection] {
        let categories = FeatureStrings.settingsCategories(language)
        let nav = SettingsNavigationStrings.localized(language)
        let hub = FeatureStrings.hub(language)

        var core: [SettingsSidebarItem] = [
            SettingsSidebarItem(id: .page(.features),
                                destination: FeatureSettingsDestination(.features),
                                title: hub.pageTitle, icon: "square.grid.2x2"),
            SettingsSidebarItem(id: .page(.general),
                                destination: FeatureSettingsDestination(.general),
                                title: s.tabGeneral, icon: "gearshape"),
            SettingsSidebarItem(id: .setting(.panelConfiguration),
                                destination: FeatureSettingsDestination(.general, sectionAnchor: .panelConfiguration),
                                title: s.menuBarSection, icon: "menubar.rectangle"),
        ]
        if FeatureVisibilitySupport.isPageVisible(.notch, isAvailable: isAvailable) {
            core.append(SettingsSidebarItem(id: .page(.notch),
                                            destination: FeatureSettingsDestination(.notch),
                                            title: FeatureStrings.notch(language).title, icon: "macbook"))
        }
        if FeatureVisibilitySupport.isPageVisible(.monitor, isAvailable: isAvailable) {
            core.append(SettingsSidebarItem(id: .page(.monitor),
                                            destination: FeatureSettingsDestination(.monitor),
                                            title: s.tabMonitor, icon: "chart.line.uptrend.xyaxis"))
        }

        let pinnedItems: [SettingsSidebarItem] = SettingsPinSupport
            .visiblePins(from: pinnedStorageValues, isAvailable: isAvailable)
            .map { pin in
                let info = pinPresentation(pin, strings: s, language: language,
                                           superKeySource: superKeySource)
                return SettingsSidebarItem(id: .pinned(pin.storageValue),
                                           destination: pin.destination,
                                           title: info.title, icon: info.icon)
            }

        var workspaceItems: [SettingsSidebarItem] = []
        if FeatureVisibilitySupport.isPageVisible(.workspace, isAvailable: isAvailable) {
            workspaceItems.append(SettingsSidebarItem(
                id: .page(.workspace),
                destination: FeatureSettingsDestination(.workspace),
                title: nav.workspaceTitle, icon: "square.stack.3d.up"))
        }

        var preferenceItems: [SettingsSidebarItem] = []
        if FeatureVisibilitySupport.isPageVisible(.energy, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.energy), destination: FeatureSettingsDestination(.energy),
                title: hub.groupEnergyDisplay, icon: "bolt.fill"))
        }
        if FeatureVisibilitySupport.isPageVisible(.sound, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.sound), destination: FeatureSettingsDestination(.sound),
                title: hub.groupSound, icon: "speaker.wave.2"))
        }
        if FeatureVisibilitySupport.isPageVisible(.mouse, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.mouse), destination: FeatureSettingsDestination(.mouse),
                title: s.tabMouse, icon: "computermouse"))
        }
        if FeatureVisibilitySupport.isPageVisible(.keyboard, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.keyboard), destination: FeatureSettingsDestination(.keyboard),
                title: nav.keyboardDomainTitle, icon: "keyboard"))
        }
        if FeatureVisibilitySupport.isPageVisible(.windowsDock, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.windowsDock), destination: FeatureSettingsDestination(.windowsDock),
                title: hub.groupWindowsDock, icon: "rectangle.on.rectangle"))
        }
        if FeatureVisibilitySupport.isPageVisible(.files, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.files), destination: FeatureSettingsDestination(.files),
                title: hub.groupClipboardFiles, icon: "doc.on.clipboard"))
        }
        if FeatureVisibilitySupport.isPageVisible(.screenshot, isAvailable: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.screenshot), destination: FeatureSettingsDestination(.screenshot),
                title: FeatureStrings.screenshot(language).screenCaptureTitle, icon: "camera.viewfinder"))
        }
        if SettingsDomainCatalog.quickToolsFeatures.contains(where: isAvailable) {
            preferenceItems.append(SettingsSidebarItem(
                id: .page(.quickTools), destination: FeatureSettingsDestination(.quickTools),
                title: s.quickToolsTab, icon: "wand.and.rays"))
        }

        let appItems: [SettingsSidebarItem] = [
            SettingsSidebarItem(id: .page(.shortcuts),
                                destination: FeatureSettingsDestination(.shortcuts),
                                title: s.shortcutsPageTitle, icon: "command"),
            SettingsSidebarItem(id: .page(.advanced),
                                destination: FeatureSettingsDestination(.advanced),
                                title: s.tabAdvanced, icon: "wrench.and.screwdriver"),
            SettingsSidebarItem(id: .page(.about),
                                destination: FeatureSettingsDestination(.about),
                                title: s.tabAbout, icon: "info.circle"),
        ]

        var result: [SettingsSidebarSection] = [
            SettingsSidebarSection(id: 0, title: categories.essentials, items: core,
                                   storageKey: SettingsSidebarSectionID.core.rawValue),
        ]
        if !pinnedItems.isEmpty {
            result.append(SettingsSidebarSection(id: 1, title: nav.sectionPinned, items: pinnedItems,
                                                 storageKey: SettingsSidebarSectionID.pinned.rawValue))
        }
        if !workspaceItems.isEmpty {
            result.append(SettingsSidebarSection(id: 2, title: nav.sectionWorkspace, items: workspaceItems,
                                                 storageKey: SettingsSidebarSectionID.workspace.rawValue))
        }
        if !preferenceItems.isEmpty {
            result.append(SettingsSidebarSection(id: 3, title: nav.sectionPreferences, items: preferenceItems,
                                                 storageKey: SettingsSidebarSectionID.preferences.rawValue))
        }
        result.append(SettingsSidebarSection(id: 4, title: categories.app, items: appItems,
                                             storageKey: SettingsSidebarSectionID.app.rawValue))
        return result
    }

    private static func pinPresentation(_ pin: SettingsPin,
                                        strings s: Strings,
                                        language: AppLanguage,
                                        superKeySource: SuperKeySource) -> (title: String, icon: String) {
        let hub = FeatureStrings.hub(language)
        let nav = SettingsNavigationStrings.localized(language)
        switch pin {
        case .anchor(let anchor):
            if anchor == .panelConfiguration {
                return (s.menuBarSection, "menubar.rectangle")
            }
            if let owner = AppFeature.allCases.first(where: { $0.settingsDestination.sectionAnchor == anchor }) {
                return (owner.hubTitle(s, hub: hub, language: language), owner.symbolName)
            }
            return (s.tabGeneral, "pin")
        case .page(let page):
            switch page {
            case .energy: return (hub.groupEnergyDisplay, "bolt.fill")
            case .sound: return (hub.groupSound, "speaker.wave.2")
            case .mouse: return (s.tabMouse, "computermouse")
            case .keyboard: return (nav.keyboardDomainTitle, "keyboard")
            case .windowsDock: return (hub.groupWindowsDock, "rectangle.on.rectangle")
            case .files: return (hub.groupClipboardFiles, "doc.on.clipboard")
            case .screenshot: return (FeatureStrings.screenshot(language).screenCaptureTitle, "camera.viewfinder")
            case .quickTools: return (s.quickToolsTab, "wand.and.rays")
            case .monitor: return (s.tabMonitor, "chart.line.uptrend.xyaxis")
            case .notch: return (FeatureStrings.notch(language).title, "macbook")
            case .superKey:
                return (FeatureStrings.superKey(language).pageTitle, superKeySource.systemImage)
            case .dock:
                return (FeatureStrings.settingsPages(language).dockTitle, "dock.rectangle")
            case .clipboard:
                return (FeatureStrings.clipboard(language).title, "doc.on.clipboard")
            case .cutPaste:
                return (FeatureStrings.finderRename(language).pageTitle, "filemenu.and.selection")
            case .windowLayout:
                return (FeatureStrings.windowLayout(language).title, "rectangle.3.group")
            default:
                if let owner = AppFeature.allCases.first(where: {
                    $0.settingsDestination.page == page && $0.settingsDestination.sectionAnchor == nil
                }) {
                    return (owner.hubTitle(s, hub: hub, language: language), owner.symbolName)
                }
                if let owner = AppFeature.allCases.first(where: { $0.settingsDestination.page == page }) {
                    return (owner.hubTitle(s, hub: hub, language: language), owner.symbolName)
                }
                return (s.tabGeneral, "pin")
            }
        }
    }
}
