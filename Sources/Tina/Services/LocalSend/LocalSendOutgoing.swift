// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CryptoKit
import Foundation
import UniformTypeIdentifiers

/// Preserve what the user selected across the time spent choosing a peer and retrying.
struct LocalSendSource: Sendable {
    let url: URL
    let device: dev_t
    let inode: ino_t
    let size: Int64
    let isDirectory: Bool

    init(_ url: URL) throws {
        var info = stat()
        let kind: mode_t
        guard lstat(try LocalSendSupport.fileSystemPath(url), &info) == 0 else {
            throw LocalSendFailure.storage
        }
        kind = info.st_mode & S_IFMT
        guard kind == S_IFREG || kind == S_IFDIR else {
            throw LocalSendFailure.storage
        }
        self.url = url
        device = info.st_dev
        inode = info.st_ino
        isDirectory = kind == S_IFDIR
        size = kind == S_IFREG ? max(0, info.st_size) : 0
    }
}

/// A draft has a single source. Captures stay in memory until cleared or sent.
enum LocalSendPayload: Sendable {
    case files([LocalSendSource])
    case text(String)
    case screenshot(Data, name: String)

    static func selection(_ urls: [URL]) -> [URL]? {
        guard (1...LocalSendSupport.maxFileCount).contains(urls.count) else { return nil }
        var seen = Set<String>()
        var files: [URL] = []
        for url in urls {
            guard let path = try? LocalSendSupport.fileSystemPath(url),
                  ["", "localhost"].contains(url.host?.lowercased() ?? ""),
                  !url.pathComponents.contains(".."), !url.pathComponents.contains("."),
                  url.pathComponents.count > 1 else { return nil }
            if seen.insert(path).inserted { files.append(url) }
        }
        return files
    }

    static func bind(_ urls: [URL], keeping previous: [LocalSendSource] = []) throws -> Self {
        let combined = previous.map(\.url) + urls
        if combined.count > LocalSendSupport.maxFileCount { throw LocalSendFailure.tooManyFiles }
        guard let selection = selection(combined) else { throw LocalSendFailure.invalid }
        // Appending to a draft must not rebind its earlier paths to replacement files.
        return .files(previous + (try selection.dropFirst(previous.count).map(LocalSendSource.init)))
    }

    static func capture(_ data: Data) -> Self? {
        guard data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else { return nil }
        return .screenshot(data, name: "Screenshot-\(UUID().uuidString.prefix(8)).png")
    }
}

struct LocalSendOutgoingFile {
    let dto: LocalSendFileDto
    let url: URL?
    let data: Data?
    private var device: dev_t?
    private var inode: ino_t?

    // A peer can take a minute to approve. Re-open without following links and
    // bind the upload to the exact entry selected before the confirmation.
    func openSource() throws -> FileHandle? {
        guard let url else { return nil }
        let fd = open(try LocalSendSupport.fileSystemPath(url), O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw LocalSendFailure.storage }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size == dto.size,
              info.st_dev == device, info.st_ino == inode else {
            close(fd)
            throw LocalSendFailure.storage
        }
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }

    static func prepare(_ payload: LocalSendPayload, includeChecksum: Bool = false,
                        skipRelativePaths: Set<String> = [],
                        cancelled: () -> Bool,
                        progress: (Double) -> Void) throws -> [Self] {
        func checkCancellation() throws {
            if cancelled() { throw LocalSendFailure.cancelled }
        }
        try checkCancellation()
        func inline(_ data: Data, name: String? = nil, type: String, preview: String? = nil) throws -> [Self] {
            let id = UUID().uuidString
            let hash = includeChecksum ? LocalSendSupport.hex(SHA256.hash(data: data)) : nil
            let dto = LocalSendFileDto(id: id, fileName: name ?? id + ".txt", size: Int64(data.count), fileType: type,
                                       sha256: hash, preview: preview)
            try checkCancellation()
            progress(1)
            return [Self(dto: dto, url: nil, data: data)]
        }
        let sources: [LocalSendSource]
        switch payload {
        case .text(let text):
            let data = Data(text.utf8)
            return try inline(data, type: "text/plain",
                              preview: data.count <= LocalSendSupport.previewLimit ? text : nil)
        case let .screenshot(data, name):
            return try inline(data, name: name, type: "image/png")
        case .files(let files):
            sources = files
        }

        var plan: [(url: URL, name: String, size: Int64, device: dev_t, inode: ino_t, modified: String?)] = []
        var total: Int64 = 0
        func visit(_ url: URL, relative: String, expected: LocalSendSource? = nil) throws {
            try checkCancellation()
            let path = try LocalSendSupport.fileSystemPath(url)
            var info = stat()
            guard lstat(path, &info) == 0 else {
                throw expected != nil && errno == ENOENT ? LocalSendFailure.sourceChanged : LocalSendFailure.storage
            }
            if let expected, info.st_dev != expected.device || info.st_ino != expected.inode {
                throw LocalSendFailure.sourceChanged
            }
            let kind = info.st_mode & S_IFMT
            guard kind == S_IFDIR || kind == S_IFREG else { return }
            guard let name = LocalSendSupport.sanitizedRelativePath(relative) else { throw LocalSendFailure.invalid }
            let fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard fd >= 0 else { throw LocalSendFailure.storage }
            defer { close(fd) }
            var opened = stat()
            guard fstat(fd, &opened) == 0, opened.st_dev == info.st_dev, opened.st_ino == info.st_ino else {
                throw LocalSendFailure.storage
            }
            if kind == S_IFDIR {
                for child in try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                    if LocalSendSupport.isIgnoredSystemFile(child.lastPathComponent) { continue }
                    try visit(child, relative: name + "/" + child.lastPathComponent)
                }
            } else {
                if skipRelativePaths.contains(name) { return }
                guard plan.count < LocalSendSupport.maxFileCount else {
                    throw LocalSendFailure.tooManyFiles
                }
                guard info.st_size >= 0, info.st_size <= 100_000_000_000 - total else {
                    throw LocalSendFailure.invalid
                }
                total += info.st_size
                let modified = LocalSendSupport.formatISO8601(info.st_mtimespec)
                plan.append((url, name, info.st_size, info.st_dev, info.st_ino, modified))
            }
        }
        for source in sources { try visit(source.url, relative: source.url.lastPathComponent, expected: source) }
        guard !plan.isEmpty else { throw LocalSendFailure.invalid }
        var result: [Self] = []
        for item in plan {
            try checkCancellation()
            var hash: String?
            if includeChecksum && item.size <= 64 * 1024 * 1024 {
                let fd = open(try LocalSendSupport.fileSystemPath(item.url), O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
                guard fd >= 0 else { throw LocalSendFailure.storage }
                let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
                defer { try? handle.close() }
                var info = stat()
                guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size == item.size,
                      info.st_dev == item.device, info.st_ino == item.inode else {
                    throw LocalSendFailure.storage
                }
                var digest = SHA256()
                var count: Int64 = 0
                while count < item.size {
                    try checkCancellation()
                    guard let chunk = try handle.read(upToCount: 1024 * 1024), !chunk.isEmpty else {
                        throw LocalSendFailure.storage
                    }
                    digest.update(data: chunk)
                    count += Int64(chunk.count)
                    guard count <= item.size else { throw LocalSendFailure.storage }
                    if count < item.size {
                        progress((Double(result.count) + Double(count) / Double(item.size)) / Double(plan.count))
                    }
                }
                hash = LocalSendSupport.hex(digest.finalize())
            }
            let mime = UTType(filenameExtension: item.url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            let metadata = item.modified.map { LocalSendFileMetadata(modified: $0) }
            let dto = LocalSendFileDto(id: UUID().uuidString, fileName: item.name, size: item.size,
                                       fileType: mime, sha256: hash, metadata: metadata)
            result.append(Self(dto: dto, url: item.url, data: nil, device: item.device, inode: item.inode))
            progress(Double(result.count) / Double(plan.count))
        }
        try checkCancellation()
        return result
    }
}
