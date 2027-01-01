// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Quick switching from the menu panel: toggle any profile switch and it
/// writes `/etc/hosts` immediately without an extra Apply button.
struct PanelHostsProfilesView: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = HostsProfilesService.shared
    @Environment(\.notchPresentation) private var inNotch

    var onClose: () -> Void

    private var strings: HostsProfilesStrings { FeatureStrings.hostsProfiles(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            status
            profiles
            if let failure = service.lastFailure, let text = failureText(failure) {
                Label(text, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .panelCard()
            }
        }
        .onAppear {
            PanelInteractionState.shared.viewKeepsPopoverOpen = true
            service.load()
            service.refresh()
        }
        .onDisappear { PanelInteractionState.shared.viewKeepsPopoverOpen = false }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Label(strings.title, systemImage: "network.badge.shield.half.filled")
                .font(.system(size: 12, weight: .semibold))
            Spacer()
            Button {
                SettingsRouter.shared.request(.hostsProfiles)
                appDelegate()?.openSettingsWindow()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .help(l10n.s.menuSettings)
            .accessibilityLabel(l10n.s.menuSettings)
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help(l10n.s.menuClose)
            .accessibilityLabel(l10n.s.menuClose)
        }
    }

    private var status: some View {
        HStack(spacing: 6) {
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
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard()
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

    @ViewBuilder
    private var profiles: some View {
        if service.profiles.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "network").foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strings.emptyProfiles)
                            .font(.system(size: 11, weight: .medium))
                        Text(strings.emptyProfilesHint)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
                Button(strings.addProfile) {
                    SettingsRouter.shared.request(.hostsProfiles)
                    appDelegate()?.openSettingsWindow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .panelCard()
        } else {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(service.profiles) { profile in
                    HStack(spacing: 7) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(profile.isEnabled ? Color.accentColor : .secondary)
                            .frame(width: 14)
                        Text(profile.name.isEmpty ? strings.newProfileName : profile.name)
                            .font(.system(size: 11.5, weight: profile.isEnabled ? .medium : .regular))
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Toggle("", isOn: Binding(
                            get: { profile.isEnabled },
                            set: { service.setEnabled(profile.id, $0) }))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .disabled(service.isWorking)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelCard()
        }
    }

    private func failureText(_ failure: HostsProfilesFailure) -> String? {
        switch failure {
        case .invalid(let issues):
            guard let issue = issues.first else { return nil }
            return message(for: issue)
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
}
