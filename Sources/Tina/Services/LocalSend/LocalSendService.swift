// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine

/// UI snapshots are main-thread only. The serial queue owns runtime creation,
/// callbacks, reconfiguration and teardown, including disposal during launch.
final class LocalSendService: ObservableObject {
    private static weak var existing: LocalSendService?
    static let shared: LocalSendService = {
        let service = LocalSendService()
        existing = service
        return service
    }()

    // A restore or uninstall can remove defaults before termination runs.
    static func stopIfStarted() { existing?.stopForTermination() }
    @Published private(set) var status = LocalSendStatus.disabled
    @Published private(set) var useHTTP = false
    @Published private(set) var networkStatus = LocalSendNetworkStatus.unknown
    @Published private(set) var search = LocalSendSearchState.idle
    @Published private(set) var devices: [LocalSendDevice] = []
    @Published private(set) var trusted: [LocalSendTrusted] = []
    @Published private(set) var manual: [LocalSendManual] = []
    @Published private(set) var candidate: LocalSendManual?
    @Published private(set) var probeFailure: LocalSendFailure?
    @Published private(set) var pending: LocalSendOffer?
    @Published private(set) var inbox = LocalSendInbox()
    @Published private(set) var sending: LocalSendTransfer?
    @Published private(set) var receiving: LocalSendTransfer?
    @Published private(set) var fingerprint = ""
    @Published private(set) var failure: LocalSendFailure?
    @Published private(set) var pinSaved = false
    @Published private(set) var pinVersion = 0
    @Published private(set) var isProbing = false

    struct Draft {
        let id = UUID()
        var payload: LocalSendPayload?
        let external: Bool
    }
    @Published private(set) var draft: Draft?
    private var finderEnabled: Bool?

    private let queue = DispatchQueue(label: "LocalSend.network", qos: .utility)
    private var runtime: LocalSendRuntime? // queue only
    private var generation = UUID()
    private var probeID: UUID?
    private var observers: [NSObjectProtocol] = []
    fileprivate struct Submission {
        let id: String
        let payload: LocalSendPayload
        let draftID: UUID?
    }
    struct HTTPConfirmation: Identifiable {
        let id = UUID()
        let device: LocalSendDevice
        fileprivate let submission: Submission
    }
    private var confirmationID: UUID?
    private var lastSend: Submission?
    var ready: Bool {
        guard enabled, !sleeping else { return false }
        switch status {
        case .listening, .sendOnly: return true
        default: return false
        }
    }
    private var submitting = false
    var bindingFiles: Bool { draft != nil && draft?.payload == nil }
    var canRetry: Bool {
        lastSend != nil && !submitting && sending?.state.active != true && sending?.state != .failed(.sourceChanged)
    }
    private var sleeping = false
    private var enabled: Bool { LocalSendEntry.isEnabled }

    private init() {}

    func syncWithPreferences() {
        dispatchPrecondition(condition: .onQueue(.main))
        if finderEnabled != enabled {
            finderEnabled = enabled
            FinderNewFileService.syncWithPreferences()
        }
        guard enabled else { stop(); return }
        guard !sleeping else { return }
        observeSleep()
        let preferences = LocalSendPreferences(defaults: .standard)
        // Rebuild the listener and client together. Invalidate old callbacks,
        // retries and peer selections before exposing the new transport.
        if useHTTP != (preferences.transport == .http) { stop(keepObservers: true) }
        manual = preferences.manual
        if status == .disabled || status == .identityError || status == .storageError { start(preferences, reset: false) }
        else { perform { $0.configure(preferences) } }
    }

    private func observeSleep() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        observers = [center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.sleeping = true
            self?.stop(keepObservers: true)
        }, center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.sleeping = false
            self?.syncWithPreferences()
        }]
    }

    private func start(_ preferences: LocalSendPreferences, reset: Bool) {
        useHTTP = preferences.transport == .http
        status = .starting
        failure = nil
        let token = UUID()
        generation = token
        queue.async { [self] in
            do {
                guard let root = PrivateFileStore.containerURL?.appendingPathComponent("LocalSend", isDirectory: true) else {
                    throw LocalSendFailure.storage
                }
                if reset {
                    let trust = root.appendingPathComponent("trusted-devices.json")
                    if FileManager.default.fileExists(atPath: trust.path) { try FileManager.default.removeItem(at: trust) }
                }
                let credentials = try LocalSendCredentials.load(for: preferences.transport, root: root, reset: reset)
                guard enabled else { return }
                let session = LocalSendRuntime(queue: queue, root: root, credentials: credentials, preferences: preferences) { [weak self] event in
                    DispatchQueue.main.async {
                        guard let self, self.generation == token, self.enabled else { return }
                        self.apply(event)
                    }
                }
                runtime = session
                session.start()
                LocalSendWriter.cleanup(folder: preferences.folder)
            } catch {
                AppLog.error(.localSend, "identity unavailable", rateLimitKey: "identity", interval: 60)
                DispatchQueue.main.async {
                    guard self.generation == token else { return }
                    self.status = .identityError
                }
            }
        }
    }

    private func stop(keepObservers: Bool = false) {
        if !keepObservers {
            observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
            observers.removeAll()
            sleeping = false
        }
        draft = nil
        confirmationID = nil
        search = .idle
        MainActor.assumeIsolated { LocalSendStandalonePanel.current?.close() }
        guard status != .disabled else { return }
        generation = UUID()
        queue.async { [self] in
            runtime?.stop()
            runtime = nil
            AppLog.info(.localSend, "stopped")
        }
        if pending != nil { MainActor.assumeIsolated { LocalSendReceivePrompt.shared.hide() } }
        status = .disabled
        networkStatus = .unknown
        devices = []
        trusted = []
        manual = []
        candidate = nil
        probeFailure = nil
        probeID = nil
        isProbing = false
        pending = nil
        sending = nil
        receiving = nil
        inbox = LocalSendInbox()
        lastSend = nil
        submitting = false
        failure = nil
        fingerprint = ""
        pinSaved = false
        UserDefaults.standard.set(0, forKey: DefaultsKey.localSendLastPort)
    }

    func stopForTermination() {
        stop()
        queue.sync {} // Finish closing writers before the process exits.
    }

    @MainActor private func apply(_ event: LocalSendRuntime.Event) {
        switch event {
        case let .ready(port, id, list, saved):
            status = port.map(LocalSendStatus.listening) ?? .sendOnly
            fingerprint = id
            trusted = list
            pinSaved = saved
            UserDefaults.standard.set(port ?? 0, forKey: DefaultsKey.localSendLastPort)
            AppLog.notice(.localSend, "started receive=\(useHTTP ? "http" : "https") port=\(port ?? 0)")
        case .network(let value): networkStatus = value
        case .search(let state): search = state
        case .devices(let list):
            devices = list
            AppLog.info(.localSend, "devices=\(list.count)", rateLimitKey: "peers", interval: 10)
        case .storageError:
            stop(keepObservers: true)
            status = .storageError
            failure = .storage
        case .candidate(let id, let result):
            guard id == probeID else { return }
            probeID = nil
            isProbing = false
            switch result {
            case .success(let value): candidate = value
            case .failure(let error): probeFailure = error
            }
        case .trusted(let list): trusted = list
        case .pin(let saved):
            pinSaved = saved
            pinVersion += 1
        case .failure(let error): failure = error
        case .sending(let transfer):
            if sending?.state != transfer.state || sending?.id != transfer.id { report(transfer, outgoing: true) }
            sending = transfer
            if transfer.state == .finished {
                failure = nil
                if let id = lastSend?.draftID, id == draft?.id { draft = nil }
                lastSend = nil
            }
        case let .receiving(offer, transfer):
            if pending?.id != offer?.id {
                pending = offer
                if let offer { LocalSendReceivePrompt.shared.show(offer) }
                else { LocalSendReceivePrompt.shared.hide() }
            }
            if receiving?.state != transfer.state || receiving?.id != transfer.id { report(transfer, outgoing: false) }
            if transfer.state == .pendingConfirmation || transfer.state == .receiving || transfer.state == .finished {
                failure = nil
            }
            if transfer.state == .finished { inbox.record(transfer) }
            receiving = transfer
            if transfer.state == .finished, let text = transfer.message,
               UserDefaults.standard.bool(forKey: DefaultsKey.localSendTextAutoCopy) { copy(text, feedback: false) }
        }
    }

    private func report(_ transfer: LocalSendTransfer, outgoing: Bool) {
        AppLog.info(.localSend, "outgoing=\(outgoing) state=\(transfer.state) files=\(transfer.urls.count)",
                    rateLimitKey: "transfer-\(transfer.state)", interval: 2)
        let action: String
        let key: LocalSendStrings.Key
        switch transfer.state {
        case .pendingConfirmation: action = "request"; key = .receiveRequest
        case .finished: action = outgoing ? "sent" : "received"; key = outgoing ? .sendComplete : .receiveComplete
        case .failed(let error):
            failure = error
            action = "failed"
            key = outgoing ? .sendFailed : .receiveFailed
        default: return
        }
        Notifier.postLocalSend(title: LocalSendStrings.text(key), body: transfer.alias,
                               identifier: "localsend.\(action).\(transfer.id)")
    }

    @MainActor func handleNotification(_ identifier: String) -> Bool {
        guard enabled else { return false }
        if let pending, identifier == "localsend.request.\(pending.id)" {
            LocalSendReceivePrompt.shared.show(pending)
            return false
        }
        if let result = inbox.results.first(where: { identifier == "localsend.received.\($0.id)" }) {
            inbox.select(result.id)
            if !result.urls.isEmpty { reveal(result); return false }
        }
        return true
    }

    private func perform(_ operation: @escaping (LocalSendRuntime) -> Void) {
        guard enabled, !sleeping, status != .storageError else { return }
        queue.async { [self] in if let runtime { operation(runtime) } }
    }

    func refresh() {
        guard ready, search != .searching else { return }
        perform { $0.refresh() }
    }

    func probe(host: String, port: Int) {
        candidate = nil
        guard ready, (1...65535).contains(port), LocalSendSupport.validHost(host) else { probeFailure = .invalid; return }
        probeFailure = nil
        let token = UUID()
        probeID = token
        isProbing = true
        DispatchQueue.global(qos: .utility).async {
            let ip = LocalSendSupport.resolveLocalHost(host)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.probeID == token, self.enabled else { return }
                guard let ip else {
                    self.probeID = nil
                    self.isProbing = false
                    self.probeFailure = .network
                    return
                }
                self.perform { $0.probe(.init(ip: ip, port: port), manual: token) }
            }
        }
    }

    func addManual() {
        guard enabled, let candidate, !manual.contains(where: { $0.address == candidate.address }) else { return }
        saveManual(manual + [candidate])
        self.candidate = nil
        refresh()
    }

    func removeManual(_ id: String) {
        guard enabled else { return }
        saveManual(manual.filter { $0.id != id })
    }

    func clearInvalidManualDevices() {
        let prefs = LocalSendPreferences(defaults: .standard)
        guard enabled, status == .storageError, prefs.invalidManualRecords else { return }
        UserDefaults.standard.removeObject(forKey: prefs.transport.manualKey)
        syncWithPreferences()
    }

    private func saveManual(_ list: [LocalSendManual]) {
        guard status != .storageError, !LocalSendPreferences(defaults: .standard).invalidManualRecords else {
            failure = .storage
            return
        }
        guard let data = try? JSONEncoder().encode(list) else { failure = .storage; return }
        let transport: LocalSendTransport = useHTTP ? .http : .https
        UserDefaults.standard.set(data, forKey: transport.manualKey)
        syncWithPreferences()
    }

    func trust(_ fingerprint: String) { perform { $0.setTrusted(fingerprint, enabled: true) } }
    func untrust(_ fingerprint: String) { perform { $0.setTrusted(fingerprint, enabled: false) } }
    func setPIN(_ pin: String?) {
        failure = nil
        perform { $0.setPIN(pin) }
    }

    func resetIdentity() {
        guard enabled, !sleeping else { return }
        stop(keepObservers: true)
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendManualDevices)
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendHTTPManualDevices)
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendHTTPDeviceID)
        start(.init(defaults: .standard), reset: true)
    }

    func accept(_ id: String) { perform { $0.accept(id) } }
    func reject(_ id: String) { perform { $0.reject(id) } }
    func cancelSend() { perform { $0.cancelSend() } }
    func cancelReceive() { perform { $0.cancelReceive() } }

    func stage(_ payload: LocalSendPayload?, external: Bool = false) {
        guard enabled, !sleeping else { return }
        confirmationID = nil
        if failure == .sourceChanged { failure = nil }
        // A new selection must not leave a retry button that sends a different draft.
        if lastSend != nil, external || lastSend?.draftID != nil {
            lastSend = nil
            if !submitting, sending?.state.active != true { sending = nil }
        }
        draft = payload.map { Draft(payload: $0, external: external) }
    }

    func stageFiles(_ urls: [URL], appending: Bool = false, external: Bool = false) {
        guard enabled, !sleeping else { return }
        guard !appending || !bindingFiles else { return }
        var previous: [LocalSendSource] = []
        if appending, case .files(let sources) = draft?.payload { previous = sources }
        stage(nil, external: external)
        let pending = Draft(payload: nil, external: external)
        draft = pending
        DispatchQueue.global(qos: .userInitiated).async { [previous] in
            let result = Result { try LocalSendPayload.bind(urls, keeping: previous) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.enabled, self.draft?.id == pending.id else { return }
                switch result {
                case .success(let payload): self.draft?.payload = payload
                case .failure(let error):
                    self.draft = nil
                    self.failure = error as? LocalSendFailure ?? .storage
                }
            }
        }
    }

    func removeDraftFile(at index: Int) {
        guard enabled, !sleeping, let current = draft, case .files(var sources) = current.payload,
              sources.indices.contains(index) else { return }
        sources.remove(at: index)
        if sources.isEmpty {
            stage(nil)
        } else {
            stage(.files(sources), external: current.external)
        }
    }

    // Every path, including a retry, stages the exact payload before asking for
    // consent. Only a single use of the current confirmation can start HTTP I/O.
    func send(to deviceID: String, message: String? = nil) -> HTTPConfirmation? {
        let request: Submission
        if let message {
            guard !message.isEmpty else { return nil }
            request = Submission(id: deviceID, payload: .text(message), draftID: nil)
        } else if let draft, let payload = draft.payload {
            request = Submission(id: deviceID, payload: payload, draftID: draft.id)
        } else { return nil }
        return prepare(request, pin: nil)
    }

    func retry(pin: String? = nil) -> HTTPConfirmation? {
        guard canRetry, let lastSend else { return nil }
        return prepare(lastSend, pin: pin)
    }

    private func prepare(_ request: Submission, pin: String?) -> HTTPConfirmation? {
        guard ready, !submitting, sending?.state.active != true else { return nil }
        confirmationID = nil
        guard let device = devices.first(where: { $0.id == request.id && $0.online }) else {
            failure = .network
            return nil
        }
        if device.transport == .http {
            guard pin == nil else { failure = .httpPINUnavailable; return nil }
            let prompt = HTTPConfirmation(device: device, submission: request)
            confirmationID = prompt.id
            return prompt
        }
        submit(request, pin: pin, confirmedHTTP: false)
        return nil
    }

    func resolveHTTP(_ prompt: HTTPConfirmation, approved: Bool) {
        guard prompt.id == confirmationID else { return }
        confirmationID = nil
        guard approved, ready, !submitting, sending?.state.active != true else { return }
        guard devices.contains(where: { $0.online && $0.transport == .http && $0.id == prompt.device.id
            && $0.alias == prompt.device.alias }) else { failure = .network; return }
        submit(prompt.submission, pin: nil, confirmedHTTP: true)
    }

    private func submit(_ request: Submission, pin: String?, confirmedHTTP: Bool) {
        lastSend = request
        failure = nil
        // Block a second click until the runtime publishes its first state or rejects the request.
        submitting = true
        let token = generation
        sending = nil
        queue.async { [self] in
            runtime?.send(to: request.id, payload: request.payload, pin: pin, confirmedHTTP: confirmedHTTP)
            DispatchQueue.main.async {
                guard self.generation == token else { return }
                self.submitting = false
            }
        }
    }

    func reveal(_ transfer: LocalSendTransfer) {
        guard enabled, inbox.results.contains(where: { $0.id == transfer.id }) || transfer.id == sending?.id else { return }
        let existing = transfer.urls.filter { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }
        let targets = LocalSendSupport.revealTargets(urls: existing, folder: transfer.folder)
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        if !targets.isEmpty { NSWorkspace.shared.activateFileViewerSelecting(targets) }
    }

    func copy(_ message: String, feedback: Bool = true) {
        guard enabled else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(message, forType: .string)
        if feedback {
            QuickToolHUD.show(icon: "doc.on.doc", message: L10n.shared.s.copiedToClipboard)
        }
    }
}
