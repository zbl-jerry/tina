// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

enum LocalSendTests {
    static func run(_ suite: TestSuite) {
        for test in [testLocalSendHTTP, testLocalSendSupport, testLocalSendStrings] {
            do { try test(); suite.expect(true, "LocalSend contracts") }
            catch { suite.expect(false, "LocalSend contract failed \(error)") }
        }
        do {
            let fingerprint = String(repeating: "A9", count: 32)
            let json = """
            {"alias":"mac","version":"2.2","fingerprint":"\(fingerprint)","protocol":"https","port":53317,"other":true}
            """
            let device = try JSONDecoder().decode(LocalSendDeviceInfo.self, from: Data(json.utf8))
            suite.expect(device.valid && device.deviceType == nil, "compatible v2 discovery")
            var invalid = device
            invalid.version = "3.0"
            suite.expect(!invalid.valid, "no v3")
            let plain = try JSONDecoder().decode(LocalSendDeviceInfo.self, from: Data("""
            {"alias":"Mobile","version":"2.1","deviceType":"mobile","fingerprint":"peer-42","protocol":"http","port":53317}
            """.utf8))
            suite.expect(plain.valid && plain.protocol == .http && device.protocol == .https, "HTTP discovery and default HTTPS")
            let plainInfo = try JSONDecoder().decode(LocalSendRegisterResponse.self, from: Data("""
            {"alias":"Mobile","version":"2.1","deviceType":"mobile","fingerprint":"peer-42","download":false}
            """.utf8))
            suite.expect(plainInfo.verified(port: 53317, fingerprint: nil, transport: .http, expected: "peer-42")?.protocol == .http,
                         "v2.1 HTTP info may omit the transport and port")
            suite.expect(plainInfo.verified(port: 53317, fingerprint: nil) == nil
                         && plainInfo.verified(port: 53317, fingerprint: nil, transport: .http, expected: "other") == nil,
                         "no implicit HTTP fallback or changed HTTP device ID")
            suite.expect(!LocalSendRegisterResponse.valid(version: "2.1", fingerprint: "", transport: .http)
                         && !LocalSendRegisterResponse.valid(version: "2.1", fingerprint: "a\nb", transport: .http)
                         && !LocalSendRegisterResponse.valid(version: "2.1", fingerprint: String(repeating: "a", count: 129), transport: .http),
                         "bound HTTP device IDs")
            let data = try JSONEncoder().encode(device)
            let response = try JSONDecoder().decode(LocalSendRegisterResponse.self, from: data)
            suite.expect(response.verified(port: 53317, fingerprint: fingerprint) == device, "matched server identity")
            suite.expect(response.verified(port: 53317, fingerprint: "unknown") == nil, "wrong certificate")
            suite.expect(response.verified(port: 53317, fingerprint: nil, transport: .http) == nil,
                         "a response declaring HTTPS cannot be used for HTTP")
            suite.expect(response.verified(port: 65536, fingerprint: fingerprint) == nil, "port bounds")
            suite.expect(LocalSendSupport.validHost("my-mac.local") && !LocalSendSupport.validHost(".local")
                         && LocalSendSupport.resolveLocalHost("localhost") == "127.0.0.1"
                         && LocalSendSupport.resolveLocalHost("example.com") == nil, "local names only")
            for (status, expected) in [(409, LocalSendFailure.busy), (401, .httpPINUnavailable), (200, .invalid)] {
                let reply = LocalSendHTTPResponse(status: status, body: Data(), fingerprint: nil)
                do {
                    _ = try reply.device(port: 53317, transport: .http, expected: nil)
                    suite.expect(false, "invalid probe must fail")
                } catch { suite.expect(error as? LocalSendFailure == expected, "probe preserves status or decoding error") }
            }
            var state = LocalSendTransferState.preparing
            suite.expect(!state.advance(to: .receiving), "cannot switch direction")
            suite.expect(state.advance(to: .waiting) && state.advance(to: .uploading) && state.advance(to: .finished), "upload transitions")
            suite.expect(!state.advance(to: .cancelled), "terminal state cannot change")
            for (status, failure) in [400: LocalSendFailure.invalid, 401: .pinRequired, 403: .rejected, 409: .busy,
                                      422: .checksum, 429: .rateLimited, 500: .storage] {
                suite.expect(LocalSendFailure(status: status) == failure, "status \(status)")
            }
            suite.expect((try? LocalSendIdentity.load(root: nil)) == nil, "no container fails closed")
            var inbox = LocalSendInbox()
            for index in 0...10 {
                inbox.record(.init(id: String(index), alias: "test", state: .finished, message: "text-\(index)"))
            }
            inbox.record(.init(id: "declined", alias: "peer", state: .rejected))
            suite.expect(inbox.results.count == 10 && inbox.results.first?.message == "text-10", "bounded accepted results survive refusal")
            inbox.select("3")
            suite.expect(inbox.results.first?.message == "text-3" && inbox.results.count == 10, "notification selects original result")
            try testLocalSendDiscovery(suite)
            try testLocalSendLoopback(suite)
            try testLocalSendRuntime(suite)
        } catch { suite.expect(false, "LocalSend protocol test failed \(error)") }
    }
}

// Reproduce another app owning the wildcard port without contacting any LAN peer.
private func testLocalSendDiscovery(_ suite: TestSuite) throws {
    let owner = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    guard owner >= 0 else { throw LocalSendFailure.network }
    defer { close(owner) }
    var address = sockaddr_in()
    var size = socklen_t(MemoryLayout<sockaddr_in>.size)
    address.sin_len = UInt8(size)
    address.sin_family = sa_family_t(AF_INET)
    let bound = withUnsafeMutablePointer(to: &address) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            bind(owner, $0, size) == 0 && getsockname(owner, $0, &size) == 0
        }
    }
    guard bound else { throw LocalSendFailure.network }
    let port = UInt16(bigEndian: address.sin_port)
    let queue = DispatchQueue(label: "tina.tests.localsend.discovery")
    let signal = DispatchSemaphore(value: 0)
    var found: [String] = []
    var failures = 0
    let discovery = LocalSendDiscovery(queue: queue, loopbackPort: port, received: { ip, device in
        found.append(ip + "/" + device.fingerprint)
        signal.signal()
    }, failure: { failures += 1 })
    defer { queue.sync { discovery.stop() } }
    let local = LocalSendDeviceInfo(alias: "Local", fingerprint: "local", port: 53318, protocol: .http)
    let other = LocalSendDeviceInfo(alias: "Other", fingerprint: String(repeating: "A", count: 64), port: 53319, announce: false)
    let peer = LocalSendDeviceInfo(alias: "HTTP", fingerprint: "phone", port: 53320, protocol: .http, announce: false)
    queue.sync {
        discovery.start(local)
        discovery.announce(other)
        discovery.announce(peer)
    }
    let deadline = DispatchTime.now() + 2
    let receivedBoth = signal.wait(timeout: deadline) == .success && signal.wait(timeout: deadline) == .success
    suite.expect(receivedBoth && queue.sync {
        failures == 0 && found.sorted() == ["127.0.0.1/\(other.fingerprint)", "127.0.0.1/phone"].sorted()
    }, "group-only UDP binding receives both HTTPS and HTTP announcements and excludes self")
}
