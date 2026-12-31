// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit

/// External actions only populate the composer. No entry point chooses a peer.
enum LocalSendEntry {
    static var isEnabled: Bool {
        AppFeature.localSend.isAvailable && UserDefaults.standard.bool(forKey: DefaultsKey.localSendEnabled)
    }

    @MainActor @discardableResult
    static func present(files: [URL]) -> Bool {
        guard isEnabled, let files = LocalSendPayload.selection(files) else { return false }
        guard presentPanel() else { return false }
        LocalSendService.shared.stageFiles(files, external: true)
        return true
    }

    @MainActor @discardableResult
    static func present(png: Data) -> Bool {
        guard isEnabled, let capture = LocalSendPayload.capture(png) else { return false }
        return presentPanel(capture)
    }

    @MainActor @discardableResult
    static func present(text: String) -> Bool {
        guard isEnabled, !text.isEmpty else { return false }
        return presentPanel(.text(text))
    }

    @MainActor @discardableResult
    static func presentPanel(_ payload: LocalSendPayload? = nil) -> Bool {
        guard isEnabled, let delegate = appDelegate() else { return false }
        if let payload { LocalSendService.shared.stage(payload, external: true) }
        // Let the originating context menu, drag session or thumbnail close first.
        DispatchQueue.main.async { delegate.showLocalSendPanel() }
        return true
    }
}
