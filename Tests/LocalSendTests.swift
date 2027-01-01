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
            testLocalSendHistory(suite)
            try testLocalSendClipboard(suite)
            try testLocalSendDiscovery(suite)
            try testLocalSendLoopback(suite)
            try testLocalSendRuntime(suite)
        } catch { suite.expect(false, "LocalSend protocol test failed \(error)") }
    }
}

private func testLocalSendHistory(_ suite: TestSuite) {
    var history = LocalSendHistory()
    for state in [LocalSendTransferState.preparing, .waiting, .receiving, .uploading, .pendingConfirmation] {
        history.record(.init(id: "live", alias: "peer", state: state), direction: .incoming)
    }
    suite.expect(history.entries.isEmpty, "progress and pending offers do not create history")
    for index in 0...20 {
        history.record(.init(id: String(index), alias: "test", state: .finished, isText: true, message: "text-\(index)"), direction: .incoming)
    }
    let time = Date()
    let file = URL(fileURLWithPath: "/tmp/example.txt")
    let sent = LocalSendTransfer(id: "out", alias: "Mac", state: .finished, transport: .http, urls: [file])
    history.record(sent, direction: .outgoing, at: time)
    history.record(.init(id: "declined", alias: "peer", state: .rejected), direction: .incoming)
    history.record(sent, direction: .outgoing)
    suite.expect(history.entries(for: nil).prefix(3).map(\.id) == ["declined", "out", "20"],
                 "both directions are newest first and duplicate callbacks do not reorder history")
    let outgoing = history.entries(for: .outgoing)
    suite.expect(outgoing.count == 1 && outgoing.first?.date == time && outgoing.first?.transfer.urls == [file]
                 && outgoing.first?.transfer.transport == .http, "sent history retains the original time, transport and Finder target")
    suite.expect(history.entries(for: .incoming).count == 21 && history.received.count == 20
                 && history.received.first?.message == "text-20", "bounded accepted results survive refusal")
    history.selectReceived("3")
    suite.expect(history.received.first?.message == "text-3" && history.entries.first?.id == "declined",
                 "notification selects its original result without rewriting chronology")
    for index in 0...20 {
        history.record(.init(id: "send-\(index)", alias: "Mac", state: .finished), direction: .outgoing)
        history.record(.init(id: "error-\(index)", alias: "Mac", state: .failed(.network)), direction: .outgoing)
    }
    history.record(.init(id: "cancel", alias: "phone", state: .cancelled), direction: .incoming)
    history.record(.init(id: "timeout", alias: "phone", state: .timedOut), direction: .incoming)
    suite.expect(history.entries.count == 50 && history.entries.first?.transfer.state == .timedOut
                 && !history.entries.contains(where: { $0.id == "out" }) && history.received.first?.id == "3",
                 "sends and failed attempts are bounded independently up to 50 and cannot evict accepted content")
    // Persisted history keeps metadata without storing text bodies on disk.
    let encoded = try? JSONEncoder().encode(history.persistedEntries())
    let decoded = encoded.flatMap { try? JSONDecoder().decode([LocalSendHistory.PersistedEntry].self, from: $0) }
    let restored = decoded.map(LocalSendHistory.load(from:))
    suite.expect(restored?.entries.count == 50 && restored?.entries.allSatisfy({ $0.transfer.message == nil }) == true,
                 "persisted history retains metadata up to 50 entries and omits text message content")
    history.record(.init(id: "new", alias: "phone", state: .finished), direction: .incoming)
    suite.expect(history.received.first?.id == "new", "next successful receive restores latest-first panel order")
    history = LocalSendHistory()
    suite.expect(history.entries.isEmpty && history.received.isEmpty, "reset drops both history and notification targets")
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
