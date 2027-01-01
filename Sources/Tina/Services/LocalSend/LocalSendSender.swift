// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// One outgoing transfer. Never replay prepare or upload on another address after a peer has answered.
final class LocalSendSender: @unchecked Sendable {
    private static let maxConcurrentUploads = 3
    private let queue: DispatchQueue
    private let client: LocalSendHTTPClient
    private let info: LocalSendDeviceInfo
    private let target: LocalSendDevice
    private var transfer: LocalSendTransfer
    private var address: LocalSendAddress?
    private var session: LocalSendPrepareUploadResponse?
    private var task: UUID?
    private var activeTasks: [String: UUID] = [:]
    private var inFlightBytes: [String: Int64] = [:]
    private var nextIndex = 0
    private var preparation: Task<Void, Never>?
    private var files: [LocalSendOutgoingFile] = []
    private var total: Int64 = 0
    private var sent: Int64 = 0
    private var start: TimeInterval = 0
    var update: ((LocalSendTransfer) -> Void)?
    var connected: ((LocalSendAddress, LocalSendDeviceInfo) -> Void)?

    init(queue: DispatchQueue, client: LocalSendHTTPClient, info: LocalSendDeviceInfo, target: LocalSendDevice) {
        self.queue = queue
        self.client = client
        self.info = info
        self.target = target
        transfer = LocalSendTransfer(id: UUID().uuidString, alias: target.alias, state: .preparing, transport: target.transport, targetID: target.id)
    }

    func send(_ payload: LocalSendPayload, pin: String?, includeChecksum: Bool = false, skipPaths: Set<String> = []) {
        guard info.protocol == client.transport, target.transport == client.transport else { fail(.invalid); return }
        guard pin == nil || client.transport == .https else { fail(.httpPINUnavailable); return }
        transfer.completedPaths = skipPaths
        switch payload {
        case .files(let sources): transfer.urls = sources.map(\.url)
        case .screenshot(_, let name): transfer.name = name
        case .text: transfer.isText = true
        }
        update?(transfer)
        preparation = Task.detached(priority: .utility) { [weak self, queue] in
            var previous = 0.0
            let result = Result {
                try LocalSendOutgoingFile.prepare(payload, includeChecksum: includeChecksum,
                                                  skipRelativePaths: skipPaths,
                                                  cancelled: { Task.isCancelled },
                                                  progress: { value in
                    let now = ProcessInfo.processInfo.systemUptime
                    guard now - previous >= 0.1 else { return }
                    previous = now
                    queue.async { [weak self] in
                        guard let self, self.transfer.state == .preparing else { return }
                        self.transfer.progress = value
                        self.update?(self.transfer)
                    }
                })
            }
            queue.async { [weak self] in
                guard let self, self.transfer.state.active else { return }
                self.preparation = nil
                switch result {
                case .success(let files):
                    self.files = files
                    self.transfer.totalFiles = files.count
                    self.transfer.totalBytes = files.reduce(0) { $0 + $1.dto.size }
                    self.transfer.firstFileName = files.first?.dto.fileName
                    self.probe(index: 0, pin: pin)
                case .failure(let error): self.fail(error as? LocalSendFailure ?? .storage)
                }
            }
        }
    }

    private func probe(index: Int, pin: String?) {
        guard index < target.addresses.count, index < 2 else { fail(.network); return }
        let endpoint = target.addresses[index]
        task = client.request(ip: endpoint.ip, port: endpoint.port, expected: target.fingerprint, route: "info") { [weak self] result in
            guard let self, self.transfer.state.active else { return }
            switch result {
            case .success(let response):
                do {
                    let device = try response.device(port: endpoint.port, transport: self.client.transport,
                                                     expected: self.target.fingerprint)
                    self.address = endpoint
                    self.connected?(endpoint, device)
                    self.prepare(at: endpoint, pin: pin)
                } catch { self.fail(error as? LocalSendFailure ?? .invalid) }
            case .failure(let failure):
                if self.client.transport == .http || failure == .identityMismatch || failure == .clientAuthMissing
                    || index + 1 >= min(self.target.addresses.count, 2) {
                    self.fail(failure)
                }
                else { self.probe(index: index + 1, pin: pin) }
            }
        }
    }

    private func prepare(at endpoint: LocalSendAddress, pin: String?) {
        let payload = LocalSendPrepareUploadRequest(info: info, files: Dictionary(uniqueKeysWithValues: files.map { ($0.dto.id, $0.dto) }))
        guard payload.valid, let body = try? JSONEncoder().encode(payload), body.count <= Int(LocalSendSupport.prepareBodyLimit) else { fail(.invalid); return }
        transition(.waiting)
        task = client.request(ip: endpoint.ip, port: endpoint.port, expected: target.fingerprint, route: "prepare-upload",
                              query: pin.map { ["pin": $0] } ?? [:], body: body) { [weak self] result in
            guard let self, self.transfer.state.active else { return }
            switch result {
            case .failure(let failure): self.fail(failure)
            case .success(let response):
                if response.status == 204 { self.transition(.finished); return }
                if response.status == 401 && self.client.transport == .http { self.fail(.httpPINUnavailable); return }
                guard response.status == 200 else { self.fail(.init(status: response.status)); return }
                guard let accepted = try? JSONDecoder().decode(LocalSendPrepareUploadResponse.self, from: response.body),
                      (1...256).contains(accepted.sessionId.utf8.count), !accepted.files.isEmpty,
                      accepted.files.allSatisfy({ payload.files[$0.key] != nil && (1...512).contains($0.value.utf8.count) })
                else { self.fail(.invalid); return }
                self.session = accepted
                self.transfer.skipped = self.files.count - accepted.files.count
                self.files.removeAll { accepted.files[$0.dto.id] == nil }
                if self.transfer.skipped > 0 { self.transfer.urls = self.files.compactMap(\.url) }
                self.transfer.totalFiles = self.files.count
                self.total = self.files.reduce(0) { $0 + $1.dto.size }
                self.transfer.totalBytes = self.total
                self.transfer.firstFileName = self.files.first?.dto.fileName
                self.start = ProcessInfo.processInfo.systemUptime
                self.nextIndex = 0
                self.transition(.uploading)
                self.pumpUploads()
            }
        }
    }

    private func pumpUploads() {
        guard transfer.state == .uploading else { return }
        while activeTasks.count < Self.maxConcurrentUploads && nextIndex < files.count {
            let file = files[nextIndex]
            nextIndex += 1
            startUpload(file)
        }
        if activeTasks.isEmpty && nextIndex >= files.count {
            transition(.finished)
        }
    }

    private func startUpload(_ file: LocalSendOutgoingFile) {
        guard let address, let session, let token = session.files[file.dto.id] else { fail(.invalid); return }
        transfer.name = file.dto.fileName
        let query = ["sessionId": session.sessionId, "fileId": file.dto.id, "token": token]
        let source: FileHandle?
        do { source = try file.openSource() }
        catch { fail(.storage); return }
        inFlightBytes[file.dto.id] = 0
        let requestID = client.request(ip: address.ip, port: address.port, expected: target.fingerprint, route: "upload",
                                       query: query, body: file.data, file: source, progress: { [weak self] count in
            guard let self, self.transfer.state == .uploading else { return }
            let clamped = min(count, file.dto.size)
            self.inFlightBytes[file.dto.id] = clamped
            let activeBytes = self.inFlightBytes.values.reduce(Int64(0), +)
            let bytes = self.sent + activeBytes
            self.transfer.name = file.dto.fileName
            self.transfer.progress = Double(bytes) / Double(max(self.total, 1))
            self.transfer.fileProgress = Double(clamped) / Double(max(file.dto.size, 1))
            self.transfer.speed = Double(bytes) / max(0.001, ProcessInfo.processInfo.systemUptime - self.start)
            self.update?(self.transfer)
        }) { [weak self, source] result in
            try? source?.close()
            guard let self, self.transfer.state.active else { return }
            self.activeTasks[file.dto.id] = nil
            self.inFlightBytes[file.dto.id] = nil
            switch result {
            case .success(let response) where (200...299).contains(response.status):
                self.sent += file.dto.size
                self.transfer.completedPaths.insert(file.dto.fileName)
                self.pumpUploads()
            case .success(let response):
                self.fail(.init(status: response.status))
            case .failure(let failure):
                self.fail(failure)
            }
        }
        activeTasks[file.dto.id] = requestID
    }

    private func transition(_ state: LocalSendTransferState) {
        guard transfer.state.advance(to: state) else { return }
        transfer.progress = state == .finished ? 1 : 0
        // Only retain a successfully delivered, size-limited inline preview.
        if state == .finished, transfer.isText { transfer.message = files.first?.dto.preview }
        if !state.active {
            for id in activeTasks.values { client.cancel(id) }
            activeTasks.removeAll()
            inFlightBytes.removeAll()
            files.removeAll()
        }
        update?(transfer)
    }

    private func fail(_ error: LocalSendFailure) {
        notifyPeer()
        transition(.failed(error))
    }

    private func notifyPeer() {
        guard let session, let address else { return }
        client.request(ip: address.ip, port: address.port, expected: target.fingerprint,
                       route: "cancel", query: ["sessionId": session.sessionId]) { _ in }
    }

    func remoteCancel(ip: String, fingerprint: String?, id: String) -> Bool {
        guard transfer.state.active, session?.sessionId == id, address?.ip == ip,
              client.transport == .http ? fingerprint == nil : target.fingerprint == fingerprint else { return false }
        cancel(notify: false)
        return true
    }

    func cancel(notify: Bool = true) {
        guard transfer.state.active else { return }
        preparation?.cancel()
        if let task { client.cancel(task) }
        for id in activeTasks.values { client.cancel(id) }
        activeTasks.removeAll()
        if notify { notifyPeer() }
        transition(.cancelled)
    }
}
