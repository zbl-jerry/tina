// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation
import Network
import Security

/// All state, including request callbacks, belongs to the supplied serial queue.
final class LocalSendHTTPServer {
    private let queue: DispatchQueue
    private let credentials: LocalSendCredentials
    private let handler: (LocalSendHTTPRequest) -> Void
    private var listener: NWListener?
    private var requests = [ObjectIdentifier: LocalSendHTTPRequest]()

    init(queue: DispatchQueue, credentials: LocalSendCredentials,
         handler: @escaping (LocalSendHTTPRequest) -> Void) {
        self.queue = queue
        self.credentials = credentials
        self.handler = handler
    }

    func start(ports: ClosedRange<Int> = 53317...53327, loopbackOnly: Bool = false, ready: @escaping (Int?) -> Void) {
        stop()
        guard ports.lowerBound > 0, ports.upperBound <= 65535 else {
            ready(nil)
            return
        }
        guard case .https(let identity) = credentials else {
            bind(ports, tls: nil, loopbackOnly: loopbackOnly, ready: ready)
            return
        }
        guard let local = sec_identity_create(identity.secIdentity) else { ready(nil); return }
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_set_local_identity(options, local)
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_set_tls_renegotiation_enabled(options, false)
        sec_protocol_options_set_tls_resumption_enabled(options, false)
        sec_protocol_options_set_tls_tickets_enabled(options, false)
        sec_protocol_options_set_peer_authentication_required(options, true)
        sec_protocol_options_set_verify_block(options, { _, trust, complete in
            complete(LocalSendIdentity.fingerprint(of: sec_trust_copy_ref(trust).takeRetainedValue()) != nil)
        }, queue)
        bind(ports, tls: tls, loopbackOnly: loopbackOnly, ready: ready)
    }

    static func ipv4Address(of host: NWEndpoint.Host) -> String? {
        let address: IPv4Address?
        switch host {
        case .ipv4(let v4): address = v4
        case .ipv6(let v6): address = v6.asIPv4
        case .name: address = nil
        @unknown default: address = nil
        }
        guard let raw = address?.rawValue, raw.count == 4 else { return nil }
        let ip = "\(raw[0]).\(raw[1]).\(raw[2]).\(raw[3])"
        return LocalSendSupport.isLocalIP(ip) ? ip : nil
    }

    private func bind(_ ports: ClosedRange<Int>, tls: NWProtocolTLS.Options?, loopbackOnly: Bool, ready: @escaping (Int?) -> Void) {
        let port = ports.lowerBound
        func retry(_ server: LocalSendHTTPServer) {
            guard port < ports.upperBound else { ready(nil); return }
            server.bind((port + 1)...ports.upperBound, tls: tls, loopbackOnly: loopbackOnly, ready: ready)
        }
        let candidate: NWListener
        do {
            let parameters = NWParameters(tls: tls)
            if loopbackOnly { parameters.requiredInterfaceType = .loopback }
            candidate = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: UInt16(port))!)
        } catch { retry(self); return }
        listener = candidate
        candidate.newConnectionHandler = { [weak self, weak candidate] connection in
            guard let self, let candidate, self.listener === candidate, self.requests.count < 32,
                  case .hostPort(let host, _) = connection.endpoint,
                  let ip = Self.ipv4Address(of: host) else { connection.cancel(); return }
            let id = ObjectIdentifier(connection)
            let request = LocalSendHTTPRequest(connection, ip: ip, transport: self.credentials.transport,
                                               queue: self.queue) { [weak self] in
                self?.requests[id] = nil
            }
            self.requests[id] = request
            request.start(self.handler)
        }
        var started = false
        candidate.stateUpdateHandler = { [weak self, weak candidate] state in
            guard let self, let candidate, self.listener === candidate else { return }
            switch state {
            case .ready:
                started = true
                ready(port)
            case .waiting where started:
                // Network.framework can restore the listener on a path change.
                // Stop advertising until the next ready callback.
                ready(nil)
            case .failed, .waiting:
                self.listener = nil
                candidate.cancel()
                if started { ready(nil) } else { retry(self) }
            default: break
            }
        }
        candidate.start(queue: queue)
    }

    func stop() {
        listener?.cancel()
        listener = nil
        for request in requests.values { request.cancel() }
    }
}

final class LocalSendHTTPRequest {
    let ip: String
    let transport: LocalSendTransport
    private(set) var fingerprint: String?
    private var started = false
    private(set) var route = ""
    private(set) var query = [String: String]()
    var onDisconnect: (() -> Void)?
    var onBodyFailure: ((LocalSendFailure) -> Void)?
    private let connection: NWConnection
    private let timer: DispatchSourceTimer
    private let queue: DispatchQueue
    private let remove: () -> Void
    private var parser = LocalSendHTTPParser()
    private var head: LocalSendHTTPParser.Head?
    private var responding = false
    private var closed = false
    private var peerEOF = false
    private var consume: ((Data) throws -> Void)?
    private var completion: (() -> Void)?

    fileprivate init(_ connection: NWConnection, ip: String, transport: LocalSendTransport,
                     queue: DispatchQueue, remove: @escaping () -> Void) {
        self.connection = connection
        self.ip = ip
        self.transport = transport
        self.queue = queue
        self.remove = remove
        timer = DispatchSource.makeTimerSource(queue: queue)
    }

    fileprivate func start(_ handler: @escaping (LocalSendHTTPRequest) -> Void) {
        timer.setEventHandler { [weak self] in self?.cancel() }
        timer.schedule(deadline: .now() + 10)
        timer.resume()
        connection.stateUpdateHandler = { [weak self] state in
            guard let self, !self.closed else { return }
            switch state {
            case .ready where !self.started:
                if self.transport == .https {
                    guard let fingerprint = self.peerFingerprint() else { self.cancel(); return }
                    self.fingerprint = fingerprint
                }
                self.started = true
                self.timer.schedule(deadline: .now() + 5)
                self.readHead(handler)
            case .failed, .cancelled: self.cancel()
            default: break
            }
        }
        connection.start(queue: queue)
    }

    // The listener shares its verify block across clients. Bind the request to
    // this connection's leaf, even when handshakes complete out of order.
    private func peerFingerprint() -> String? {
        guard let tls = connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata else { return nil }
        var leaf: SecCertificate?
        sec_protocol_metadata_access_peer_certificate_chain(tls.securityProtocolMetadata) { cert in
            if leaf == nil { leaf = sec_certificate_copy_ref(cert).takeRetainedValue() }
        }
        var trust: SecTrust?
        guard let leaf, SecTrustCreateWithCertificates(leaf, SecPolicyCreateBasicX509(), &trust) == errSecSuccess,
              let trust else { return nil }
        return LocalSendIdentity.fingerprint(of: trust)
    }

    private func receive(_ process: @escaping (LocalSendHTTPRequest, Data, Bool) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, eof, error in
            guard let self, !self.closed, !self.responding else { return }
            if let data, !data.isEmpty {
                process(self, data, eof || error != nil)
                return
            }
            if error != nil {
                self.cancel()
            } else if self.consume != nil {
                self.fail(400)
            } else {
                self.cancel()
            }
        }
    }

    private func readHead(_ handler: @escaping (LocalSendHTTPRequest) -> Void) {
        receive { request, data, eof in
            do {
                guard let head = try request.parser.readHead(data) else {
                    if eof { request.cancel() } else { request.readHead(handler) }
                    return
                }
                request.head = head
                request.route = head.route
                request.query = head.query
                request.peerEOF = eof
                request.timer.schedule(deadline: .now() + request.timeout)
                handler(request)
            } catch LocalSendHTTPParser.Failure.unknownRoute { request.respond(404) }
            catch { request.respond(400) }
        }
    }

    private var timeout: TimeInterval {
        switch route {
        case "info", "register": return 5
        case "cancel": return 3
        default: return 30
        }
    }

    func readBody(limit: Int64, consume: @escaping (Data) throws -> Void, completion: @escaping () -> Void) {
        guard !closed, !responding, let head else { return }
        self.head = nil
        do { try parser.beginBody(head, limit: limit) } catch { fail(400); return }
        self.consume = consume
        self.completion = completion
        if head.expectsContinue {
            connection.send(content: Data("HTTP/1.1 100 Continue\r\n\r\n".utf8), completion: .contentProcessed { [weak self] error in
                if error != nil { self?.cancel() }
            })
        }
        pump(Data())
    }

    private func pump(_ data: Data, eof: Bool = false) {
        guard let consume else { return }
        if eof { peerEOF = true }
        do {
            guard try parser.readBody(data, consume: consume) else {
                if peerEOF { fail(400); return }
                timer.schedule(deadline: .now() + timeout)
                receive { $0.pump($1, eof: $2) }
                return
            }
        } catch LocalSendHTTPParser.Failure.invalid { fail(400); return }
        catch { fail(500); return }
        let done = completion
        self.consume = nil
        completion = nil
        if route == "prepare-upload" { timer.schedule(deadline: .now() + 310) }
        done?()
        // Keep a receive outstanding during confirmation so EOF releases the slot.
        if !responding && !closed && !peerEOF { receive { request, _, _ in request.fail(400) } }
    }

    private func fail(_ status: Int) {
        if let failure = onBodyFailure {
            onBodyFailure = nil
            onDisconnect = nil
            failure(status == 400 ? .invalid : .storage)
            respond(status)
        } else {
            let notify = onDisconnect
            onDisconnect = nil
            respond(status)
            notify?()
        }
    }

    private static func reasonPhrase(for status: Int) -> String {
        switch status {
        case 200: return "OK"
        case 204: return "No Content"
        case 400: return "Bad Request"
        case 401: return "Unauthorized"
        case 403: return "Forbidden"
        case 404: return "Not Found"
        case 409: return "Conflict"
        case 422: return "Unprocessable Content"
        case 429: return "Too Many Requests"
        case 500: return "Internal Server Error"
        default: return ""
        }
    }

    func respond(_ status: Int, body: Data = Data()) {
        guard !closed, !responding else { return }
        responding = true
        timer.schedule(deadline: .now() + timeout)
        let length = status == 204 ? "" : "Content-Length: \(body.count)\r\n"
        let contentType = status == 204 || body.isEmpty ? "" : "Content-Type: application/json\r\n"
        var response = Data("HTTP/1.1 \(status) \(Self.reasonPhrase(for: status))\r\nConnection: close\r\n\(contentType)\(length)\r\n".utf8)
        if status != 204 { response.append(body) }
        connection.send(content: response, contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { [weak self] error in
            if error == nil { self?.onDisconnect = nil }
            self?.cancel()
        })
    }

    func cancel() {
        guard !closed else { return }
        closed = true
        timer.cancel()
        connection.cancel()
        consume = nil
        completion = nil
        remove()
        let notify = onDisconnect
        onDisconnect = nil
        notify?()
    }
}
