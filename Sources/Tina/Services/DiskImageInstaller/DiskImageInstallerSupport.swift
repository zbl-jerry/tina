// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation

enum DiskImageInstallerSupport {
    static func imageURL(mountedAt mountURL: URL, hdiutilInfo: Data) -> URL? {
        guard let root = try? PropertyListSerialization.propertyList(from: hdiutilInfo,
                                                                    options: [],
                                                                    format: nil) as? [String: Any],
              let images = root["images"] as? [[String: Any]]
        else { return nil }

        let mountPath = normalizedPath(mountURL.path)
        let matches = images.compactMap { image -> String? in
            guard let path = image["image-path"] as? String,
                  path.hasPrefix("/"),
                  let entities = image["system-entities"] as? [[String: Any]],
                  entities.contains(where: {
                      guard let entityMount = $0["mount-point"] as? String else { return false }
                      return normalizedPath(entityMount) == mountPath
                  })
            else { return nil }
            return path
        }

        guard Set(matches).count == 1, let path = matches.first else { return nil }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        guard url.pathExtension.caseInsensitiveCompare("dmg") == .orderedSame else { return nil }
        return url
    }

    /// A mount notification does not identify its initiator. Build scripts can
    /// opt their output tree out without changing how other images are opened.
    static func offersInstall(volumeIsBrowsable: Bool?, imageURL: URL, temporaryDirectories: [URL]) -> Bool {
        guard volumeIsBrowsable == true else { return false }
        let imagePath = normalizedPath(imageURL.path)
        guard !temporaryDirectories.contains(where: { imagePath.hasPrefix(normalizedPath($0.path) + "/") })
        else { return false }

        var directory = URL(fileURLWithPath: imagePath).deletingLastPathComponent()
        while directory.path != "/" {
            let marker = directory.appendingPathComponent(".tina-no-install")
            if FileManager.default.fileExists(atPath: marker.path) { return false }
            directory.deleteLastPathComponent()
        }
        return true
    }

    /// Used only for the cleanup checkbox. Neither Downloads nor quarantine
    /// establishes who mounted the image.
    static func hasDownloadOrigin(_ imageURL: URL, downloadsURL: URL?) -> Bool {
        if imageURL.path.withCString({ getxattr($0, "com.apple.quarantine", nil, 0, 0, 0) }) > 0 { return true }
        guard let downloadsURL else { return false }
        return normalizedPath(imageURL.path).hasPrefix(normalizedPath(downloadsURL.path) + "/")
    }

    static func applicationsDomain(useUserApplications: Bool) -> FileManager.SearchPathDomainMask {
        useUserApplications ? .userDomainMask : .localDomainMask
    }

    static func collisionDomains(
        useUserApplications: Bool
    ) -> [FileManager.SearchPathDomainMask] {
        useUserApplications ? [.localDomainMask, .userDomainMask] : [.localDomainMask]
    }

    static func destinationURLs(for appURL: URL, applicationsURLs: [URL]) -> [URL]? {
        guard !applicationsURLs.isEmpty else { return nil }
        let destinations = applicationsURLs.compactMap {
            destinationURL(for: appURL, applicationsURL: $0)
        }
        return destinations.count == applicationsURLs.count ? destinations : nil
    }

    static func collisionURLs(for appURL: URL,
                              useUserApplications: Bool,
                              fileManager fm: FileManager) -> [URL]? {
        var applicationsURLs: [URL] = []
        for domain in collisionDomains(useUserApplications: useUserApplications) {
            // Search-path URLs do not require the directory to exist or create it.
            guard let applicationsURL = fm.urls(for: .applicationDirectory, in: domain).first
            else { return nil }
            applicationsURLs.append(applicationsURL)
        }
        return destinationURLs(for: appURL, applicationsURLs: applicationsURLs)
    }

    static func destinationURL(for appURL: URL, applicationsURL: URL) -> URL? {
        let name = appURL.lastPathComponent
        guard appURL.pathExtension.caseInsensitiveCompare("app") == .orderedSame,
              !name.hasPrefix("."),
              !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
        else { return nil }

        let root = applicationsURL.standardizedFileURL
        let destination = root.appendingPathComponent(name, isDirectory: true).standardizedFileURL
        guard destination.deletingLastPathComponent() == root else { return nil }
        return destination
    }

    static func displayName(preferred: String?, appURL: URL) -> String {
        let fallback = appURL.deletingPathExtension().lastPathComponent
        let source = preferred?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? preferred! : fallback
        let words = source.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        let flattened = words.joined(separator: " ").unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && !CharacterSet.illegalCharacters.contains($0)
        }
        let result = String(String.UnicodeScalarView(flattened).prefix(80))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? fallback : result
    }

    private static func normalizedPath(_ path: String) -> String {
        var existing = URL(fileURLWithPath: path).standardizedFileURL
        var missingComponents: [String] = []
        while existing.path != "/", !FileManager.default.fileExists(atPath: existing.path) {
            missingComponents.append(existing.lastPathComponent)
            existing.deleteLastPathComponent()
        }
        return missingComponents.reversed().reduce(existing.resolvingSymlinksInPath()) {
            $0.appendingPathComponent($1)
        }.path
    }
}

enum DiskImageTrustTargetKind: Equatable {
    case diskImage
    case appBundle
}

enum DiskImageTrustSignature: Equatable {
    case accepted
    case validUnaccepted
    case invalid

    /// `codesign` proves the bundle was not altered; `spctl` answers whether
    /// Gatekeeper would let it run. A self-signed or unnotarized app verifies
    /// but is still refused, which the confirmation explains before asking.
    static func classify(codesignStatus: Int32, spctlStatus: Int32) -> Self {
        guard codesignStatus == 0 else { return .invalid }
        return spctlStatus == 0 ? .accepted : .validUnaccepted
    }
}

struct DiskImageRunningApp: Equatable {
    let processIdentifier: Int32
    let bundleIdentifier: String?
    let executablePath: String?
    let name: String
}

extension DiskImageInstallerSupport {
    static func trustTargetKind(pathExtension: String, isDirectory: Bool, isPackage: Bool) -> DiskImageTrustTargetKind? {
        switch pathExtension.lowercased() {
        case "dmg": return isDirectory ? nil : .diskImage
        case "app": return isDirectory && isPackage ? .appBundle : nil
        default: return nil
        }
    }

    /// An installation replaces a bundle on disk, but a running copy keeps
    /// its old code in memory and reopening it only activates that process.
    /// Report any running copy by bundle identifier or by an executable
    /// inside the destination bundle so the caller can stop before changing
    /// files. The calling app itself never counts.
    static func runningConflict(bundleIdentifiers: Set<String>, destinationPath: String?,
                                ownProcessIdentifier: Int32,
                                running: [DiskImageRunningApp]) -> String? {
        let destinationPrefix = destinationPath.map { $0 + "/" }
        for app in running where app.processIdentifier != ownProcessIdentifier {
            if let identifier = app.bundleIdentifier, bundleIdentifiers.contains(identifier) {
                return app.name
            }
            if let destinationPrefix, let executable = app.executablePath,
               executable.hasPrefix(destinationPrefix) {
                return app.name
            }
        }
        return nil
    }
}

/// Removes only the download quarantine marker `com.apple.quarantine`, the
/// same attribute `xattr -d` targets. Other extended attributes are untouched.
enum QuarantineAttribute {
    static let name = "com.apple.quarantine"

    static func isPresent(at url: URL) -> Bool {
        url.path.withCString { getxattr($0, name, nil, 0, 0, XATTR_NOFOLLOW) } >= 0
    }

    /// Removes the marker from one path without following a symbolic link.
    /// A path that never had it already counts as done.
    static func removeSingle(from url: URL) -> Bool {
        if url.path.withCString({ removexattr($0, name, XATTR_NOFOLLOW) }) == 0 { return true }
        return errno == ENOATTR
    }

    /// Strips the marker from an app bundle or file tree without following
    /// symbolic links, matching `xattr -dr` on the quarantine attribute only.
    static func removeRecursively(from root: URL, fileManager: FileManager = .default) -> Bool {
        guard removeSingle(from: root) else { return false }
        guard let values = try? root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              values.isDirectory == true, values.isSymbolicLink != true else { return true }
        return removeFromChildren(of: root, fileManager: fileManager)
    }

    private static func removeFromChildren(of directory: URL, fileManager: FileManager) -> Bool {
        guard let children = try? fileManager.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: []
        ) else { return false }
        var allRemoved = true
        for child in children {
            if !removeSingle(from: child) { allRemoved = false }
            guard let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else {
                allRemoved = false
                continue
            }
            if values.isSymbolicLink == true { continue }
            if values.isDirectory == true, !removeFromChildren(of: child, fileManager: fileManager) {
                allRemoved = false
            }
        }
        return allRemoved
    }
}
