// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Combine
import Foundation

/// Owns the Carbon global hotkeys for verification-code accounts and pastes
/// the current live code into the focused app via `TransientPaste` with a
/// concealed pasteboard mark. Follows the `totpAuthenticator` feature's
/// availability and silences every key while a shortcut recorder is listening.
final class TOTPAuthenticatorHotkeyService: ObservableObject {
    static let shared = TOTPAuthenticatorHotkeyService()

    @Published private(set) var refusedAccountIDs: Set<UUID> = []
    /// Cached next available Command + Shift + 0-9 recommendation so 1-second
    /// countdown redraws never query WindowServer symbolic hotkeys.
    @Published private(set) var suggestedShortcut: GlobalShortcut?

    private var running = false
    private var hotkeys: [UUID: TOTPAccountHotkey] = [:]
    private var nextHotkeyID: UInt32 = 1
    private var captureObserver: NSObjectProtocol?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var pendingSystemRefresh: DispatchWorkItem?
    private var accountsCancellable: AnyCancellable?
    /// The Accessibility prompt fires at most once per launch; later attempts
    /// without Accessibility beep instead of nagging (PastePlain's pattern).
    private var promptedForAccessibility = false

    private var registeredCount: Int {
        hotkeys.keys.filter { !refusedAccountIDs.contains($0) }.count
    }

    private init() {
        captureObserver = NotificationCenter.default.addObserver(
            forName: ShortcutCapture.captureDidBeginNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.suspendShortcuts(reason: "shortcut_capture")
        }
        // Carbon registrations can stop delivering after sleep, screen lock or
        // a session change without returning an error. Rebuild them once the
        // system settles instead of trusting the held reference forever.
        let workspace = NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            workspace.addObserver(forName: NSWorkspace.didWakeNotification,
                                  object: nil, queue: .main) { [weak self] _ in
                self?.scheduleSystemRefresh(reason: "workspace_wake")
            },
            workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification,
                                  object: nil, queue: .main) { [weak self] _ in
                self?.scheduleSystemRefresh(reason: "screens_wake")
            },
            workspace.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification,
                                  object: nil, queue: .main) { [weak self] _ in
                self?.scheduleSystemRefresh(reason: "session_active")
            },
        ]
        distributedObservers = [
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("com.apple.screenIsUnlocked"),
                object: nil, queue: .main
            ) { [weak self] _ in
                self?.scheduleSystemRefresh(reason: "screen_unlocked")
            },
        ]
        accountsCancellable = TOTPAuthenticatorService.shared.$accounts
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncHotkeys()
                self?.refreshSuggestedShortcut()
            }
    }

    // MARK: - Lifecycle

    /// Called by `FeatureRuntime` at launch, when feature availability changes,
    /// after shortcut recording ends, and when the TOTP settings page appears.
    /// Always rebuilds the registrations: preferences are the source of truth,
    /// and a held `EventHotKeyRef` does not prove macOS still delivers it.
    func syncWithPreferences() {
        guard AppFeature.totpAuthenticator.isAvailable else {
            stop(reason: "feature_unavailable")
            return
        }
        running = true
        TOTPAuthenticatorService.shared.load()
        let gate = TOTPHotkeyGate.evaluate(
            running: running,
            featureAvailable: AppFeature.totpAuthenticator.isAvailable,
            recordingShortcut: ShortcutCapture.isCapturing
        )
        switch gate {
        case .ready:
            let previous = hotkeys.count
            suspendShortcuts(reason: "resync")
            syncHotkeys()
            refreshSuggestedShortcut()
            if previous > 0 || !hotkeys.isEmpty || !refusedAccountIDs.isEmpty {
                AppLog.notice(.totpHotkeys,
                              "hotkeys_resynced registered=\(registeredCount) refused=\(refusedAccountIDs.count) previous=\(previous)")
            }
        case .recordingShortcut:
            AppLog.notice(.totpHotkeys, "hotkeys_resync_deferred reason=\(gate.rawValue)")
            suspendShortcuts(reason: gate.rawValue)
            refreshSuggestedShortcut()
        case .featureUnavailable, .stopped:
            break
        }
    }

    func stop(reason: String = "requested") {
        let wasActive = running || !hotkeys.isEmpty || !refusedAccountIDs.isEmpty
        let registeredBeforeStop = registeredCount
        let refusedBeforeStop = refusedAccountIDs.count
        pendingSystemRefresh?.cancel()
        pendingSystemRefresh = nil
        running = false
        suspendShortcuts(reason: "stop:\(reason)")
        if wasActive {
            AppLog.notice(.totpHotkeys,
                          "service_stopped reason=\(reason) registered=\(registeredBeforeStop) refused=\(refusedBeforeStop)")
        }
        refusedAccountIDs.removeAll()
        suggestedShortcut = nil
    }

    func suspendShortcuts(reason: String = "requested") {
        guard !hotkeys.isEmpty else { return }
        let count = hotkeys.count
        for (id, hotkey) in hotkeys {
            hotkey.unregister()
            ShortcutRegistrationAudit.shared.clear(key: TOTPAuthenticatorService.shortcutStorageKey(id))
        }
        hotkeys.removeAll()
        AppLog.notice(.totpHotkeys, "hotkeys_suspended reason=\(reason) accounts=\(count)")
    }

    /// Coalesces the wake notifications that arrive together (for example
    /// screens waking and the session unlocking) into one rebuild after the
    /// system has settled.
    private func scheduleSystemRefresh(reason: String) {
        let gate = TOTPHotkeyGate.evaluate(
            running: running,
            featureAvailable: AppFeature.totpAuthenticator.isAvailable,
            recordingShortcut: ShortcutCapture.isCapturing
        )
        guard gate == .ready else { return }
        let accountCount = TOTPAuthenticatorService.shared.accounts
            .filter { $0.globalShortcut != nil }.count
        guard accountCount > 0 else { return }
        pendingSystemRefresh?.cancel()
        AppLog.notice(.totpHotkeys,
                      "hotkeys_refresh_scheduled reason=\(reason) accounts=\(accountCount)")
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingSystemRefresh = nil
            self.rebuildHotkeys(reason: reason)
        }
        pendingSystemRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func rebuildHotkeys(reason: String) {
        let gate = TOTPHotkeyGate.evaluate(
            running: running,
            featureAvailable: AppFeature.totpAuthenticator.isAvailable,
            recordingShortcut: ShortcutCapture.isCapturing
        )
        guard gate == .ready else {
            AppLog.notice(.totpHotkeys,
                          "hotkeys_refresh_skipped reason=\(reason) cause=\(gate.rawValue)")
            return
        }
        let previous = hotkeys.count
        suspendShortcuts(reason: reason)
        syncHotkeys()
        AppLog.notice(.totpHotkeys,
                      "hotkeys_refreshed reason=\(reason) registered=\(registeredCount) refused=\(refusedAccountIDs.count) previous=\(previous)")
    }

    // MARK: - Shortcut editing & conflict checks

    func refreshSuggestedShortcut() {
        guard AppFeature.totpAuthenticator.isAvailable else {
            suggestedShortcut = nil
            return
        }
        suggestedShortcut = recommendedShortcut(excluding: nil)
    }

    func recommendedShortcut(excluding accountID: UUID?) -> GlobalShortcut? {
        let liveEntries = SymbolicHotKeys.liveEntries()
        let symbolic = GlobalShortcut.systemSymbolicHotKeys
        return TOTPAuthenticatorService.shared.recommendedShortcut(excluding: accountID) { candidate in
            conflictMessage(for: candidate, excluding: accountID) == nil
                && !GlobalShortcut.conflictsWithSystemShortcut(candidate,
                                                               liveEntries: liveEntries,
                                                               symbolicHotKeys: symbolic)
        }
    }

    func conflictMessage(for shortcut: GlobalShortcut, excluding accountID: UUID?) -> String? {
        let strings = L10n.shared.s
        if let other = TOTPAuthenticatorService.shared.conflictingAccount(for: shortcut, excluding: accountID) {
            return String(format: strings.shortcutConflictFormat, other.displayName)
        }
        if let role = GlobalShortcutRole.conflict(for: shortcut, excluding: nil) {
            return String(format: strings.shortcutConflictFormat, role.title(strings))
        }
        return nil
    }

    func takeOverDecision(for shortcut: GlobalShortcut,
                          accountID: UUID?,
                          currentShortcut: GlobalShortcut?) -> RecorderTakeOverDecision {
        let takenOver = accountID.map {
            SystemShortcutTakeover.isTakenOver(TOTPAuthenticatorService.shortcutStorageKey($0),
                                               for: shortcut)
        } ?? false
        return SystemShortcutTakeoverSupport.recorderDecision(
            shortcut: shortcut,
            conflictsWithMacOS: SystemShortcutTakeover.conflictsWithMacOS(shortcut),
            takenOver: takenOver,
            current: currentShortcut)
    }

    @discardableResult
    func setShortcut(_ shortcut: GlobalShortcut?,
                     for id: UUID,
                     takeOverSystem: Bool = false) -> String? {
        guard AppFeature.totpAuthenticator.isAvailable else { return nil }
        let storageKey = TOTPAuthenticatorService.shortcutStorageKey(id)
        guard let shortcut else {
            SystemShortcutTakeover.setTakeOver(storageKey, false)
            TOTPAuthenticatorService.shared.setShortcut(nil, for: id)
            syncHotkeys()
            refreshSuggestedShortcut()
            return nil
        }
        guard shortcut.isValid else {
            return L10n.shared.s.shortcutInvalid
        }
        if let conflict = conflictMessage(for: shortcut, excluding: id) {
            return conflict
        }
        if takeOverSystem {
            SystemShortcutTakeover.setTakeOver(storageKey, true, shortcut: shortcut)
        } else {
            let current = TOTPAuthenticatorService.shared.accounts
                .first(where: { $0.id == id })?.globalShortcut
            switch takeOverDecision(for: shortcut, accountID: id, currentShortcut: current) {
            case .offer:
                return String(format: L10n.shared.s.shortcutConflictFormat, "macOS")
            case .save(let clearTakeOver):
                if clearTakeOver { SystemShortcutTakeover.setTakeOver(storageKey, false) }
            }
        }
        guard TOTPAuthenticatorService.shared.setShortcut(shortcut, for: id) else {
            return L10n.shared.s.shortcutInvalid
        }
        syncHotkeys()
        refreshSuggestedShortcut()
        return nil
    }

    /// Completes a system-shortcut take-over for an account that was just created
    /// in the Add sheet with a macOS-conflicting shortcut.
    func applySystemTakeOverIfNeeded(_ shortcut: GlobalShortcut?, for id: UUID, takeOver: Bool) {
        guard takeOver, let shortcut else { return }
        SystemShortcutTakeover.setTakeOver(TOTPAuthenticatorService.shortcutStorageKey(id),
                                           true,
                                           shortcut: shortcut)
        syncHotkeys()
        refreshSuggestedShortcut()
    }

    func clearShortcut(for id: UUID) {
        _ = setShortcut(nil, for: id)
    }

    // MARK: - Registration

    private func syncHotkeys() {
        let gate = TOTPHotkeyGate.evaluate(
            running: running,
            featureAvailable: AppFeature.totpAuthenticator.isAvailable,
            recordingShortcut: ShortcutCapture.isCapturing
        )
        guard gate == .ready else {
            suspendShortcuts(reason: gate.rawValue)
            return
        }
        let accounts = TOTPAuthenticatorService.shared.accounts
        var wanted = Set<UUID>()
        var refused = Set<UUID>()
        for account in accounts {
            let storageKey = TOTPAuthenticatorService.shortcutStorageKey(account.id)
            guard let shortcut = account.globalShortcut else {
                ShortcutRegistrationAudit.shared.clear(key: storageKey)
                continue
            }
            wanted.insert(account.id)
            let hotkey: TOTPAccountHotkey
            if let existing = hotkeys[account.id] {
                hotkey = existing
            } else {
                let hotkeyID = nextHotkeyID
                nextHotkeyID &+= 1
                hotkey = TOTPAccountHotkey(id: hotkeyID)
                let accountID = account.id
                hotkey.onPress = { [weak self] in self?.pasteCode(for: accountID) }
                hotkeys[account.id] = hotkey
            }
            let accountTag = account.id.uuidString.prefix(8)
            switch hotkey.sync(enabled: true, shortcut: shortcut, storageKey: storageKey) {
            case .registered:
                ShortcutRegistrationAudit.shared.report(key: storageKey, failed: false)
                AppLog.notice(.totpHotkeys,
                              "shortcut_registered account=\(accountTag) shortcut=\(shortcut.storageValue)")
            case .unchanged:
                ShortcutRegistrationAudit.shared.report(key: storageKey, failed: false)
            case .refused(let status):
                refused.insert(account.id)
                ShortcutRegistrationAudit.shared.report(key: storageKey, failed: true) { [weak self] in
                    self?.syncWithPreferences()
                }
                AppLog.notice(.totpHotkeys,
                              "shortcut_refused account=\(accountTag) shortcut=\(shortcut.storageValue) status=\(status)")
            }
        }
        let existingIDs = Set(accounts.map(\.id))
        for (id, hotkey) in hotkeys where !wanted.contains(id) {
            hotkey.unregister()
            hotkeys.removeValue(forKey: id)
            let storageKey = TOTPAuthenticatorService.shortcutStorageKey(id)
            ShortcutRegistrationAudit.shared.clear(key: storageKey)
            if !existingIDs.contains(id) {
                SystemShortcutTakeover.setTakeOver(storageKey, false)
            }
        }
        if refusedAccountIDs != refused {
            refusedAccountIDs = refused
        }
    }

    // MARK: - Pasting

    func pasteCode(for id: UUID) {
        let accountTag = id.uuidString.prefix(8)
        AppLog.notice(.totpHotkeys, "hotkey_pressed account=\(accountTag)")
        let gate = TOTPHotkeyGate.evaluate(
            running: running,
            featureAvailable: AppFeature.totpAuthenticator.isAvailable,
            recordingShortcut: ShortcutCapture.isCapturing
        )
        guard gate == .ready else {
            AppLog.notice(.totpHotkeys, "paste_ignored account=\(accountTag) reason=\(gate.rawValue)")
            return
        }
        guard let account = TOTPAuthenticatorService.shared.accounts.first(where: { $0.id == id }),
              let shortcut = account.globalShortcut
        else {
            AppLog.notice(.totpHotkeys, "paste_ignored account=\(accountTag) reason=account_or_shortcut_missing")
            return
        }

        let strings = FeatureStrings.totpAuthenticator(L10n.shared.language)
        guard let code = TOTPAuthenticatorService.shared.code(for: account) else {
            AppLog.notice(.totpHotkeys, "paste_failed account=\(accountTag) reason=no_secret")
            NSSound.beep()
            QuickToolHUD.show(icon: AppFeature.totpAuthenticator.symbolName,
                              message: strings.noSecret)
            return
        }

        // Without Accessibility the synthesized ⌘V can never be posted: prompt
        // once per launch and beep afterwards, matching PastePlainService.
        guard AXIsProcessTrusted() else {
            if promptedForAccessibility {
                AppLog.notice(.totpHotkeys,
                              "paste_failed account=\(accountTag) reason=accessibility_not_granted prompt=already_shown")
                NSSound.beep()
            } else {
                promptedForAccessibility = true
                AppLog.notice(.totpHotkeys,
                              "paste_failed account=\(accountTag) reason=accessibility_not_granted prompt=requested")
                Permissions.shared.requestAccessibility()
            }
            return
        }

        var releaseHotkey = false
        let willPostShortcut = { [weak self] in
            guard let self else { return }
            releaseHotkey = shortcut.isStandardPasteCommand
            if releaseHotkey { self.hotkeys[id]?.unregister() }
        }
        let restoreHotkey = { [weak self] in
            if releaseHotkey { self?.syncHotkeys() }
        }
        let started = TransientPaste.shared.paste(
            code,
            concealed: true,
            willPostShortcut: willPostShortcut,
            didPostShortcut: {
                restoreHotkey()
                AppLog.notice(.totpHotkeys, "paste_posted account=\(accountTag)")
                QuickToolHUD.show(icon: AppFeature.totpAuthenticator.symbolName,
                                  message: strings.pasted)
            },
            didFail: {
                restoreHotkey()
                AppLog.notice(.totpHotkeys, "paste_failed account=\(accountTag) reason=shortcut_not_posted")
                NSSound.beep()
            }
        )
        if !started {
            AppLog.notice(.totpHotkeys, "paste_failed account=\(accountTag) reason=paste_busy")
            NSSound.beep()
        }
    }
}

/// One Carbon global hotkey per verification-code account, sharing one event
/// handler. Mirrors `DisplayPresetHotkey` with its own signature `'VUTP'`.
private final class TOTPAccountHotkey {
    enum SyncResult: Equatable {
        case registered
        case unchanged
        case refused(OSStatus)
    }

    private static var instances: [UInt32: TOTPAccountHotkey] = [:]
    private static var sharedHandler: EventHandlerRef?
    private static let signature: OSType = 0x5655_5450 // 'VUTP'

    private let hotKeyID: UInt32
    private var hotKeyRef: EventHotKeyRef?
    private var registeredShortcut: GlobalShortcut?
    private var claimedKey: String?
    var onPress: (() -> Void)?

    init(id: UInt32) {
        hotKeyID = id
    }

    @discardableResult
    func sync(enabled: Bool, shortcut: GlobalShortcut, storageKey: String) -> SyncResult {
        guard enabled else {
            unregister()
            return .unchanged
        }
        if hotKeyRef != nil, registeredShortcut == shortcut { return .unchanged }
        unregister()
        Self.installSharedHandlerIfNeeded()
        Self.instances[hotKeyID] = self
        let id = EventHotKeyID(signature: Self.signature, id: hotKeyID)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(shortcut.carbonKeyCode,
                                         shortcut.carbonModifiers,
                                         id, GetEventDispatcherTarget(), 0, &ref)
        guard status == noErr, let ref else {
            registeredShortcut = nil
            Self.instances.removeValue(forKey: hotKeyID)
            return .refused(status == noErr ? OSStatus(paramErr) : status)
        }
        hotKeyRef = ref
        registeredShortcut = shortcut
        claimedKey = storageKey
        SystemShortcutTakeover.claim(storageKey, shortcut: shortcut)
        return .registered
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let claimedKey { SystemShortcutTakeover.release(claimedKey) }
        claimedKey = nil
        hotKeyRef = nil
        registeredShortcut = nil
        Self.instances.removeValue(forKey: hotKeyID)
    }

    private static func installSharedHandlerIfNeeded() {
        guard sharedHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ -> OSStatus in
            var id = EventHotKeyID()
            if let event {
                GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                  EventParamType(typeEventHotKeyID), nil,
                                  MemoryLayout<EventHotKeyID>.size, nil, &id)
            }
            guard id.signature == TOTPAccountHotkey.signature,
                  let instance = TOTPAccountHotkey.instances[id.id]
            else { return OSStatus(eventNotHandledErr) }
            DispatchQueue.main.async { instance.onPress?() }
            return noErr
        }, 1, &spec, nil, &sharedHandler)
    }
}
