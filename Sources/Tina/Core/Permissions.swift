// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import AVFoundation
import Combine
import CoreGraphics
import EventKit
import Speech
import UserNotifications

/// Central place to check, request and watch the TCC permissions the app uses.
/// Accessibility powers the scroll inverter and the switcher's event tap;
/// Screen Recording powers window titles and thumbnails in the switcher.
final class Permissions: ObservableObject {
    static let shared = Permissions()

    static var supportsScopedAccess: Bool { PrivacySettings.supportsScopedAccess }
    @Published private(set) var accessibilityScope: AccessibilityScope = .missing
    var accessibility: Bool { accessibilityScope.isGranted }
    var accessibilityIsPartial: Bool { accessibilityScope == .partial }
    @Published private(set) var screenRecording = false
    /// Input Monitoring is needed only by the recorder's optional key overlay:
    /// macOS withholds key events from a listen-only tap without it.
    @Published private(set) var inputMonitoring = false

    @Published private(set) var diskAccess = DiskAccess()
    var fullDiskAccess: Bool { diskAccess.full == true }
    var fullDiskAccessIsLimited: Bool { diskAccess.limited }
    var diskAccessIsUnknown: Bool { diskAccess.full == nil }
    private var diskSurfaces: Set<UUID> = []
    private var watchingTrash = false
    private var diskRevision = 0
    private let diskQueue = DispatchQueue(label: "com.tina.disk-permissions", qos: .utility)
    /// Refreshed inside refresh() only (launch and activation); notifications
    /// have no cheap poll and the portal calls refresh() when it appears.
    @Published private(set) var notifications: NotificationPermissionState = .unknown
    /// Camera access for the preview mirror. The status read is free, so it
    /// rides the same refresh() moments as the rest.
    @Published private(set) var camera: CameraPermissionState = .unknown
    private let calendarReader = CalendarPermissionReader()
    @Published private(set) var calendarAccess: EKAuthorizationStatus?
    @Published private(set) var requestingCalendar = false
    @Published private(set) var calendarRequestFailed = false
    private var calendarPermissionResolution: TimeInterval?

    var keepsCalendarPrompt: Bool {
        NotchSupport.keepsPermissionSurface(requesting: requestingCalendar,
                                            resolvedAt: calendarPermissionResolution,
                                            now: ProcessInfo.processInfo.systemUptime)
    }
    /// Optional microphone access, used only while a recording that asked for
    /// it is active.
    @Published private(set) var microphone: MicrophonePermissionState = .unknown
    /// The per-app Speech Recognition grant the live captions need. The
    /// system's own Dictation switch is separate and is checked by the
    /// caption service when listening starts.
    @Published private(set) var speechRecognition: SpeechPermissionState = .unknown

    enum NotificationPermissionState {
        case granted, denied, undetermined, unknown
    }

    enum CameraPermissionState {
        case granted, denied, undetermined, unknown
    }

    enum MicrophonePermissionState {
        case granted, denied, undetermined, unknown
    }

    enum SpeechPermissionState {
        case granted, denied, restricted, undetermined, unknown
    }

    private var activePermissionTimer: Timer?
    private var activationObserver: NSObjectProtocol?
    private var defaultsObserver: NSObjectProtocol?
    private var permissionSurfaceDemands: Set<UUID> = []
    private var settingsPermissionSurfaceDemands: Set<UUID> = []
    private var currentPollInterval: TimeInterval?

    private init() {
        // Seed cheap, side-effect-free TCC flags synchronously so `syncAtLaunch()`
        // sees real initial grants immediately instead of syncing every feature
        // once as `false` and a second time on the next main-queue turn.
        accessibilityScope = AccessibilityScope.current()
        screenRecording = CGPreflightScreenCaptureAccess()
        inputMonitoring = CGPreflightListenEventAccess()
        AppLog.notice(.permissions,
                      "permissions_initial accessibility=\(accessibilityScope) screenRecording=\(screenRecording) inputMonitoring=\(inputMonitoring)")
        refresh()
        // Watch Accessibility and Screen Recording only while a running
        // feature or visible permission surface can use the result. One-shot
        // tools refresh when invoked, so their mere availability must not keep
        // a timer alive in the background.
        scheduleActivePermissionPolling()
        // Re-check everything the instant the user returns from System Settings
        // (e.g. after relaunching for Full Disk Access), so the state reflects
        // immediately instead of waiting for the next poll.
        activationObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                                    object: nil, queue: .main) { [weak self] _ in
            self?.refresh()
            self?.scheduleActivePermissionPolling()
        }
        // A preference written away from the main thread must not wait for
        // it here (see `DefaultsChangeObserver`).
        defaultsObserver = DefaultsChangeObserver.observe { [weak self] in
            self?.scheduleActivePermissionPolling()
        }
    }

    deinit {
        activePermissionTimer?.invalidate()
        if let activationObserver { NotificationCenter.default.removeObserver(activationObserver) }
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
    }

    private var desiredPollInterval: TimeInterval? {
        let accessibilityIsNeeded = AppFeature.activeFeatures(using: .accessibility)
            .contains { $0.monitorsPermissionChanges }
        let screenRecordingIsNeeded = AppFeature.activeFeatures(using: .screenRecording)
            .contains { $0.monitorsPermissionChanges }
        return PermissionPollingSupport.interval(
            visibleSurfaceCount: permissionSurfaceDemands.count,
            accessibilityIsNeeded: accessibilityIsNeeded,
            screenRecordingIsNeeded: screenRecordingIsNeeded,
            accessibilityIsGranted: accessibility,
            screenRecordingIsGranted: screenRecording)
    }

    private func scheduleActivePermissionPolling() {
        let interval = desiredPollInterval
        guard interval != currentPollInterval else { return }
        currentPollInterval = interval
        activePermissionTimer?.invalidate()
        activePermissionTimer = nil
        guard let interval else { return }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.refreshActivePermissions()
        }
        timer.tolerance = interval * 0.4
        RunLoop.main.add(timer, forMode: .common)
        activePermissionTimer = timer
    }

    /// Visible permission UI owns a stable demand identifier so repeated
    /// SwiftUI appearances cannot accidentally leave an unbalanced timer.
    func setActivePermissionSurface(_ id: UUID, visible: Bool, inSettings: Bool = false) {
        if visible {
            if inSettings {
                guard SettingsWindowVisibility.shared.isOpen else { return }
                settingsPermissionSurfaceDemands.insert(id)
            }
            permissionSurfaceDemands.insert(id)
            refreshActivePermissions()
        } else {
            permissionSurfaceDemands.remove(id)
            settingsPermissionSurfaceDemands.remove(id)
        }
        scheduleActivePermissionPolling()
    }

    func clearSettingsPermissionSurfaces() {
        permissionSurfaceDemands.subtract(settingsPermissionSurfaceDemands)
        settingsPermissionSurfaceDemands.removeAll()
        scheduleActivePermissionPolling()
    }

    /// Disk checks are only needed by visible disk tools and the opt-in Trash watcher.
    func refresh() {
        refreshActivePermissions()
        refreshNotificationPermission()
        refreshCameraPermission()
        if !requestingCalendar {
            calendarReader.refresh { [weak self] status in
                guard let self, !self.requestingCalendar, self.calendarAccess != status else { return }
                self.calendarAccess = status
            }
        }
        refreshMicrophonePermission()
        refreshSpeechPermission()
        refreshDiskAccess()
    }

    func setDiskSurface(_ id: UUID, visible: Bool) {
        if visible {
            if diskSurfaces.insert(id).inserted { refreshDiskAccess() }
        } else {
            diskSurfaces.remove(id)
        }
    }

    func setTrashMonitoring(_ enabled: Bool) {
        guard enabled != watchingTrash else { return }
        watchingTrash = enabled
        diskRevision &+= 1
        if !enabled, diskAccess.trash != .unknown { diskAccess.trash = .unknown }
        refreshDiskAccess()
    }

    private func refreshDiskAccess() {
        guard watchingTrash || !diskSurfaces.isEmpty else { return }
        diskRevision &+= 1
        let revision = diskRevision
        let watch = watchingTrash
        diskQueue.async { [weak self] in
            let result = DiskAccess.read(watchingTrash: watch, fullAccess: PermissionPreflight.fullDiskAccess) {
                let home = FileManager.default.homeDirectoryForCurrentUser
                return TrashAccess.check(UninstallerSupport.trashURL(home: home))
            }
            DispatchQueue.main.async { [weak self] in
                // Ignore a check that finished after the watcher was turned off.
                guard let self, self.diskRevision == revision, self.diskAccess != result else { return }
                self.diskAccess = result
                AppLog.notice(.permissions,
                              "permission_changed kind=diskAccess full=\(String(describing: result.full)) trash=\(result.trash)")
            }
        }
    }

    private func refreshCameraPermission() {
        let state: CameraPermissionState
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: state = .granted
        case .denied, .restricted: state = .denied
        case .notDetermined: state = .undetermined
        @unknown default: state = .unknown
        }
        DispatchQueue.main.async {
            if self.camera != state {
                self.camera = state
                AppLog.notice(.permissions, "permission_changed kind=camera state=\(state)")
            }
        }
    }

    private func refreshMicrophonePermission() {
        let state: MicrophonePermissionState
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: state = .granted
        case .denied, .restricted: state = .denied
        case .notDetermined: state = .undetermined
        @unknown default: state = .unknown
        }
        DispatchQueue.main.async {
            if self.microphone != state {
                self.microphone = state
                AppLog.notice(.permissions, "permission_changed kind=microphone state=\(state)")
            }
        }
    }

    private func refreshSpeechPermission() {
        let state: SpeechPermissionState
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: state = .granted
        case .denied: state = .denied
        case .restricted: state = .restricted
        case .notDetermined: state = .undetermined
        @unknown default: state = .unknown
        }
        DispatchQueue.main.async {
            if self.speechRecognition != state {
                self.speechRecognition = state
                AppLog.notice(.permissions, "permission_changed kind=speechRecognition state=\(state)")
            }
        }
    }

    private func refreshNotificationPermission() {
        // Asking the system for the notification centre ends the process
        // outright when it cannot resolve this app, which is what happens
        // when the bundle is replaced or moved out from under a running copy.
        // An update does exactly that, so reporting nothing beats dying.
        guard Bundle.main.bundleIdentifier != nil,
              FileManager.default.fileExists(atPath: Bundle.main.bundlePath) else {
            if notifications != .unknown { notifications = .unknown }
            return
        }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let state: NotificationPermissionState
            switch settings.authorizationStatus {
            case .authorized, .provisional: state = .granted
            case .denied: state = .denied
            case .notDetermined: state = .undetermined
            @unknown default: state = .unknown
            }
            DispatchQueue.main.async {
                if self?.notifications != state {
                    self?.notifications = state
                    AppLog.notice(.permissions, "permission_changed kind=notifications state=\(state)")
                }
            }
        }
    }

    /// Accessibility and Screen Recording only — free, side-effect-free checks
    /// suitable for frequent polling.
    private func refreshActivePermissions() {
        let ax = AccessibilityScope.current()
        let sr = CGPreflightScreenCaptureAccess()
        let im = CGPreflightListenEventAccess()
        DispatchQueue.main.async {
            if self.accessibilityScope != ax {
                self.accessibilityScope = ax
                AppLog.notice(.permissions,
                              "permission_changed kind=accessibility granted=\(ax.isGranted) partial=\(ax == .partial)")
            }
            if self.screenRecording != sr {
                self.screenRecording = sr
                AppLog.notice(.permissions, "permission_changed kind=screenRecording granted=\(sr)")
            }
            if self.inputMonitoring != im {
                self.inputMonitoring = im
                AppLog.notice(.permissions, "permission_changed kind=inputMonitoring granted=\(im)")
            }
            // A flip can change which cadence applies (e.g. the last grant
            // landed while the app was in the background).
            self.scheduleActivePermissionPolling()
        }
    }

    /// Several feature switches call this unconditionally. A partial grant
    /// is a valid choice, not an invitation to prompt for more on every toggle.
    func requestAccessibility() {
        guard !AXIsProcessTrusted() else {
            refreshActivePermissions()
            return
        }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        refreshActivePermissions()
        if !trusted { PermissionGuideOverlay.shared.show(for: .accessibility) }
    }

    /// Shows the system Screen Recording prompt (once per TCC reset) and
    /// floats the guide card, like the Accessibility path.
    func requestScreenRecording() {
        CGRequestScreenCaptureAccess()
        refreshActivePermissions()
        if !screenRecording {
            PermissionGuideOverlay.shared.show(for: .screenRecording)
        }
    }

    /// Shows the system Input Monitoring prompt (once per TCC reset) and opens
    /// the pane while the grant is missing. Unlike Screen Recording, the
    /// grant starts working in this process without a relaunch.
    func requestInputMonitoring() {
        _ = CGRequestListenEventAccess()
        refreshActivePermissions()
        if !inputMonitoring {
            openInputMonitoringSettings()
        }
    }

    /// Drops this app's entry from the list and asks again. The entry macOS
    /// keeps is bound to the app's code signature, so a copy signed
    /// differently (a local build, an update signed another way) finds the
    /// switch on and the permission gone; nothing short of removing the entry
    /// makes the system ask afresh. `tccutil` does that for the calling
    /// user's own entries with no privilege, and is the command Apple
    /// documents for the purpose.
    func startOver(_ kind: PermissionKind) {
        guard kind == .accessibility || kind == .screenRecording,
              let bundleID = Bundle.main.bundleIdentifier else { return }
        let service = kind == .accessibility ? "Accessibility" : "ScreenCapture"
        // Off the main thread through the bounded runner, like
        // `SelfUninstall.resetTCC`: a stuck tccutil must not hang the UI. The
        // hop back also lets the button's click finish before the card that
        // holds the button is rebuilt by the new request.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // A grant may have landed between the guide showing and this click.
            if kind == .accessibility ? AXIsProcessTrusted() : CGPreflightScreenCaptureAccess() {
                DispatchQueue.main.async { [weak self] in self?.refreshActivePermissions() }
                return
            }
            _ = Shell.run("/usr/bin/tccutil", ["reset", service, bundleID])
            DispatchQueue.main.async {
                guard let self else { return }
                self.refreshActivePermissions()
                if kind == .accessibility { self.requestAccessibility() } else { self.requestScreenRecording() }
            }
        }
    }

    func openAccessibilitySettings() {
        open(pane: "Privacy_Accessibility")
    }

    func openScreenRecordingSettings() {
        open(pane: "Privacy_ScreenCapture")
    }

    func openInputMonitoringSettings() {
        open(pane: "Privacy_ListenEvent")
    }

    /// Shows the system prompt. The completion runs on the main queue with
    /// the refreshed state, which is also what the user sees in the caption
    /// settings row.
    func requestSpeechRecognition(completion: ((SpeechPermissionState) -> Void)? = nil) {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                self.refreshSpeechPermission()
                let state: SpeechPermissionState
                switch status {
                case .authorized: state = .granted
                case .denied: state = .denied
                case .restricted: state = .restricted
                case .notDetermined: state = .undetermined
                @unknown default: state = .unknown
                }
                completion?(state)
            }
        }
    }

    func openSpeechRecognitionSettings() {
        open(pane: "Privacy_SpeechRecognition")
    }

    func openFullDiskAccessSettings() {
        open(pane: "Privacy_AllFiles")
    }

    func openLocalNetworkSettings() {
        if #available(macOS 15, *) { open(pane: "Privacy_LocalNetwork") }
    }

    func openFilesAndFoldersSettings() {
        open(pane: "Privacy_FilesAndFolders")
    }

    func requestFullDiskAccess() {
        guard !Self.supportsScopedAccess else {
            openFullDiskAccessSettings()
            return
        }
        // On older systems a protected access can add this app to the list.
        // Use only the directory the uninstaller actually watches.
        diskQueue.async {
            let home = FileManager.default.homeDirectoryForCurrentUser
            _ = TrashAccess.check(UninstallerSupport.trashURL(home: home))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                self.openFullDiskAccessSettings()
            }
        }
    }

    /// Reading calendar events requires full access even though the app never writes them.
    func requestCalendar() {
        guard !requestingCalendar else { return }
        requestingCalendar = true
        calendarRequestFailed = false
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let store = EKEventStore()
            store.requestFullAccessToEvents { [weak self, store] _, error in
                _ = store
                DispatchQueue.main.async { [weak self] in
                    self?.calendarReader.refresh { [weak self] status in
                        guard let self else { return }
                        self.calendarPermissionResolution = ProcessInfo.processInfo.systemUptime
                        self.calendarRequestFailed = NotchCalendarSupport.requestFailed(status: status, hasError: error != nil)
                        self.calendarAccess = status
                        self.requestingCalendar = false
                    }
                }
            }
        }
    }

    func openCalendarSettings() {
        open(pane: "Privacy_Calendars")
    }

    func requestCamera() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    func requestMicrophone(completion: ((Bool) -> Void)? = nil) {
        AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
            DispatchQueue.main.async {
                self?.microphone = granted ? .granted : .denied
                completion?(granted)
            }
        }
    }

    func openCameraSettings() {
        open(pane: "Privacy_Camera")
    }

    func openMicrophoneSettings() {
        open(pane: "Privacy_Microphone")
    }

    func openNotificationSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!
        NSWorkspace.shared.open(url)
    }

    func openAutomationSettings() {
        open(pane: "Privacy_Automation")
    }

    func openAudioCaptureSettings() {
        open(pane: "Privacy_AudioCapture")
    }

    func openAppManagementSettings() {
        let pane = URL(string:
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AppBundles")!
        if NSWorkspace.shared.open(pane) { return }

        // A general Privacy & Security page is still useful if a future macOS
        // version stops accepting the pane identifier.
        let fallback = URL(string: "x-apple.systempreferences:com.apple.preference.security")!
        NSWorkspace.shared.open(fallback)
    }

    private func open(pane: String) {
        let url = PrivacySettings.url(for: pane)
        if !NSWorkspace.shared.open(url), url != PrivacySettings.overview {
            NSWorkspace.shared.open(PrivacySettings.overview)
        }
    }

    // MARK: - Automation (Apple Events)

    enum AutomationTarget: String, CaseIterable {
        case finder = "com.apple.finder"
    }

    enum AutomationStatus {
        case granted, denied, undetermined, notDeterminable
    }

    /// Never prompts (askUserIfNeeded false). A target that is not running
    /// cannot be checked and reads as notDeterminable. Call off the main
    /// thread; the check can block briefly.
    static func automationStatus(for target: AutomationTarget) -> AutomationStatus {
        var descriptor = AEAddressDesc()
        let bundleID = target.rawValue
        let created = bundleID.withCString { pointer in
            AECreateDesc(typeApplicationBundleID, pointer, bundleID.utf8.count, &descriptor)
        }
        guard created == noErr else { return .notDeterminable }
        defer { AEDisposeDesc(&descriptor) }
        switch AEDeterminePermissionToAutomateTarget(&descriptor, typeWildCard, typeWildCard, false) {
        case noErr: return .granted
        case OSStatus(errAEEventNotPermitted): return .denied
        case OSStatus(errAEEventWouldRequireUserConsent): return .undetermined
        default: return .notDeterminable
        }
    }
}
