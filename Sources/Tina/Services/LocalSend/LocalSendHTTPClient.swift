// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation
import Network
import Security

struct LocalSendHTTPResponse {
    let status: Int
    let body: Data
    let fingerprint: String?

    func device(port: Int, transport: LocalSendTransport, expected: String?) throws -> LocalSendDeviceInfo {
        guard status == 200 else {
            if status == 401 && transport == .http { throw LocalSendFailure.httpPINUnavailable }
            throw LocalSendFailure(status: status)
        }
        guard let reply = try? JSONDecoder().decode(LocalSendRegisterResponse.self, from: body),
              reply.protocol == nil || reply.protocol == transport,
              LocalSendRegisterResponse.valid(version: reply.version, fingerprint: reply.fingerprint, transport: transport),
              !LocalSendSupport.deviceName(reply.alias).isEmpty else { throw LocalSendFailure.invalid }
        guard let peer = reply.verified(port: port, fingerprint: fingerprint, transport: transport, expected: expected)
        else { throw LocalSendFailure.identityMismatch }
        return peer
    }
}

final class LocalSendHTTPClient {
    private let queue: DispatchQueue
    private let credentials: LocalSendCredentials
    var transport: LocalSendTransport { credentials.transport }
    private var pending: [UUID: LocalSendRequest] = [:]

    init(queue: DispatchQueue, credentials: LocalSendCredentials) {
        self.queue = queue
        self.credentials = credentials
    }

    @discardableResult
    func request(ip: String, port: Int, expected: String?, route: String, query: [String: String] = [:],
                 body: Data? = nil, file: FileHandle? = nil, timeoutOverride: TimeInterval? = nil,
                 progress: ((Int64) -> Void)? = nil,
                 completion: @escaping (Result<LocalSendHTTPResponse, LocalSendFailure>) -> Void) -> UUID {
        let id = UUID()
        let timeout: TimeInterval
        switch route {
        case "info", "register": timeout = timeoutOverride ?? 5
        case "prepare-upload": timeout = timeoutOverride ?? 300
        case "upload": timeout = timeoutOverride ?? 30
        case "cancel": timeout = timeoutOverride ?? 3
        default: timeout = 0
        }
        let maxBody = route == "prepare-upload" ? LocalSendRequest.prepareLimit : LocalSendRequest.limit
        guard timeout > 0, LocalSendSupport.isLocalIP(ip), (1...65535).contains(port),
              expected != nil || route == "info" || route == "register",
              file == nil || (route == "upload" && body == nil),
              route != "info" || body == nil,
              route == "upload" || (body?.count ?? 0) <= maxBody,
              let address = IPv4Address(ip) else {
            queue.async { completion(.failure(.invalid)) }
            return id
        }
        if transport == .http && query["pin"] != nil {
            queue.async { completion(.failure(.httpPINUnavailable)) }
            return id
        }
        var parts = URLComponents()
        parts.path = "/api/localsend/v2/" + route
        if !query.isEmpty {
            parts.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let target = parts.string, target.utf8.count < 32 * 1024 else {
            queue.async { completion(.failure(.invalid)) }
            return id
        }
        let request = LocalSendRequest(queue: queue, progress: progress) { [weak self] result in
            self?.pending[id] = nil
            completion(result)
        }
        pending[id] = request
        request.start(address: address, port: UInt16(port), credentials: credentials, expected: expected, route: route,
                      target: target, body: body ?? Data(), file: file, timeout: timeout)
        return id
    }

    func cancel(_ id: UUID) { pending[id]?.cancel() }

    func stop() {
        for request in pending.values { request.cancel() }
    }
    deinit { stop() }
}

// HTTPS gates even the request line (PIN/token) on mTLS readiness.
private final class LocalSendRequest {
    static let limit = 256 * 1024
    static let prepareLimit = Int(LocalSendSupport.prepareBodyLimit)
    private let queue: DispatchQueue
    private let timer: DispatchSourceTimer
    private let progress: ((Int64) -> Void)?
    private let completion: (Result<LocalSendHTTPResponse, LocalSendFailure>) -> Void
    private var connection: NWConnection?
    private var fingerprint: String?
    private var challenged = false
    private var started = false
    private var finished = false
    private var parser = LocalSendHTTPParser()
    private var responseBody = Data()
    private var source: FileHandle?
    private var length: Int64 = 0
    private var sent: Int64 = 0
    private var finalWritePending = false
    private var pendingSuccess: LocalSendHTTPResponse?
    private var lastProgress: TimeInterval = 0
    private var uploading = false

    init(queue: DispatchQueue, progress: ((Int64) -> Void)?,
         completion: @escaping (Result<LocalSendHTTPResponse, LocalSendFailure>) -> Void) {
        self.queue = queue
        self.progress = progress
        self.completion = completion
        timer = DispatchSource.makeTimerSource(queue: queue)
    }

    func start(address: IPv4Address, port: UInt16, credentials: LocalSendCredentials,
               expected: String?, route: String,
               target: String, body: Data, file: FileHandle?, timeout: TimeInterval) {
        timer.setEventHandler { [weak self] in self?.finish(.failure(.timedOut)) }
        timer.schedule(deadline: .now() + min(timeout, 10))
        timer.resume()
        uploading = route == "upload"
        length = Int64(body.count)
        if let file {
            var info = stat()
            guard fstat(file.fileDescriptor, &info) == 0,
                  info.st_mode & S_IFMT == S_IFREG, info.st_size >= 0 else { finish(.failure(.storage)); return }
            source = file
            length = info.st_size
        }
        let method = route == "info" ? "GET" : "POST"
        var head = "\(method) \(target) HTTP/1.1\r\nHost: \(address):\(port)\r\nConnection: close\r\n"
        if method == "POST" {
            head += "Content-Length: \(length)\r\n"
            head += uploading ? "Content-Type: application/octet-stream\r\n" : "Content-Type: application/json\r\n"
        }
        head += "\r\n"
        guard head.utf8.count <= 32 * 1024 else { finish(.failure(.invalid)); return }

        let parameters: NWParameters
        switch credentials {
        case .http: parameters = .tcp
        case .https(let identity):
            guard let local = sec_identity_create(identity.secIdentity) else { finish(.failure(.invalid)); return }
            parameters = tlsParameters(local: local, expected: expected)
        }
        parameters.preferNoProxies = true
        let connection = NWConnection(host: .ipv4(address), port: NWEndpoint.Port(rawValue: port)!, using: parameters)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            guard let self, !self.finished else { return }
            switch state {
            case .ready where !self.started:
                if credentials.transport == .https {
                    if self.fingerprint == nil {
                        self.finish(.failure(.identityMismatch)); return
                    }
                    if !self.challenged {
                        self.finish(.failure(.clientAuthMissing)); return
                    }
                }
                self.started = true
                if timeout > 10 { self.timer.schedule(deadline: .now() + timeout) }
                self.send(Data(head.utf8), body: body, count: 0)
            case .waiting where !self.started, .failed, .cancelled: self.finish(.failure(.network))
            default: break
            }
        }
        connection.start(queue: queue)
    }

    private func tlsParameters(local: sec_identity_t, expected: String?) -> NWParameters {
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_set_tls_renegotiation_enabled(options, false)
        sec_protocol_options_set_tls_resumption_enabled(options, false)
        sec_protocol_options_set_tls_tickets_enabled(options, false)
        sec_protocol_options_set_peer_authentication_required(options, true)
        sec_protocol_options_set_verify_block(options, { [weak self] _, trust, complete in
            guard let self, !self.finished,
                  let pin = LocalSendIdentity.fingerprint(of: sec_trust_copy_ref(trust).takeRetainedValue()),
                  expected == nil || expected == pin else {
                complete(false)
                self?.finish(.failure(.identityMismatch))
                return
            }
            self.fingerprint = pin
            complete(true)
        }, queue)
        sec_protocol_options_set_challenge_block(options, { [weak self] _, complete in
            guard let self, !self.finished else { complete(nil); return }
            self.challenged = true
            complete(local)
        }, queue)
        return NWParameters(tls: tls)
    }

    func cancel() { finish(.failure(.cancelled)) }

    private func finish(_ result: Result<LocalSendHTTPResponse, LocalSendFailure>) {
        guard !finished else { return }
        finished = true
        timer.cancel()
        connection?.cancel()
        connection = nil
        source = nil
        queue.async { [completion] in completion(result) }
    }

    // Keep a single write outstanding. Read the next chunk only after TCP accepts this one.
    private func send(_ data: Data, body: Data, count: Int) {
        finalWritePending = sent + Int64(count) == length
        connection?.send(content: data, completion: .contentProcessed { [weak self] error in
            guard let self, !self.finished else { return }
            guard error == nil else { self.finish(.failure(.network)); return }
            if self.uploading { self.timer.schedule(deadline: .now() + 30) }
            // A peer can reject the headers before consuming a large upload.
            if count == 0 { self.receive() }
            self.sent += Int64(count)
            let now = ProcessInfo.processInfo.systemUptime
            if count > 0 && (self.sent == self.length || now - self.lastProgress >= 0.1) {
                self.lastProgress = now
                self.progress?(self.sent)
                guard !self.finished else { return }
            }
            if let response = self.pendingSuccess {
                self.finish(.success(response))
                return
            }
            guard self.sent < self.length else { return }
            let size = Int(min(64 * 1024, self.length - self.sent))
            let chunk: Data
            if let source = self.source {
                guard let bytes = try? source.read(upToCount: size), !bytes.isEmpty else {
                    self.finish(.failure(.storage)); return
                }
                chunk = bytes
            } else {
                chunk = body.dropFirst(Int(self.sent)).prefix(size)
            }
            self.send(chunk, body: body, count: chunk.count)
        })
    }

    private func deliver(status: Int) {
        let response = LocalSendHTTPResponse(status: status, body: responseBody, fingerprint: fingerprint)
        // A fast reply can precede the last contentProcessed callback. Never
        // accept a 2xx before all bytes are submitted and the write succeeds.
        if status >= 300 || sent == length { finish(.success(response)) }
        else if finalWritePending { pendingSuccess = response }
        else { finish(.failure(.invalid)) }
    }

    private func receive() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, eof, error in
            guard let self, !self.finished else { return }
            if self.uploading { self.timer.schedule(deadline: .now() + 30) }
            let terminated = eof || error != nil
            if let data, !data.isEmpty {
                do {
                    if let status = try self.parser.readResponse(data, eof: terminated, body: &self.responseBody) {
                        self.deliver(status: status)
                        return
                    }
                } catch { self.finish(.failure(.invalid)); return }
                if terminated { self.finish(.failure(.network)) }
                else { self.receive() }
                return
            }
            if error != nil {
                self.finish(.failure(.network))
                return
            }
            if eof {
                do {
                    if let status = try self.parser.readResponse(Data(), eof: true, body: &self.responseBody) {
                        self.deliver(status: status)
                    } else {
                        self.finish(.failure(.network))
                    }
                } catch { self.finish(.failure(.invalid)) }
                return
            }
            self.receive()
        }
    }
}
