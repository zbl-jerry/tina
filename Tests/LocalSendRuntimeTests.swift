// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// Two independent identities exercise the actual sender, preferences, trust and
/// teardown without broadcasting or touching the user's settings or Downloads.
func testLocalSendRuntime(_ suite: TestSuite) throws {
    let manager = FileManager.default
    let id = "com.tina.tests.localsend.\(UUID().uuidString)"
    let root = manager.temporaryDirectory.appendingPathComponent(id, isDirectory: true)
    let folder = root.appendingPathComponent("inbox", isDirectory: true)
    try manager.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? manager.removeItem(at: root) }
    guard let defaults = UserDefaults(suiteName: id) else { throw LocalSendFailure.storage }
    defer { defaults.removePersistentDomain(forName: id) }
    defaults.set(folder.path, forKey: DefaultsKey.localSendSaveFolderPath)
    let initial = LocalSendPreferences(defaults: defaults)
    suite.expect(initial.transport == .https && !initial.legacyAutoAccept, "encrypted receive asks for confirmation by default")
    defaults.set("trustedAutoAccept", forKey: DefaultsKey.localSendReceivePolicy)
    defaults.set(true, forKey: DefaultsKey.localSendUseHTTP)
    let plain = LocalSendPreferences(defaults: defaults)
    suite.expect(plain.transport == .http && plain.legacyAutoAccept, "the old TLS setting remains available for migration while using HTTP")
    defaults.set(false, forKey: DefaultsKey.localSendUseHTTP)
    suite.expect(LocalSendPreferences(defaults: defaults).legacyAutoAccept, "returning to HTTPS restores trusted auto-accept")
    defaults.removeObject(forKey: DefaultsKey.localSendReceivePolicy)
    defaults.set("Receiver", forKey: DefaultsKey.localSendDeviceName)
    let preferences = LocalSendPreferences(defaults: defaults)
    let host = try LocalSendIdentity.load(root: root)
    let peer = try LocalSendIdentity.load(root: root.appendingPathComponent("sender"))
    suite.expect(try LocalSendIdentity.load(root: root).fingerprint == host.fingerprint, "identity survives a restart")
    let queue = DispatchQueue(label: "tina.tests.localsend.runtime")
    let started = DispatchSemaphore(value: 0)
    let terminal = DispatchSemaphore(value: 0)
    var port: Int?
    var pending: LocalSendOffer?
    var message: String?
    var onOffer: ((LocalSendOffer) -> Void)?
    var result: LocalSendTransfer?
    var prompts = 0
    let runtime = LocalSendRuntime(queue: queue, root: root, credentials: .https(host), preferences: preferences, defaults: defaults) { event in
        switch event {
        case .ready(let value, _, _, _): port = value; started.signal()
        case .receiving(let offer, let transfer):
            pending = offer
            if let offer { prompts += 1; onOffer?(offer) }
            if transfer.state == .finished { message = transfer.message }
        default: break
        }
    }
    let client = LocalSendHTTPClient(queue: queue, credentials: .https(peer))
    defer { queue.sync { runtime.stop(); client.stop() } }
    let first = Int.random(in: 54500...59000)
    queue.sync { runtime.start(ports: first...(first + 5), loopbackOnly: true) }
    guard started.wait(timeout: .now() + 5) == .success, let port else { throw LocalSendFailure.network }
    let endpoint = LocalSendAddress(ip: "127.0.0.1", port: port)
    let target = LocalSendDevice(fingerprint: host.fingerprint, alias: "Receiver", addresses: [endpoint], online: true)
    let local = LocalSendDeviceInfo(alias: "Sender", fingerprint: peer.fingerprint, port: port)
    func send(_ payload: LocalSendPayload, pin: String? = nil) throws -> LocalSendTransferState {
        let sender = LocalSendSender(queue: queue, client: client, info: local, target: target)
        queue.sync {
            result = nil
            sender.update = { transfer in
                if !transfer.state.active { result = transfer; terminal.signal() }
            }
            sender.send(payload, pin: pin)
        }
        defer { withExtendedLifetime(sender) {} }
        guard terminal.wait(timeout: .now() + 8) == .success, let state = queue.sync(execute: { result?.state }) else {
            throw LocalSendFailure.timedOut
        }
        return state
    }
    queue.sync {
        runtime.setPIN("0123")
        runtime.configure(preferences) // Queued before the PIN save completed.
        onOffer = { [weak runtime] offer in
            runtime?.accept(offer.id, trust: true)
        }
    }
    suite.expect(try send(.text("hello")) == .failed(.pinRequired), "sender prompts for receiver PIN")
    suite.expect(queue.sync { result?.message == nil }, "an unsuccessful send leaves no text in the result")
    suite.expect(try send(.text("你好"), pin: "0123") == .finished, "correct PIN completes after confirmation")
    suite.expect(queue.sync { result?.message == "你好" }, "outgoing history has the accepted inline text after a 204 response")
    suite.expect(queue.sync { prompts == 1 && pending == nil && message == "你好" }, "untrusted peer required approval")
    queue.sync { onOffer = nil }
    suite.expect(try send(.text("PIN")) == .failed(.pinRequired), "trust does not bypass the receiver PIN")
    let source = root.appendingPathComponent("multi", isDirectory: true)
    try manager.createDirectory(at: source, withIntermediateDirectories: true)
    let bytes = Data(repeating: 7, count: 128 * 1024)
    try bytes.write(to: source.appendingPathComponent("测试 🐾.bin"))
    try Data().write(to: source.appendingPathComponent("empty.txt"))
    for i in 1...4 {
        try Data(repeating: UInt8(i), count: 8192).write(to: source.appendingPathComponent("concurrent-\(i).bin"))
    }
    suite.expect(try send(.bind([source]), pin: "0123") == .finished, "trusted concurrent folder transfer completes")
    suite.expect(queue.sync { prompts == 1 }, "trusted fingerprint skips the second confirmation")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent("multi/测试 🐾.bin")) == bytes, "folder bytes intact")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent("multi/empty.txt")).isEmpty, "empty file sent")
    for i in 1...4 {
        suite.expect(try Data(contentsOf: folder.appendingPathComponent("multi/concurrent-\(i).bin"))
                     == Data(repeating: UInt8(i), count: 8192), "concurrent upload file \(i) intact")
    }
    // HTTPS trust record must NOT authorize plaintext HTTP.
    let httpsTrust = LocalSendTrusted(fingerprint: peer.fingerprint, alias: "Sender", autoSave: true, httpIP: nil, transport: .https)
    suite.expect(httpsTrust.accepts(peer.fingerprint, transport: .https, ip: "127.0.0.1")
                 && !httpsTrust.accepts(peer.fingerprint, transport: .http, ip: "127.0.0.1"),
                 "explicit HTTPS trust only authorizes HTTPS")
    guard let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="),
          let capture = LocalSendPayload.capture(png), case .screenshot(_, let name) = capture else {
        throw LocalSendFailure.invalid
    }
    suite.expect(try send(capture, pin: "0123") == .finished, "in-memory screenshot transfer completes")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent(name)) == png, "received PNG is byte-identical")
    suite.expect(queue.sync { result?.urls.isEmpty == true && prompts == 1 }, "screenshot needs no local file or extra prompt")
    queue.sync {
        runtime.untrust(peer.fingerprint)
        runtime.setPIN(nil)
        runtime.configure(preferences)
        onOffer = { [weak runtime] offer in runtime?.reject(offer.id) }
    }
    suite.expect(try send(.text("decline")) == .failed(.rejected), "revocation restores confirmation and reports rejection")
    suite.expect(queue.sync { prompts == 2 }, "no silent approval after trust removal")
    let pendingRequest = DispatchSemaphore(value: 0)
    let cancelledRequest = DispatchSemaphore(value: 0)
    let spec = LocalSendFileDto(id: "inline", fileName: "note.txt", size: 2, fileType: "text/plain", preview: "ok")
    let body = try JSONEncoder().encode(LocalSendPrepareUploadRequest(info: local, files: [spec.id: spec]))
    queue.sync {
        onOffer = { _ in pendingRequest.signal() }
        client.request(ip: endpoint.ip, port: port, expected: host.fingerprint, route: "prepare-upload", body: body) { _ in }
    }
    suite.expect(pendingRequest.wait(timeout: .now() + 5) == .success, "pending prepare awaits decision")
    queue.sync {
        _ = client.request(ip: endpoint.ip, port: port, expected: host.fingerprint, route: "cancel") { reply in
            if case .success(let response) = reply, response.status == 200 { cancelledRequest.signal() }
        }
    }
    suite.expect(cancelledRequest.wait(timeout: .now() + 5) == .success && queue.sync { pending == nil },
                 "authenticated pending sender can cancel before it knows the session ID")
    queue.sync { runtime.stop() }
    suite.expect(try send(.text("offline")) == .failed(.network), "stopped runtime is unreachable")
    defaults.set(Data("broken".utf8), forKey: DefaultsKey.localSendManualDevices)
    suite.expect(LocalSendPreferences(defaults: defaults).invalidManualRecords, "manual pins fail closed on corruption")
    let trust = root.appendingPathComponent("trusted-devices.json")
    let corrupt = Data("broken".utf8)
    try corrupt.write(to: trust)
    var refused = false
    queue.sync {
        let broken = LocalSendRuntime(queue: queue, root: root, credentials: .https(host), preferences: preferences, defaults: defaults) {
            if case .storageError = $0 { refused = true }
        }
        broken.start(ports: port...port, loopbackOnly: true)
        broken.untrust(peer.fingerprint)
        broken.stop()
    }
    suite.expect(try Data(contentsOf: trust) == corrupt && refused, "invalid trust store survives without starting a listener")
    suite.expect(try LocalSendIdentity.load(root: root, reset: true).fingerprint != host.fingerprint, "reset rotates certificate")
    try testLocalSendMixedDiscovery(suite, root: root.appendingPathComponent("mixed"))
    try testLocalSendHTTPRuntime(suite, root: root.appendingPathComponent("http"), png: png)
}

private func testLocalSendHTTPRuntime(_ suite: TestSuite, root: URL, png: Data) throws {
    let senderSuite = "com.tina.tests.localsend.sender.\(UUID().uuidString)"
    let receiverSuite = "com.tina.tests.localsend.receiver.\(UUID().uuidString)"
    guard let outgoing = UserDefaults(suiteName: senderSuite), let incoming = UserDefaults(suiteName: receiverSuite) else {
        throw LocalSendFailure.storage
    }
    defer {
        outgoing.removePersistentDomain(forName: senderSuite)
        incoming.removePersistentDomain(forName: receiverSuite)
    }
    let folder = root.appendingPathComponent("inbox", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    outgoing.set(true, forKey: DefaultsKey.localSendUseHTTP)
    incoming.set(true, forKey: DefaultsKey.localSendUseHTTP)
    incoming.set(folder.path, forKey: DefaultsKey.localSendSaveFolderPath)
    incoming.set("trustedAutoAccept", forKey: DefaultsKey.localSendReceivePolicy)
    let queue = DispatchQueue(label: "tina.tests.localsend.http.runtime")
    func start(_ name: String, _ defaults: UserDefaults, _ emit: @escaping (LocalSendRuntime.Event) -> Void) throws
        -> (LocalSendRuntime, Int, String) {
        let directory = root.appendingPathComponent(name)
        let preferences = LocalSendPreferences(defaults: defaults)
        let credentials = try LocalSendCredentials.load(for: preferences.transport, root: directory, defaults: defaults)
        let ready = DispatchSemaphore(value: 0)
        var endpoint: (Int, String)?
        let runtime = LocalSendRuntime(queue: queue, root: directory, credentials: credentials,
                                       preferences: preferences, defaults: defaults) { event in
            emit(event)
            if case .ready(let port, let id, _, _) = event {
                if let port { endpoint = (port, id) }
                ready.signal()
            }
        }
        let first = Int.random(in: 55000...64000)
        queue.sync { runtime.start(ports: first...(first + 5), loopbackOnly: true) }
        guard ready.wait(timeout: .now() + 5) == .success, let (port, id) = endpoint else {
            queue.sync { runtime.stop() }
            throw LocalSendFailure.network
        }
        if defaults.bool(forKey: DefaultsKey.localSendUseHTTP) {
            suite.expect(id == defaults.string(forKey: DefaultsKey.localSendHTTPDeviceID), "HTTP uses its own device ID")
        } else {
            suite.expect(id == credentials.deviceID && id != defaults.string(forKey: DefaultsKey.localSendHTTPDeviceID),
                         "default HTTPS uses the certificate fingerprint")
        }
        return (runtime, port, id)
    }

    let probed = DispatchSemaphore(value: 0)
    let published = DispatchSemaphore(value: 0)
    let terminal = DispatchSemaphore(value: 0)
    var candidate: Result<LocalSendManual, LocalSendFailure>?
    var devices: [LocalSendDevice] = []
    var result: LocalSendTransferState?
    var failure: LocalSendFailure?
    func observe(_ event: LocalSendRuntime.Event) {
        switch event {
        case .candidate(_, let value): candidate = value; probed.signal()
        case .devices(let list): devices = list.filter(\.online); published.signal()
        case .sending(let transfer) where !transfer.state.active: result = transfer.state; terminal.signal()
        case .failure(let error): failure = error; terminal.signal()
        default: break
        }
    }
    let senderTLS = try LocalSendIdentity.load(root: root.appendingPathComponent("sender"))
    let (sender, senderPort, senderID) = try start("sender", outgoing, observe)
    defer { queue.sync { sender.stop() } }
    // A pre-existing trust record must never authorize an unauthenticated HTTP offer.
    let receiverRoot = root.appendingPathComponent("receiver")
    try FileManager.default.createDirectory(at: receiverRoot, withIntermediateDirectories: true)
    let damaged = receiverRoot.appendingPathComponent("identity")
    try FileManager.default.createDirectory(at: damaged, withIntermediateDirectories: false)
    suite.expect((try? LocalSendCredentials.load(for: .https, root: receiverRoot, defaults: incoming)) == nil,
                 "broken TLS credentials remain a hard error for HTTPS")
    let trust = [LocalSendTrusted(fingerprint: senderID, alias: "Sender")]
    let trustData = try JSONEncoder().encode(trust)
    try trustData.write(to: receiverRoot.appendingPathComponent("trusted-devices.json"))
    var decide: ((LocalSendOffer) -> Void)?
    var prompts = 0
    var message: String?
    var migrated: LocalSendTrusted?
    let (receiver, port, receiverID) = try start("receiver", incoming) { event in
        if case .ready(_, _, let list, _) = event { migrated = list.first }
        if case .receiving(let offer, let transfer) = event {
            if let offer { prompts += 1; decide?(offer) }
            if transfer.state == .finished { message = transfer.message }
        }
    }
    defer { queue.sync { receiver.stop() } }
    let address = LocalSendAddress(ip: "127.0.0.1", port: port)
    suite.expect(migrated?.accepts(senderID, transport: .https, ip: address.ip) == true
                 && migrated?.accepts(senderID, transport: .http, ip: address.ip) == false,
                 "migration keeps existing TLS auto-accept without granting HTTP permission")
    func probe(_ runtime: LocalSendRuntime) throws -> Result<LocalSendManual, LocalSendFailure> {
        queue.sync { candidate = nil; runtime.probe(address, manual: UUID()) }
        guard probed.wait(timeout: .now() + 8) == .success, let candidate else { throw LocalSendFailure.timedOut }
        return candidate
    }
    // A later settings import cannot promote a legacy record migrated with approval disabled.
    let disabledRoot = root.appendingPathComponent("legacy-off")
    try FileManager.default.createDirectory(at: disabledRoot, withIntermediateDirectories: true)
    try trustData.write(to: disabledRoot.appendingPathComponent("trusted-devices.json"))
    for policy in ["confirm", "trustedAutoAccept"] {
        incoming.set(policy, forKey: DefaultsKey.localSendReceivePolicy)
        var legacy: LocalSendTrusted?
        let (old, _, _) = try start("legacy-off", incoming) { event in
            if case .ready(_, _, let list, _) = event { legacy = list.first }
        }
        queue.sync { old.stop() }
        suite.expect(legacy?.autoSave == false && legacy?.httpIP == nil, "a disabled legacy record stays disabled after import")
    }
    let manual = try probe(sender).get()
    suite.expect(manual.fingerprint == receiverID && manual.address == address, "manual HTTP probe returns advertised ID and endpoint")
    queue.sync { sender.probe(manual.address, expected: manual.fingerprint, register: true) }
    guard published.wait(timeout: .now() + 8) == .success, let target = queue.sync(execute: { devices.first }) else {
        throw LocalSendFailure.timedOut
    }
    suite.expect(target.fingerprint == receiverID && target.deviceModel == "macOS",
                 "registered HTTP device keeps its advertised ID and device model")
    let duplicateReady = DispatchSemaphore(value: 0)
    var duplicatePort: Int?
    var duplicateOnline = true
    let info = Data("""
    {"alias":"Other","version":"2.1","deviceType":"mobile","fingerprint":"\(receiverID)","download":false}
    """.utf8)
    let duplicate = LocalSendHTTPServer(queue: queue, credentials: .http(receiverID)) { request in
        request.respond(request.route == "info" && duplicateOnline ? 200 : 503, body: info)
    }
    defer { queue.sync { duplicate.stop() } }
    let first = Int.random(in: 55000...64000)
    queue.sync {
        duplicate.start(ports: first...(first + 5), loopbackOnly: true) { duplicatePort = $0; duplicateReady.signal() }
    }
    guard duplicateReady.wait(timeout: .now() + 5) == .success, let duplicatePort else { throw LocalSendFailure.network }
    let other = LocalSendAddress(ip: "127.0.0.1", port: duplicatePort)
    queue.sync { sender.probe(other, expected: receiverID) }
    func waitForDevices(_ matches: () -> Bool) -> Bool {
        let deadline = DispatchTime.now() + 5
        while !queue.sync(execute: matches) {
            if published.wait(timeout: deadline) != .success { return false }
        }
        return true
    }
    suite.expect(waitForDevices {
        devices.count == 2 && devices.first { $0.id == target.id }?.addresses == [address]
            && devices.first { $0.id != target.id }?.addresses == [other]
    }, "a second endpoint claiming the same HTTP ID cannot redirect the selected transfer")
    queue.sync { duplicateOnline = false; sender.expire(now: Date().addingTimeInterval(61)) }
    suite.expect(waitForDevices {
        devices.count == 1 && devices.first?.id == target.id && (devices.first?.lastSeen ?? .distantPast) > target.lastSeen
    }, "periodic HTTP probes check the raw ID and mark only the unreachable address offline")
    queue.sync { duplicateOnline = true; sender.refresh() }
    suite.expect(waitForDevices { devices.count == 2 && devices.contains { $0.addresses == [other] } },
                 "refresh restores the offline HTTP endpoint using its raw ID")
    let trustURL = receiverRoot.appendingPathComponent("trusted-devices.json")
    let migratedData = try Data(contentsOf: trustURL)
    let records = try JSONDecoder().decode([LocalSendTrusted].self, from: migratedData)
    suite.expect(records.first?.autoSave == true && records.first?.httpIP == nil,
                 "freeze the old HTTPS permission on disk independently of future settings imports")
    queue.sync { receiver.trust(deviceID: senderID) }
    suite.expect(try Data(contentsOf: trustURL) == migratedData,
                 "a bare HTTP identifier without a selected endpoint cannot grant trust")
    func send(_ payload: LocalSendPayload, pin: String? = nil, from runtime: LocalSendRuntime = sender,
              to id: String = target.id) throws -> LocalSendTransferState {
        queue.sync {
            result = nil
            failure = nil
            runtime.send(to: id, payload: payload, pin: pin)
        }
        guard terminal.wait(timeout: .now() + 8) == .success else { throw LocalSendFailure.timedOut }
        return try queue.sync {
            if let failure { return .failed(failure) }
            guard let result else { throw LocalSendFailure.invalid }
            return result
        }
    }
    queue.sync { decide = { [weak receiver] in receiver?.accept($0.id) } }
    suite.expect(try send(.text("你好 HTTP")) == .finished, "HTTP text sends directly to the selected target")
    suite.expect(queue.sync { prompts == 1 && message == "你好 HTTP" }, "legacy TLS permission does not approve HTTP text")
    guard let capture = LocalSendPayload.capture(png), case .screenshot(_, let name) = capture else { throw LocalSendFailure.invalid }
    suite.expect(try send(capture) == .finished, "HTTP screenshot completes")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent(name)) == png, "HTTP preserves PNG bytes")
    let file = root.appendingPathComponent("sample.bin")
    let bytes = Data(repeating: 0xAB, count: 128 * 1024)
    try bytes.write(to: file)
    suite.expect(try send(.bind([file])) == .finished, "HTTP file completes")
    suite.expect(try Data(contentsOf: folder.appendingPathComponent(file.lastPathComponent)) == bytes, "HTTP preserves file bytes")
    suite.expect(queue.sync { prompts == 3 }, "an untrusted receiver still prompts for each file")
    queue.sync { decide = { [weak receiver] in receiver?.reject($0.id) } }
    suite.expect(try send(.text("decline")) == .failed(.rejected), "HTTP rejection reaches the sender")
    suite.expect(try send(.text("decline")) == .failed(.rejected) && queue.sync { prompts == 5 },
                 "HTTP retry goes directly to the receiver, which can still decline")
    suite.expect(try send(.text("outbound PIN"), pin: "0123") == .failed(.httpPINUnavailable),
                 "HTTP refuses an outgoing PIN")
    queue.sync { receiver.setPIN("0123") }
    suite.expect(!incoming.bool(forKey: DefaultsKey.localSendPINEnabled) && queue.sync { prompts == 5 },
                 "HTTP does not enable a PIN or send a PIN-protected transfer")

    let secureSuite = "com.tina.tests.localsend.secure.\(UUID().uuidString)"
    guard let secureDefaults = UserDefaults(suiteName: secureSuite) else { throw LocalSendFailure.storage }
    defer { secureDefaults.removePersistentDomain(forName: secureSuite) }
    // Reuse the ID in the receiver's trust file, but give this listener its own certificate.
    secureDefaults.set(senderID, forKey: DefaultsKey.localSendHTTPDeviceID)
    var secureTrust: [LocalSendTrusted] = []
    var secureDevices: [LocalSendDevice] = []
    var secureMessage: String?
    var approve: ((LocalSendOffer) -> Void)?
    let (secure, securePort, secureID) = try start("secure", secureDefaults) { event in
        switch event {
        case .trusted(let list): secureTrust = list
        case .devices(let list): secureDevices = list; published.signal()
        case .receiving(let offer, let transfer):
            if let offer { approve?(offer) }
            if transfer.state == .finished { secureMessage = transfer.message }
        default: observe(event)
        }
    }
    defer { queue.sync { secure.stop() } }
    let secureAddress = LocalSendAddress(ip: "127.0.0.1", port: securePort)
    queue.sync {
        approve = { [weak secure] offer in
            suite.expect(offer.fingerprint == senderTLS.fingerprint, "HTTPS send uses the sender's own certificate")
            secure?.accept(offer.id)
        }
        sender.probe(secureAddress, expected: secureID, transport: .https)
    }
    suite.expect(waitForDevices {
        devices.contains { $0.id == target.id && $0.transport == .http }
            && devices.contains { $0.id == secureID && $0.transport == .https && $0.addresses == [secureAddress] }
    }, "one HTTP listener discovers both HTTP and HTTPS targets")
    suite.expect(try send(.text("secure"), to: secureID) == .finished,
                 "HTTP receive mode can send HTTPS without plaintext confirmation")
    suite.expect(queue.sync { secureMessage == "secure" }, "HTTPS peer received the encrypted transfer")

    // A failed background register must not publish a ghost or report an unknown peer as a changed identity.
    let unknownID = String(repeating: "B", count: 64)
    queue.sync { failure = nil; secure.probe(other, expected: unknownID, register: true) }
    let secureProbe = try probe(secure)
    suite.expect((try? secureProbe.get()) == nil, "default HTTPS probe must not downgrade to HTTP")
    queue.sync { secure.probe(address, expected: receiverID, transport: .http) }
    suite.expect(waitForDevices {
        secureDevices.contains { $0.id == target.id && $0.online && $0.transport == .http }
    }, "HTTPS receive mode can explicitly discover HTTP")
    suite.expect(queue.sync {
        failure == nil && !secureDevices.contains { $0.addresses.contains(other) || $0.fingerprint == unknownID }
    }, "failed background register does not create a ghost device or spam identityMismatch")
    queue.sync {
        secure.trust(deviceID: target.id)
        decide = { [weak receiver] offer in
            suite.expect(offer.fingerprint == senderID, "HTTP uses the advertised HTTP ID even in HTTPS receive mode")
            receiver?.accept(offer.id)
        }
    }
    suite.expect(queue.sync {
        secureTrust.count == 1 && secureTrust.first?.httpIP == address.ip
            && secureTrust.first?.fingerprint == receiverID && secureTrust.first?.autoSave == true
    }, "the selected HTTP peer can be trusted even while receiving over HTTPS")
    suite.expect(try send(.text("cross-mode"), from: secure) == .finished,
                 "HTTPS listener sends directly to an HTTP target")
    suite.expect(queue.sync { prompts == 6 && message == "cross-mode" }, "legacy TLS trust cannot bypass HTTP approval")
    queue.sync { secure.stop(); sender.expire(now: Date().addingTimeInterval(61)) }
    suite.expect(waitForDevices {
        !devices.contains { $0.id == secureID } && devices.contains { $0.id == target.id }
    }, "after HTTPS shutdown the HTTP target remains online")

    let senderAddress = LocalSendAddress(ip: "127.0.0.1", port: senderPort)
    let senderKey = LocalSendTransport.http.deviceKey(senderID, at: senderAddress)
    queue.sync {
        receiver.trust(deviceID: senderKey)
        decide = { [weak receiver] offer in receiver?.reject(offer.id) }
    }
    suite.expect(try send(.text("auto")) == .finished && queue.sync { prompts == 6 && message == "auto" },
                 "an explicitly trusted HTTP device skips the prompt for text")
    let autoFile = root.appendingPathComponent("auto.bin")
    try bytes.write(to: autoFile)
    suite.expect(try send(.bind([autoFile])) == .finished && queue.sync { prompts == 6 }
                 && (try? Data(contentsOf: folder.appendingPathComponent("auto.bin"))) == bytes,
                 "a trusted HTTP device saves the complete file in the selected directory without a prompt")
    queue.sync { receiver.untrust(senderID) }
    suite.expect(try send(.text("manual")) == .failed(.rejected) && queue.sync { prompts == 7 },
                 "revoking an HTTP device restores approval immediately")

    queue.sync { decide = { [weak receiver] in receiver?.accept($0.id, trust: true) } }
    suite.expect(try send(.text("allow")) == .finished && queue.sync { prompts == 8 },
                 "accepting an HTTP offer can authorize that device")
    queue.sync { receiver.stop() }
    incoming.set("confirm", forKey: DefaultsKey.localSendReceivePolicy)
    weak var restored: LocalSendRuntime?
    var saved: LocalSendTrusted?
    var lastTransport: LocalSendTransport?
    let (restarted, restoredPort, _) = try start("receiver", incoming) { event in
        if case .ready(_, _, let list, _) = event { saved = list.first }
        if case .receiving(let offer, let transfer) = event {
            lastTransport = transfer.transport
            if let offer { prompts += 1; restored?.reject(offer.id) }
        }
    }
    defer { queue.sync { restarted.stop(); restored = nil } }
    queue.sync { restored = restarted }
    suite.expect(saved?.accepts(senderID, transport: .http, ip: "127.0.0.2") == false
                 && saved?.accepts(senderID, transport: .http, ip: nil) == false
                 && saved?.accepts(senderID, transport: .https, ip: "127.0.0.2") == true,
                 "a new IP requires confirmation on HTTP but a verified matching certificate remains trusted")
    let client = LocalSendHTTPClient(queue: queue, credentials: .http(senderID))
    defer { queue.sync { client.stop() } }
    func offerFrom(_ id: String) throws -> Int? {
        let origin = LocalSendDeviceInfo(alias: "Sender", fingerprint: id, port: senderPort, protocol: .https)
        let note = LocalSendFileDto(id: "note", fileName: "note.txt", size: 2, fileType: "text/plain", preview: "ok")
        let data = try JSONEncoder().encode(LocalSendPrepareUploadRequest(info: origin, files: [note.id: note]))
        let done = DispatchSemaphore(value: 0)
        var code: Int?
        queue.sync {
            _ = client.request(ip: address.ip, port: restoredPort, expected: receiverID, route: "prepare-upload", body: data) {
                code = try? $0.get().status
                done.signal()
            }
        }
        guard done.wait(timeout: .now() + 5) == .success else { throw LocalSendFailure.timedOut }
        return code
    }
    suite.expect(try offerFrom(senderID.lowercased()) == 204 && queue.sync { prompts == 8 && lastTransport == .http },
                 "after restart a trusted HTTPS listener can send over HTTP without a prompt")
    suite.expect(try offerFrom(senderTLS.fingerprint) == 403 && queue.sync { prompts == 9 && lastTransport == .http },
                 "a different device ID with the same alias and address still requires approval")
    let reply = DispatchSemaphore(value: 0)
    var status: Int?
    incoming.set(true, forKey: DefaultsKey.localSendPINEnabled)
    let (protected, protectedPort, _) = try start("protected", incoming) { _ in }
    defer { queue.sync { protected.stop() } }
    queue.sync {
        _ = client.request(ip: "127.0.0.1", port: protectedPort, expected: receiverID, route: "prepare-upload", body: Data()) {
            status = try? $0.get().status
            reply.signal()
        }
    }
    suite.expect(reply.wait(timeout: .now() + 5) == .success && status == 403,
                 "existing PIN protection refuses HTTP without inviting a plaintext PIN retry")
    outgoing.set(try JSONEncoder().encode([manual]), forKey: DefaultsKey.localSendHTTPManualDevices)
    suite.expect(LocalSendPreferences(defaults: outgoing).manual.map(\.id) == [manual.id], "HTTP remembers its manual device")
    let offlineManual = LocalSendManual(fingerprint: "offline-peer", alias: "Offline",
                                        address: .init(ip: "127.0.0.1", port: 59999))
    outgoing.set(try JSONEncoder().encode([manual, offlineManual]), forKey: DefaultsKey.localSendHTTPManualDevices)
    var allDevices: [LocalSendDevice] = []
    let (pruner, _, _) = try start("pruner", outgoing) { event in
        if case .devices(let list) = event { allDevices = list; published.signal() }
    }
    defer { queue.sync { pruner.stop() } }
    queue.sync { pruner.configure(LocalSendPreferences(defaults: outgoing)) }
    suite.expect(waitForDevices { allDevices.contains { $0.fingerprint == "offline-peer" } },
                 "configure seeds newly added manual device")
    outgoing.set(try JSONEncoder().encode([manual]), forKey: DefaultsKey.localSendHTTPManualDevices)
    queue.sync { pruner.configure(LocalSendPreferences(defaults: outgoing)) }
    suite.expect(waitForDevices { !allDevices.contains { $0.fingerprint == "offline-peer" } },
                 "removing a manual device prunes its offline entry immediately")
    queue.sync { sender.stop() }
    outgoing.removeObject(forKey: DefaultsKey.localSendUseHTTP)
    suite.expect(LocalSendPreferences(defaults: outgoing).manual.isEmpty, "HTTPS cannot inherit HTTP manual peers")
}

// Three real listeners, multicast confined to lo0 with TTL 0. No manual peer or
// direct probe is supplied to the searching runtime.
private func testLocalSendMixedDiscovery(_ suite: TestSuite, root: URL) throws {
    let queue = DispatchQueue(label: "tina.tests.localsend.mixed")
    let udpPort = UInt16.random(in: 54000...64000)
    let first = Int.random(in: 54500...63300)
    let finished = DispatchSemaphore(value: 0)
    var runtimes: [LocalSendRuntime] = []
    var domains: [String: UserDefaults] = [:]
    var devices: [LocalSendDevice] = []
    var states: [LocalSendSearchState] = []
    var offers = 0
    defer {
        queue.sync { runtimes.forEach { $0.stop() } }
        for (domain, defaults) in domains { defaults.removePersistentDomain(forName: domain) }
    }
    for (index, name) in ["Phone", "Laptop", "Mac"].enumerated() {
        let domain = "com.tina.tests.localsend.mixed.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: domain) else { throw LocalSendFailure.storage }
        domains[domain] = defaults
        defaults.set(name, forKey: DefaultsKey.localSendDeviceName)
        defaults.set(index == 0, forKey: DefaultsKey.localSendUseHTTP)
        let directory = root.appendingPathComponent(name)
        let preferences = LocalSendPreferences(defaults: defaults)
        let credentials = try LocalSendCredentials.load(for: preferences.transport, root: directory, defaults: defaults)
        let started = DispatchSemaphore(value: 0)
        let runtime = LocalSendRuntime(queue: queue, root: directory, credentials: credentials,
                                       preferences: preferences, defaults: defaults) { event in
            switch event {
            case .ready(.some, _, _, _): started.signal()
            case .devices(let list) where name == "Mac": devices = list
            case .search(let state) where name == "Mac":
                states.append(state)
                if case .finished = state { finished.signal() }
            case .receiving: offers += 1
            default: break
            }
        }
        runtimes.append(runtime)
        let lower = first + index * 10
        queue.sync {
            runtime.start(ports: lower...(lower + 9), loopbackOnly: true, loopbackDiscoveryPort: udpPort)
        }
        guard started.wait(timeout: .now() + 5) == .success else { throw LocalSendFailure.timedOut }
    }
    // Only the last starter searches. Older peers must answer even if they do not
    // independently broadcast again after the Mac joins the group.
    let mac = runtimes[2]
    // Official clients cache the last announcement by IP and ignore discoveryOnly.
    var observed: [LocalSendDeviceInfo] = []
    var httpReply: LocalSendDeviceInfo?
    let observer = LocalSendDiscovery(queue: queue, loopbackPort: udpPort, received: { _, info in
        if info.alias == "Mac" { observed.append(info) }
        if info.alias == "Phone", info.announce == false { httpReply = info }
    }, failure: {})
    defer { queue.sync { observer.stop() } }
    queue.sync { observer.start(.init(alias: "Observer", fingerprint: String(repeating: "F", count: 64), port: 0)) }
    queue.sync { mac.refresh(); mac.refresh() }
    suite.expect(finished.wait(timeout: .now() + 8) == .success && queue.sync {
        states == [.searching, .finished(nil)]
    }, "concurrent refreshes share one bounded search")
    suite.expect(queue.sync {
        devices.count == 2 && devices.contains { $0.online && $0.alias == "Phone" && $0.transport == .http }
            && devices.contains { $0.online && $0.alias == "Laptop" && $0.transport == .https }
    }, "automatic search finds both transports without publishing self or callback endpoints")
    suite.expect(queue.sync {
        !observed.isEmpty && observed.allSatisfy { $0.protocol == .https && $0.discoveryOnly != true && $0.port != mac.callbackPort }
    }, "only the real receive endpoint may appear in a legacy client's UDP cache")
    suite.expect(queue.sync {
        httpReply?.protocol == .http && httpReply?.port == devices.first { $0.alias == "Phone" }?.addresses.first?.port
    }, "an HTTPS peer that ignores an unproven HTTP identifier can still discover the real HTTP listener")
    let client = LocalSendHTTPClient(queue: queue, credentials: .http("callback-test"))
    defer { queue.sync { client.stop() } }
    let port = queue.sync { mac.callbackPort }
    func request(_ route: String) throws -> LocalSendHTTPResponse {
        let done = DispatchSemaphore(value: 0)
        var reply: Result<LocalSendHTTPResponse, LocalSendFailure>?
        queue.sync {
            _ = client.request(ip: "127.0.0.1", port: port, expected: "callback", route: route) {
                reply = $0
                done.signal()
            }
        }
        guard done.wait(timeout: .now() + 6) == .success, let reply else { throw LocalSendFailure.timedOut }
        return try reply.get()
    }
    suite.expect(try request("info").status == 404 && request("register").status == 404,
                 "callback is invisible to legacy discovery clients")
    suite.expect(try request("prepare-upload").status == 404 && request("upload").status == 404 && queue.sync { offers == 0 },
                 "HTTP callback never accepts transfers into a Mac receiving over HTTPS")
    queue.sync { mac.refresh(); mac.stop(); mac.refresh() }
    suite.expect(queue.sync { states == [.searching, .finished(nil), .searching] }, "stop invalidates further searches")
    suite.expect((try? request("info")) == nil, "stop closes the alternate listener")
}
