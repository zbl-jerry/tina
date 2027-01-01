// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CryptoKit
import Foundation
import Network
import Security

// Only the test thread waits. Network callbacks always run on the fixture queue.
private final class LoopbackResult<Value>: @unchecked Sendable {
    private let ready = DispatchSemaphore(value: 0)
    private var value: Value?

    func resolve(_ value: Value) {
        self.value = value
        ready.signal()
    }

    func wait(_ operation: String) throws -> Value {
        guard ready.wait(timeout: .now() + 12) == .success, let value else {
            throw NSError(domain: "LocalSendLoopback", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Timed out waiting for \(operation)"])
        }
        return value
    }
}

func testLocalSendLoopback(_ suite: TestSuite) throws {
    let manager = FileManager.default
    let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let folder = root.appendingPathComponent("received", isDirectory: true)
    try manager.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? manager.removeItem(at: root) }
    let host = try LocalSendIdentity.load(root: root.appendingPathComponent("host"))
    let peer = try LocalSendIdentity.load(root: root.appendingPathComponent("peer"))
    let queue = DispatchQueue(label: "tina.tests.localsend.loopback")
    let client = LocalSendHTTPClient(queue: queue, credentials: .https(peer))
    let start = Int.random(in: 55000...64000)
    var simulateFullDisk = false
    let receiver = LocalSendReceiver(queue: queue, info: .init(alias: "host", fingerprint: host.fingerprint, port: start),
                                     folder: folder, confirmation: 2) { writer, chunk in
        if simulateFullDisk { throw LocalSendFailure.storage }
        try writer.write(chunk)
    }
    let server = LocalSendHTTPServer(queue: queue, credentials: .https(host), handler: receiver.handle)
    defer { queue.sync { client.stop(); receiver.stop(); server.stop() } }
    let bound = LoopbackResult<Int?>()
    queue.sync { server.start(ports: start...(start + 8), loopbackOnly: true, ready: bound.resolve) }
    guard let port = try bound.wait("listener") else { throw LocalSendFailure.network }
    let sender = LocalSendDeviceInfo(alias: "peer", fingerprint: peer.fingerprint, port: port)
    var registered: LocalSendDeviceInfo?
    var last: LocalSendTransfer?
    var onTerminal: ((LocalSendTransfer) -> Void)?
    var decide: ((LocalSendOffer) -> Void)?
    queue.sync {
        receiver.info.port = port
        receiver.registered = { _, device in registered = device }
        receiver.update = { offer, transfer in
            last = transfer
            if let offer { decide?(offer) }
            if !transfer.state.active { onTerminal?(transfer) }
        }
    }
    func request(_ route: String, query: [String: String] = [:], body: Data? = nil, file: FileHandle? = nil,
                 expected: String? = nil, progress: ((Int64) -> Void)? = nil) throws -> LocalSendHTTPResponse {
        let reply = LoopbackResult<Result<LocalSendHTTPResponse, LocalSendFailure>>()
        _ = queue.sync {
            client.request(ip: "127.0.0.1", port: port, expected: expected ?? host.fingerprint, route: route,
                           query: query, body: body, file: file, progress: progress, completion: reply.resolve)
        }
        return try reply.wait(route).get()
    }
    func payload(_ files: [LocalSendFileDto], info: LocalSendDeviceInfo? = nil) throws -> Data {
        let indexed = Dictionary(uniqueKeysWithValues: files.map { ($0.id, $0) })
        return try JSONEncoder().encode(LocalSendPrepareUploadRequest(info: info ?? sender, files: indexed))
    }
    func accept(_ files: [LocalSendFileDto], selected: Set<String>? = nil) throws -> LocalSendPrepareUploadResponse {
        queue.sync { decide = { [weak receiver] in receiver?.accept($0.id, selected: selected) } }
        let response = try request("prepare-upload", body: payload(files))
        suite.expect(response.status == 200, "accepted offer returns upload credentials, got \(response.status)")
        return try JSONDecoder().decode(LocalSendPrepareUploadResponse.self, from: response.body)
    }
    func credentials(_ reply: LocalSendPrepareUploadResponse, _ id: String) throws -> [String: String] {
        guard let token = reply.files[id], !token.isEmpty else { throw LocalSendFailure.invalid }
        return ["sessionId": reply.sessionId, "fileId": id, "token": token]
    }

    let registration = try request("register", body: JSONEncoder().encode(sender))
    let info = try JSONDecoder().decode(LocalSendRegisterResponse.self, from: registration.body)
    suite.expect(registration.status == 200 && info.verified(port: port, fingerprint: registration.fingerprint)?.fingerprint == host.fingerprint,
                 "register advertises the server TLS identity")
    suite.expect(queue.sync { registered == sender }, "register verifies the client certificate")
    do {
        _ = try request("info", expected: peer.fingerprint)
        suite.expect(false, "a different server fingerprint must fail")
    } catch LocalSendFailure.identityMismatch { suite.expect(true, "server pin mismatch") }
    let wire = LoopbackWire(queue: queue, port: port, host: host, peer: peer)
    try wire.checkFraming(suite)
    try checkResponseFraming(suite)
    try wire.checkTLSOnly(suite, client: client)
    try wire.checkImmediateClose204(suite)

    let small = LocalSendFileDto(id: "a", fileName: "small.bin", size: 3, fileType: "application/octet-stream")
    let bytes = Data("abc".utf8)
    let offer = try payload([small])
    let traversal = LocalSendFileDto(id: "a", fileName: "../escape", size: 3, fileType: small.fileType)
    suite.expect(try request("prepare-upload", body: payload([traversal])).status == 400, "reject traversal")
    suite.expect(try request("prepare-upload", body: Data("{".utf8)).status == 400, "reject malformed JSON")
    suite.expect(try request("prepare-upload", body: payload([small], info: queue.sync { receiver.info })).status == 403,
                 "offer fingerprint must match client TLS certificate")

    var plaintextListener = sender
    plaintextListener.protocol = .http
    let crossMode = LocalSendFileDto(id: "note", fileName: "note.txt", size: 2, fileType: "text/plain", preview: "ok")
    queue.sync { decide = { [weak receiver] in receiver?.accept($0.id) } }
    suite.expect(try request("prepare-upload", body: payload([crossMode], info: plaintextListener)).status == 204
                 && queue.sync { last?.transport == .https && last?.message == "ok" },
                 "HTTP listener can send over authenticated HTTPS and transfer reflects the real transport")
    var cancelledPort: Int?
    var cancelledTransport: LocalSendTransport?
    queue.sync {
        receiver.cancelPeer = { address, mode, _, _ in cancelledPort = address.port; cancelledTransport = mode }
    }
    plaintextListener.port = 53535
    let crossFile = try request("prepare-upload", body: payload([small], info: plaintextListener))
    queue.sync { receiver.stop(); receiver.cancelPeer = nil }
    suite.expect(crossFile.status == 200 && cancelledPort == plaintextListener.port && cancelledTransport == .http,
                 "receiver cancellation targets the sender's advertised listener")
    var wrongIdentity = queue.sync { receiver.info }
    wrongIdentity.protocol = .http
    suite.expect(try request("prepare-upload", body: payload([crossMode], info: wrongIdentity)).status == 403,
                 "advertising HTTP cannot bypass the TLS certificate check")
    let pin = try LocalSendPIN("0123")
    queue.sync {
        receiver.pin = pin
        receiver.pinRequired = true
        decide = { [weak receiver] in receiver?.reject($0.id) }
    }
    suite.expect(try request("prepare-upload", body: offer).status == 401, "missing PIN")
    suite.expect(try request("prepare-upload", query: ["pin": "1234"], body: offer).status == 401, "wrong PIN")

    do {
        _ = try request("prepare-upload", body: offer, expected: peer.fingerprint)
        suite.expect(false, "prepare pin mismatch cannot become a peer rejection")
    } catch LocalSendFailure.identityMismatch { suite.expect(true, "prepare verifies server identity") }
    let rejection = try request("prepare-upload", query: ["pin": "0123"], body: offer)
    suite.expect(rejection.status == 403 && LocalSendFailure(status: rejection.status) == .rejected,
                 "manual mTLS rejection reaches sender")
    suite.expect(queue.sync { last?.state == .rejected }, "correct PIN reaches manual rejection")
    queue.sync { receiver.pinRequired = false; decide = nil }
    suite.expect(try request("prepare-upload", body: offer).status == 403, "confirmation deadline rejects offer on sender")
    suite.expect(queue.sync { last?.state == .timedOut }, "confirmation deadline expires on receiver")

    let pending = LoopbackResult<String>()
    let aborted = LoopbackResult<Result<LocalSendHTTPResponse, LocalSendFailure>>()
    let terminal = LoopbackResult<LocalSendTransfer>()
    let id = queue.sync {
        decide = { pending.resolve($0.id) }
        onTerminal = terminal.resolve
        return client.request(ip: "127.0.0.1", port: port, expected: host.fingerprint, route: "prepare-upload",
                              body: offer, completion: aborted.resolve)
    }
    let pendingID = try pending.wait("confirmation")
    queue.sync { client.cancel(id) }
    if case .failure(.cancelled) = try aborted.wait("client cancellation") {
        suite.expect(true, "pending offer cancelled")
    } else { suite.expect(false, "client cancellation must remain distinct from rejection") }
    let disconnected = try terminal.wait("sender disconnect")
    suite.expect(disconnected.id == pendingID && disconnected.state == .cancelled, "disconnect cancels pending offer")
    queue.sync {
        onTerminal = nil
        decide = { [weak receiver] in receiver?.accept($0.id) }
    }
    let text = "你好 🌍"
    let message = LocalSendFileDto(id: "m", fileName: "note.txt", size: Int64(text.utf8.count), fileType: "text/plain", preview: text)
    let inline = try request("prepare-upload", body: payload([message]))
    suite.expect(inline.status == 204 && inline.body.isEmpty && queue.sync { last?.message == text && last?.state == .finished },
                 "accepted inline UTF-8 message completes without upload")
    suite.expect(try manager.contentsOfDirectory(atPath: folder.path).isEmpty, "inline message leaves no files")

    let cancelled = try accept([small])
    suite.expect(try request("prepare-upload", body: offer).status == 409, "accepted session occupies the slot")
    suite.expect(try request("cancel", query: ["sessionId": cancelled.sessionId]).status == 200, "sender cancels session")
    suite.expect(queue.sync { last?.state == .cancelled }, "receiver reports cancellation")
    suite.expect(try request("upload", query: credentials(cancelled, small.id), body: bytes).status == 403, "cancel invalidates tokens")

    let oversized = try accept([small])
    let excess = try wire.chunkedUpload(credentials(oversized, small.id), chunks: "4\r\nabcd\r\n0\r\n\r\n")
    suite.expect(excess.hasPrefix("HTTP/1.1 400 "), "chunked upload cannot exceed declared file size")
    suite.expect(try manager.contentsOfDirectory(atPath: folder.path).isEmpty, "oversized stream leaves no partial file")

    suite.expect(queue.sync { last?.state == .failed(.invalid) }, "malformed stream reports a protocol error")
    let diskFull = try accept([small])
    queue.sync { simulateFullDisk = true }
    let writeFailure = try request("upload", query: credentials(diskFull, small.id), body: bytes)
    queue.sync { simulateFullDisk = false }
    suite.expect(writeFailure.status == 500, "writer errors reach the sender before teardown")
    suite.expect(queue.sync { last?.state == .failed(.storage) }, "write failure preserves its cause")
    suite.expect(try manager.contentsOfDirectory(atPath: folder.path).isEmpty, "write failure removes the partial file")

    var corrupt = small
    corrupt.sha256 = String(repeating: "0", count: 64)
    let bad = try accept([corrupt])
    suite.expect(try request("upload", query: credentials(bad, small.id), body: bytes).status == 422, "checksum mismatch")
    suite.expect(queue.sync { last?.state == .failed(.checksum) }, "checksum failure terminates session")
    suite.expect(try manager.contentsOfDirectory(atPath: folder.path).isEmpty, "failed transfer removes partial files")

    let partialGood = LocalSendFileDto(id: "ok", fileName: "partial-ok.bin", size: 3, fileType: small.fileType)
    var partialBad = LocalSendFileDto(id: "bad", fileName: "partial-bad.bin", size: 3, fileType: small.fileType)
    partialBad.sha256 = String(repeating: "0", count: 64)
    let partialBatch = try accept([partialGood, partialBad])
    suite.expect(try request("upload", query: credentials(partialBatch, partialBad.id), body: bytes).status == 422,
                 "single corrupt file in batch returns 422")
    suite.expect(queue.sync { last?.state == .receiving && last?.failedFiles == 1 },
                 "multi-file session continues after single file failure")
    suite.expect(try request("upload", query: credentials(partialBatch, partialGood.id), body: bytes).status == 200,
                 "remaining file in batch still uploads")
    suite.expect(queue.sync { last?.state == .finished && last?.urls.count == 1 && last?.failedFiles == 1 && last?.skipped == 1 },
                 "batch finishes with partial success preserving received files")
    try manager.removeItem(at: folder.appendingPathComponent("partial-ok.bin"))

    let overrideFolder = root.appendingPathComponent("override-inbox", isDirectory: true)
    try manager.createDirectory(at: overrideFolder, withIntermediateDirectories: true)
    queue.sync { decide = { [weak receiver] in receiver?.accept($0.id, folder: overrideFolder) } }
    let overrideResp = try request("prepare-upload", body: payload([small]))
    suite.expect(overrideResp.status == 200, "accept with folder override returns 200")
    let overrideSession = try JSONDecoder().decode(LocalSendPrepareUploadResponse.self, from: overrideResp.body)
    suite.expect(try request("upload", query: credentials(overrideSession, small.id), body: bytes).status == 200,
                 "upload to override folder succeeds")
    suite.expect((try? Data(contentsOf: overrideFolder.appendingPathComponent(small.fileName))) == bytes,
                 "override folder receives file bytes")

    let data = Data((0...255).map(UInt8.init).flatMap { Array(repeating: $0, count: 2049) })
    let source = root.appendingPathComponent("source")
    try data.write(to: source)
    let large = LocalSendFileDto(id: "b+&=%", fileName: "one/二/🌍.bin", size: Int64(data.count), fileType: small.fileType,
                                 sha256: LocalSendSupport.hex(SHA256.hash(data: data)))
    let skipped = LocalSendFileDto(id: "c", fileName: "skip.bin", size: 3, fileType: small.fileType)
    let batch = try accept([small, large, skipped], selected: [small.id, large.id])
    suite.expect(Set(batch.files.keys) == [small.id, large.id], "only selected files receive tokens")
    let first = try credentials(batch, small.id)
    let second = try credentials(batch, large.id)
    var swapped = first
    swapped["token"] = second["token"]
    suite.expect(try request("upload", query: swapped, body: bytes).status == 403, "token is bound to its file")
    let chunked = try wire.chunkedUpload(first, chunks: "1\r\na\r\n2\r\nbc\r\n0\r\n\r\n")
    suite.expect(chunked.hasPrefix("HTTP/1.1 200 "), "chunked file accepted after 100 Continue")
    suite.expect(queue.sync { last?.state == .receiving }, "session waits for second file")
    suite.expect(try request("upload", query: first, body: bytes).status == 403, "spent token cannot be replayed")
    let handle = try FileHandle(forReadingFrom: source)
    defer { try? handle.close() }
    try manager.removeItem(at: source)
    var counts = [Int64]()
    let upload = try request("upload", query: second, file: handle, progress: { counts.append($0) })
    suite.expect(upload.status == 200, "streamed pinned file accepted")
    suite.expect(counts.last == large.size && counts == counts.sorted(), "upload progress reaches the exact file size")
    suite.expect(try handle.offset() == UInt64(data.count), "pinned file consumed in one pass")
    suite.expect(queue.sync { last?.state == .finished && last?.urls.count == 2 }, "batch completes after both files")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent(small.fileName)) == bytes, "first file preserved")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent(large.fileName)) == data, "nested streamed bytes preserved")
    suite.expect(!manager.fileExists(atPath: folder.appendingPathComponent(skipped.fileName).path), "unselected file absent")

    queue.sync { receiver.pinRequired = true }
    for _ in 0..<5 {
        suite.expect(try request("prepare-upload", query: ["pin": "1234"], body: offer).status == 401, "wrong PIN before lockout")
    }
    suite.expect(try request("prepare-upload", query: ["pin": "0123"], body: offer).status == 429, "PIN lockout survives mTLS")

    queue.sync { server.stop() }
    let stopped = ProcessInfo.processInfo.systemUptime
    do {
        _ = try request("info")
        suite.expect(false, "stopped listener must be unreachable")
    } catch LocalSendFailure.network {
        suite.expect(ProcessInfo.processInfo.systemUptime - stopped < 3, "connection refusal precedes the info timeout")
    }
}

private func checkResponseFraming(_ suite: TestSuite) throws {
    var parser = LocalSendHTTPParser()
    var body = Data()
    let head = "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n"
    let message = Data((head + "2\r\nab\r\n1\r\nc\r\n0\r\n\r\n").utf8)
    for (index, byte) in message.enumerated() {
        let status = try parser.readResponse(Data([byte]), eof: false, body: &body)
        if status != (index == message.count - 1 ? 200 : nil) { throw LocalSendFailure.invalid }
    }
    suite.expect(body == Data("abc".utf8), "fragmented chunked response")
    for invalid in [head + "1\r\na\r\n80000\r\n", "HTTP/1.1 200 OK\r\nContent-Length: 524289\r\n\r\n",
                    "HTTP/1.1 200 OK\r\nContent-Length: 0\r\nTransfer-Encoding: chunked\r\n\r\n"] {
        var decoder = LocalSendHTTPParser()
        var output = Data()
        do {
            _ = try decoder.readResponse(Data(invalid.utf8), eof: false, body: &output)
            suite.expect(false, "reject oversized or ambiguous response")
        } catch LocalSendHTTPParser.Failure.invalid { suite.expect(true, "bounded response") }
    }
}

// Raw TLS fixtures exercise malformed framing and peers that omit mutual authentication.
private struct LoopbackWire {
    let queue: DispatchQueue
    let port: Int
    let host: LocalSendIdentity
    let peer: LocalSendIdentity

    func checkTLSOnly(_ suite: TestSuite, client: LocalSendHTTPClient) throws {
        let tls = NWProtocolTLS.Options()
        guard let identity = sec_identity_create(host.secIdentity) else { throw LocalSendFailure.invalid }
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, identity)
        sec_protocol_options_set_peer_authentication_required(tls.securityProtocolOptions, false)
        let parameters = NWParameters(tls: tls)
        parameters.requiredInterfaceType = .loopback
        let listener = try NWListener(using: parameters)
        defer { listener.cancel() }
        let bound = LoopbackResult<UInt16>()
        let observed = LoopbackResult<Int>()
        listener.stateUpdateHandler = { [weak listener] state in
            if case .ready = state, let port = listener?.port { bound.resolve(port.rawValue) }
        }
        listener.newConnectionHandler = { connection in
            connection.start(queue: queue)
            connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { bytes, _, _, _ in
                observed.resolve(bytes?.count ?? 0)
                guard bytes?.isEmpty == false else { connection.cancel(); return }
                connection.send(content: Data("HTTP/1.1 204 No Content\r\n\r\n".utf8),
                                completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        listener.start(queue: queue)
        let target = Int(try bound.wait("TLS-only listener"))
        let result = LoopbackResult<Result<LocalSendHTTPResponse, LocalSendFailure>>()
        _ = queue.sync {
            client.request(ip: "127.0.0.1", port: target, expected: host.fingerprint, route: "prepare-upload",
                           query: ["pin": "0123"], body: Data("private preview".utf8), completion: result.resolve)
        }
        let reply = try result.wait("TLS-only peer")
        suite.expect(try observed.wait("TLS-only request bytes") == 0, "TLS-only peer receives no HTTP bytes")
        if case .failure(.clientAuthMissing) = reply {
            suite.expect(true, "TLS-only peer refused with distinct clientAuthMissing error")
        } else { suite.expect(false, "a valid pin without a client certificate challenge must fail with clientAuthMissing") }
    }

    func checkImmediateClose204(_ suite: TestSuite) throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        let listener = try NWListener(using: parameters)
        defer { listener.cancel() }
        let bound = LoopbackResult<UInt16>()
        listener.stateUpdateHandler = { [weak listener] state in
            if case .ready = state, let port = listener?.port { bound.resolve(port.rawValue) }
        }
        listener.newConnectionHandler = { connection in
            connection.start(queue: queue)
            connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { _, _, _, _ in
                connection.send(content: Data("HTTP/1.1 204 No Content\r\nConnection: close\r\n\r\n".utf8),
                                contentContext: .finalMessage, isComplete: true,
                                completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        listener.start(queue: queue)
        let target = Int(try bound.wait("immediate 204 listener"))
        let plainClient = LocalSendHTTPClient(queue: queue, credentials: .http("sender"))
        defer { queue.sync { plainClient.stop() } }
        let result = LoopbackResult<Result<LocalSendHTTPResponse, LocalSendFailure>>()
        _ = queue.sync {
            plainClient.request(ip: "127.0.0.1", port: target, expected: "peer", route: "prepare-upload",
                                body: Data("{}".utf8), completion: result.resolve)
        }
        let reply = try result.wait("immediate 204 response").get()
        suite.expect(reply.status == 204 && reply.body.isEmpty, "204 followed immediately by close succeeds")
    }

    func chunkedUpload(_ query: [String: String], chunks: String) throws -> String {
        let target = try path("upload", query: query)
        let head = "POST \(target) HTTP/1.1\r\nHost: localhost\r\nTransfer-Encoding: chunked\r\nExpect: 100-continue"
        return try exchange(head, afterContinue: chunks)
    }

    private func path(_ route: String, query: [String: String]) throws -> String {
        var parts = URLComponents()
        parts.path = "/api/localsend/v2/" + route
        if !query.isEmpty { parts.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
        guard let target = parts.string else { throw LocalSendFailure.invalid }
        return target
    }

    private func exchange(_ head: String, afterContinue: String? = nil, authenticated: Bool = true,
                          halfClose: Bool = false) throws -> String {
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        if authenticated {
            guard let identity = sec_identity_create(peer.secIdentity) else { throw LocalSendFailure.invalid }
            sec_protocol_options_set_local_identity(options, identity)
        }
        let fingerprint = host.fingerprint
        sec_protocol_options_set_verify_block(options, { _, trust, complete in
            complete(LocalSendIdentity.fingerprint(of: sec_trust_copy_ref(trust).takeRetainedValue()) == fingerprint)
        }, queue)
        let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: UInt16(port))!, using: NWParameters(tls: tls))
        defer { connection.cancel() }
        connection.start(queue: queue)
        func readHead() throws -> String {
            var data = Data()
            while data.range(of: Data("\r\n\r\n".utf8)) == nil {
                let part = LoopbackResult<Data?>()
                connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { bytes, _, _, _ in part.resolve(bytes) }
                guard let bytes = try part.wait("TLS response"), !bytes.isEmpty else { throw LocalSendFailure.network }
                data.append(bytes)
            }
            return String(decoding: data, as: UTF8.self)
        }
        if halfClose {
            connection.send(content: Data((head + "\r\n\r\n").utf8), contentContext: .finalMessage, isComplete: true,
                            completion: .idempotent)
        } else {
            connection.send(content: Data((head + "\r\n\r\n").utf8), completion: .idempotent)
        }
        if let afterContinue {
            let interim = try readHead()
            guard interim.hasPrefix("HTTP/1.1 100 Continue\r\n") else { throw LocalSendFailure.invalid }
            connection.send(content: Data(afterContinue.utf8), completion: .idempotent)
        }
        return try readHead()
    }

    func checkFraming(_ suite: TestSuite) throws {
        let info = "GET /api/localsend/v2/info HTTP/1.1\r\nHost: localhost"
        suite.expect(try exchange(info).hasPrefix("HTTP/1.1 200 OK\r\n"), "authenticated raw TLS control")
        suite.expect(try exchange(info, halfClose: true).hasPrefix("HTTP/1.1 200 OK\r\n"),
                     "half-closed request with trailing data succeeds")
        do {
            _ = try exchange(info, authenticated: false)
            suite.expect(false, "no HTTP response permitted without client certificate")
        } catch LocalSendFailure.network { suite.expect(true, "mTLS rejects missing certificate") }
        let register = "POST /api/localsend/v2/register HTTP/1.1\r\nHost: localhost"
        suite.expect(try exchange(register + "\r\nContent-Length: 262145").hasPrefix("HTTP/1.1 400 "), "reject oversized body before reading")
        suite.expect(try exchange(info + "\r\nX: " + String(repeating: "a", count: 32768)).hasPrefix("HTTP/1.1 400 "), "reject oversized header")
        suite.expect(try exchange("DELETE /api/localsend/v2/info HTTP/1.1").hasPrefix("HTTP/1.1 404 "), "reject unsupported method")
    }
}
