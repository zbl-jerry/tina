// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Sidebar selection for the SwitchHosts-style split view: a permanent
/// read-only System Hosts entry at the top, followed by user profiles.
private enum HostsSidebarSelection: Hashable {
    case system
    case profile(UUID)
}

private struct HostsProfileDraft: Equatable {
    var name: String
    var content: String
}

/// The full hosts page: a pinned read-only System Hosts entry and switchable
/// user profiles on the left, and a syntax-highlighted code editor with line
/// numbers on the right. Toggling a switch takes effect immediately; saving an
/// enabled profile applies immediately, while saving a disabled profile only
/// updates local storage.
struct HostsProfilesSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = HostsProfilesService.shared
    @State private var selection: HostsSidebarSelection = .system
    @State private var drafts: [UUID: HostsProfileDraft] = [:]
    @State private var pendingDelete: HostsProfile?
    @State private var pendingUnsavedToggle: (profile: HostsProfile, enabled: Bool)?
    @State private var wrapsLines = true
    @State private var copiedSystemHosts = false
    @State private var recentlySavedProfileID: UUID?
    @State private var editorController = HostsEditorController()

    private var strings: HostsProfilesStrings { FeatureStrings.hostsProfiles(l10n.language) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                profileColumn
                    .frame(width: 220)
                Divider()
                editorColumn
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            service.load()
            service.refresh()
        }
        .onChange(of: service.profiles.map(\.id)) { _, ids in
            let validIDs = Set(ids)
            drafts = drafts.filter { validIDs.contains($0.key) }
            if case .profile(let id) = selection, !validIDs.contains(id) {
                selection = .system
            }
        }
        .alert(strings.deleteConfirmTitle,
               isPresented: Binding(get: { pendingDelete != nil },
                                    set: { if !$0 { pendingDelete = nil } })) {
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingDelete = nil }
            Button(strings.delete, role: .destructive) {
                if let pendingDelete {
                    let id = pendingDelete.id
                    service.delete(id) { ok in
                        if ok { drafts.removeValue(forKey: id) }
                    }
                }
                pendingDelete = nil
            }
        } message: {
            Text(strings.deleteConfirmMessage)
        }
        .confirmationDialog(
            strings.unsaved,
            isPresented: Binding(get: { pendingUnsavedToggle != nil },
                                 set: { if !$0 { pendingUnsavedToggle = nil } }),
            titleVisibility: .visible
        ) {
            Button(strings.save + " & " + strings.apply) {
                if let pending = pendingUnsavedToggle {
                    let draft = drafts[pending.profile.id]
                    service.setEnabled(pending.profile.id,
                                       pending.enabled,
                                       pendingName: draft?.name,
                                       pendingContent: draft?.content) { ok in
                        if ok {
                            drafts.removeValue(forKey: pending.profile.id)
                        }
                    }
                }
                pendingUnsavedToggle = nil
            }
            Button(strings.apply) {
                if let pending = pendingUnsavedToggle {
                    service.setEnabled(pending.profile.id, pending.enabled)
                }
                pendingUnsavedToggle = nil
            }
            Button(l10n.s.uninstallerCancel, role: .cancel) { pendingUnsavedToggle = nil }
        } message: {
            if let pending = pendingUnsavedToggle {
                Text(effectiveName(for: pending.profile))
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "network.badge.shield.half.filled")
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
            statusBadge
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var statusBadge: some View {
        HStack(spacing: 5) {
            if service.isWorking {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
            }
            Text(service.isWorking ? strings.saving : statusText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private var statusColor: Color {
        switch service.state {
        case .applied: return .green
        case .outdated, .notApplied: return .orange
        case .empty, .unknown: return .secondary
        }
    }

    private var statusText: String {
        switch service.state {
        case .applied(let count): return String(format: strings.statusApplied, count)
        case .outdated(let count): return String(format: strings.statusOutdated, count)
        case .notApplied: return strings.statusNotApplied
        case .empty: return strings.statusEmpty
        case .unknown: return strings.statusUnknown
        }
    }

    // MARK: - Sidebar

    private var profileColumn: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 3) {
                    systemHostsRow

                    Divider()
                        .padding(.vertical, 4)
                        .padding(.horizontal, 6)

                    if service.profiles.isEmpty {
                        VStack(spacing: 6) {
                            Text(strings.emptyProfiles)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(strings.emptyProfilesHint)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .multilineTextAlignment(.center)
                            Button(strings.addProfile) {
                                let id = service.addProfile()
                                selection = .profile(id)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .padding(.top, 2)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 16)
                    } else {
                        ForEach(service.profiles) { profile in
                            profileRow(profile)
                                .contextMenu {
                                    Button(strings.duplicate) {
                                        if let copy = service.duplicate(profile.id) {
                                            selection = .profile(copy)
                                        }
                                    }
                                    Button(strings.moveUp) { service.move(profile.id, by: -1) }
                                        .disabled(!canMove(profile.id, by: -1))
                                    Button(strings.moveDown) { service.move(profile.id, by: 1) }
                                        .disabled(!canMove(profile.id, by: 1))
                                    Divider()
                                    Button(strings.delete, role: .destructive) { pendingDelete = profile }
                                }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))

            Divider()
            sidebarToolbar
        }
    }

    private var systemHostsRow: some View {
        let isSelected = (selection == .system)
        return Button {
            selection = .system
            service.refresh()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .frame(width: 16)
                Text(strings.systemHosts)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(strings.readOnly)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Color.primary.opacity(0.06), in: Capsule())
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .background(sidebarRowBackground(isSelected: isSelected))
        }
        .buttonStyle(.plain)
    }

    private func profileRow(_ profile: HostsProfile) -> some View {
        let isSelected = (selection == .profile(profile.id))
        let displayName = effectiveName(for: profile)
        let dirty = isDirty(profile)
        let hasIssues = !issues(for: profile).isEmpty
        return HStack(spacing: 7) {
            Button {
                selection = .profile(profile.id)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(
                            hasIssues
                                ? Color.orange
                                : (profile.isEnabled || isSelected ? Color.accentColor : .secondary)
                        )
                        .frame(width: 16)
                    Text(displayName.isEmpty ? strings.newProfileName : displayName)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? Color.accentColor : .primary)
                        .lineLimit(1)
                    if dirty {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 5, height: 5)
                            .help(strings.unsaved)
                    }
                    if hasIssues {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.orange)
                    }
                    Spacer(minLength: 2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Toggle(displayName.isEmpty ? strings.newProfileName : displayName, isOn: Binding(
                get: { profile.isEnabled },
                set: { newValue in
                    if isDirty(profile) {
                        pendingUnsavedToggle = (profile, newValue)
                        return
                    }
                    service.setEnabled(profile.id, newValue)
                }))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
            .disabled(service.isWorking)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(sidebarRowBackground(isSelected: isSelected))
    }

    @ViewBuilder
    private func sidebarRowBackground(isSelected: Bool) -> some View {
        if isSelected {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.accentColor.opacity(0.14))
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: 3)
                    .padding(.vertical, 4)
            }
        } else {
            Color.clear
        }
    }

    private var sidebarToolbar: some View {
        HStack(spacing: 2) {
            iconButton("plus", help: strings.addProfile) {
                let id = service.addProfile()
                selection = .profile(id)
            }
            iconButton("doc.on.doc", help: strings.duplicate) {
                if let profile = selectedProfile, let copy = service.duplicate(profile.id) {
                    selection = .profile(copy)
                }
            }
            .disabled(selectedProfile == nil || service.isWorking)
            iconButton("trash", help: strings.delete) {
                if let profile = selectedProfile { pendingDelete = profile }
            }
            .disabled(selectedProfile == nil || service.isWorking)
            Spacer()
            iconButton("chevron.up", help: strings.moveUp) {
                if let profile = selectedProfile { service.move(profile.id, by: -1) }
            }
            .disabled(service.isWorking || (selectedProfile.map { !canMove($0.id, by: -1) } ?? true))
            iconButton("chevron.down", help: strings.moveDown) {
                if let profile = selectedProfile { service.move(profile.id, by: 1) }
            }
            .disabled(service.isWorking || (selectedProfile.map { !canMove($0.id, by: 1) } ?? true))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private func canMove(_ id: UUID, by offset: Int) -> Bool {
        guard let index = service.profiles.firstIndex(where: { $0.id == id }) else { return false }
        return service.profiles.indices.contains(index + offset)
    }

    private var selectedProfile: HostsProfile? {
        guard case .profile(let id) = selection else { return nil }
        return service.profiles.first { $0.id == id }
    }

    // MARK: - Draft helpers

    private func effectiveName(for profile: HostsProfile) -> String {
        drafts[profile.id]?.name ?? profile.name
    }

    private func effectiveContent(for profile: HostsProfile) -> String {
        drafts[profile.id]?.content ?? profile.content
    }

    private func isDirty(_ profile: HostsProfile) -> Bool {
        guard let draft = drafts[profile.id] else { return false }
        return draft.name != profile.name || draft.content != profile.content
    }

    private func updateDraft(for profile: HostsProfile, name: String? = nil, content: String? = nil) {
        let next = HostsProfileDraft(
            name: name ?? effectiveName(for: profile),
            content: content ?? effectiveContent(for: profile)
        )
        if next.name == profile.name && next.content == profile.content {
            drafts.removeValue(forKey: profile.id)
        } else {
            drafts[profile.id] = next
        }
        if recentlySavedProfileID == profile.id {
            recentlySavedProfileID = nil
        }
    }

    private func issues(for profile: HostsProfile) -> [HostsValidationIssue] {
        let candidate = HostsProfile(
            id: profile.id,
            name: effectiveName(for: profile),
            content: effectiveContent(for: profile),
            isEnabled: profile.isEnabled
        )
        return HostsProfilesSupport.validate(candidate)
    }

    private func save(_ profile: HostsProfile) {
        let name = effectiveName(for: profile)
        let content = effectiveContent(for: profile)
        guard isDirty(profile) else { return }
        if profile.isEnabled && !issues(for: profile).isEmpty { return }

        service.saveProfile(profile.id, name: name, content: content) { ok in
            if ok {
                drafts.removeValue(forKey: profile.id)
                recentlySavedProfileID = profile.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    if recentlySavedProfileID == profile.id {
                        recentlySavedProfileID = nil
                    }
                }
            }
        }
    }

    // MARK: - Editor Column

    private var editorColumn: some View {
        VStack(spacing: 0) {
            editorToolbar
            Divider()
            editorSurface
            if let profile = selectedProfile {
                issuesBanner(for: profile)
            }
            failureBanner
            Divider()
            editorStatusBar
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var editorToolbar: some View {
        HStack(spacing: 8) {
            if let profile = selectedProfile {
                let dirty = isDirty(profile)
                let blockedByIssues = profile.isEnabled && !issues(for: profile).isEmpty
                Image(systemName: "doc.text")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(profile.isEnabled ? Color.accentColor : .secondary)
                TextField(strings.namePlaceholder, text: Binding(
                    get: { effectiveName(for: profile) },
                    set: { updateDraft(for: profile, name: $0) }))
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .frame(maxWidth: 220)
                .onSubmit { save(profile) }

                Spacer(minLength: 8)

                toolbarIconButton("number", help: strings.toggleComment, active: false) {
                    editorController.toggleComment()
                }
                toolbarIconButton("magnifyingglass", help: strings.find, active: false) {
                    editorController.openFindBar()
                }
                toolbarIconButton("arrow.turn.down.left", help: strings.wordWrap, active: wrapsLines) {
                    wrapsLines.toggle()
                }

                saveButton(for: profile, dirty: dirty, blockedByIssues: blockedByIssues)
            } else {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                Text(strings.systemHosts)
                    .font(.system(size: 13, weight: .semibold))
                Text(strings.readOnly)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.07), in: Capsule())

                Spacer(minLength: 8)

                toolbarIconButton(copiedSystemHosts ? "checkmark" : "doc.on.doc",
                                  help: copiedSystemHosts ? strings.copied : strings.copyAll,
                                  active: copiedSystemHosts) {
                    copySystemHosts()
                }
                .disabled(service.systemHostsContent == nil)

                toolbarIconButton("arrow.clockwise", help: strings.refresh, active: false) {
                    service.refresh()
                }
                toolbarIconButton("magnifyingglass", help: strings.find, active: false) {
                    editorController.openFindBar()
                }
                .disabled(service.systemHostsContent == nil)
                toolbarIconButton("arrow.turn.down.left", help: strings.wordWrap, active: wrapsLines) {
                    wrapsLines.toggle()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
    }

    @ViewBuilder
    private func saveButton(for profile: HostsProfile, dirty: Bool, blockedByIssues: Bool) -> some View {
        let showSaved = (recentlySavedProfileID == profile.id && !dirty)
        let button = Button {
            save(profile)
        } label: {
            if showSaved {
                Label(strings.saved, systemImage: "checkmark")
                    .font(.system(size: 11, weight: .medium))
            } else {
                Text(strings.save)
                    .font(.system(size: 11, weight: .medium))
            }
        }
        .controlSize(.small)
        .keyboardShortcut("s", modifiers: .command)
        .disabled(!dirty || service.isWorking || blockedByIssues)

        if dirty && !blockedByIssues {
            button.buttonStyle(.borderedProminent)
        } else {
            button.buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private var editorSurface: some View {
        if let profile = selectedProfile {
            let profileIssues = issues(for: profile)
            let errorLines = Set(profileIssues.map(\.lineNumber).filter { $0 > 0 })
            HostsCodeEditor(
                text: Binding(
                    get: { effectiveContent(for: profile) },
                    set: { updateDraft(for: profile, content: $0) }),
                documentID: profile.id.uuidString,
                isReadOnly: false,
                wrapsLines: wrapsLines,
                errorLines: errorLines,
                managedStartBadge: strings.managedStartBadge,
                managedEndBadge: strings.managedEndBadge,
                controller: editorController,
                onSave: { save(profile) }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        } else if service.systemHostsReadFailed {
            VStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 24))
                    .foregroundStyle(.orange)
                Text(strings.failureRead)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button(strings.refresh) {
                    service.refresh()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let content = service.systemHostsContent {
            HostsCodeEditor(
                text: .constant(content),
                documentID: "system-hosts",
                isReadOnly: true,
                wrapsLines: wrapsLines,
                errorLines: [],
                managedStartBadge: strings.managedStartBadge,
                managedEndBadge: strings.managedEndBadge,
                controller: editorController
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        } else {
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(strings.statusUnknown)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func issuesBanner(for profile: HostsProfile) -> some View {
        let profileIssues = issues(for: profile)
        if !profileIssues.isEmpty {
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.orange)
                        Text(strings.issuesHeader)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.orange)
                    }
                    ForEach(Array(profileIssues.prefix(8).enumerated()), id: \.offset) { _, issue in
                        Button {
                            if issue.lineNumber > 0 {
                                editorController.jumpToLine(issue.lineNumber)
                            }
                        } label: {
                            Text(message(for: issue))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                    if profileIssues.count > 8 {
                        Text("+\(profileIssues.count - 8)")
                            .font(.system(size: 10))
                            .foregroundStyle(.orange)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
            }
            .frame(maxHeight: 84)
            .background(Color.orange.opacity(0.08))
        }
    }

    @ViewBuilder
    private var failureBanner: some View {
        if let failure = service.lastFailure, let text = failureText(failure) {
            Divider()
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                Text(text)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                Spacer(minLength: 6)
                Button {
                    service.clearFailure()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.orange.opacity(0.08))
        }
    }

    private var editorStatusBar: some View {
        let activeText: String
        let profileIssues: [HostsValidationIssue]
        let dirty: Bool
        if let profile = selectedProfile {
            activeText = effectiveContent(for: profile)
            profileIssues = issues(for: profile)
            dirty = isDirty(profile)
        } else {
            activeText = service.systemHostsContent ?? ""
            profileIssues = []
            dirty = false
        }
        let stats = HostsProfilesSupport.documentStats(for: activeText)

        return HStack(spacing: 12) {
            Text(String(format: strings.lineCountFormat, stats.lineCount))
            Text(String(format: strings.entryCountFormat, stats.entryCount))
            Text(HostsProfilesSupport.formattedByteCount(stats.byteCount))

            if selectedProfile == nil {
                Text(strings.readOnly)
                    .foregroundStyle(.tertiary)
            } else if !profileIssues.isEmpty {
                HStack(spacing: 3) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.orange)
                    Text(String(format: strings.issueCountFormat, profileIssues.count))
                        .foregroundStyle(.orange)
                }
            } else if dirty {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 6, height: 6)
                    Text(strings.unsaved)
                        .foregroundStyle(Color.accentColor)
                }
            } else {
                HStack(spacing: 3) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.green)
                    Text(strings.validStatus)
                }
            }

            Spacer(minLength: 8)

            if selectedProfile == nil {
                Text("/etc/hosts")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .help(strings.systemHostsHint)
            } else {
                Text(strings.contentHelp)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(.tertiary)
                    .help(strings.contentHelp)
            }
        }
        .font(.system(size: 10.5))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
    }

    // MARK: - Helpers

    private func copySystemHosts() {
        guard let content = service.systemHostsContent else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(content, forType: .string)
        copiedSystemHosts = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            copiedSystemHosts = false
        }
    }

    private func failureText(_ failure: HostsProfilesFailure) -> String? {
        switch failure {
        case .invalid(let issues):
            return issues.first.map(message(for:))
        case .readFailed: return strings.failureRead
        case .unbalanced: return strings.failureUnbalanced
        case .backupFailed: return strings.failureBackup
        case .writeFailed: return strings.failureWrite
        case .busy: return strings.failureBusy
        }
    }

    private func message(for issue: HostsValidationIssue) -> String {
        switch issue.reason {
        case .invalidAddress: return String(format: strings.issueInvalidAddress, issue.lineNumber)
        case .missingHostname: return String(format: strings.issueMissingHostname, issue.lineNumber)
        case .invalidHostname: return String(format: strings.issueInvalidHostname, issue.lineNumber)
        case .controlCharacter: return String(format: strings.issueControlCharacter, issue.lineNumber)
        case .lineTooLong: return String(format: strings.issueLineTooLong, issue.lineNumber)
        case .contentTooLarge: return strings.issueContentTooLarge
        case .reservedMarker: return String(format: strings.issueReservedMarker, issue.lineNumber)
        }
    }

    private func iconButton(_ symbol: String, help: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .frame(width: 22, height: 20)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private func toolbarIconButton(_ symbol: String, help: String, active: Bool,
                                   action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(active ? Color.accentColor : .secondary)
                .frame(width: 24, height: 22)
                .background(active ? Color.accentColor.opacity(0.14) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}
