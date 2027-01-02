// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import FinderSync
import Carbon
import Security

/// No watcher or polling is needed: Finder invokes the feature on demand.
enum FinderNewFileService {
    private static var replayGuard = FinderNewFileReplayGuard()
    private static let io = FinderNewFileIO()
    // Main-thread state: don't accept a queued Finder action while permissions
    // or the app itself are being removed.
    private static var tearingDown = false
    private static var quitting = false
    private static var destinationPanel: NSOpenPanel?

    static var enabled: Bool {
        !tearingDown && AppFeature.finderNewFile.isAvailable
            && UserDefaults.standard.bool(forKey: DefaultsKey.finderNewFileEnabled)
    }

    static var items: [FinderNewFileItem] { configuredItems() }

    static func configuredItems(raw: String? = nil, defaults: UserDefaults = .standard) -> [FinderNewFileItem] {
        FinderNewFileItem.items(raw ?? defaults.string(forKey: DefaultsKey.finderNewFileItems) ?? "",
            legacySelection: defaults.string(forKey: DefaultsKey.finderNewFileKinds),
            legacyCustom: defaults.string(forKey: DefaultsKey.finderNewFileCustomItems) ?? "[]")
    }

    static func syncWithPreferences() {
        publish(enabled: enabled, includeLocalSend: !tearingDown,
                includeQuarantine: !tearingDown && AppFeature.diskImageInstaller.isAvailable)
    }

    static func suspend() {
        publish(enabled: false, includeLocalSend: false, includeQuarantine: false)
    }

    static func beginSystemTeardown() {
        tearingDown = true
        io.suspend()
        suspend()
    }

    static func endSystemTeardown() {
        tearingDown = false
        io.resume()
        syncWithPreferences()
    }

    /// Called on the teardown worker after admission has stopped. A file
    /// write already in progress may finish before permissions/data are removed.
    static func waitForPendingIO() { io.waitUntilIdle() }

    // Normal quit differs from a permission reset: accepted requests keep
    // their generation and finish, but new work cannot enter. Do not hide
    // the persisted menu: the extension can launch the host again later.
    static func beginTermination() -> Bool {
        quitting = true
        cancelDestinationPanel()
        return !io.isIdle
    }

    static func finishPendingIOBeforeTermination(_ completion: @escaping () -> Void) {
        io.whenIdle(completion)
    }

    static func cancelTermination() { quitting = false }

    static var acceptsTemplateEdits: Bool { io.ticket != nil }
    static var acceptsNewWork: Bool { !quitting && acceptsTemplateEdits }

    static func removeTemplate(_ template: FinderNewFileItem.Template) {
        io.enqueue { FinderNewFileTemplateStore.remove(template) }
    }

    static func importTemplate(_ source: URL,
                               completion: @escaping (Result<FinderNewFileItem.Template, Error>) -> Void) {
        guard acceptsNewWork, let ticket = io.ticket else {
            completion(.failure(CocoaError(.userCancelled)))
            return
        }
        io.enqueue({
            Result { () throws -> FinderNewFileItem.Template in
                guard io.isCurrent(ticket) else { throw CocoaError(.userCancelled) }
                return try FinderNewFileTemplateStore.importFile(source)
            }
        }, completion: { result in
            guard io.isCurrent(ticket) else {
                if case .success(let template) = result { removeTemplate(template) }
                completion(.failure(CocoaError(.userCancelled)))
                return
            }
            completion(result)
        })
    }

    /// Finder Sync enablement is a PlugInKit user election, not a TCC grant.
    /// Only an explicit Clear all permissions/uninstall may change it.
    static func clearExtensionPermission() -> Bool {
        #if TINA_DEVELOPMENT
        let id = "com.tina.utils.dev.finder-new-file"
        #else
        let id = "com.tina.utils.finder-new-file"
        #endif
        // Use the exact identifier and verify the system election, rather
        // than relying on a potentially stale FinderSync enablement query.
        let ignored = FinderNewFileExtensionElection.ensureIgnored(identifier: id) { arguments in
            let result = Shell.run("/usr/bin/pluginkit", arguments)
            if result.status != 0 {
                AppLog.error(.finder, "Finder extension reset failed status=\(result.status)")
            }
            return result
        }
        AppLog.notice(.finder, "Finder extension reset id=\(id) result=\(ignored ? "confirmed" : "unconfirmed")")
        return ignored
    }

    private static func publish(enabled: Bool, includeLocalSend: Bool, includeQuarantine: Bool) {
        if !enabled { cancelDestinationPanel() }
        let language = L10n.shared.language
        let strings = FeatureStrings.finderNewFile(language)
        let snapshot = FinderNewFileSnapshot(enabled: enabled, language: language.rawValue,
            entries: enabled ? items.filter(\.isEnabled).map { $0.menuItem(strings) } : [],
            localSendTitle: includeLocalSend && LocalSendEntry.isEnabled ? LocalSendStrings.text(.sendViaLocalSend, language: language) : nil,
            quarantineTitle: includeQuarantine ? FeatureStrings.diskImageInstaller(language).finderMenuTitle : nil)
        do { try FinderNewFileExchange.publish(snapshot) }
        catch { AppLog.error(.finder, "Finder menu preferences could not be shared: \(AppLog.errorSummary(error))") }
    }

    /// Reports the system's enablement state, not whether Finder has launched the extension process.
    static var extensionEnabled: Bool { FIFinderSyncController.isExtensionEnabled }

    static func openExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    /// Capture the OS sender synchronously, before leaving the Apple event.
    static func handleOpenURLs(_ urls: [URL]) {
        guard !quitting, !tearingDown else { return }
        let send = urls.count == 1 && LocalSendEntry.isEnabled ? FinderLocalSendRequest.decode(urls[0]) : nil
        let requests = enabled ? urls.compactMap { FinderNewFileRequest.decode($0) } : []
        let quarantine = urls.count == 1 && AppFeature.diskImageInstaller.isAvailable
            ? FinderQuarantineRequest.decode(urls[0]) : nil
        guard send != nil || !requests.isEmpty || quarantine != nil else { return }
        guard FinderNewFileSender.isEmbeddedExtension() else {
            AppLog.error(.finder, "Finder rejected unauthenticated Apple event")
            return
        }
        // Register authenticated requests before a subsequent quit can close
        // admission. Only the small preflight runs in the Apple event callback.
        for request in requests { handle(request) }
        if let quarantine, extensionEnabled, DiskImageInstallerService.shared.isObservingMounts,
           replayGuard.accept(quarantine) {
            DiskImageInstallerService.shared.handleFinderRequest(quarantine)
        }
        guard let send, extensionEnabled, let ticket = io.ticket, replayGuard.accept(send) else { return }
        io.enqueue({
            io.isCurrent(ticket) ? send.localSources() : nil
        }, completion: { sources in
            guard !quitting, io.isCurrent(ticket), LocalSendEntry.isEnabled, extensionEnabled else { return }
            guard let sources else {
                AppLog.warning(.localSend, "finder selection unavailable", rateLimitKey: "finder-selection", interval: 5)
                NSSound.beep()
                return
            }
            MainActor.assumeIsolated { _ = LocalSendEntry.presentPanel(.files(sources)) }
        })
    }

    private static func handle(_ request: FinderNewFileRequest) {
        guard !quitting, enabled, extensionEnabled,
              let id = request.customID ?? request.kind?.itemID,
              let item = items.first(where: { $0.id == id && $0.isEnabled }),
              replayGuard.accept(request), let ticket = io.ticket else { return }
        if let directory = request.directory {
            enqueueCreation(of: item, in: directory, ticket: ticket)
        } else {
            chooseDirectory(for: item, ticket: ticket)
        }
    }

    private static func cancelDestinationPanel() {
        let panel = destinationPanel
        destinationPanel = nil
        if panel?.isVisible == true { panel?.cancel(nil) }
    }

    private static func chooseDirectory(for item: FinderNewFileItem, ticket: UUID) {
        cancelDestinationPanel()
        let panel = NSOpenPanel()
        destinationPanel = panel
        let strings = FeatureStrings.finderNewFile(L10n.shared.language)
        panel.title = strings.title
        panel.prompt = strings.create
        panel.message = item.outputName
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false

        // The front Finder window may have changed since its toolbar was
        // clicked. Use its folder only as a suggestion for the user's choice.
        DispatchQueue.global(qos: .userInitiated).async {
            let suggestedPath = FinderBridge.insertionLocationPath(requestPermission: false)
            FinderNewFileIO.onMain {
                guard destinationPanel === panel else { return }
                guard !quitting, io.isCurrent(ticket), enabled, extensionEnabled,
                      items.contains(item) else { cancelDestinationPanel(); return }
                if let suggestedPath {
                    panel.directoryURL = URL(fileURLWithPath: suggestedPath, isDirectory: true)
                }
                NSApp.activate(ignoringOtherApps: true)
                panel.begin { [weak panel] response in
                    guard let panel, destinationPanel === panel else { return }
                    destinationPanel = nil
                    guard response == .OK, let directory = panel.url, !quitting,
                          FinderNewFileRequest.isLocalDirectoryURL(directory) else { return }
                    enqueueCreation(of: item, in: directory, ticket: ticket)
                }
                panel.makeKeyAndOrderFront(nil)
            }
        }
    }

    private static func enqueueCreation(of item: FinderNewFileItem, in directory: URL, ticket: UUID) {
        // The immutable request and item travel together. Before starting
        // I/O, recheck the main-thread configuration: a waiting request must
        // not run after disablement, editing or a permission reset.
        io.enqueueCreation(in: directory, ticket: ticket, isConfigured: {
            enabled && extensionEnabled && items.contains(item)
        }) { directory in
            do {
                _ = try FinderNewFileCreator.create(item, in: directory,
                    templateDirectory: FinderNewFileTemplateStore.directory,
                    bundledTemplates: Bundle.main.resourceURL?.appendingPathComponent("FinderNewFileTemplates", isDirectory: true))
            } catch {
                // Do not open a new modal alert while AppKit is quitting.
                AppLog.error(.finder, "Finder New File creation failed: \(AppLog.errorSummary(error))")
                FinderNewFileIO.onMain {
                    guard !quitting, io.isCurrent(ticket), enabled else { return }
                    showCreationError(error, directory: directory)
                }
            }
        }
    }

    private static func showCreationError(_ error: Error, directory: URL) {
        let strings = FeatureStrings.finderNewFile(L10n.shared.language)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = strings.error
        alert.informativeText = directory.path + "\n\n" + error.localizedDescription
        alert.addButton(withTitle: strings.cancel)
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

}

/// Authenticate the sender while AppKit is still handling the Apple event.
/// A bundle identifier or a PID supplied in a URL is not proof of identity.
/// The read-only sender audit token is supplied by the OS, and the running
/// code must match the exact signed extension embedded in this installation.
/// This works with stable local, ad-hoc and Developer ID signatures alike.
enum FinderNewFileSender {
    static func isEmbeddedExtension() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              let token = event.attributeDescriptor(forKeyword: AEKeyword(keySenderAuditTokenAttr))?.data,
              token.count == 32,
              let plugIns = Bundle.main.builtInPlugInsURL else { return false }
        let extensionURL = plugIns.appendingPathComponent("TinaFinderNewFile.appex", isDirectory: true)
        let flags = SecCSFlags(rawValue: 0)
        var expected: SecStaticCode?
        guard SecStaticCodeCreateWithPath(extensionURL as CFURL, flags, &expected) == errSecSuccess,
              let expected,
              SecStaticCodeCheckValidity(expected, flags, nil) == errSecSuccess else { return false }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(expected, SecCSFlags(rawValue: kSecCSSigningInformation),
                                             &info) == errSecSuccess,
              let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data,
              !hash.isEmpty else { return false }
        let hex = hash.map { String(format: "%02x", $0) }.joined()
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(("cdhash H\"\(hex)\"" as CFString), flags, &requirement) == errSecSuccess,
              let requirement else { return false }
        var sender: SecCode?
        let attributes = [kSecGuestAttributeAudit as String: token] as CFDictionary
        guard SecCodeCopyGuestWithAttributes(nil, attributes, flags, &sender) == errSecSuccess,
              let sender else { return false }
        return SecCodeCheckValidity(sender, flags, requirement) == errSecSuccess
    }
}
