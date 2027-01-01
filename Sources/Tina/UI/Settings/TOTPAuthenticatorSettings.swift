// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The verification-code page: one row per account, a live code and countdown,
/// per-account paste shortcuts, and the add, rename and delete flows. The secret
/// is never shown again after it is saved; editing an account changes its label
/// or shortcut only.
struct TOTPAuthenticatorSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = TOTPAuthenticatorService.shared
    @ObservedObject private var hotkeyService = TOTPAuthenticatorHotkeyService.shared
    @ObservedObject private var permissions = Permissions.shared
    @State private var showsAddSheet = false
    @State private var pendingRename: TOTPAccount?
    @State private var pendingDelete: TOTPAccount?
    @State private var confirmingExport = false
    @State private var backupStatus: (message: String, isError: Bool, fileURL: URL?)?

    private var strings: TOTPAuthenticatorStrings { FeatureStrings.totpAuthenticator(l10n.language) }
    private var hasConfiguredShortcuts: Bool {
        service.accounts.contains { $0.globalShortcut != nil }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if hasConfiguredShortcuts && !permissions.accessibility {
                accessibilityBanner
                Divider()
            }
            if let backupStatus {
                backupStatusBanner(backupStatus.message,
                                   isError: backupStatus.isError,
                                   fileURL: backupStatus.fileURL)
                Divider()
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(TOTPCaptureShield())
        .onAppear {
            service.load()
            hotkeyService.syncWithPreferences()
        }
        .sheet(isPresented: $showsAddSheet) {
            TOTPAddAccountSheet(service: service, hotkeyService: hotkeyService)
        }
        .sheet(item: $pendingRename) { account in
            TOTPRenameSheet(account: account, service: service)
        }
        .alert(strings.deleteConfirmTitle,
               isPresented: Binding(get: { pendingDelete != nil },
                                    set: { if !$0 { pendingDelete = nil } })) {
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingDelete = nil }
            Button(strings.delete, role: .destructive) {
                if let pendingDelete { service.delete(pendingDelete.id) }
                pendingDelete = nil
            }
        } message: {
            Text(strings.deleteConfirmMessage)
        }
        .alert(strings.exportBackup, isPresented: $confirmingExport) {
            Button(l10n.s.uninstallerCancel, role: .cancel) {}
            Button(strings.exportBackup, role: .destructive) {
                exportBackup()
            }
        } message: {
            Text(strings.localOnlyNote)
        }
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: AppFeature.totpAuthenticator.symbolName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text(strings.title).font(.headline)
                Text(strings.caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                Button {
                    importBackup()
                } label: {
                    Label(strings.importBackup, systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)

                Button {
                    confirmingExport = true
                } label: {
                    Label(strings.exportBackup, systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .disabled(service.accounts.isEmpty)

                Button {
                    showsAddSheet = true
                } label: {
                    Label(strings.addAccount, systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    private func backupStatusBanner(_ message: String, isError: Bool, fileURL: URL?) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(isError ? .orange : .green)
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(isError ? .orange : .secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let fileURL {
                Button(l10n.s.cleanerRevealInFinder) {
                    NSWorkspace.shared.activateFileViewerSelecting([fileURL])
                }
                .controlSize(.small)
            }
            Button {
                backupStatus = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(l10n.s.menuClose)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background((isError ? Color.orange : Color.green).opacity(0.08))
    }

    private var accessibilityBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
            Text(strings.accessibilityPasteNote)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(l10n.s.permissionRequest) {
                permissions.requestAccessibility()
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.08))
    }

    @ViewBuilder
    private var content: some View {
        if service.accounts.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "lock.rotation")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
                Text(strings.emptyTitle)
                    .font(.system(size: 13, weight: .medium))
                Text(strings.emptyHint)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 8) {
                    Button(strings.addAccount) { showsAddSheet = true }
                        .buttonStyle(.bordered)
                    Button(strings.importBackup) { importBackup() }
                        .buttonStyle(.bordered)
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(service.accounts) { account in
                            TOTPAccountRow(account: account,
                                           date: context.date,
                                           strings: strings,
                                           service: service,
                                           hotkeyService: hotkeyService,
                                           rename: { pendingRename = account },
                                           delete: { pendingDelete = account })
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: "key.fill")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(strings.localOnlyNote)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    private func exportBackup() {
        guard let data = service.exportBackupData(),
              let document = try? JSONDecoder().decode(TOTPBackupDocument.self, from: data),
              !document.accounts.isEmpty
        else {
            backupStatus = (strings.exportFailed, true, nil)
            return
        }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Tina Verification Codes.json"
        panel.message = strings.localOnlyNote
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            backupStatus = (String(format: strings.exportSuccessFormat, document.accounts.count), false, url)
        } catch {
            backupStatus = (strings.exportFailed, true, nil)
        }
    }

    private func importBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = readBackupFile(at: url) else {
            backupStatus = (strings.importFailed, true, nil)
            return
        }
        let result = service.importBackup(from: data) { shortcut in
            hotkeyService.conflictMessage(for: shortcut, excluding: nil) == nil
        }
        switch result {
        case .success(let summary):
            hotkeyService.syncWithPreferences()
            hotkeyService.refreshSuggestedShortcut()
            if summary.imported > 0 && summary.skipped > 0 {
                backupStatus = (String(format: strings.importWithSkippedFormat,
                                       summary.imported, summary.skipped), false, nil)
            } else if summary.imported > 0 {
                backupStatus = (String(format: strings.importSuccessFormat, summary.imported), false, nil)
            } else if summary.skipped > 0 {
                backupStatus = (String(format: strings.importAllSkippedFormat, summary.skipped), false, nil)
            } else {
                backupStatus = (strings.importFailed, true, nil)
            }
        case .failure(.noAccounts):
            backupStatus = (strings.importNoAccounts, true, nil)
        case .failure(.invalidFile), .failure(.unsupportedVersion):
            backupStatus = (strings.importInvalidFile, true, nil)
        }
    }

    /// Reads the backup the person chose in the Import panel. The read is a
    /// button action, never part of a view body, so it lives in one helper the
    /// repository's "views read files once" contract can see.
    private func readBackupFile(at url: URL) -> Data? {
        try? Data(contentsOf: url)
    }
}

/// One account row. The code stays hidden until the pointer rests on it, so a
/// screenshot of the page does not carry a working code; the panel window also
/// refuses capture while its own list is open.
private struct TOTPAccountRow: View {
    let account: TOTPAccount
    let date: Date
    let strings: TOTPAuthenticatorStrings
    @ObservedObject var service: TOTPAuthenticatorService
    @ObservedObject var hotkeyService: TOTPAuthenticatorHotkeyService
    @ObservedObject private var l10n = L10n.shared
    let rename: () -> Void
    let delete: () -> Void

    @State private var revealsCode = false
    @State private var isRecordingShortcut = false
    @State private var shortcutError: String?
    @State private var pendingTakeOver: GlobalShortcut?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                TOTPAccountNameText(text: account.displayName, fontSize: 12.5)
                    .frame(maxWidth: .infinity, alignment: .leading)

                codeButton
                    .layoutPriority(1)

                countdown
                    .layoutPriority(1)

                Button {
                    copy()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .help(strings.copyHint)
                .accessibilityLabel(strings.copy)

                Menu {
                    Button(strings.rename, action: rename)
                    Button(strings.moveUp) { service.move(account.id, by: -1) }
                        .disabled(!canMove(by: -1))
                    Button(strings.moveDown) { service.move(account.id, by: 1) }
                        .disabled(!canMove(by: 1))
                    Divider()
                    Button(strings.delete, role: .destructive, action: delete)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .menuIndicator(.hidden)
                .frame(width: 22)
                .help(strings.rename)
            }

            shortcutBar
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
        .onChange(of: l10n.language) { _, _ in shortcutError = nil }
    }

    private var shortcutBar: some View {
        let assigned = account.globalShortcut
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                if assigned == nil, pendingTakeOver == nil,
                   let suggested = hotkeyService.suggestedShortcut {
                    Button(String(format: strings.shortcutRecommendedFormat, suggested.displayString)) {
                        applyShortcut(suggested)
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                }
                ShortcutRecorderButton(
                    shortcut: pendingTakeOver ?? assigned,
                    isEnabled: true,
                    waitingTitle: l10n.s.shortcutPressKeys,
                    emptyTitle: assigned == nil && pendingTakeOver == nil ? l10n.s.shortcutNone : nil,
                    clearAction: clearShortcut,
                    notCapturedAction: { shortcutError = l10n.s.shortcutNotCaptured },
                    recordingChanged: { recording in
                        isRecordingShortcut = recording
                        if recording {
                            shortcutError = nil
                            pendingTakeOver = nil
                        }
                    },
                    invalidAction: { shortcutError = l10n.s.shortcutInvalid },
                    captureAction: applyShortcut
                )
                .frame(width: 108)
                .accessibilityLabel("\(account.displayName): \(strings.pasteShortcutLabel)")

                Button(action: clearShortcut) {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .disabled(assigned == nil && pendingTakeOver == nil)
                .help(l10n.s.shortcutClear)
                .accessibilityLabel(l10n.s.shortcutClear)
            }

            if hotkeyService.refusedAccountIDs.contains(account.id) {
                Text(l10n.s.shortcutUnavailable)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let shortcutError {
                Text(shortcutError)
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if isRecordingShortcut {
                Text("\(ShortcutRecordingCaption.text(l10n.s, canClear: true)) \(strings.shortcutRecommendHint)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let pendingTakeOver {
                SystemShortcutTakeOverOffer(
                    shortcut: pendingTakeOver,
                    onAccept: {
                        let chosen = pendingTakeOver
                        self.pendingTakeOver = nil
                        shortcutError = hotkeyService.setShortcut(chosen, for: account.id, takeOverSystem: true)
                    },
                    onDismiss: {
                        self.pendingTakeOver = nil
                        shortcutError = String(format: l10n.s.shortcutConflictFormat, "macOS")
                    })
            }
        }
    }

    private func applyShortcut(_ shortcut: GlobalShortcut) {
        pendingTakeOver = nil
        if let conflict = hotkeyService.conflictMessage(for: shortcut, excluding: account.id) {
            shortcutError = conflict
            return
        }
        switch hotkeyService.takeOverDecision(for: shortcut,
                                              accountID: account.id,
                                              currentShortcut: account.globalShortcut) {
        case .offer:
            pendingTakeOver = shortcut
            shortcutError = nil
            return
        case .save:
            shortcutError = hotkeyService.setShortcut(shortcut, for: account.id)
        }
    }

    private func clearShortcut() {
        pendingTakeOver = nil
        shortcutError = nil
        hotkeyService.clearShortcut(for: account.id)
    }

    private var codeButton: some View {
        let code = service.code(for: account, at: date)
        return Button(action: copy) {
            Group {
                if let code {
                    Text(revealsCode ? TOTPSupport.grouped(code) : TOTPSupport.maskedCode(digits: account.digits))
                        .font(.system(size: 14.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(revealsCode ? .primary : .secondary)
                } else {
                    Text(strings.noSecret)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.orange)
                }
            }
            .frame(width: 128, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { revealsCode = $0 }
        .help(revealsCode ? strings.copyHint : strings.revealHint)
        .accessibilityLabel(account.displayName)
        .accessibilityValue(code.map { TOTPSupport.grouped($0) } ?? strings.noSecret)
        .accessibilityHint(strings.copyHint)
    }

    private var countdown: some View {
        let remaining = service.secondsRemaining(for: account, at: date)
        let fraction = Double(remaining) / Double(max(1, account.period))
        return HStack(spacing: 5) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.1), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color.accentColor,
                            style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 16, height: 16)
            Text(String(format: strings.secondsFormat, remaining))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .leading)
        }
    }

    private func canMove(by offset: Int) -> Bool {
        guard let index = service.accounts.firstIndex(where: { $0.id == account.id }) else {
            return false
        }
        return service.accounts.indices.contains(index + offset)
    }

    private func copy() {
        guard service.copy(account, at: date) != nil else { return }
        QuickToolHUD.show(icon: AppFeature.totpAuthenticator.symbolName,
                          message: strings.copied)
    }
}

/// The add flow. A setup link fills the same fields the manual form uses, so
/// there is exactly one validation path and one place where the secret is
/// written to the Keychain.
struct TOTPAddAccountSheet: View {
    @ObservedObject var service: TOTPAuthenticatorService
    @ObservedObject var hotkeyService: TOTPAuthenticatorHotkeyService
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss

    @State private var linkText = ""
    @State private var name = ""
    @State private var issuer = ""
    @State private var secretText = ""
    @State private var algorithm: TOTPAlgorithm = .sha1
    @State private var digits = TOTPSupport.defaultDigits
    @State private var period = TOTPSupport.defaultPeriod
    @State private var shortcut: GlobalShortcut?
    @State private var tookOverSystemShortcut = false
    @State private var pendingTakeOver: GlobalShortcut?
    @State private var isRecordingShortcut = false
    @State private var shortcutError: String?
    @State private var isReadingImage = false
    @State private var imageReadGeneration = 0
    @State private var showsAdvanced = false
    @State private var error: TOTPError?
    @State private var notice: String?

    private var strings: TOTPAuthenticatorStrings { FeatureStrings.totpAuthenticator(l10n.language) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: AppFeature.totpAuthenticator.symbolName)
                    .foregroundStyle(Color.accentColor)
                Text(strings.addTitle).font(.headline)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    linkSection
                    Divider()
                    manualSection
                    advancedSection
                    if let error {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(strings.errorTitle)
                                .font(.system(size: 11, weight: .medium))
                            Text(error.message(strings))
                                .font(.system(size: 11))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(.orange)
                    }
                    if let notice {
                        Label(notice, systemImage: "info.circle")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(strings.localOnlyNote)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }

            Divider()
            HStack {
                Spacer()
                Button(strings.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(strings.save) { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(width: 500)
        .frame(minHeight: 500)
        .background(TOTPCaptureShield())
        .onAppear { hotkeyService.refreshSuggestedShortcut() }
        .onDisappear {
            imageReadGeneration += 1
            ScreenTextService.shared.cancelQRPayload()
        }
        .onChange(of: l10n.language) { _, _ in shortcutError = nil }
    }

    private var linkSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(strings.pasteLabel)
                .font(.system(size: 11.5, weight: .medium))
            HStack(spacing: 8) {
                TextField(strings.pastePlaceholder, text: $linkText)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .monospaced))
                Button(strings.useLink) { useLink() }
                    .disabled(linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            Text(strings.pasteHelp)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button {
                    scanQRCode()
                } label: {
                    Label(strings.scanQR, systemImage: "qrcode.viewfinder")
                }
                .disabled(!AppFeature.screenOCR.isAvailable)
                Button {
                    scanQRFromImage()
                } label: {
                    Label(strings.scanImage, systemImage: "photo")
                }
                .disabled(isReadingImage)
            }
            if !AppFeature.screenOCR.isAvailable {
                Text(strings.scanUnavailable)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(strings.scanHint)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var manualSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(strings.manualHeader)
                .font(.system(size: 11.5, weight: .medium))
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    label(strings.nameLabel)
                    TextField(strings.namePlaceholder, text: $name)
                        .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    label(strings.issuerLabel)
                    TextField(strings.issuerPlaceholder, text: $issuer)
                        .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    label(strings.secretLabel)
                    TextField(strings.secretPlaceholder, text: $secretText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11.5, design: .monospaced))
                }
                GridRow {
                    label(strings.pasteShortcutLabel)
                    HStack(spacing: 8) {
                        ShortcutRecorderButton(
                            shortcut: pendingTakeOver ?? shortcut,
                            isEnabled: true,
                            waitingTitle: l10n.s.shortcutPressKeys,
                            emptyTitle: shortcut == nil && pendingTakeOver == nil ? l10n.s.shortcutNone : nil,
                            clearAction: clearDraftShortcut,
                            notCapturedAction: { shortcutError = l10n.s.shortcutNotCaptured },
                            recordingChanged: { recording in
                                isRecordingShortcut = recording
                                if recording {
                                    shortcutError = nil
                                    pendingTakeOver = nil
                                }
                            },
                            invalidAction: { shortcutError = l10n.s.shortcutInvalid },
                            captureAction: applyDraftShortcut
                        )
                        .frame(width: 108)
                        Button(action: clearDraftShortcut) {
                            Image(systemName: "xmark.circle.fill")
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(shortcut == nil && pendingTakeOver == nil)
                        .help(l10n.s.shortcutClear)
                        .accessibilityLabel(l10n.s.shortcutClear)
                        if shortcut == nil, pendingTakeOver == nil,
                           let suggested = hotkeyService.suggestedShortcut {
                            Button(String(format: strings.shortcutRecommendedFormat, suggested.displayString)) {
                                applyDraftShortcut(suggested)
                            }
                            .controlSize(.small)
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            if let shortcutError {
                Text(shortcutError)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if isRecordingShortcut {
                Text("\(ShortcutRecordingCaption.text(l10n.s, canClear: true)) \(strings.shortcutRecommendHint)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(strings.shortcutRecommendHint)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let pendingTakeOver {
                SystemShortcutTakeOverOffer(
                    shortcut: pendingTakeOver,
                    onAccept: {
                        shortcut = pendingTakeOver
                        tookOverSystemShortcut = true
                        self.pendingTakeOver = nil
                        shortcutError = nil
                    },
                    onDismiss: {
                        self.pendingTakeOver = nil
                        shortcutError = String(format: l10n.s.shortcutConflictFormat, "macOS")
                    })
            }
            Text(strings.secretHelp)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var advancedSection: some View {
        DisclosureGroup(isExpanded: $showsAdvanced) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    label(strings.algorithmLabel)
                    Picker("", selection: $algorithm) {
                        ForEach(TOTPAlgorithm.allCases) { algorithm in
                            Text(algorithm.rawValue).tag(algorithm)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 120, alignment: .leading)
                }
                GridRow {
                    label(strings.digitsLabel)
                    Picker("", selection: $digits) {
                        Text("6").tag(6)
                        Text("8").tag(8)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 100)
                }
                GridRow {
                    label(strings.periodLabel)
                    HStack(spacing: 6) {
                        TextField("", value: $period, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 70)
                        Text(String(format: strings.secondsFormat, period))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.top, 8)
        } label: {
            Text(strings.advancedLabel)
                .font(.system(size: 11.5, weight: .medium))
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .gridColumnAlignment(.trailing)
            .frame(width: 110, alignment: .trailing)
    }

    private var canSave: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !issuer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasName && !secretText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func useLink() {
        switch TOTPSupport.parse(linkText) {
        case .success(let imported):
            fill(from: imported)
        case .failure(let failure):
            error = failure
            notice = nil
        }
    }

    private func fill(from imported: TOTPImportedAccount) {
        name = imported.name
        issuer = imported.issuer
        secretText = TOTPSupport.base32Encode(imported.secret)
        algorithm = imported.algorithm
        digits = imported.digits
        period = imported.period
        error = nil
        notice = nil
    }

    private func scanQRCode() {
        guard AppFeature.screenOCR.isAvailable else {
            notice = strings.scanUnavailable
            return
        }
        guard Permissions.shared.screenRecording else {
            notice = "\(l10n.s.permissionRequired): \(l10n.s.permissionScreenRecording)"
            Permissions.shared.requestScreenRecording()
            return
        }
        notice = strings.scanHint
        ScreenTextService.shared.captureQRPayload { payload in
            switch TOTPSupport.importFromQRPayloads([payload]) {
            case .success(let imported):
                fill(from: imported)
            case .failure(let failure):
                error = failure
                notice = nil
            case nil:
                notice = strings.scanNoCode
            }
        }
    }

    private func scanQRFromImage() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else { return }

        imageReadGeneration += 1
        let generation = imageReadGeneration
        isReadingImage = true
        error = nil
        notice = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result = TOTPQRImageReader.read(url: url)
            DispatchQueue.main.async {
                guard imageReadGeneration == generation else { return }
                isReadingImage = false
                switch result {
                case .account(let imported):
                    fill(from: imported)
                case .parseError(let failure):
                    error = failure
                    notice = nil
                case .noCodeFound:
                    error = nil
                    notice = strings.scanImageNoCode
                case .unreadableImage:
                    error = nil
                    notice = strings.scanImageUnreadable
                }
            }
        }
    }

    private func applyDraftShortcut(_ candidate: GlobalShortcut) {
        pendingTakeOver = nil
        if let conflict = hotkeyService.conflictMessage(for: candidate, excluding: nil) {
            shortcutError = conflict
            return
        }
        switch hotkeyService.takeOverDecision(for: candidate, accountID: nil, currentShortcut: shortcut) {
        case .offer:
            pendingTakeOver = candidate
            shortcutError = nil
        case .save:
            shortcut = candidate
            tookOverSystemShortcut = false
            shortcutError = nil
        }
    }

    private func clearDraftShortcut() {
        shortcut = nil
        tookOverSystemShortcut = false
        pendingTakeOver = nil
        shortcutError = nil
    }

    private func save() {
        switch service.add(name: name, issuer: issuer, secretText: secretText,
                           algorithm: algorithm, digits: digits, period: period,
                           shortcut: shortcut) {
        case .success(let added):
            hotkeyService.applySystemTakeOverIfNeeded(shortcut, for: added.id,
                                                      takeOver: tookOverSystemShortcut)
            dismiss()
        case .failure(let failure):
            error = failure
            notice = nil
        }
    }
}

/// Renaming changes the row's label only. The secret, algorithm and period
/// stay as saved, so a typo cannot silently invalidate working codes.
struct TOTPRenameSheet: View {
    let account: TOTPAccount
    @ObservedObject var service: TOTPAuthenticatorService
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var issuer: String

    private var strings: TOTPAuthenticatorStrings { FeatureStrings.totpAuthenticator(l10n.language) }

    init(account: TOTPAccount, service: TOTPAuthenticatorService) {
        self.account = account
        self.service = service
        _name = State(initialValue: account.name)
        _issuer = State(initialValue: account.issuer)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(strings.rename).font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    Text(strings.nameLabel)
                        .foregroundStyle(.secondary)
                    TextField(strings.namePlaceholder, text: $name)
                        .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    Text(strings.issuerLabel)
                        .foregroundStyle(.secondary)
                    TextField(strings.issuerPlaceholder, text: $issuer)
                        .textFieldStyle(.roundedBorder)
                }
            }
            HStack {
                Spacer()
                Button(strings.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(strings.save) {
                    if service.rename(account.id, name: name, issuer: issuer) {
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          && issuer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}

extension TOTPError {
    func message(_ strings: TOTPAuthenticatorStrings) -> String {
        switch self {
        case .notOTPAuth: return strings.errorNotOTPAuth
        case .unsupportedType: return strings.errorUnsupportedType
        case .missingSecret: return strings.errorMissingSecret
        case .invalidSecret: return strings.errorInvalidSecret
        case .invalidDigits: return strings.errorInvalidDigits
        case .invalidPeriod: return strings.errorInvalidPeriod
        case .invalidAlgorithm: return strings.errorInvalidAlgorithm
        case .invalidLabel: return strings.errorInvalidLabel
        case .malformed: return strings.errorMalformed
        case .storageFailed: return strings.errorStorage
        case .invalidName: return strings.errorInvalidName
        }
    }
}
