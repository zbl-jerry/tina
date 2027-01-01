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
    @Published private(set) var trustWriteFailed = false
    @Published private(set) var manual: [LocalSendManual] = []
    @Published private(set) var candidate: LocalSendManual?
    @Published private(set) var probeFailure: LocalSendFailure?
    @Published private(set) var pending: LocalSendOffer?
    @Published private(set) var history = LocalSendHistory()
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
    private struct Submission {
        let id: String
        let payload: LocalSendPayload
        let draftID: UUID?
        var completedPaths: Set<String> = []
    }
    private var lastSend: Submission?
    private var historyLoaded = false
    var lastTargetID: String {
        UserDefaults.standard.string(forKey: DefaultsKey.localSendLastTargetID) ?? ""
    }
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
            self?.pauseForSleep()
        }, center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.sleeping = false
            self?.syncWithPreferences()
        }]
    }

    /// Sleep stops only the network listeners while preserving history, drafts, and UI state.
    private func pauseForSleep() {
        search = .idle
        guard status != .disabled else { return }
        generation = UUID()
        queue.async { [self] in
            runtime?.stop()
            runtime = nil
            AppLog.info(.localSend, "paused_for_sleep")
        }
        if pending != nil { MainActor.assumeIsolated { LocalSendReceivePrompt.shared.dismiss() } }
        status = .disabled
        pending = nil
        probeID = nil
        isProbing = false
        submitting = false
        if sending?.state.active == true { sending = nil }
        if receiving?.state.active == true { receiving = nil }
        devices = devices.map {
            var copy = $0
            copy.online = false
            copy.reachableFromUs = false
            copy.reachedUs = false
            return copy
        }
        UserDefaults.standard.set(0, forKey: DefaultsKey.localSendLastPort)
    }

    private static var historyURL: URL? {
        PrivateFileStore.containerURL?.appendingPathComponent("LocalSend/history.json")
    }

    private func loadPersistedHistoryIfNeeded() {
        guard !historyLoaded else { return }
        historyLoaded = true
        guard history.entries.isEmpty, let url = Self.historyURL else { return }
        queue.async { [weak self] in
            guard let data = try? Data(contentsOf: url),
                  let records = try? JSONDecoder().decode([LocalSendHistory.PersistedEntry].self, from: data),
                  !records.isEmpty else { return }
            let loaded = LocalSendHistory.load(from: records)
            DispatchQueue.main.async {
                guard let self, self.enabled, self.history.entries.isEmpty else { return }
                self.history = loaded
            }
        }
    }

    private func persistHistory() {
        guard let url = Self.historyURL else { return }
        let snapshot = history.persistedEntries()
        queue.async {
            if snapshot.isEmpty {
                try? FileManager.default.removeItem(at: url)
            } else if let data = try? JSONEncoder().encode(snapshot) {
                _ = PrivateFileStore.write(data, to: url)
            }
        }
    }

    private func start(_ preferences: LocalSendPreferences, reset: Bool) {
        useHTTP = preferences.transport == .http
        status = .starting
        failure = nil
        loadPersistedHistoryIfNeeded()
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
            historyLoaded = false
        }
        draft = nil
        search = .idle
        MainActor.assumeIsolated { LocalSendStandalonePanel.current?.close() }
        guard status != .disabled else { return }
        generation = UUID()
        queue.async { [self] in
            runtime?.stop()
            runtime = nil
            AppLog.info(.localSend, "stopped")
        }
        if pending != nil { MainActor.assumeIsolated { LocalSendReceivePrompt.shared.dismiss() } }
        status = .disabled
        networkStatus = .unknown
        devices = []
        trusted = []
        trustWriteFailed = false
        manual = []
        candidate = nil
        probeFailure = nil
        probeID = nil
        isProbing = false
        pending = nil
        sending = nil
        receiving = nil
        history = LocalSendHistory()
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
        case .trusted(let list):
            trusted = list
            trustWriteFailed = false
        case .trustWriteFailed: trustWriteFailed = true
        case .pin(let saved):
            pinSaved = saved
            pinVersion += 1
        case .failure(let error): failure = error
        case .sending(let transfer):
            if !transfer.completedPaths.isEmpty {
                lastSend?.completedPaths = transfer.completedPaths
            }
            if sending?.state != transfer.state || sending?.id != transfer.id { report(transfer, outgoing: true) }
            sending = transfer
            if transfer.state == .finished {
                failure = nil
                if let targetID = transfer.targetID, !targetID.isEmpty {
                    UserDefaults.standard.set(targetID, forKey: DefaultsKey.localSendLastTargetID)
                }
                if let id = lastSend?.draftID, id == draft?.id { draft = nil }
                lastSend = nil
            }
        case let .receiving(offer, transfer):
            if pending?.id != offer?.id {
                pending = offer
                if let offer { LocalSendReceivePrompt.shared.present(offer) }
                else { LocalSendReceivePrompt.shared.dismiss() }
            }
            if receiving?.state != transfer.state || receiving?.id != transfer.id { report(transfer, outgoing: false) }
            if transfer.state == .pendingConfirmation || transfer.state == .receiving || transfer.state == .finished {
                failure = nil
            }
            receiving = transfer
            if transfer.state == .finished, let text = transfer.message,
               UserDefaults.standard.bool(forKey: DefaultsKey.localSendTextAutoCopy) { copy(text, feedback: false) }
        }
    }

    private func report(_ transfer: LocalSendTransfer, outgoing: Bool) {
        if !transfer.state.active {
            history.record(transfer, direction: outgoing ? .outgoing : .incoming)
            persistHistory()
        }
        AppLog.info(.localSend, "outgoing=\(outgoing) state=\(transfer.state) files=\(transfer.urls.count)",
                    rateLimitKey: "transfer-\(transfer.state)", interval: 2)
        let action: String
        let title: String
        let body: String
        var notifAction: Notifier.LocalSendAction?
        var notifActionTitle: String?
        let sizeText = transfer.totalBytes > 0
            ? ByteCountFormatter.string(fromByteCount: transfer.totalBytes, countStyle: .file) : nil
        let firstName = transfer.firstFileName ?? transfer.urls.first?.lastPathComponent
        switch transfer.state {
        case .pendingConfirmation:
            action = "request"
            if transfer.isText {
                title = "\(transfer.alias) · \(LocalSendStrings.text(.message))"
                body = LocalSendStrings.text(.receiveRequest)
            } else {
                let countPart = transfer.totalFiles > 0 ? "\(transfer.totalFiles) \(LocalSendStrings.text(.files))" : LocalSendStrings.text(.files)
                let sizePart = sizeText.map { " (\($0))" } ?? ""
                title = "\(transfer.alias) · \(countPart)\(sizePart)"
                body = firstName ?? LocalSendStrings.text(.receiveRequest)
            }
        case .timedOut where !outgoing:
            action = "missed"
            title = LocalSendStrings.text(.missedRequest)
            if transfer.isText {
                body = "\(transfer.alias) · \(LocalSendStrings.text(.message))"
            } else if transfer.totalFiles > 0 {
                body = "\(transfer.alias) · \(transfer.totalFiles) \(LocalSendStrings.text(.files))"
            } else {
                body = transfer.alias
            }
        case .finished:
            action = outgoing ? "sent" : "received"
            let base = LocalSendStrings.text(outgoing ? .sendComplete : .receiveComplete)
            if transfer.isText {
                title = base
                if !outgoing, let text = transfer.message, !text.isEmpty {
                    let snippet = String(text.replacingOccurrences(of: "\n", with: " ").prefix(80))
                    body = "\(transfer.alias) · \(snippet)"
                    notifAction = .copy
                    notifActionTitle = LocalSendStrings.text(.copy)
                } else {
                    body = "\(transfer.alias) · \(LocalSendStrings.text(.message))"
                }
            } else {
                let count = max(transfer.urls.count, transfer.totalFiles)
                let countPart = count > 0 ? " · \(count) \(LocalSendStrings.text(.files))" : ""
                let sizePart = sizeText.map { " (\($0))" } ?? ""
                title = base + countPart + sizePart
                body = firstName.map { "\(transfer.alias) · \($0)" } ?? transfer.alias
                if !outgoing && !transfer.urls.isEmpty {
                    notifAction = .reveal
                    notifActionTitle = LocalSendStrings.text(.reveal)
                }
            }
        case .failed(let error):
            failure = error
            action = "failed"
            title = LocalSendStrings.text(outgoing ? .sendFailed : .receiveFailed)
            body = "\(transfer.alias) · \(LocalSendStrings.text(error.displayKey))"
        default: return
        }
        Notifier.postLocalSend(title: title, body: body, identifier: "localsend.\(action).\(transfer.id)",
                               action: notifAction, actionTitle: notifActionTitle)
    }

    @MainActor func handleNotification(_ identifier: String, actionIdentifier: String = "") -> Bool {
        guard enabled else { return false }
        if let pending, identifier == "localsend.request.\(pending.id)" {
            LocalSendReceivePrompt.shared.present(pending)
            return false
        }
        if let result = history.received.first(where: { identifier == "localsend.received.\($0.id)" }) {
            history.selectReceived(result.id)
            if actionIdentifier == Notifier.localSendCopyActionIdentifier, let text = result.message {
                copy(text)
                return false
            }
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
        let localIPs = LocalSendSupport.activeIPv4Addresses()
        guard ready, (1...65535).contains(port),
              LocalSendSupport.validManualInput(host, hasLocalIP: !localIPs.isEmpty) else { probeFailure = .invalid; return }
        probeFailure = nil
        let token = UUID()
        probeID = token
        isProbing = true
        DispatchQueue.global(qos: .utility).async {
            let ips = LocalSendSupport.resolveManualTargets(host, localIPs: localIPs)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.probeID == token, self.enabled else { return }
                guard let first = ips.first else {
                    self.probeID = nil
                    self.isProbing = false
                    self.probeFailure = .network
                    return
                }
                let fallbacks = ips.dropFirst().map { LocalSendAddress(ip: $0, port: port) }
                self.perform { $0.probe(.init(ip: first, port: port), manual: token, fallbacks: fallbacks) }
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

    func autoSaves(_ device: LocalSendDevice) -> Bool {
        // The incoming transport is selected by this Mac, independently of the peer’s listener.
        let mode: LocalSendTransport = useHTTP ? .http : .https
        return trusted.contains { $0.accepts(device.fingerprint, transport: mode, ip: device.addresses.first?.ip) }
    }

    func setAutoSave(_ active: Bool, for device: LocalSendDevice) {
        guard ready else { return }
        if active {
            guard device.online else { return }
            perform { $0.trust(deviceID: device.id) }
        } else { untrust(LocalSendTrusted.identifier(device.fingerprint)) }
    }

    func untrust(_ id: String) { perform { $0.untrust(id) } }
    func setPIN(_ pin: String?) {
        failure = nil
        perform { $0.setPIN(pin) }
    }

    func resetIdentity() {
        guard enabled, !sleeping else { return }
        stop(keepObservers: true)
        historyLoaded = false
        if let url = Self.historyURL { queue.async { try? FileManager.default.removeItem(at: url) } }
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendManualDevices)
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendHTTPManualDevices)
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendHTTPDeviceID)
        UserDefaults.standard.removeObject(forKey: DefaultsKey.localSendLastTargetID)
        start(.init(defaults: .standard), reset: true)
    }

    func forgetPeer(targetID: String) {
        guard enabled else { return }
        if let device = devices.first(where: { $0.id == targetID }) {
            let trustID = LocalSendTrusted.identifier(device.fingerprint)
            if trusted.contains(where: { $0.id == trustID }) { untrust(trustID) }
            let remainingManual = manual.filter {
                $0.fingerprint != device.fingerprint && !device.addresses.contains($0.address)
            }
            if remainingManual.count != manual.count { saveManual(remainingManual) }
        }
        failure = nil
        refresh()
    }

    func accept(_ id: String, selected: Set<String>? = nil, folder: URL? = nil, trust: Bool = false) {
        perform { $0.accept(id, selected: selected, folder: folder, trust: trust) }
    }
    func reject(_ id: String) { perform { $0.reject(id) } }
    func cancelSend() { perform { $0.cancelSend() } }
    func cancelReceive() { perform { $0.cancelReceive() } }

    func stage(_ payload: LocalSendPayload?, external: Bool = false) {
        guard enabled, !sleeping else { return }
        if failure == .sourceChanged { failure = nil }
        // A new selection must not leave a retry button that sends a different draft.
        if lastSend != nil, external || lastSend?.draftID != nil {
            lastSend = nil
            if !submitting, sending?.state.active != true { sending = nil }
        }
        draft = payload.map { Draft(payload: $0, external: external) }
    }

    func stageFiles(_ urls: [URL], appending: Bool = false, external: Bool = false, fromClipboard: Bool = false) {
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
                    // A stale copied URL is not an error in a user-selected draft.
                    if !fromClipboard { self.failure = error as? LocalSendFailure ?? .storage }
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

    func send(to deviceID: String, message: String? = nil) {
        if let message {
            guard !message.isEmpty else { return }
            submit(.init(id: deviceID, payload: .text(message), draftID: nil), pin: nil)
        } else if let draft, let payload = draft.payload {
            submit(.init(id: deviceID, payload: payload, draftID: draft.id), pin: nil)
        }
    }

    func retry(pin: String? = nil) {
        guard canRetry, let lastSend else { return }
        submit(lastSend, pin: pin)
    }

    private func submit(_ request: Submission, pin: String?) {
        guard ready, !submitting, sending?.state.active != true else { return }
        guard let device = devices.first(where: { $0.id == request.id && $0.online }) else {
            failure = .network
            return
        }
        guard device.transport == .https || pin == nil else { failure = .httpPINUnavailable; return }
        lastSend = request
        failure = nil
        // Block a second click until the runtime publishes its first state or rejects the request.
        submitting = true
        let token = generation
        sending = nil
        queue.async { [self] in
            runtime?.send(to: request.id, payload: request.payload, pin: pin, skipPaths: request.completedPaths)
            DispatchQueue.main.async {
                guard self.generation == token else { return }
                self.submitting = false
            }
        }
    }

    func clearHistory() {
        guard enabled else { return }
        history = LocalSendHistory()
        persistHistory()
        if let transfer = sending, !transfer.state.active {
            sending = nil
            lastSend = nil
        }
        if receiving?.state.active == false { receiving = nil }
    }

    func reveal(_ transfer: LocalSendTransfer) {
        guard enabled, history.entries.contains(where: { $0.id == transfer.id })
                || transfer.id == sending?.id || transfer.id == receiving?.id else { return }
        let existing = transfer.urls.filter { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }
        let targets = LocalSendSupport.revealTargets(urls: existing, folder: transfer.folder)
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        if !targets.isEmpty { NSWorkspace.shared.activateFileViewerSelecting(targets) }
    }

    func copy(_ message: String, feedback: Bool = true) {
        guard enabled else { return }
        GeneralPasteboardAccess.shared.async(timeout: 2, { _ -> Bool? in
            guard LocalSendEntry.isEnabled else { return nil }
            let board = NSPasteboard.general
            board.clearContents()
            return board.setString(message, forType: .string)
        }, then: { copied in
            guard feedback, copied == true else { return }
            QuickToolHUD.show(icon: "doc.on.doc", message: L10n.shared.s.copiedToClipboard)
        })
    }
}
