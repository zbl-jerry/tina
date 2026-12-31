// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

enum LocalSendStatus: Equatable { case disabled, starting, listening(Int), sendOnly, identityError, storageError }
enum LocalSendNetworkStatus { case unknown, available, likelyDenied }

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
    private var discovery: LocalSendDiscovery?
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

    func start(ports: ClosedRange<Int> = 53317...53327, loopbackOnly: Bool = false) {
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
        receiver.registered = { [weak self] in self?.record($0, $1) }
        receiver.remoteCancel = { [weak self] in self?.sender?.remoteCancel(ip: $0, fingerprint: $1, id: $2) ?? false }
        receiver.cancelPeer = { [weak self] address, peer, id in
            self?.client.request(ip: address.ip, port: address.port, expected: peer, route: "cancel",
                                 query: ["sessionId": id]) { _ in }
        }
        let server = LocalSendHTTPServer(queue: queue, credentials: credentials, handler: receiver.handle)
        self.server = server
        server.start(ports: ports, loopbackOnly: loopbackOnly) { [weak self] port in
            guard let self, !self.stopped else { return }
            self.listening = port != nil
            if let port { self.receiver.info.port = port }
            self.emit(.ready(port, self.receiver.info.fingerprint, self.trusted, self.receiver.pin != nil))
            if self.receiver.pinRequired && self.preferences.transport == .http { self.emit(.failure(.httpPINUnavailable)) }
            else if self.receiver.pinRequired && self.receiver.pin == nil { self.emit(.failure(.storage)) }
            if self.discovery != nil { self.discovery?.announce(self.announcement) }
            else if !loopbackOnly { self.startDiscovery() }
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
        receiver.automatic = value.autoAccept ? Set(trusted.map(\.id)) : []
        receiver.folder = value.folder
        let fallback = value.alias.isEmpty ? LocalSendSupport.deviceName(Host.current().localizedName ?? "Mac") : ""
        receiver.info.alias = value.alias.isEmpty ? (fallback.isEmpty ? "Mac" : fallback) : value.alias
        discovery?.announce(announcement)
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
            guard let peer = devices[fingerprint], peer.online else { return }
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
        emit(.network(status))
    }

    private func startDiscovery() {
        let discovery = LocalSendDiscovery(queue: queue, received: { [weak self] in self?.discovered($0, $1) },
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
                probe(address, expected: device.fingerprint, fallbacks: fallbacks)
            } else if now.timeIntervalSince(device.lastSeen) > 120 && !trusted.contains(where: { $0.id == device.id })
                        && !preferences.manual.contains(where: { preferences.transport.deviceKey($0.fingerprint, at: $0.address) == device.id }) {
                devices[device.id] = nil
                publish()
            }
        }
    }

    func refresh() {
        discovery?.announce(announcement)
        for item in preferences.manual { probe(item.address, expected: item.fingerprint) }
        for device in devices.values where !device.online {
            if let address = device.addresses.first { probe(address, expected: device.fingerprint) }
        }
    }

    private func discovered(_ ip: String, _ info: LocalSendDeviceInfo) {
        let endpoint = LocalSendAddress(ip: ip, port: info.port)
        let id = info.protocol.identifier(info.fingerprint)
        guard permits(endpoint, id) else { return }
        if info.announce == false {
            // An unverified fallback cannot update a known peer or be trusted.
            let peer = LocalSendDevice(fingerprint: id, alias: LocalSendSupport.deviceName(info.alias),
                                       deviceModel: info.deviceModel.map(LocalSendSupport.deviceName).flatMap { $0.isEmpty ? nil : $0 },
                                       deviceType: info.deviceType, addresses: [endpoint], transport: info.protocol)
            if devices[peer.id] == nil && devices.count < 256 {
                devices[peer.id] = peer
                publish()
            }
            probe(endpoint, expected: id)
        } else { probe(endpoint, expected: id, register: listening) }
    }

    private func permits(_ endpoint: LocalSendAddress, _ id: String) -> Bool {
        if let pin = preferences.manual.first(where: { $0.address == endpoint }), pin.fingerprint != id {
            emit(.failure(.identityMismatch)); return false
        }
        return id != receiver.info.fingerprint
    }

    func probe(_ address: LocalSendAddress, expected: String? = nil, register: Bool = false, manual: UUID? = nil,
               fallbacks: [LocalSendAddress] = []) {
        guard !stopped, probing.count < 32, probing.insert(address.label).inserted else {
            if let manual { emit(.candidate(manual, .failure(.busy))) }
            return
        }
        let pin = expected ?? preferences.manual.first(where: { $0.address == address })?.fingerprint
        let body = register ? try? JSONEncoder().encode(receiver.info) : nil
        let started = Date()
        client.request(ip: address.ip, port: address.port, expected: pin, route: register ? "register" : "info", body: body) {
            [weak self] result in
            guard let self, !self.stopped else { return }
            self.probing.remove(address.label)
            let mode = self.client.transport
            let reason: LocalSendFailure
            do {
                let info = try result.get().device(port: address.port, transport: mode, expected: pin)
                guard info.fingerprint != self.receiver.info.fingerprint else { throw LocalSendFailure.invalid }
                if let manual {
                    self.emit(.candidate(manual, .success(.init(fingerprint: info.fingerprint, alias: info.alias, address: address))))
                } else { self.record(address, info) }
                return
            } catch { reason = error as? LocalSendFailure ?? .invalid }
            if let next = fallbacks.first, reason != .identityMismatch {
                self.probe(next, expected: pin, register: register, fallbacks: Array(fallbacks.dropFirst()))
                return
            }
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
            } else if reason == .identityMismatch {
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
        guard info.protocol == preferences.transport, permits(address, id),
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
            self.emit(.devices(self.devices.values.sorted { $0.alias.localizedStandardCompare($1.alias) == .orderedAscending }))
        }
    }

    func send(to id: String, payload: LocalSendPayload, pin: String?) {
        guard !stopped else { return }
        guard let target = devices[id], !target.addresses.isEmpty else { emit(.failure(.network)); return }
        guard sender == nil else { emit(.failure(.busy)); return }
        let sender = LocalSendSender(queue: queue, client: client, info: receiver.info, target: target)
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
        discovery?.stop()
        client.stop()
        sender?.cancel()
        receiver.stop()
        server?.stop()
    }
}
