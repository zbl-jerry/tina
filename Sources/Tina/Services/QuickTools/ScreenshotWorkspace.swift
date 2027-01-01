// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// The same action identifiers are used by the command bar, panel and launchers.
/// Local inputs deliberately don't go through the screen recording permission gate.
enum ScreenshotWorkspaceAction: String, CaseIterable {
    case window, presets, clipboard, files, manager, visibility, undo, unlock
    case whiteboard, transparent, finish, scan
    case color, nextGroup, toggleShortcuts, toggleCorners, clearHistory, settings, help

    private(set) static var changingTriggers = false

    func title(language: AppLanguage) -> String {
        let shot = FeatureStrings.screenshot(language)
        let sources = FeatureStrings.commandBar(language)
        let board = ScreenshotWhiteboardStrings.localized(language)
        let pins = PinLabel.labels(language)
        switch self {
        case .window: return ScreenshotAutomationStrings().window
        case .presets: return ScreenshotAutomationStrings().presets
        case .clipboard: return shot.pinButton + " · " + sources.sourceClipboard
        case .files: return shot.pinButton + " · " + sources.sourceFiles
        case .manager: return pins[PinLabel.pins.rawValue] + " · " + pins[PinLabel.group.rawValue]
        case .visibility: return pins[PinLabel.hidden.rawValue] + " ⇄ " + pins[PinLabel.show.rawValue]
        case .undo: return L10n.shared.s.menuUndo + " · " + L10n.shared.s.menuClose
        case .unlock: return pins[PinLabel.unlock.rawValue]
        case .whiteboard: return board.title
        case .transparent: return board.title + " · " + board.desktop
        case .finish: return shot.done + " · " + board.title
        case .color: return L10n.shared.s.colorPickerName
        case .nextGroup: return pins[PinLabel.group.rawValue] + " →"
        case .toggleShortcuts: return ScreenshotAutomationStrings().presets + " · " + L10n.shared.s.quickToolShortcutToggle + " ⇄"
        case .toggleCorners: return ScreenshotAutomationStrings().corners + " ⇄"
        case .clearHistory:
            let recent = FeatureStrings.recentCaptures(language)
            return recent.screenshot + " · " + ScreenshotAutomationStrings().history + " · " + recent.clear
        case .settings: return shot.pageTitle + " · " + L10n.shared.s.menuSettings
        case .help: return shot.pageTitle + " · " + shot.toolShortcutsTitle
        case .scan: return L10n.shared.s.qrScanName + " · " + sources.sourceFiles
        }
    }

    var symbol: String {
        switch self {
        case .window: return "macwindow"
        case .presets: return "slider.horizontal.3"
        case .clipboard: return "pin"
        case .files: return "photo.on.rectangle"
        case .manager: return "square.grid.2x2"
        case .visibility: return "eye"
        case .undo: return "arrow.uturn.backward"
        case .unlock: return "lock.open"
        case .whiteboard: return "rectangle.and.pencil.and.ellipsis"
        case .transparent: return "pencil.tip"
        case .finish: return "stop.circle"
        case .scan: return "barcode.viewfinder"
        case .color: return "eyedropper"
        case .nextGroup: return "rectangle.stack.badge.play"
        case .toggleShortcuts: return "keyboard"
        case .toggleCorners: return "rectangle.dashed"
        case .clearHistory: return "trash"
        case .settings: return "gearshape"
        case .help: return "questionmark.circle"
        }
    }

    var available: Bool {
        guard AppFeature.screenshot.isAvailable else { return false }
        switch self {
        case .finish: return ScreenshotWhiteboard.shared.isActive
        case .undo: return ScreenshotPinController.shared.canUndo
        case .visibility, .unlock: return !ScreenshotPinController.shared.pins.isEmpty
        case .scan: return AppFeature.screenOCR.isAvailable
        case .color: return AppFeature.colorPicker.isAvailable
        case .nextGroup:
            let pins = ScreenshotPinController.shared
            return pins.order.count > 1 && !pins.pins.contains(where: \.editing)
        case .clearHistory: return RecentCaptureService.shared.entries.contains { $0.kind == .screenshot }
        default: return true
        }
    }

    func perform(completion: ((String) -> Void)? = nil) {
        guard available else {
            completion?(!AppFeature.screenshot.isAvailable || self == .scan || self == .color ? "denied" : "failed")
            return
        }
        MainActor.assumeIsolated {
            let pins = ScreenshotPinController.shared
            switch self {
            case .window: return ScreenshotPrecisionCapture.captureFrontWindow(completion: completion)
            case .presets: ScreenshotAutomation.shared.showPresets()
            case .clipboard, .files, .scan:
                let batch = ScreenshotWorkspaceBatch(completion)
                let receive: ScreenshotPinImport.Receiver = { input in
                    if self == .scan {
                        ScreenshotRecognition.shared.recognize(image: input.image, codes: true, batch: batch)
                    } else {
                        batch.record(Self.pinResult(input))
                    }
                }
                if self == .clipboard {
                    ScreenshotPinImport.shared.readClipboard(batch: batch, receive: receive)
                } else {
                    ScreenshotPinImport.shared.readFiles(batch: batch, receive: receive)
                }
                return
            case .color: return Self.sampleColor(completion)
            case .nextGroup:
                pins.watch()
                guard !pins.locked else { completion?("denied"); return }
                guard let index = pins.order.firstIndex(of: pins.active) else { completion?("failed"); return }
                let target = pins.order[(index + 1) % pins.order.count]
                pins.switchGroup(target)
                guard pins.active == target else { completion?("failed"); return }
            case .toggleShortcuts, .toggleCorners:
                let service = ScreenshotAutomation.shared
                let shortcuts = self == .toggleShortcuts
                let key = shortcuts ? \ScreenshotPresetConfiguration.shortcuts : \ScreenshotPresetConfiguration.corners
                let enabled = !service.config[keyPath: key]
                Self.changingTriggers = completion != nil && service.activePreset?.workspace == rawValue
                service.config[keyPath: key] = enabled
                Self.changingTriggers = false
                guard service.config[keyPath: key] == enabled,
                      !shortcuts || !enabled || service.triggers.failures.isEmpty else {
                    if completion == nil { service.showPresets() }
                    completion?("failed")
                    return
                }
                QuickToolHUD.show(icon: symbol, message: (enabled ? "✓ " : "− ") + title(language: L10n.shared.language))
            case .clearHistory: return Self.clearScreenshots(completion)
            case .settings:
                guard let delegate = appDelegate() else { completion?("failed"); return }
                SettingsRouter.shared.request(AppFeature.screenshot.settingsDestination, targetFeature: .screenshot)
                delegate.openSettingsWindow()
            case .help:
                let shot = FeatureStrings.screenshot(L10n.shared.language)
                let alert = NSAlert()
                alert.messageText = title(language: L10n.shared.language)
                alert.informativeText = [shot.hintDrag, shot.hintClick, shot.hintFullScreen, shot.hintRepeat,
                                         shot.hintLoupe, shot.hintCancel, shot.toolShortcutsCaption].joined(separator: "\n")
                alert.addButton(withTitle: shot.done)
                guard Self.present(alert) else { completion?("cancelled"); return }
            case .manager:
                pins.watch()
                guard !pins.locked else { completion?("denied"); return }
                pins.showManager()
            case .visibility:
                guard pins.pins.contains(where: { $0.layout.suspended }) || !pins.visible.isEmpty else {
                    completion?("failed")
                    return
                }
                pins.toggleVisibility()
            case .undo: pins.undoClose()
            case .unlock:
                pins.unlockAll()
                guard !pins.pins.contains(where: { $0.layout.through }) else { completion?("failed"); return }
            case .whiteboard, .transparent:
                let status = ScreenshotWhiteboard.shared.start(live: self == .transparent)
                completion?(status)
                return
            case .finish:
                let status = ScreenshotWhiteboard.shared.finishResult()
                completion?(status)
                return
            }
            completion?(AppFeature.screenshot.isAvailable ? "success" : "cancelled")
        }
    }

    @MainActor private static var sampler: (id: UUID, picker: NSColorSampler)?
    @MainActor private static weak var prompt: NSWindow?

    @MainActor
    private static func sampleColor(_ completion: ((String) -> Void)?) {
        guard sampler == nil, ScreenshotTrigger.allowed else { completion?("failed"); return }
        let picker = NSColorSampler()
        let id = UUID()
        sampler = (id, picker)
        let revision = FeatureRuntime.shared.revision
        picker.show { color in
            DispatchQueue.main.async {
                guard sampler?.id == id else { return }
                sampler = nil
                guard revision == FeatureRuntime.shared.revision, AppFeature.screenshot.isAvailable,
                      AppFeature.colorPicker.isAvailable, !ScreenshotTrigger.locked else { completion?("denied"); return }
                guard let color else { completion?("cancelled"); return }
                guard let value = ColorSamplerService.shared.formattedValue(color) else { completion?("failed"); return }
                let board = NSPasteboard.general
                board.clearContents()
                board.declareTinaSource()
                guard board.setString(value, forType: .string) else { completion?("failed"); return }
                QuickToolHUD.show(icon: "eyedropper", message: value, swatch: color)
                completion?("success")
            }
        }
    }

    @MainActor
    private static func present(_ alert: NSAlert) -> Bool {
        guard prompt == nil, NSApp.modalWindow == nil, !ScreenshotTrigger.locked else { return false }
        let revision = FeatureRuntime.shared.revision
        prompt = alert.window
        defer { prompt = nil }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn && prompt === alert.window &&
            revision == FeatureRuntime.shared.revision && AppFeature.screenshot.isAvailable && !ScreenshotTrigger.locked
    }

    @MainActor
    private static func clearScreenshots(_ completion: ((String) -> Void)?) {
        let history = RecentCaptureService.shared
        let targets = history.entries.filter { $0.kind == .screenshot }
        guard !targets.isEmpty else { completion?("failed"); return }
        let language = L10n.shared.language
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = Self.clearHistory.title(language: language) + " × " + String(targets.count)
        let remove = alert.addButton(withTitle: FeatureStrings.recentCaptures(language).clear)
        remove.hasDestructiveAction = true
        remove.keyEquivalent = ""
        alert.addButton(withTitle: FeatureStrings.screenshot(language).cancel).keyEquivalent = "\r"
        guard present(alert) else { completion?("cancelled"); return }
        history.removeScreenshots(targets) { removed in
            guard AppFeature.screenshot.isAvailable else { completion?("cancelled"); return }
            if !removed {
                QuickToolHUD.show(icon: "exclamationmark.triangle",
                                  message: FeatureStrings.quickToggles(language).actionFailed)
            }
            completion?(removed ? "success" : "failed")
        }
    }

    @MainActor static var cancelWindow: (() -> Void)?

    @MainActor
    func cancelPending() {
        switch self {
        case .color: Self.sampler = nil
        case .clearHistory, .help:
            if let prompt = Self.prompt, NSApp.modalWindow === prompt { NSApp.abortModal() }
            Self.prompt = nil
        case .window: Self.cancelWindow?()
        case .clipboard, .files, .scan:
            ScreenshotPinImport.shared.cancelWorkspace()
        case .whiteboard, .transparent, .finish: ScreenshotWhiteboard.shared.cancelDialog()
        default: break
        }
    }

    static func pin(_ input: ScreenshotPinInput) {
        _ = pinResult(input)
    }

    private static func pinResult(_ input: ScreenshotPinInput) -> String {
        guard AppFeature.screenshot.isAvailable else { return "denied" }
        if !ScreenshotPinController.shared.pin(input: input) {
            if ScreenshotPinController.shared.locked { return "denied" }
            QuickToolHUD.show(icon: "pin.slash", message: pinText(.memory))
            return "failed"
        }
        return "success"
    }

    static func showMenu() {
        guard AppFeature.screenshot.isAvailable else { return }
        let menu = NSMenu()
        for action in allCases {
            menu.pinAction(action.title(language: L10n.shared.language)) { action.perform() }
            menu.items.last?.isEnabled = action.available
        }
        menu.autoenablesItems = false
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
}

struct ScreenshotWorkspaceMenu: View {
    @ObservedObject private var language = L10n.shared
    @ObservedObject private var board = ScreenshotWhiteboard.shared

    var body: some View {
        Menu {
            ForEach(ScreenshotWorkspaceAction.allCases, id: \.self) { action in
                Button {
                    appDelegate()?.closePopover()
                    DispatchQueue.main.async { action.perform() }
                } label: {
                    Label(action.title(language: language.language), systemImage: action.symbol)
                }
                .disabled(!action.available)
            }
        } label: {
            Label(pinText(.pins) + " · " + board.labels.title, systemImage: "pin")
        }
    }
}
