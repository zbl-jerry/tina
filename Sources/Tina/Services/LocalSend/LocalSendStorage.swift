// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CryptoKit
import Foundation

// Each writer is confined to its transfer queue until finish() is handed off.
final class LocalSendWriter {
    private static let marker = "com.tina.localsend.partial"
    private static let rootFlags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
    private static let subDirectoryFlags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC
    private let folder: URL
    private let file: LocalSendFileDto
    private let components: [String]
    private let root: Int32
    private let temporary = ".tina-localsend-\(UUID().uuidString).partial"
    private var fd: Int32 = -1
    private var hasMarker = false
    private var received: Int64 = 0
    private var digest = SHA256()

    init(folder: URL, file: LocalSendFileDto) throws {
        guard file.size >= 0, let path = LocalSendSupport.sanitizedRelativePath(file.fileName) else {
            throw LocalSendFailure.invalid
        }
        self.folder = folder
        self.file = file
        components = path.utf8.split(separator: 47).map { String(decoding: $0, as: UTF8.self) }
        root = open(try LocalSendSupport.fileSystemPath(folder), Self.rootFlags)
        guard root >= 0 else { throw LocalSendFailure.storage }
        let baseFlags = O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK
        var opened = openat(root, temporary, baseFlags | O_EXLOCK, 0o600)
        if opened < 0 && (errno == ENOTSUP || errno == EOPNOTSUPP) {
            opened = openat(root, temporary, baseFlags, 0o600)
        }
        fd = opened
        guard fd >= 0 else {
            cancel()
            throw LocalSendFailure.storage
        }
        if fsetxattr(fd, Self.marker, temporary, temporary.utf8.count, 0, 0) == 0 {
            hasMarker = true
        } else if errno != ENOTSUP && errno != EOPNOTSUPP {
            cancel()
            throw LocalSendFailure.storage
        }
    }

    deinit {
        cancel()
        if root >= 0 { close(root) }
    }

    private static func owns(_ fd: Int32, in directory: Int32, name: String) -> Bool {
        var opened = stat(), entry = stat()
        return fstat(fd, &opened) == 0 && opened.st_mode & S_IFMT == S_IFREG && opened.st_nlink == 1
            && opened.st_uid == geteuid() && fstatat(directory, name, &entry, AT_SYMLINK_NOFOLLOW) == 0
            && opened.st_dev == entry.st_dev && opened.st_ino == entry.st_ino
    }

    static func cleanup(folder: URL) {
        guard let path = try? LocalSendSupport.fileSystemPath(folder) else { return }
        let root = open(path, rootFlags)
        guard root >= 0 else { return }
        defer { close(root) }
        let prefix = ".tina-localsend-", suffix = ".partial"
        for name in (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? [] {
            guard name.hasPrefix(prefix), name.hasSuffix(suffix),
                  UUID(uuidString: String(name.dropFirst(prefix.count).dropLast(suffix.count))) != nil else { continue }
            let fd = openat(root, name, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK | O_EXLOCK)
            guard fd >= 0 else { continue }
            defer { close(fd) }
            var bytes = [UInt8](repeating: 0, count: name.utf8.count)
            guard fgetxattr(fd, marker, &bytes, name.utf8.count, 0, 0) == name.utf8.count,
                  bytes.elementsEqual(name.utf8), owns(fd, in: root, name: name) else { continue }
            unlinkat(root, name, 0)
        }
    }

    func cancel() {
        guard fd >= 0 else { return }
        if Self.owns(fd, in: root, name: temporary) { unlinkat(root, temporary, 0) }
        close(fd)
        fd = -1
    }

    func write(_ data: Data) throws {
        guard fd >= 0 else { throw LocalSendFailure.cancelled }
        guard data.count <= file.size - received else {
            cancel()
            throw LocalSendFailure.invalid
        }
        try data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let count = Darwin.write(fd, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if count < 0 && errno == EINTR { continue }
                guard count > 0 else {
                    cancel()
                    throw LocalSendFailure.storage
                }
                offset += count
            }
        }
        received += Int64(data.count)
        if file.sha256 != nil { digest.update(data: data) }
    }

    // A directory descriptor stays valid after an ancestor is moved or replaced.
    private func verifyDirectory(_ directory: Int32, relative: ArraySlice<String>) throws {
        var current = open(try LocalSendSupport.fileSystemPath(folder), Self.rootFlags)
        guard current >= 0 else { throw LocalSendFailure.storage }
        defer { close(current) }
        for part in relative {
            let next = openat(current, part, Self.subDirectoryFlags)
            guard next >= 0 else { throw LocalSendFailure.storage }
            close(current)
            current = next
        }
        var original = stat(), resolved = stat()
        guard fstat(directory, &original) == 0, fstat(current, &resolved) == 0,
              original.st_dev == resolved.st_dev, original.st_ino == resolved.st_ino else {
            throw LocalSendFailure.storage
        }
    }

    func finish(cancelled: () -> Bool = { false }) throws -> URL {
        guard fd >= 0, !cancelled() else { throw LocalSendFailure.cancelled }
        defer { cancel() }
        guard received == file.size else { throw LocalSendFailure.invalid }
        if let hash = file.sha256, LocalSendSupport.hex(digest.finalize()) != hash.lowercased() {
            throw LocalSendFailure.checksum
        }
        if let modified = file.metadata?.modified, let mtime = LocalSendSupport.parseISO8601(modified) {
            var times = [timespec(tv_sec: 0, tv_nsec: Int(UTIME_OMIT)), mtime]
            _ = futimens(fd, &times)
        }
        guard fsync(fd) == 0 else { throw LocalSendFailure.storage }
        guard !cancelled() else { throw LocalSendFailure.cancelled }
        try verifyDirectory(root, relative: [])
        var directory = root
        defer { if directory != root { close(directory) } }
        var destination = folder
        let subdirs = components.dropLast()
        for part in subdirs {
            guard !cancelled() else { throw LocalSendFailure.cancelled }
            guard mkdirat(directory, part, 0o755) == 0 || errno == EEXIST else { throw LocalSendFailure.storage }
            let next = openat(directory, part, Self.subDirectoryFlags)
            guard next >= 0 else { throw LocalSendFailure.storage }
            if directory != root { close(directory) }
            directory = next
            destination.appendPathComponent(part, isDirectory: true)
        }
        let name = components.last!
        guard fchmod(fd, 0o644) == 0 else { throw LocalSendFailure.storage }
        for index in 0..<10_000 {
            guard !cancelled() else { throw LocalSendFailure.cancelled }
            let candidate = Self.candidate(name, index: index)
            try verifyDirectory(directory, relative: subdirs)
            guard Self.owns(fd, in: root, name: temporary) else { throw LocalSendFailure.storage }
            if renameatx_np(root, temporary, directory, candidate, UInt32(RENAME_EXCL)) == 0 {
                guard Self.owns(fd, in: directory, name: candidate) else { throw LocalSendFailure.storage }
                if hasMarker { fremovexattr(fd, Self.marker, 0) }
                return destination.appendingPathComponent(candidate, isDirectory: false)
            }
            guard errno == EEXIST else { throw LocalSendFailure.storage }
            var existing = stat()
            if fstatat(directory, candidate, &existing, AT_SYMLINK_NOFOLLOW) == 0,
               existing.st_mode & S_IFMT == S_IFLNK { throw LocalSendFailure.storage }
        }
        throw LocalSendFailure.storage
    }

    private static func candidate(_ name: String, index: Int) -> String {
        guard index > 0 else { return name }
        let suffix = " (\(index))"
        var stem = (name as NSString).deletingPathExtension
        var ext = String(name.dropFirst(stem.count))
        if ext.utf8.count + suffix.utf8.count >= 255 { stem = name; ext = "" }
        while !stem.isEmpty && stem.utf8.count + suffix.utf8.count + ext.utf8.count > 255 { stem.removeLast() }
        return stem + suffix + ext
    }
}
