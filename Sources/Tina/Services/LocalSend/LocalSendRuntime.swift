// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

enum LocalSendStatus: Equatable { case disabled, starting, listening(Int), sendOnly, identityError, storageError }
enum LocalSendNetworkStatus { case unknown, available, likelyDenied }

enum LocalSendSearchIssue: Equatable {
    case noInterfaces, multicastFailed, noListener, identity, probe(LocalSendFailure)
}

enum LocalSendSearchState: Equatable {
    case idle, searching, finished(LocalSendSearchIssue?)
}

struct LocalSendPreferences {
    var alias: String
    let folder: URL
    let transport: LocalSendTransport
    let invalidManualRecords: Bool
    let autoAccept: Bool
    let manual: [LocalSendManual]

    init(defaults: UserDefaults) {
        alias = LocalSendSupport.deviceName(defaults.string(forKey: DefaultsKey.localSendDeviceName) ?? "")
        let path = defaults.string(forKey: DefaultsKey.localSendSaveFolderPath) ?? ""
        folder = path.hasPrefix("/") ? URL(fileURLWithPath: path, isDirectory: true) : .downloadsDirectory
        let mode: LocalSendTransport = defaults.bool(forKey: DefaultsKey.localSendUseHTTP) ? .http : .https
        transport = mode
        autoAccept = mode == .https && defaults.string(forKey: DefaultsKey.localSendReceivePolicy) == "trustedAutoAccept"
        let raw = defaults.object(forKey: mode.manualKey)
        if raw == nil || (raw as? Data)?.isEmpty == true {
            manual = []
            invalidManualRecords = false
        } else if let data = raw as? Data, let records = try? JSONDecoder().decode([LocalSendManual].self, from: data),
                  Set(records.map(\.id)).count == records.count, records.allSatisfy({
                      LocalSendSupport.isLocalIP($0.address.ip) && (1...65535).contains($0.address.port)
                          && LocalSendRegisterResponse.valid(version: "2.2", fingerprint: $0.fingerprint, transport: mode)
                  }) {
            manual = records
            invalidManualRecords = false
        } else {
            manual = []
            invalidManualRecords = true
        }
    }
}

/// A runtime belongs to exactly one enabled period. The service invalidates its
/// output before tearing it down so a late callback cannot reopen an old prompt.
final class LocalSendRuntime {
    enum Event {
        case ready(Int?, String, [LocalSendTrusted], Bool)
        case network(LocalSendNetworkStatus)
        case devices([LocalSendDevice])
        case search(LocalSendSearchState)
        case sending(LocalSendTransfer)
        case receiving(LocalSendOffer?, LocalSendTransfer)
        case candidate(UUID, Result<LocalSendManual, LocalSendFailure>)
        case storageError
        case trusted([LocalSendTrusted])
        case pin(Bool)
        case failure(LocalSendFailure)
    }

    private let queue: DispatchQueue
    private let root: URL
    private let defaults: UserDefaults
    private let credentials: LocalSendCredentials
    private let client: LocalSendHTTPClient
    private let receiver: LocalSendReceiver
    private var server: LocalSendHTTPServer?
    // Only the preferred listener can receive offers. The other one is restricted to
    // discovery callbacks and cancellation of transfers initiated from this Mac.
    private var alternate: (client: LocalSendHTTPClient, receiver: LocalSendReceiver, server: LocalSendHTTPServer)?
    var callbackPort: Int { alternate?.receiver.info.port ?? 0 }
    private var discovery: LocalSendDiscovery?
    private var searchDeadline: DispatchWorkItem?
    private var probeFailure: LocalSendFailure?
    private var announcements = 0
    private var registrations = 0
    private var probeCount = 0
    private var sender: LocalSendSender?
    private var timer: DispatchSourceTimer?
    private var devices: [String: LocalSendDevice] = [:]
    private var probing: Set<String> = []
    private var trusted: [LocalSendTrusted] = []
    private var preferences: LocalSendPreferences
    private var networkStatus = LocalSendNetworkStatus.unknown
    private var listening = false
    private var stopped = false
    private var publishScheduled = false
    private var lastFallback = Date.distantPast
    private var emit: (Event) -> Void
    private var pinURL: URL { root.appendingPathComponent("pin.json") }
    private var trustURL: URL { root.appendingPathComponent("trusted-devices.json") }
    private var announcement: LocalSendDeviceInfo {
        var info = receiver.info
        if !listening { info.port = 0 }
        return info
    }

    init(queue: DispatchQueue, root: URL, credentials: LocalSendCredentials, preferences: LocalSendPreferences,
         defaults: UserDefaults = .standard, emit: @escaping (Event) -> Void) {
        self.defaults = defaults
        self.queue = queue
        self.root = root
        self.credentials = credentials
        self.preferences = preferences
        self.emit = emit
        client = LocalSendHTTPClient(queue: queue, credentials: credentials)
        let info = LocalSendDeviceInfo(alias: "Mac", fingerprint: credentials.deviceID, port: 53317, protocol: credentials.transport)
        receiver = LocalSendReceiver(queue: queue, info: info, folder: preferences.folder)
    }

    func start(ports: ClosedRange<Int> = 53317...53327, loopbackOnly: Bool = false,
               loopbackDiscoveryPort: UInt16? = nil) {
        // Trust and endpoint pins are security records. Never silently replace
        // unreadable records with first-use state. An explicit reset can recover.
        do {
            guard preferences.transport == credentials.transport, !preferences.invalidManualRecords else { throw LocalSendFailure.storage }
            if preferences.transport == .https {
                let data = try Data(contentsOf: trustURL)
                trusted = try JSONDecoder().decode([LocalSendTrusted].self, from: data)
                guard Set(trusted.map(\.id)).count == trusted.count,
                      trusted.allSatisfy({ LocalSendRegisterResponse.valid(version: "2.2", fingerprint: $0.id) })
                else { throw LocalSendFailure.storage }
            }
        } catch CocoaError.fileReadNoSuchFile { trusted = [] }
        catch {
            emit(.storageError)
            stop()
            return
        }
        // Only this queue changes enforcement. A stale UI snapshot can never
        // turn it off, including after a crash between a file and defaults write.
        receiver.pinRequired = defaults.bool(forKey: DefaultsKey.localSendPINEnabled)
        do {
            let data = try Data(contentsOf: pinURL)
            receiver.pinRequired = true
            receiver.pin = try JSONDecoder().decode(LocalSendPIN.self, from: data)
        } catch CocoaError.fileReadNoSuchFile { /* No digest on first use. */ }
        catch { receiver.pinRequired = true }
        if receiver.pinRequired { defaults.set(true, forKey: DefaultsKey.localSendPINEnabled) }
        configure(preferences)
        receiver.update = { [weak self] in self?.emit(.receiving($0, $1)) }
        receiver.registered = { [weak self] address, info in
            self?.registrations += 1
            self?.record(address, info)
        }
        receiver.remoteCancel = { [weak self] in self?.sender?.remoteCancel(ip: $0, fingerprint: $1, id: $2) ?? false }
        receiver.cancelPeer = { [weak self] address, peer, id in
            self?.client.request(ip: address.ip, port: address.port, expected: peer, route: "cancel",
                                 query: ["sessionId": id]) { _ in }
        }
        let other: LocalSendTransport = credentials.transport == .https ? .http : .https
        if let identity = try? LocalSendCredentials.load(for: other, root: root, defaults: defaults) {
            let info = LocalSendDeviceInfo(alias: receiver.info.alias, fingerprint: identity.deviceID,
                                           port: 0, protocol: other, discoveryOnly: true)
            let callback = LocalSendReceiver(queue: queue, info: info, folder: receiver.folder)
            callback.registered = receiver.registered
            callback.remoteCancel = receiver.remoteCancel
            alternate = (LocalSendHTTPClient(queue: queue, credentials: identity), callback,
                         LocalSendHTTPServer(queue: queue, credentials: identity, handler: callback.handle))
        } else {
            AppLog.warning(.localSend, "discovery credential_unavailable transport=\(other.rawValue)")
        }
        let server = LocalSendHTTPServer(queue: queue, credentials: credentials, handler: receiver.handle)
        self.server = server
        var callbackStarted = false
        server.start(ports: ports, loopbackOnly: loopbackOnly) { [weak self] port in
            guard let self, !self.stopped else { return }
            self.listening = port != nil
            if let port { self.receiver.info.port = port }
            self.emit(.ready(port, self.receiver.info.fingerprint, self.trusted, self.receiver.pin != nil))
            if self.receiver.pinRequired && self.preferences.transport == .http { self.emit(.failure(.httpPINUnavailable)) }
            else if self.receiver.pinRequired && self.receiver.pin == nil { self.emit(.failure(.storage)) }
            if self.discovery != nil { self.discovery?.announce(self.announcement) }
            else if !loopbackOnly || loopbackDiscoveryPort != nil {
                self.startDiscovery(loopbackPort: loopbackOnly ? loopbackDiscoveryPort : nil)
            }
            if !callbackStarted, let alternate = self.alternate, let port {
                callbackStarted = true
                let lower = port + 1
                guard lower <= ports.upperBound else { return }
                alternate.server.start(ports: lower...ports.upperBound, loopbackOnly: loopbackOnly) { [weak self] port in
                    guard let self, !self.stopped, let alternate = self.alternate else { return }
                    alternate.receiver.info.port = port ?? 0
                    if self.searchDeadline != nil { self.discovery?.announce(alternate.receiver.info) }
                    AppLog.notice(.localSend, "discovery callback transport=\(other.rawValue) port=\(port ?? 0)")
                }
            }
        }
    }

    func configure(_ value: LocalSendPreferences) {
        guard !stopped else { return }
        guard value.transport == client.transport, !value.invalidManualRecords else { emit(.storageError); stop(); return }
        let previousManual = Set(preferences.manual.map { preferences.transport.deviceKey($0.fingerprint, at: $0.address) })
        let currentManual = Set(value.manual.map { value.transport.deviceKey($0.fingerprint, at: $0.address) })
        preferences = value
        var changed = false
        for removed in previousManual.subtracting(currentManual) {
            if devices[removed]?.online == false && !trusted.contains(where: { $0.id == removed }) {
                devices[removed] = nil
                changed = true
            }
        }
        for item in value.manual {
            let peer = LocalSendDevice(fingerprint: item.fingerprint, alias: item.alias,
                                       addresses: [item.address], transport: value.transport)
            if devices[peer.id] == nil && devices.count < 256 {
                devices[peer.id] = peer
                changed = true
            }
        }
        if changed { publish() }
        if searchDeadline != nil {
            for item in value.manual where !previousManual.contains(value.transport.deviceKey(item.fingerprint, at: item.address)) {
                probe(item.address, expected: item.fingerprint)
            }
        }
        receiver.automatic = value.autoAccept ? Set(trusted.map(\.id)) : []
        receiver.folder = value.folder
        let fallback = value.alias.isEmpty ? LocalSendSupport.deviceName(Host.current().localizedName ?? "Mac") : ""
        receiver.info.alias = value.alias.isEmpty ? (fallback.isEmpty ? "Mac" : fallback) : value.alias
        alternate?.receiver.info.alias = receiver.info.alias
        discovery?.announce(announcement)
        if searchDeadline != nil, let alternate { discovery?.announce(alternate.receiver.info) }
    }

    func setPIN(_ value: String?) {
        guard !stopped else { return }
        guard preferences.transport == .https else { emit(.failure(.httpPINUnavailable)); return }
        do {
            if let value {
                let pin = try LocalSendPIN(value)
                guard PrivateFileStore.write(try JSONEncoder().encode(pin), to: pinURL) else { throw LocalSendFailure.storage }
                receiver.pin = pin
            } else {
                if FileManager.default.fileExists(atPath: pinURL.path) { try FileManager.default.removeItem(at: pinURL) }
                receiver.pin = nil
            }
            receiver.pinRequired = value != nil
            defaults.set(value != nil, forKey: DefaultsKey.localSendPINEnabled)
            emit(.pin(value != nil))
        } catch { emit(.failure(error as? LocalSendFailure ?? .storage)) }
    }

    func setTrusted(_ fingerprint: String, enabled: Bool) {
        guard !stopped, preferences.transport == .https else { return }
        var list = trusted.filter { $0.id != fingerprint }
        if enabled {
            guard let peer = devices[fingerprint], peer.transport == .https, peer.online else { return }
            list.append(.init(fingerprint: fingerprint, alias: peer.alias))
        }
        guard let data = try? JSONEncoder().encode(list), PrivateFileStore.write(data, to: trustURL) else {
            emit(.failure(.storage)); return
        }
        trusted = list
        receiver.automatic = preferences.autoAccept ? Set(list.map(\.id)) : []
        emit(.trusted(list))
    }

    private func updateNetworkStatus(_ status: LocalSendNetworkStatus) {
        guard networkStatus != status else { return }
        networkStatus = status
        AppLog.notice(.localSend, "discovery network=\(status)", rateLimitKey: "network-\(status)", interval: 5)
        emit(.network(status))
    }

    private func startDiscovery(loopbackPort: UInt16?) {
        let discovery = LocalSendDiscovery(queue: queue, loopbackPort: loopbackPort, received: { [weak self] in self?.discovered($0, $1) },
                                           failure: { [weak self] in self?.updateNetworkStatus(.likelyDenied) },
                                           recovered: { [weak self] in
            if self?.networkStatus == .likelyDenied { self?.updateNetworkStatus(.unknown) }
        })
        self.discovery = discovery
        discovery.start(announcement)
        for item in trusted { devices[item.id] = .init(fingerprint: item.id, alias: item.alias) }
        for item in preferences.manual {
            let peer = LocalSendDevice(fingerprint: item.fingerprint, alias: item.alias,
                                       addresses: [item.address], transport: preferences.transport)
            if devices[peer.id] == nil { devices[peer.id] = peer }
        }
        publish()
        for item in preferences.manual { probe(item.address, expected: item.fingerprint) }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 60, repeating: 60, leeway: .seconds(5))
        timer.setEventHandler { [weak self] in self?.expire() }
        timer.resume()
        self.timer = timer
    }

    func expire(now: Date = Date()) {
        for device in Array(devices.values) where now.timeIntervalSince(device.lastSeen) >= 60 {
            if device.online, let address = device.addresses.first {
                let fallbacks = device.transport == .https ? Array(device.addresses.dropFirst()) : []
                probe(address, expected: device.fingerprint, fallbacks: fallbacks, transport: device.transport)
            } else if now.timeIntervalSince(device.lastSeen) > 120 && !trusted.contains(where: { $0.id == device.id })
                        && !preferences.manual.contains(where: { preferences.transport.deviceKey($0.fingerprint, at: $0.address) == device.id }) {
                devices[device.id] = nil
                publish()
            }
        }
    }

    // Search owns a bounded progress interval, not the continuous multicast subscription.
    func refresh() {
        guard !stopped, searchDeadline == nil else { return }
        announcements = 0
        registrations = 0
        probeCount = 0
        probeFailure = nil
        emit(.search(.searching))
        let deadline = DispatchWorkItem { [weak self] in self?.finishSearch() }
        searchDeadline = deadline
        // info/register time out after five seconds. Allow the last probe to report its reason.
        queue.asyncAfter(deadline: .now() + 5.5, execute: deadline)
        discovery?.refresh(announcement)
        if let alternate { discovery?.announce(alternate.receiver.info) }
        AppLog.notice(.localSend, "discovery start receive=\(client.transport.rawValue) interfaces=\(discovery?.interfaceCount ?? 0) " +
                      "listening=\(listening) callback=\(callbackPort)")
        for item in preferences.manual { probe(item.address, expected: item.fingerprint) }
        for device in Array(devices.values) {
            guard let address = device.addresses.first else { continue }
            let fallbacks = device.transport == .https ? Array(device.addresses.dropFirst()) : []
            probe(address, expected: device.fingerprint, fallbacks: fallbacks, transport: device.transport)
        }
    }

    private func finishSearch() {
        guard !stopped, searchDeadline != nil else { return }
        searchDeadline = nil
        let online = devices.values.filter(\.online)
        let secure = online.filter { $0.transport == .https }.count
        let issue: LocalSendSearchIssue?
        if discovery?.multicastFailed == true { issue = .multicastFailed }
        else if discovery?.interfaceCount == 0 { issue = .noInterfaces }
        else if alternate == nil { issue = .identity }
        else if !listening || callbackPort == 0 { issue = .noListener }
        else if online.isEmpty, let probeFailure { issue = .probe(probeFailure) }
        else { issue = nil }
        let result = issue.map { String(describing: $0) } ?? (online.isEmpty ? "empty" : "ok")
        AppLog.notice(.localSend, "discovery finish result=\(result) announcements=\(announcements) " +
                      "registrations=\(registrations) probes=\(probeCount) https=\(secure) http=\(online.count - secure)")
        emit(.search(.finished(issue)))
    }

    private func endpoint(for mode: LocalSendTransport) -> (client: LocalSendHTTPClient, info: LocalSendDeviceInfo)? {
        if mode == client.transport { return (client, receiver.info) }
        guard let alternate else { return nil }
        return (alternate.client, alternate.receiver.info)
    }

    private func discovered(_ ip: String, _ info: LocalSendDeviceInfo) {
        let endpoint = LocalSendAddress(ip: ip, port: info.port)
        let id = info.protocol.identifier(info.fingerprint)
        guard permits(endpoint, id, info.protocol) else { return }
        announcements += 1
        if info.discoveryOnly == true {
            // Answer an active search on our own receive transport. The requester
            // can now list us, but its restricted callback is never a target.
            guard info.announce == true, info.protocol == client.transport, listening else { return }
            probe(endpoint, expected: id, register: true, replyOnly: true)
        } else if info.announce == false {
            // An unverified fallback cannot update a known peer or be trusted.
            let peer = LocalSendDevice(fingerprint: id, alias: LocalSendSupport.deviceName(info.alias),
                                       deviceModel: info.deviceModel.map(LocalSendSupport.deviceName).flatMap { $0.isEmpty ? nil : $0 },
                                       deviceType: info.deviceType, addresses: [endpoint], transport: info.protocol)
            if devices[peer.id] == nil && devices.count < 256 {
                devices[peer.id] = peer
                publish()
            }
            probe(endpoint, expected: id, transport: info.protocol)
        } else {
            // Only register a usable receive endpoint. A peer on the other transport
            // is verified via info without adding our callback to its device list.
            probe(endpoint, expected: id, register: listening && info.protocol == client.transport, transport: info.protocol)
        }
    }

    private func permits(_ address: LocalSendAddress, _ id: String, _ mode: LocalSendTransport) -> Bool {
        if mode == preferences.transport, let pin = preferences.manual.first(where: { $0.address == address }), pin.fingerprint != id {
            emit(.failure(.identityMismatch)); return false
        }
        return id != receiver.info.fingerprint && id != alternate?.receiver.info.fingerprint
    }

    func probe(_ address: LocalSendAddress, expected: String? = nil, register: Bool = false, manual: UUID? = nil,
               fallbacks: [LocalSendAddress] = [], transport: LocalSendTransport? = nil, replyOnly: Bool = false) {
        let mode = transport ?? preferences.transport
        let probeKey = mode.rawValue + "/" + address.label
        guard !stopped, let endpoint = endpoint(for: mode), probing.count < 32, probing.insert(probeKey).inserted else {
            if let manual { emit(.candidate(manual, .failure(.busy))) }
            return
        }
        let manualID = mode == preferences.transport ? preferences.manual.first(where: { $0.address == address })?.fingerprint : nil
        let pin = expected ?? manualID
        let register = register && endpoint.info.port != 0
        let body = register ? try? JSONEncoder().encode(endpoint.info) : nil
        let started = Date()
        probeCount += 1
        endpoint.client.request(ip: address.ip, port: address.port, expected: pin, route: register ? "register" : "info", body: body) {
            [weak self] result in
            guard let self, !self.stopped else { return }
            self.probing.remove(probeKey)
            if replyOnly { return }
            let reason: LocalSendFailure
            do {
                let info = try result.get().device(port: address.port, transport: mode, expected: pin)
                guard self.permits(address, info.fingerprint, mode) else { throw LocalSendFailure.invalid }
                if let manual {
                    self.emit(.candidate(manual, .success(.init(fingerprint: info.fingerprint, alias: info.alias, address: address))))
                } else { self.record(address, info) }
                return
            } catch { reason = error as? LocalSendFailure ?? .invalid }
            if let next = fallbacks.first, reason != .identityMismatch {
                self.probe(next, expected: pin, register: register, fallbacks: Array(fallbacks.dropFirst()), transport: mode)
                return
            }
            if self.searchDeadline != nil, manual == nil { self.probeFailure = reason }
            AppLog.notice(.localSend, "discovery probe_failed transport=\(mode.rawValue) register=\(register) reason=\(reason)",
                        rateLimitKey: "probe-\(mode.rawValue)-\(reason)", interval: 5)
            if let pin {
                let key = mode.deviceKey(pin, at: address)
                if let peer = self.devices[key], peer.lastSeen < started,
                   peer.addresses.first == address || fallbacks.isEmpty {
                    self.devices[key]?.online = false
                    self.publish()
                }
            }
            if register, reason != .identityMismatch, self.lastFallback.timeIntervalSinceNow < -2 {
                self.lastFallback = Date()
                var fallback = self.announcement
                fallback.announce = false
                self.discovery?.announce(fallback)
            }
            if let manual {
                self.emit(.candidate(manual, .failure(reason)))
            } else if reason == .identityMismatch, mode == self.preferences.transport {
                let knownPeer = pin.map { id in
                    self.trusted.contains(where: { $0.id == id })
                        || self.preferences.manual.contains(where: { $0.address == address || $0.fingerprint == id })
                } ?? self.preferences.manual.contains(where: { $0.address == address })
                if knownPeer { self.emit(.failure(reason)) }
            }
        }
    }

    private func record(_ address: LocalSendAddress, _ info: LocalSendDeviceInfo) {
        let id = info.protocol.identifier(info.fingerprint)
        let key = info.protocol.deviceKey(id, at: address)
        guard info.discoveryOnly != true, permits(address, id, info.protocol),
              devices.count < 256 || devices[key] != nil || trusted.contains(where: { $0.id == key }) else { return }
        let previous = devices[key]?.addresses.filter { $0 != address } ?? []
        let model = info.deviceModel.map(LocalSendSupport.deviceName).flatMap { $0.isEmpty ? nil : $0 }
        devices[key] = .init(fingerprint: id, alias: LocalSendSupport.deviceName(info.alias),
                             deviceModel: model, deviceType: info.deviceType,
                             addresses: [address] + previous.prefix(7), online: true, transport: info.protocol)
        updateNetworkStatus(.available)
        publish()
    }

    private func publish() {
        guard !publishScheduled else { return }
        publishScheduled = true
        queue.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, !self.stopped else { return }
            self.publishScheduled = false
            self.emit(.devices(self.devices.values.sorted {
                if $0.online != $1.online { return $0.online }
                let order = $0.alias.localizedStandardCompare($1.alias)
                return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
            }))
        }
    }

    func send(to id: String, payload: LocalSendPayload, pin: String?, confirmedHTTP: Bool = false) {
        guard !stopped else { return }
        guard let target = devices[id], target.online, !target.addresses.isEmpty,
              let endpoint = endpoint(for: target.transport) else { emit(.failure(.network)); return }
        guard target.transport == .https || confirmedHTTP else { emit(.failure(.invalid)); return }
        guard sender == nil else { emit(.failure(.busy)); return }
        var info = endpoint.info
        if info.port == 0 { info.port = receiver.info.port }
        let sender = LocalSendSender(queue: queue, client: endpoint.client, info: info, target: target)
        sender.connected = { [weak self] in self?.record($0, $1) }
        sender.update = { [weak self] transfer in
            if !transfer.state.active { self?.sender = nil }
            self?.emit(.sending(transfer))
        }
        self.sender = sender
        sender.send(payload, pin: pin)
    }

    func accept(_ id: String) { receiver.accept(id) }
    func reject(_ id: String) { receiver.reject(id) }
    func cancelSend() { sender?.cancel() }
    func cancelReceive() { receiver.stop() }

    func stop() {
        stopped = true
        emit = { _ in }
        timer?.cancel()
        searchDeadline?.cancel()
        searchDeadline = nil
        discovery?.stop()
        alternate?.client.stop()
        alternate?.server.stop()
        alternate = nil
        client.stop()
        sender?.cancel()
        receiver.stop()
        server?.stop()
    }
}
