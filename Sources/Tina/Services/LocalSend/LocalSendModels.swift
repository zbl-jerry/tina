// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

// A peer's transport is fixed when discovered. A failed handshake never changes it.
enum LocalSendTransport: String, Codable, Sendable {
    case https, http

    var manualKey: String {
        self == .http ? DefaultsKey.localSendHTTPManualDevices : DefaultsKey.localSendManualDevices
    }

    // Only a verified certificate allows merging several addresses into one target.
    func deviceKey(_ id: String, at address: LocalSendAddress) -> String {
        self == .http ? "\(address.label)/\(id)" : id
    }

    func identifier(_ value: String) -> String {
        self == .https ? value.uppercased() : value
    }
}

struct LocalSendDeviceInfo: Codable, Equatable, Sendable {
    var alias: String
    var version = "2.2"
    var deviceModel: String? = "macOS"
    var deviceType: String? = "desktop"
    let fingerprint: String
    var port: Int
    var `protocol`: LocalSendTransport = .https
    var download: Bool? = false
    var announce: Bool?
    // Older Tina releases also announced their restricted callback as an endpoint.
    // Never list it as a transfer destination.
    var discoveryOnly: Bool?

    var valid: Bool {
        LocalSendRegisterResponse.valid(version: version, fingerprint: fingerprint, transport: `protocol`)
            && (1...65535).contains(port)
            && !LocalSendSupport.deviceName(alias).isEmpty
    }
}

// /info and /register responses can omit the transport and port.
struct LocalSendRegisterResponse: Codable, Equatable, Sendable {
    let alias: String
    let version: String
    let deviceModel: String?
    let deviceType: String?
    let fingerprint: String
    let download: Bool?

    var `protocol`: LocalSendTransport?
    var discoveryOnly: Bool?

    static func valid(version: String, fingerprint: String, transport: LocalSendTransport = .https) -> Bool {
        guard version.hasPrefix("2."), version.count > 2,
              version.utf8.dropFirst(2).allSatisfy({ (48...57).contains($0) }) else { return false }
        switch transport {
        case .https: return fingerprint.utf8.count == 64 && fingerprint.allSatisfy(\.isHexDigit)
        case .http: return (1...128).contains(fingerprint.utf8.count) && fingerprint.utf8.allSatisfy { (33...126).contains($0) }
        }
    }

    // In HTTP mode the claimed ID is only a consistency check, never identity proof.
    func verified(port: Int, fingerprint certificate: String?, transport: LocalSendTransport = .https,
                  expected: String? = nil) -> LocalSendDeviceInfo? {
        let id = transport.identifier(fingerprint)
        guard discoveryOnly != true, `protocol` == nil || `protocol` == transport, expected == nil || expected == id else { return nil }
        switch transport {
        case .https: guard certificate == id else { return nil }
        case .http: guard certificate == nil else { return nil }
        }
        let device = LocalSendDeviceInfo(alias: LocalSendSupport.deviceName(alias), version: version,
                                         deviceModel: deviceModel, deviceType: deviceType,
                                         fingerprint: id, port: port, protocol: transport, download: download)
        return device.valid ? device : nil
    }
}

struct LocalSendFileMetadata: Codable, Equatable, Sendable {
    var modified: String?
    var accessed: String?
}

struct LocalSendFileDto: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let fileName: String
    let size: Int64
    let fileType: String
    var sha256: String?
    var preview: String?
    var metadata: LocalSendFileMetadata?
}

struct LocalSendPrepareUploadRequest: Codable, Equatable, Sendable {
    let info: LocalSendDeviceInfo
    let files: [String: LocalSendFileDto]

    var valid: Bool {
        guard info.valid, (1...LocalSendSupport.maxFileCount).contains(files.count) else { return false }
        var remaining: Int64 = 100_000_000_000
        for (key, file) in files {
            guard !key.isEmpty, key.utf8.count <= 256, key == file.id,
                  file.size >= 0, file.size <= remaining,
                  LocalSendSupport.sanitizedRelativePath(file.fileName) != nil else { return false }
            if let hash = file.sha256, hash.utf8.count != 64 || !hash.allSatisfy(\.isHexDigit) { return false }
            remaining -= file.size
        }
        return true
    }
}

struct LocalSendPrepareUploadResponse: Codable, Equatable, Sendable {
    let sessionId: String
    let files: [String: String]
}

enum LocalSendFailure: Error, Equatable, Sendable {
    case invalid, storage, sourceChanged, checksum, cancelled, identityMismatch, timedOut, network
    case pinRequired, httpPINUnavailable, rejected, busy, localBusy, rateLimited, clientAuthMissing, tooManyFiles

    init(status: Int) {
        switch status {
        case 400: self = .invalid
        case 401: self = .pinRequired
        case 403: self = .rejected
        case 409: self = .busy
        case 422: self = .checksum
        case 429: self = .rateLimited
        case 500: self = .storage
        default: self = .network
        }
    }
}

enum LocalSendTransferState: Equatable, Sendable {
    case preparing, waiting, uploading, pendingConfirmation, receiving
    case finished, cancelled, rejected, timedOut, failed(LocalSendFailure)

    var active: Bool {
        switch self {
        case .preparing, .waiting, .uploading, .pendingConfirmation, .receiving: return true
        default: return false
        }
    }

    mutating func advance(to next: Self) -> Bool {
        guard active else { return false }
        switch (self, next) {
        case (.preparing, .waiting), (.waiting, .uploading), (.pendingConfirmation, .receiving),
             (.waiting, .finished), (.uploading, .finished), (.receiving, .finished),
             (.pendingConfirmation, .finished), (.pendingConfirmation, .rejected), (.pendingConfirmation, .timedOut),
             (_, .cancelled), (_, .failed):
            self = next
            return true
        default: return false
        }
    }
}

struct LocalSendAddress: Codable, Equatable, Sendable {
    let ip: String
    let port: Int
    var label: String { "\(ip):\(port)" }
}

struct LocalSendDevice: Identifiable, Equatable, Sendable {
    let fingerprint: String
    let alias: String
    var deviceModel: String?
    var deviceType: String?
    var addresses: [LocalSendAddress] = []
    var online = false
    var lastSeen = Date()
    var transport: LocalSendTransport = .https
    var reachableFromUs = false
    var reachedUs = false
    var id: String { addresses.first.map { transport.deviceKey(fingerprint, at: $0) } ?? fingerprint }
}

struct LocalSendTrusted: Codable, Identifiable, Sendable {
    let fingerprint: String
    let alias: String
    var addedAt = Date()
    // Older records have neither field. They can only authorize verified TLS peers.
    var autoSave: Bool?
    var httpIP: String?
    var transport: LocalSendTransport?
    var lastSeen: Date?
    var id: String { Self.identifier(fingerprint) }

    var effectiveTransport: LocalSendTransport {
        transport ?? (httpIP == nil ? .https : .http)
    }

    static func identifier(_ value: String) -> String {
        // Official clients can advertise the same certificate digest in either case.
        value.utf8.count == 64 && value.allSatisfy(\.isHexDigit) ? value.uppercased() : value
    }

    func accepts(_ peer: String, transport: LocalSendTransport, ip: String?) -> Bool {
        guard autoSave == true, id == Self.identifier(peer) else { return false }
        switch transport {
        case .https: return true // The receiver has already matched the connection certificate.
        case .http: return self.transport != .https && httpIP != nil && httpIP == ip
        }
    }
}

struct LocalSendManual: Codable, Identifiable, Sendable {
    let fingerprint: String
    let alias: String
    let address: LocalSendAddress
    var id: String { address.label }
}

struct LocalSendOffer: Identifiable, Sendable {
    let id: String
    let transport: LocalSendTransport
    let sourceIP: String
    let alias: String
    let fingerprint: String
    let files: [LocalSendFileDto]
    let message: String?
    let folder: URL
    let deadline: Date
}

struct LocalSendTransfer: Identifiable, Sendable {
    let id: String
    let alias: String
    var state: LocalSendTransferState
    var transport: LocalSendTransport = .https
    var targetID: String?
    var name = ""
    var progress = 0.0
    var fileProgress = 0.0
    var speed = 0.0
    var skipped = 0
    var failedFiles = 0
    var totalFiles = 0
    var totalBytes: Int64 = 0
    var firstFileName: String?
    var urls: [URL] = []
    var completedPaths: Set<String> = []
    var folder: URL?
    var isText = false
    var message: String?
}

/// Transfer history retains up to 50 entries (persisting metadata only; text content
/// is never written to disk). Failed attempts cannot displace successful transfers,
/// and opening a notification changes only the panel's selected result.
struct LocalSendHistory {
    static let maxPerSuccessGroup = 20
    static let maxFailures = 10

    enum Direction: String, Codable, Hashable { case incoming, outgoing }

    struct Entry: Identifiable {
        let transfer: LocalSendTransfer
        let direction: Direction
        let date: Date
        var id: String { transfer.id }
        fileprivate var retentionGroup: Direction? { transfer.state == .finished ? direction : nil }
    }

    struct PersistedEntry: Codable {
        let id: String
        let alias: String
        let direction: Direction
        let date: Date
        let transport: LocalSendTransport
        let status: String
        let failureCode: String?
        let name: String
        let skipped: Int
        let failedFiles: Int
        let totalFiles: Int
        let totalBytes: Int64
        let firstFileName: String?
        let filePaths: [String]
        let folderPath: String?
        let isText: Bool
    }

    private(set) var entries: [Entry] = []
    private var selectedID: String?

    func entries(for direction: Direction?) -> [Entry] {
        guard let direction else { return entries }
        return entries.filter { $0.direction == direction }
    }

    mutating func record(_ transfer: LocalSendTransfer, direction: Direction, at date: Date = Date()) {
        guard !transfer.state.active, !entries.contains(where: { $0.id == transfer.id }) else { return }
        let entry = Entry(transfer: transfer, direction: direction, date: date)
        if entry.retentionGroup == .incoming { selectedID = nil }
        let limit = entry.retentionGroup == nil ? Self.maxFailures : Self.maxPerSuccessGroup
        let group = entries.indices.filter { entries[$0].retentionGroup == entry.retentionGroup }
        if group.count >= limit, let oldest = group.last { entries.remove(at: oldest) }
        entries.insert(entry, at: 0)
    }

    var received: [LocalSendTransfer] {
        var results = entries.compactMap { $0.retentionGroup == .incoming ? $0.transfer : nil }
        if let selectedID, let index = results.firstIndex(where: { $0.id == selectedID }) {
            let selected = results.remove(at: index)
            results.insert(selected, at: 0)
        }
        return results
    }

    mutating func selectReceived(_ id: String) {
        if received.contains(where: { $0.id == id }) { selectedID = id }
    }

    /// Serializes metadata only; text message bodies are intentionally excluded.
    func persistedEntries() -> [PersistedEntry] {
        entries.prefix(50).map { entry in
            let t = entry.transfer
            let (status, failureCode) = Self.encodeState(t.state)
            return PersistedEntry(
                id: t.id, alias: t.alias, direction: entry.direction, date: entry.date,
                transport: t.transport, status: status, failureCode: failureCode,
                name: t.isText ? "" : t.name, skipped: t.skipped, failedFiles: t.failedFiles,
                totalFiles: t.totalFiles, totalBytes: t.totalBytes,
                firstFileName: t.isText ? nil : t.firstFileName,
                filePaths: t.urls.map(\.path), folderPath: t.folder?.path, isText: t.isText
            )
        }
    }

    static func load(from persisted: [PersistedEntry]) -> LocalSendHistory {
        var history = LocalSendHistory()
        for item in persisted.reversed() {
            let state = decodeState(status: item.status, failureCode: item.failureCode)
            let transfer = LocalSendTransfer(
                id: item.id, alias: item.alias, state: state, transport: item.transport,
                name: item.name, progress: state == .finished ? 1 : 0, skipped: item.skipped,
                failedFiles: item.failedFiles, totalFiles: item.totalFiles, totalBytes: item.totalBytes,
                firstFileName: item.firstFileName,
                urls: item.filePaths.map { URL(fileURLWithPath: $0) },
                folder: item.folderPath.map { URL(fileURLWithPath: $0, isDirectory: true) },
                isText: item.isText, message: nil
            )
            history.record(transfer, direction: item.direction, at: item.date)
        }
        return history
    }

    private static func encodeState(_ state: LocalSendTransferState) -> (String, String?) {
        switch state {
        case .finished: return ("finished", nil)
        case .cancelled: return ("cancelled", nil)
        case .rejected: return ("rejected", nil)
        case .timedOut: return ("timedOut", nil)
        case .failed(let failure): return ("failed", String(describing: failure))
        default: return ("cancelled", nil)
        }
    }

    private static func decodeState(status: String, failureCode: String?) -> LocalSendTransferState {
        switch status {
        case "finished": return .finished
        case "rejected": return .rejected
        case "timedOut": return .timedOut
        case "failed":
            let failure: LocalSendFailure
            switch failureCode {
            case "invalid": failure = .invalid
            case "storage": failure = .storage
            case "sourceChanged": failure = .sourceChanged
            case "checksum": failure = .checksum
            case "cancelled": failure = .cancelled
            case "identityMismatch": failure = .identityMismatch
            case "timedOut": failure = .timedOut
            case "pinRequired": failure = .pinRequired
            case "httpPINUnavailable": failure = .httpPINUnavailable
            case "rejected": failure = .rejected
            case "busy": failure = .busy
            case "localBusy": failure = .localBusy
            case "rateLimited": failure = .rateLimited
            case "clientAuthMissing": failure = .clientAuthMissing
            case "tooManyFiles": failure = .tooManyFiles
            default: failure = .network
            }
            return .failed(failure)
        default: return .cancelled
        }
    }
}
