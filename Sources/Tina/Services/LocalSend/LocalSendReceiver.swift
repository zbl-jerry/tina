// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CryptoKit
import Foundation
import os

/// All methods and the connection callbacks run on the server's serial queue.
/// Several uploads may belong to one accepted offer, but there is only one offer slot.
final class LocalSendReceiver {
    private final class Session {
        let offer: LocalSendOffer
        let ip: String
        let port: Int
        let peerTransport: LocalSendTransport
        let certificate: String?
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        var folder: URL
        var request: LocalSendHTTPRequest?
        var transfer: LocalSendTransfer
        var files: [String: LocalSendFileDto]
        var tokens: [String: String] = [:]
        var uploads: [String: LocalSendHTTPRequest] = [:]
        var writers: [String: LocalSendWriter] = [:]
        var lastFailure: LocalSendFailure?
        var timer: DispatchSourceTimer?
        var bytes: Int64 = 0
        var total: Int64 = 0
        var start: TimeInterval = 0
        var lastUpdate: TimeInterval = 0

        init(_ offer: LocalSendOffer, payload: LocalSendPrepareUploadRequest, request: LocalSendHTTPRequest) {
            self.offer = offer
            self.folder = offer.folder
            self.request = request
            certificate = request.fingerprint
            ip = request.ip
            port = payload.info.port
            peerTransport = payload.info.protocol
            files = payload.files
            let totalBytes = offer.files.reduce(Int64(0)) { $0 + $1.size }
            transfer = LocalSendTransfer(id: offer.id, alias: offer.alias, state: .pendingConfirmation,
                                         transport: request.transport, totalFiles: offer.files.count,
                                         totalBytes: totalBytes, firstFileName: offer.files.first?.fileName,
                                         folder: offer.folder, isText: offer.message != nil)
        }

        func matches(_ request: LocalSendHTTPRequest) -> Bool {
            request.ip == ip && request.fingerprint == certificate && request.query["sessionId"] == offer.id
        }
    }

    private let queue: DispatchQueue
    private let ioQueue = DispatchQueue(label: "LocalSend.storage", qos: .utility)
    private let confirmation: TimeInterval
    private let idle: TimeInterval
    private let writeChunk: (LocalSendWriter, Data) throws -> Void
    private var active: Session?
    private var attempts: [String: [Date]] = [:]
    private var failures: [String: [Date]] = [:]
    var info: LocalSendDeviceInfo
    var folder: URL
    var pinRequired = false
    var pin: LocalSendPIN?
    var trusted: [LocalSendTrusted] = []
    var advertised: ((LocalSendAddress, LocalSendDeviceInfo) -> Void)?
    var registered: ((LocalSendAddress, LocalSendDeviceInfo) -> Void)?
    var update: ((LocalSendOffer?, LocalSendTransfer) -> Void)?
    var remoteCancel: ((String, String?, String) -> Bool)?
    var cancelPeer: ((LocalSendAddress, LocalSendTransport, String, String) -> Void)?

    init(queue: DispatchQueue, info: LocalSendDeviceInfo, folder: URL,
         confirmation: TimeInterval = 60, idle: TimeInterval = 30,
         writeChunk: @escaping (LocalSendWriter, Data) throws -> Void = { try $0.write($1) }) {
        self.queue = queue
        self.info = info
        self.folder = folder
        self.confirmation = confirmation
        self.idle = idle
        self.writeChunk = writeChunk
    }

    func handle(_ request: LocalSendHTTPRequest) {
        guard request.transport == info.protocol else { request.respond(403); return }
        if info.discoveryOnly == true && request.route != "cancel" {
            // Do not identify the cancellation port as a receiver to older /info clients.
            request.respond(404)
            return
        }
        switch request.route {
        case "upload": upload(request)
        case "cancel", "info":
            request.readBody(limit: 0, consume: { _ in }) { [weak self, weak request] in
                guard let self, let request else { return }
                if request.route == "info" { self.identify(request) } else { self.cancel(request) }
            }
        case "register", "prepare-upload":
            var body = Data()
            let limit: Int64 = request.route == "prepare-upload" ? LocalSendSupport.prepareBodyLimit : 256 * 1024
            request.readBody(limit: limit, consume: { body.append($0) }) { [weak self, weak request] in
                guard let self, let request else { return }
                if request.route == "register" {
                    guard let device = try? JSONDecoder().decode(LocalSendDeviceInfo.self, from: body),
                          device.valid else { request.respond(400); return }
                    self.learnPeer(device, from: request)
                    self.identify(request)
                } else { self.prepare(request, body: body) }
            }
        default: request.respond(404)
        }
    }

    // A peer advertises its own listener, which can use another protocol. Check
    // that endpoint before listing it and never treat HTTP claims as TLS identity.
    private func learnPeer(_ device: LocalSendDeviceInfo, from request: LocalSendHTTPRequest) {
        guard device.discoveryOnly != true else { return }
        let address = LocalSendAddress(ip: request.ip, port: device.port)
        if device.protocol != request.transport {
            advertised?(address, device)
        } else if request.transport == .http || device.fingerprint.uppercased() == request.fingerprint {
            registered?(address, device)
        }
    }

    private func identify(_ request: LocalSendHTTPRequest) {
        let reply = LocalSendRegisterResponse(alias: info.alias, version: info.version, deviceModel: info.deviceModel,
                                               deviceType: info.deviceType, fingerprint: info.fingerprint, download: false,
                                               discoveryOnly: info.discoveryOnly)
        guard let data = try? JSONEncoder().encode(reply) else { request.respond(500); return }
        request.respond(200, body: data)
    }

    private func allow(_ request: LocalSendHTTPRequest) -> Bool {
        let now = Date()
        let ip = request.ip
        attempts = attempts.compactMapValues { dates in
            guard let last = dates.last, now.timeIntervalSince(last) < 60 else { return nil }
            return dates.filter { now.timeIntervalSince($0) < 60 }
        }
        guard attempts.count < 256 || attempts[ip] != nil, attempts[ip, default: []].count < 30 else {
            request.respond(429); return false
        }
        attempts[ip, default: []].append(now)
        // No PIN, even a correct one, can authorize a plaintext request.
        if request.transport == .http && (pinRequired || request.query["pin"] != nil) {
            request.respond(403); return false
        }
        guard pinRequired else { return true }
        failures = failures.filter { now.timeIntervalSince($0.value.last ?? .distantPast) < 600 }
        failures[ip] = failures[ip]?.filter { now.timeIntervalSince($0) < 600 }
        guard failures.count < 256 || failures[ip] != nil, failures[ip, default: []].count < 5 else {
            request.respond(429); return false
        }
        guard let input = request.query["pin"] else { request.respond(401); return false }
        guard pin?.matches(input) == true else {
            failures[ip, default: []].append(now)
            request.respond(401); return false
        }
        failures[ip] = nil
        return true
    }

    private func prepare(_ request: LocalSendHTTPRequest, body: Data) {
        guard active == nil else { request.respond(409); return }
        guard allow(request) else { return }
        guard let payload = try? JSONDecoder().decode(LocalSendPrepareUploadRequest.self, from: body), payload.valid else {
            request.respond(400); return
        }
        let id = request.transport.identifier(payload.info.fingerprint)
        guard request.transport == .http || id == request.fingerprint else {
            AppLog.notice(.localSend, "receive denied reason=identityMismatch", rateLimitKey: "receive-identity", interval: 5)
            request.respond(403); return
        }
        let offer = LocalSendOffer(id: UUID().uuidString, transport: request.transport, sourceIP: request.ip,
                                   alias: LocalSendSupport.deviceName(payload.info.alias),
                                   fingerprint: id, files: payload.files.values.sorted { $0.id < $1.id },
                                   message: LocalSendSupport.message(payload.files), folder: folder,
                                   deadline: Date().addingTimeInterval(confirmation))
        let session = Session(offer, payload: payload, request: request)
        active = session
        request.onDisconnect = { [weak self, weak session] in
            if let session { self?.finish(session, .cancelled) }
        }
        if offer.message == nil {
            let total = offer.files.reduce(Int64(0)) { $0 + $1.size }
            let values = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
            let capacity = values?.volumeAvailableCapacityForImportantUsage
                ?? values?.volumeAvailableCapacity.map(Int64.init)
            guard let path = try? LocalSendSupport.fileSystemPath(folder),
                  FileManager.default.isWritableFile(atPath: path),
                  let capacity, total <= capacity / 10 * 9 else {
                request.respond(500); finish(session, .failed(.storage)); return
            }
        }
        learnPeer(payload.info, from: request)
        let automatic = trusted.contains { $0.accepts(id, transport: request.transport, ip: request.ip) }
        AppLog.notice(.localSend, "receive transport=\(request.transport.rawValue) advertised=\(payload.info.protocol.rawValue) automatic=\(automatic)",
                      rateLimitKey: "receive-\(request.transport.rawValue)-\(automatic)", interval: 2)
        if automatic {
            accept(offer.id)
        } else {
            schedule(session, after: confirmation)
            update?(offer, session.transfer)
        }
    }

    private func schedule(_ session: Session, after delay: TimeInterval) {
        session.timer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.setEventHandler { [weak self, weak session] in
            guard let self, let session, self.active === session else { return }
            if let request = session.request {
                request.respond(403)
                self.finish(session, .timedOut)
            } else { self.finish(session, .failed(.timedOut)) }
        }
        timer.schedule(deadline: .now() + delay)
        timer.resume()
        session.timer = timer
    }

    private func hasSpace(in destination: URL, for bytes: Int64) -> Bool {
        let values = try? destination.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        let capacity = values?.volumeAvailableCapacityForImportantUsage
            ?? values?.volumeAvailableCapacity.map(Int64.init)
        guard let path = try? LocalSendSupport.fileSystemPath(destination),
              FileManager.default.isWritableFile(atPath: path),
              let capacity, bytes <= capacity / 10 * 9 else { return false }
        return true
    }

    func accept(_ id: String, selected: Set<String>? = nil, folder overrideFolder: URL? = nil,
                onAccepted: ((LocalSendOffer) -> Void)? = nil) {
        guard let session = active, session.offer.id == id, let request = session.request else { return }
        guard session.offer.deadline > Date() else { request.respond(403); finish(session, .timedOut); return }
        if let selected { session.files = session.files.filter { selected.contains($0.key) } }
        guard !session.files.isEmpty else { reject(id); return }
        if let overrideFolder, session.offer.message == nil {
            let needed = session.files.values.reduce(Int64(0)) { $0 + $1.size }
            guard hasSpace(in: overrideFolder, for: needed) else {
                request.respond(500); finish(session, .failed(.storage)); return
            }
            session.folder = overrideFolder
            session.transfer.folder = overrideFolder
        }
        request.onDisconnect = nil
        request.onBodyFailure = nil
        if let message = session.offer.message {
            if let expected = session.files.values.first?.sha256,
               LocalSendSupport.hex(SHA256.hash(data: Data(message.utf8))) != expected.lowercased() {
                request.respond(422); finish(session, .failed(.checksum)); return
            }
            onAccepted?(session.offer)
            session.transfer.message = message
            request.respond(204)
            finish(session, .finished)
            return
        }
        session.request = nil
        session.total = session.files.values.reduce(0) { $0 + $1.size }
        session.transfer.totalFiles = session.files.count
        session.transfer.totalBytes = session.total
        session.transfer.firstFileName = session.offer.files.first { session.files[$0.id] != nil }?.fileName
        session.start = ProcessInfo.processInfo.systemUptime
        session.tokens = session.files.mapValues { _ in
            var random = SystemRandomNumberGenerator()
            return (0..<32).map { _ in String(format: "%02X", random.next() as UInt8) }.joined()
        }
        let reply = LocalSendPrepareUploadResponse(sessionId: id, files: session.tokens)
        guard let data = try? JSONEncoder().encode(reply) else { request.respond(500); finish(session, .failed(.invalid)); return }
        onAccepted?(session.offer)
        request.respond(200, body: data)
        schedule(session, after: idle)
        if session.transfer.state.advance(to: .receiving) { update?(nil, session.transfer) }
    }

    func reject(_ id: String) {
        guard let session = active, session.offer.id == id, let request = session.request else { return }
        request.onDisconnect = nil
        request.onBodyFailure = nil
        request.respond(403)
        finish(session, .rejected)
    }

    private func failFile(_ key: String, in session: Session, failure: LocalSendFailure) {
        guard active === session else { return }
        session.uploads[key] = nil
        session.writers[key]?.cancel()
        session.writers[key] = nil
        session.files[key] = nil
        session.tokens[key] = nil
        session.transfer.failedFiles += 1
        session.lastFailure = session.lastFailure ?? failure
        if session.files.isEmpty {
            if session.transfer.urls.isEmpty {
                finish(session, .failed(session.lastFailure ?? failure))
            } else {
                session.transfer.skipped += session.transfer.failedFiles
                finish(session, .finished)
            }
        } else {
            update?(nil, session.transfer)
            if session.uploads.isEmpty { schedule(session, after: idle) }
        }
    }

    private func upload(_ request: LocalSendHTTPRequest) {
        guard let key = request.query["fileId"], let token = request.query["token"], request.query["sessionId"] != nil
        else { request.respond(400); return }
        guard let session = active, session.matches(request), session.tokens[key] == token,
              let file = session.files[key], session.uploads[key] == nil else { request.respond(403); return }
        let writer: LocalSendWriter
        do { writer = try LocalSendWriter(folder: session.folder, file: file) }
        catch { request.respond(500); failFile(key, in: session, failure: .storage); return }
        session.uploads[key] = request
        session.writers[key] = writer
        session.timer?.cancel()
        request.onDisconnect = { [weak self, weak session] in
            if let session { self?.failFile(key, in: session, failure: .network) }
        }
        // Leave the current connection open long enough to deliver its error.
        request.onBodyFailure = { [weak self, weak session] failure in
            guard let self, let session else { return }
            self.failFile(key, in: session, failure: failure)
        }
        var received: Int64 = 0
        request.readBody(limit: file.size, consume: { [weak self, weak session] data in
            guard let self, let session else { throw LocalSendFailure.cancelled }
            try self.writeChunk(writer, data)
            session.bytes += Int64(data.count)
            received += Int64(data.count)
            let now = ProcessInfo.processInfo.systemUptime
            if now - session.lastUpdate >= 0.1 || received == file.size {
                session.lastUpdate = now
                session.transfer.name = file.fileName
                session.transfer.fileProgress = Double(received) / Double(max(file.size, 1))
                session.transfer.progress = Double(session.bytes) / Double(max(session.total, 1))
                session.transfer.speed = Double(session.bytes) / max(now - session.start, 0.001)
                self.update?(nil, session.transfer)
            }
        }) { [weak self, weak session, weak request] in
            guard let self, let session, let request else { return }
            request.onDisconnect = nil
            request.onBodyFailure = nil
            session.writers[key] = nil
            // Run fsync and atomic rename off the network queue so slow/external volumes cannot stall peers.
            self.ioQueue.async { [weak self, weak session, weak request, queue = self.queue] in
                let result = Result {
                    try writer.finish(cancelled: { session?.cancelled.withLock { $0 } ?? true })
                }
                queue.async { [weak self, weak session, weak request] in
                    guard let self, let session, let request else { return }
                    session.uploads[key] = nil
                    guard self.active === session else { request.cancel(); return }
                    switch result {
                    case .success(let saved):
                        session.transfer.urls.append(saved)
                        session.files[key] = nil
                        session.tokens[key] = nil
                        request.respond(200)
                        if session.files.isEmpty {
                            if session.transfer.failedFiles > 0 {
                                session.transfer.skipped += session.transfer.failedFiles
                            }
                            self.finish(session, .finished)
                        } else if session.uploads.isEmpty {
                            self.schedule(session, after: self.idle)
                        }
                    case .failure(let error):
                        let failure = error as? LocalSendFailure ?? .storage
                        request.respond(failure == .checksum ? 422 : failure == .invalid ? 400 : 500)
                        self.failFile(key, in: session, failure: failure)
                    }
                }
            }
        }
    }

    private func cancel(_ request: LocalSendHTTPRequest) {
        if let session = active, let waiting = session.request,
           session.ip == request.ip, session.certificate == request.fingerprint,
           request.query["sessionId"] == nil || request.query["sessionId"] == session.offer.id {
            waiting.respond(403)
            finish(session, .cancelled)
            request.respond(200)
            return
        }
        guard let id = request.query["sessionId"] else { request.respond(400); return }
        if let session = active, session.matches(request) {
            finish(session, .cancelled)
            request.respond(200)
        } else if remoteCancel?(request.ip, request.fingerprint, id) == true { request.respond(200) }
        else { request.respond(403) }
    }

    func stop() {
        if let session = active {
            if let request = session.request {
                request.onDisconnect = nil
                request.onBodyFailure = nil
                request.respond(403)
            } else {
                cancelPeer?(.init(ip: session.ip, port: session.port), session.peerTransport,
                            session.offer.fingerprint, session.offer.id)
            }
            finish(session, .cancelled)
        }
        ioQueue.sync {}
    }

    private func finish(_ session: Session, _ state: LocalSendTransferState) {
        guard active === session, session.transfer.state.advance(to: state) else { return }
        session.cancelled.withLock { $0 = true }
        active = nil
        session.timer?.cancel()
        for writer in session.writers.values { writer.cancel() }
        for request in session.uploads.values { request.cancel() }
        if state == .finished { session.transfer.progress = 1 }
        update?(nil, session.transfer)
    }
}
