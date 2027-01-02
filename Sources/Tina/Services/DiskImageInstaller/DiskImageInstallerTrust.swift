// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import Darwin
import Foundation

// Finder's "Remove Quarantine and Open" action. The user picks one disk image
// or app bundle, sees what macOS currently thinks of its signature, and
// confirms before the quarantine attribute is removed. Nothing here silently
// bypasses Gatekeeper: each request is authenticated by the caller, asks for
// confirmation again, and only then touches the selected item.

extension DiskImageInstallerService {
    private enum TrustSource {
        /// A `.dmg` file. `appFilename` is the single top-level app found
        /// during analysis, or nil when the image should just be opened.
        case diskImage(URL, appFilename: String?)
        /// An app bundle on a read-only volume, such as a mounted image.
        case readOnlyApp(URL)
        /// A writable app bundle that is stripped and opened where it lives.
        case localApp(URL)
    }

    private struct TrustPlan {
        let targetURL: URL
        let identity: FileIdentity
        let source: TrustSource
        let displayName: String
        let bodyName: String
        let iconPath: String
        let signature: DiskImageTrustSignature?
        let destinationURL: URL?
        let existingAppName: String?
        let bundleIdentifiers: Set<String>

        var installs: Bool { destinationURL != nil }
    }

    private enum TrustOutcome {
        case installed(URL)
        case openedApp(URL)
        case openedImage(URL)
        case blockedRunning(String)
        case failed(String)
    }

    func handleFinderRequest(_ request: FinderQuarantineRequest) {
        precondition(Thread.isMainThread)
        guard isObservingMounts else { return }
        pendingTrustTargets.append(request.target)
        presentNextTrustTarget()
    }

    private func presentNextTrustTarget() {
        precondition(Thread.isMainThread)
        guard !trustPromptActive, isObservingMounts, !pendingTrustTargets.isEmpty else { return }
        let target = pendingTrustTargets.removeFirst()
        trustPromptActive = true
        // Mounting and assessing take noticeable time on a large image or a
        // bundle with many nested code items. Show the card before the work
        // starts so the action never looks ignored while analysis runs.
        let strings = FeatureStrings.diskImageInstaller(L10n.shared.language)
        showProgress(icon: NSWorkspace.shared.icon(forFile: target.path),
                     message: String(format: strings.trustCheckingFormat, target.lastPathComponent))
        let started = Date()

        workQueue.async { [weak self] in
            guard let self else { return }
            let plan = self.analyzeTrustTarget(target)
            let elapsedMs = Int((Date().timeIntervalSince(started) * 1000).rounded())
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.hideProgress()
                AppLog.notice(.diskImageInstaller, "trust_checked elapsed=\(elapsedMs)ms ok=\(plan != nil)")
                guard self.isObservingMounts else {
                    self.trustPromptActive = false
                    return
                }
                guard let plan else {
                    self.presentTrustAlert(title: nil) { [weak self] in
                        self?.trustPromptActive = false
                        self?.presentNextTrustTarget()
                    }
                    return
                }
                self.presentTrustPrompt(for: plan)
            }
        }
    }

    // MARK: - Analysis

    private func analyzeTrustTarget(_ target: URL) -> TrustPlan? {
        let pathExtension = target.pathExtension.lowercased()
        if pathExtension == "dmg" {
            guard let identity = Self.fileIdentity(at: target) else { return nil }
            return withMountedTrustImage(target, { mountPoint -> TrustPlan? in
                let apps = Self.topLevelApps(in: mountPoint)
                guard apps.count == 1, let app = apps.first else {
                    return TrustPlan(targetURL: target, identity: identity, source: .diskImage(target, appFilename: nil),
                                     displayName: target.lastPathComponent, bodyName: target.lastPathComponent,
                                     iconPath: target.path, signature: nil, destinationURL: nil,
                                     existingAppName: nil, bundleIdentifiers: [])
                }
                let appName = Self.appDisplayName(app)
                return installPlan(targetURL: target, identity: identity,
                                   source: .diskImage(target, appFilename: app.lastPathComponent),
                                   sourceApp: app, signature: Self.assessSignature(app),
                                   displayName: appName, bodyName: target.lastPathComponent,
                                   iconPath: app.path)
            }) ?? nil
        }

        guard pathExtension == "app",
              let identity = Self.itemIdentity(at: target),
              Self.validBundle(at: target) else { return nil }
        let appName = Self.appDisplayName(target)
        let signature = Self.assessSignature(target)
        if Self.isReadOnlyVolume(target) {
            return installPlan(targetURL: target, identity: identity,
                               source: .readOnlyApp(target),
                               sourceApp: target, signature: signature,
                               displayName: appName, bodyName: target.lastPathComponent,
                               iconPath: target.path)
        }
        return TrustPlan(targetURL: target, identity: identity, source: .localApp(target),
                         displayName: appName, bodyName: target.lastPathComponent, iconPath: target.path,
                         signature: signature, destinationURL: nil, existingAppName: nil,
                         bundleIdentifiers: [])
    }

    private func installPlan(targetURL: URL, identity: FileIdentity, source: TrustSource,
                             sourceApp: URL, signature: DiskImageTrustSignature,
                             displayName: String, bodyName: String, iconPath: String) -> TrustPlan? {
        let fm = FileManager.default
        let defaults = UserDefaults.standard
        let useUserApplications = defaults.bool(forKey: DefaultsKey.diskImageInstallerUseUserApplications)
        let domain = DiskImageInstallerSupport.applicationsDomain(useUserApplications: useUserApplications)
        guard let applicationsURL = fm.urls(for: .applicationDirectory, in: domain).first,
              let destinationURL = DiskImageInstallerSupport.destinationURL(for: sourceApp,
                                                                            applicationsURL: applicationsURL),
              let collisions = DiskImageInstallerSupport.collisionURLs(for: sourceApp,
                useUserApplications: useUserApplications, fileManager: fm),
              collisions.contains(destinationURL) else { return nil }
        // Another copy elsewhere on the machine keeps the destination
        // ambiguous, so leave it alone instead of replacing the wrong one.
        var existingAppName: String?
        var existingURL: URL?
        for url in collisions where fm.fileExists(atPath: url.path) {
            guard url == destinationURL else { return nil }
            existingAppName = url.deletingPathExtension().lastPathComponent
            existingURL = url
        }
        var identifiers = Set<String>()
        if let identifier = Bundle(url: sourceApp)?.bundleIdentifier { identifiers.insert(identifier) }
        if let existingURL, let identifier = Bundle(url: existingURL)?.bundleIdentifier {
            identifiers.insert(identifier)
        }
        return TrustPlan(targetURL: targetURL, identity: identity, source: source,
                         displayName: displayName, bodyName: bodyName, iconPath: iconPath,
                         signature: signature, destinationURL: destinationURL,
                         existingAppName: existingAppName, bundleIdentifiers: identifiers)
    }

    private static func appDisplayName(_ appURL: URL) -> String {
        let preferred = Bundle(url: appURL)?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle(url: appURL)?.object(forInfoDictionaryKey: "CFBundleName") as? String
        return DiskImageInstallerSupport.displayName(preferred: preferred, appURL: appURL)
    }

    private static func assessSignature(_ appURL: URL) -> DiskImageTrustSignature {
        let codesign = run("/usr/bin/codesign", arguments: ["--verify", "--deep", "--strict", appURL.path])
        let spctl = codesign.status == 0
            ? run("/usr/sbin/spctl", arguments: ["-a", "-t", "exec", appURL.path])
            : CommandResult(status: -1, output: Data())
        return DiskImageTrustSignature.classify(codesignStatus: codesign.status, spctlStatus: spctl.status)
    }

    private static func isReadOnlyVolume(_ url: URL) -> Bool {
        var info = statfs()
        guard url.path.withCString({ statfs($0, &info) }) == 0 else { return false }
        return info.f_flags & UInt32(MNT_RDONLY) != 0
    }

    /// File and directory identity for an app bundle. `fileIdentity` in the
    /// service accepts regular files only, which is right for a disk image.
    private static func itemIdentity(at url: URL) -> FileIdentity? {
        var info = stat()
        guard url.path.withCString({ lstat($0, &info) }) == 0 else { return nil }
        let kind = info.st_mode & S_IFMT
        guard kind == S_IFREG || kind == S_IFDIR else { return nil }
        return FileIdentity(device: UInt64(info.st_dev), inode: UInt64(info.st_ino))
    }

    // MARK: - Temporary mount

    private func makeTrustMountPoint() -> URL? {
        let directory = URL(fileURLWithPath: "/private/tmp", isDirectory: true)
            .appendingPathComponent("tina-trust-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            return directory
        } catch { return nil }
    }

    private func registerIgnoredMount(_ path: String) {
        if Thread.isMainThread {
            ignoredMountPaths.insert(path)
        } else {
            DispatchQueue.main.sync { _ = ignoredMountPaths.insert(path) }
        }
    }

    private func unregisterIgnoredMount(_ path: String) {
        if Thread.isMainThread {
            ignoredMountPaths.remove(path)
        } else {
            DispatchQueue.main.sync { _ = ignoredMountPaths.remove(path) }
        }
    }

    private func attachTrustImage(_ imageURL: URL, at mountPoint: URL) -> Bool {
        let result = Self.run("/usr/bin/hdiutil", arguments: [
            "attach", "-readonly", "-nobrowse", "-noautoopen",
            "-mountpoint", mountPoint.path, imageURL.path,
        ])
        return result.status == 0
    }

    private func detachTrustMount(_ mountPoint: URL) {
        let result = Self.run("/usr/bin/hdiutil", arguments: ["detach", mountPoint.path])
        if result.status != 0 {
            _ = Self.run("/usr/bin/hdiutil", arguments: ["detach", mountPoint.path, "-force"])
        }
        try? FileManager.default.removeItem(at: mountPoint)
        unregisterIgnoredMount(mountPoint.path)
    }

    /// Mounts the image read-only at a private point the automatic prompt
    /// ignores, runs `body`, then detaches and removes the mount point.
    private func withMountedTrustImage<T>(_ imageURL: URL, _ body: (URL) -> T?) -> T? {
        guard let mountPoint = makeTrustMountPoint() else { return nil }
        registerIgnoredMount(mountPoint.path)
        guard attachTrustImage(imageURL, at: mountPoint) else {
            unregisterIgnoredMount(mountPoint.path)
            try? FileManager.default.removeItem(at: mountPoint)
            return nil
        }
        defer { detachTrustMount(mountPoint) }
        return body(mountPoint)
    }

    private static func topLevelApps(in mountURL: URL) -> [URL] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: mountURL, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]) else { return [] }
        return entries.filter { url in
            guard url.pathExtension.caseInsensitiveCompare("app") == .orderedSame,
                  let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  values.isDirectory == true, values.isSymbolicLink != true else { return false }
            return DiskImageInstallerService.validBundle(at: url)
        }
    }

    // MARK: - Confirmation

    private func presentTrustPrompt(for plan: TrustPlan) {
        let strings = FeatureStrings.diskImageInstaller(L10n.shared.language)
        if plan.installs, Self.runningAppName(for: plan) != nil {
            AppLog.notice(.diskImageInstaller, "trust_open_blocked app_running")
            presentTrustAlert(title: strings.trustFailedTitle,
                              body: String(format: strings.trustRunningAppBodyFormat, plan.displayName)) { [weak self] in
                self?.trustPromptActive = false
                self?.presentNextTrustTarget()
            }
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.icon = NSWorkspace.shared.icon(forFile: plan.iconPath)
        alert.messageText = String(format: plan.installs ? strings.trustConfirmInstallTitleFormat
                                                         : strings.trustConfirmOpenTitleFormat,
                                   plan.displayName)
        var paragraphs = [String(format: strings.trustConfirmBodyFormat, plan.bodyName)]
        if let signature = plan.signature {
            switch signature {
            case .accepted: paragraphs.append(strings.trustSignatureAccepted)
            case .validUnaccepted: paragraphs.append(strings.trustSignatureUnnotarized)
            case .invalid: paragraphs.append(strings.trustSignatureInvalid)
            }
        }
        if let existing = plan.existingAppName {
            paragraphs.append(String(format: strings.trustReplacementFormat, existing))
        }
        alert.informativeText = paragraphs.joined(separator: "\n\n")
        alert.addButton(withTitle: plan.installs ? strings.trustInstallButton : strings.trustOpenButton)
        alert.addButton(withTitle: L10n.shared.s.uninstallerCancel)

        trustPrompt = NonModalAlert.present(alert) { [weak self] response in
            guard let self else { return }
            self.trustPrompt = nil
            guard response == .alertFirstButtonReturn else {
                self.trustPromptActive = false
                self.presentNextTrustTarget()
                return
            }
            self.beginTrustExecution(plan)
        }
    }

    private func presentTrustAlert(title: String?, body: String? = nil,
                                   style: NSAlert.Style = .warning, iconPath: String? = nil,
                                   completion: @escaping () -> Void) {
        let strings = FeatureStrings.diskImageInstaller(L10n.shared.language)
        let alert = NSAlert()
        alert.alertStyle = style
        if let iconPath { alert.icon = NSWorkspace.shared.icon(forFile: iconPath) }
        alert.messageText = title ?? strings.trustFailedTitle
        alert.informativeText = body ?? strings.trustFailedBody
        NonModalAlert.present(alert) { _ in completion() }
    }

    private func beginTrustExecution(_ plan: TrustPlan) {
        guard isObservingMounts else {
            trustPromptActive = false
            return
        }
        let strings = FeatureStrings.diskImageInstaller(L10n.shared.language)
        if plan.installs, Self.runningAppName(for: plan) != nil {
            AppLog.notice(.diskImageInstaller, "trust_open_blocked app_running")
            presentTrustAlert(title: strings.trustFailedTitle,
                              body: String(format: strings.trustRunningAppBodyFormat, plan.displayName)) { [weak self] in
                self?.trustPromptActive = false
                self?.presentNextTrustTarget()
            }
            return
        }
        showProgress(icon: NSWorkspace.shared.icon(forFile: plan.iconPath),
                     message: String(format: strings.trustProgressFormat, plan.displayName))
        workQueue.async { [weak self] in
            guard let self else { return }
            let outcome = self.performTrust(plan)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.hideProgress()
                self.presentTrustOutcome(outcome, plan: plan) { [weak self] in
                    self?.trustPromptActive = false
                    self?.presentNextTrustTarget()
                }
            }
        }
    }

    // MARK: - Execution

    private func performTrust(_ plan: TrustPlan) -> TrustOutcome {
        if plan.installs, Self.runningAppName(for: plan) != nil {
            return .blockedRunning(plan.displayName)
        }
        switch plan.source {
        case .localApp(let appURL):
            guard Self.itemIdentity(at: appURL) == plan.identity, Self.validBundle(at: appURL) else {
                return .failed("local app changed before opening")
            }
            guard QuarantineAttribute.removeRecursively(from: appURL) else {
                return .failed("could not remove quarantine from local app")
            }
            return .openedApp(appURL)

        case .diskImage(let imageURL, let appFilename):
            guard Self.fileIdentity(at: imageURL) == plan.identity else {
                return .failed("disk image changed before opening")
            }
            guard QuarantineAttribute.removeSingle(from: imageURL) else {
                return .failed("could not remove quarantine from disk image")
            }
            guard let appFilename else { return .openedImage(imageURL) }
            // The download stays where it is: this action never cleans up
            // the image the person chose from Finder.
            return withMountedTrustImage(imageURL, { mountPoint -> TrustOutcome? in
                let apps = Self.topLevelApps(in: mountPoint)
                guard apps.count == 1, let sourceApp = apps.first,
                      sourceApp.lastPathComponent == appFilename else {
                    return .failed("disk image contents changed before installing")
                }
                return self.installTrustedApp(sourceApp, plan: plan)
            }) ?? .failed("could not mount disk image")

        case .readOnlyApp(let appURL):
            guard Self.itemIdentity(at: appURL) == plan.identity,
                  Self.isReadOnlyVolume(appURL), Self.validBundle(at: appURL) else {
                return .failed("read-only app changed before installing")
            }
            return installTrustedApp(appURL, plan: plan)
        }
    }

    /// A running copy keeps its old code in memory even after its bundle on
    /// disk is replaced, and reopening it only activates that old process.
    /// Refuse until it is quit so an install is never reported as applied
    /// while the old version is still what the person sees.
    private static func runningAppName(for plan: TrustPlan) -> String? {
        guard plan.installs else { return nil }
        let check: () -> String? = {
            let running = NSWorkspace.shared.runningApplications
                .filter { !$0.isTerminated }
                .map { app in
                    DiskImageRunningApp(processIdentifier: app.processIdentifier,
                                        bundleIdentifier: app.bundleIdentifier,
                                        executablePath: app.executableURL?.path,
                                        name: app.localizedName ?? plan.displayName)
                }
            return DiskImageInstallerSupport.runningConflict(
                bundleIdentifiers: plan.bundleIdentifiers,
                destinationPath: plan.destinationURL?.path,
                ownProcessIdentifier: ProcessInfo.processInfo.processIdentifier,
                running: running)
        }
        if Thread.isMainThread { return check() }
        return DispatchQueue.main.sync(execute: check)
    }

    private func installTrustedApp(_ sourceApp: URL, plan: TrustPlan) -> TrustOutcome {
        guard let destinationURL = plan.destinationURL else { return .failed("no destination") }
        let fm = FileManager.default
        guard let stagingDirectory = try? fm.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                 appropriateFor: destinationURL.deletingLastPathComponent(),
                                                 create: true) else {
            return .failed("could not create staging directory")
        }
        defer { try? fm.removeItem(at: stagingDirectory) }
        let stagedApp = stagingDirectory.appendingPathComponent(sourceApp.lastPathComponent, isDirectory: true)
        let copy = Self.run("/usr/bin/ditto", arguments: [
            "--rsrc", "--extattr", "--acl", "--noqtn",
            sourceApp.path, stagedApp.path,
        ])
        guard copy.status == 0, Self.validBundle(at: stagedApp) else {
            return .failed("could not copy app")
        }
        guard QuarantineAttribute.removeRecursively(from: stagedApp) else {
            return .failed("could not remove quarantine from staged app")
        }
        if Self.runningAppName(for: plan) != nil {
            return .blockedRunning(plan.displayName)
        }
        do {
            if fm.fileExists(atPath: destinationURL.path) {
                _ = try fm.replaceItemAt(destinationURL, withItemAt: stagedApp)
            } else {
                try fm.moveItem(at: stagedApp, to: destinationURL)
            }
        } catch {
            return .failed("could not place app: \(error.localizedDescription)")
        }
        return .installed(destinationURL)
    }

    // MARK: - Outcome

    private func presentTrustOutcome(_ outcome: TrustOutcome, plan: TrustPlan,
                                     completion: @escaping () -> Void) {
        let strings = FeatureStrings.diskImageInstaller(L10n.shared.language)
        switch outcome {
        case .installed(let appURL):
            AppLog.notice(.diskImageInstaller, "trust_open_installed app=\(appURL.lastPathComponent)")
            let folder = appURL.deletingLastPathComponent().path == "/Applications"
                ? strings.applicationsFolder : strings.userApplicationsFolder
            presentTrustAlert(title: strings.installedTitle,
                              body: String(format: strings.trustInstalledBodyFormat, plan.displayName, folder),
                              style: .informational, iconPath: appURL.path) { [weak self] in
                self?.launchTrustedApp(appURL, completion: completion)
            }
        case .openedApp(let appURL):
            AppLog.notice(.diskImageInstaller, "trust_open_opened app=\(appURL.lastPathComponent)")
            launchTrustedApp(appURL, completion: completion)
        case .openedImage(let imageURL):
            AppLog.notice(.diskImageInstaller, "trust_open_image")
            let opened = NSWorkspace.shared.open(imageURL)
            guard opened else {
                presentLaunchFailure(launchingImage: true, completion: completion)
                return
            }
            completion()
        case .blockedRunning(let name):
            AppLog.notice(.diskImageInstaller, "trust_open_blocked app_running")
            guard isObservingMounts else { completion(); return }
            presentTrustAlert(title: strings.trustFailedTitle,
                              body: String(format: strings.trustRunningAppBodyFormat, name)) { completion() }
        case .failed(let reason):
            AppLog.error(.diskImageInstaller, "trust_open_failed reason=\(reason)")
            guard isObservingMounts else { completion(); return }
            presentTrustAlert(title: nil) { completion() }
        }
    }

    private func launchTrustedApp(_ appURL: URL, completion: @escaping () -> Void) {
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { [weak self] _, error in
            DispatchQueue.main.async {
                guard let self else { completion(); return }
                guard error == nil else {
                    AppLog.error(.diskImageInstaller, "trust_open_launch_failed \(AppLog.errorSummary(error!))")
                    guard self.isObservingMounts else { completion(); return }
                    self.presentLaunchFailure(launchingImage: false, completion: completion)
                    return
                }
                completion()
            }
        }
    }

    private func presentLaunchFailure(launchingImage: Bool, completion: @escaping () -> Void) {
        let strings = FeatureStrings.diskImageInstaller(L10n.shared.language)
        presentTrustAlert(title: nil,
                          body: launchingImage ? strings.trustFailedBody : strings.trustLaunchFailedBody,
                          completion: completion)
    }
}
