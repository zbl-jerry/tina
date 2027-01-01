// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Ice-style visual menu bar layout editor: each section renders as a simulated
/// menu bar strip tinted to match the user's real menu bar (with soft-light bar
/// material), backed by AppKit LayoutBar scroll/container/item views for
/// jitter-free live drag reordering across Visible, Hidden, and Always Hidden
/// sections and instant hover tooltips.
struct MenuBarOrganizerLayoutEditor: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var organizer = MenuBarOrganizer.shared
    @ObservedObject private var permissions = Permissions.shared
    @AppStorage(DefaultsKey.menuBarOrganizerControlIcon) private var controlIcon = ""
    @StateObject private var coordinator = MenuBarLayoutBarCoordinator()
    @State private var confirmingReset = false

    private static let stripHeight: CGFloat = 48
    private static let pinnedTinaID = "__tina_pinned_item__"

    private var text: MenuBarOrganizerStrings { MenuBarOrganizerStrings(l10n.language) }

    private var resolvedBackdrop: MenuBarOrganizerBackdrop {
        MenuBarOrganizerBackdrop.resolved(
            captured: organizer.layoutBackdrop,
            glyphLuminance: organizer.layoutGlyphLuminance,
            systemIsDark: colorScheme == .dark
        )
    }

    var body: some View {
        let backdrop = resolvedBackdrop
        VStack(alignment: .leading, spacing: 10) {
            SettingsRow(symbol: "rectangle.split.3x1", title: text.layoutTitle,
                        caption: text.layoutCaption) {
                HStack(spacing: 6) {
                    Button {
                        organizer.syncLayoutFromMenuBar()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help(text.layoutSyncFromBar)
                    .accessibilityLabel(text.layoutSyncFromBar)
                    .disabled(organizer.isRefreshingLayout || organizer.isApplyingLayout)

                    Button(text.layoutApply) {
                        organizer.applySavedLayout(collapseIfHidden: false)
                    }
                    .disabled(organizer.savedLayout.isEmpty || organizer.isApplyingLayout)
                }
            }

            if !permissions.accessibility {
                VStack(alignment: .leading, spacing: 6) {
                    Text(text.layoutNeedsPermission)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    PermissionRow(kind: .accessibility)
                }
                .padding(.leading, settingsRowTextInset)
            }

            if let notice = organizer.layoutNotice {
                Label(noticeMessage(for: notice), systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, settingsRowTextInset)
            }

            VStack(alignment: .leading, spacing: 12) {
                layoutPreview
                sectionStrip(.visible, symbol: "eye", tint: .accentColor,
                             title: text.layoutVisibleSection, emptyText: text.layoutEmptyVisible,
                             backdrop: backdrop)
                sectionStrip(.hidden, symbol: "eye.slash", tint: .orange,
                             title: text.layoutHiddenSection, emptyText: text.layoutEmptyHidden,
                             backdrop: backdrop)
                sectionStrip(.alwaysHidden, symbol: "lock.fill", tint: .secondary,
                             title: text.layoutAlwaysHiddenSection, emptyText: text.layoutEmptyAlwaysHidden,
                             backdrop: backdrop)
            }
            .padding(.leading, settingsRowTextInset)

            HStack(spacing: 10) {
                Button(text.layoutSyncFromBar) {
                    organizer.syncLayoutFromMenuBar()
                }
                .controlSize(.small)
                .disabled(organizer.isRefreshingLayout || organizer.isApplyingLayout)

                if !organizer.savedLayout.isEmpty {
                    Button(text.layoutReset, role: .destructive) {
                        confirmingReset = true
                    }
                    .controlSize(.small)
                    .disabled(organizer.isApplyingLayout)
                    .confirmationDialog(text.layoutReset,
                                        isPresented: $confirmingReset,
                                        titleVisibility: .visible) {
                        Button(text.layoutReset, role: .destructive) {
                            organizer.clearSavedLayout()
                        }
                        Button(l10n.s.uninstallerCancel, role: .cancel) {}
                    }
                }

                Spacer()

                if organizer.isApplyingLayout || organizer.isRefreshingLayout {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .padding(.leading, settingsRowTextInset)
        }
        .onAppear {
            wireCoordinator()
            organizer.refreshLayoutEditor()
        }
        .onDisappear {
            coordinator.hideTooltip()
        }
    }

    private var layoutPreview: some View {
        let collapsed = organizer.mode == .normalHidden
        let symbol = MenuBarOrganizerControlIcon.resolvedSymbolName(for: controlIcon, collapsed: collapsed)
        return HStack(spacing: 8) {
            if organizer.mode == .all {
                Text(text.layoutAlwaysHiddenSection)
                Text("║").accessibilityLabel(text.alwaysHiddenDivider)
            }
            if !collapsed {
                Text(text.layoutHiddenSection)
            }
            Image(systemName: symbol)
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel(text.controlIconTitle)
            Text(text.layoutVisibleSection)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .accessibilityElement(children: .combine)
    }

    private func wireCoordinator() {
        coordinator.onCommitOrder = { visibleIDs, hiddenIDs, alwaysHiddenIDs in
            let rebuilt = organizer.savedLayout.rebuilding(
                visibleIDs: visibleIDs,
                hiddenIDs: hiddenIDs,
                alwaysHiddenIDs: alwaysHiddenIDs
            )
            organizer.commitLayout(rebuilt)
        }
        coordinator.onMoveToSection = { itemID, destination in
            organizer.moveLayoutItem(itemID, to: destination, before: nil)
        }
        coordinator.onShiftItem = { itemID, delta in
            organizer.shiftLayoutItem(itemID, by: delta)
        }
        coordinator.onRemoveOffline = { itemID in
            organizer.removeOfflineLayoutItem(itemID)
        }
    }

    private func sectionStrip(_ section: MenuBarOrganizerSection,
                              symbol: String,
                              tint: Color,
                              title: String,
                              emptyText: String,
                              backdrop: MenuBarOrganizerBackdrop) -> some View {
        let items = organizer.savedLayout.items(in: section)
        let tiles = buildTiles(for: section, items: items)
        let isTargeted = coordinator.targetedSection == section
        let showEmptyLabel = items.isEmpty && section != .visible && !isTargeted
        let barColor = Color(red: backdrop.red, green: backdrop.green, blue: backdrop.blue)
        let foreground: Color = backdrop.isDark ? .white : .black
        let stripShape = RoundedRectangle(cornerRadius: 9, style: .continuous)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text("\(items.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                Spacer()
            }

            MenuBarLayoutBarRepresentable(
                section: section,
                tiles: tiles,
                backdrop: backdrop,
                strings: text,
                coordinator: coordinator
            )
            .frame(height: Self.stripHeight)
            .frame(maxWidth: .infinity)
            .overlay {
                if showEmptyLabel {
                    Text(emptyText)
                        .font(.caption)
                        .foregroundStyle(foreground.opacity(0.58))
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .allowsHitTesting(false)
                }
            }
            .background {
                ZStack {
                    stripShape.fill(barColor)
                    stripShape
                        .fill(Material.bar)
                        .opacity(backdrop.materialOverlayOpacity)
                        .blendMode(.softLight)
                    if isTargeted {
                        stripShape.fill(Color.accentColor.opacity(0.16))
                    }
                }
            }
            .clipShape(stripShape)
            .overlay {
                stripShape.strokeBorder(
                    isTargeted ? Color.accentColor : Color.primary.opacity(backdrop.isDark ? 0.16 : 0.14),
                    lineWidth: isTargeted ? 2 : 1
                )
                .allowsHitTesting(false)
            }
        }
    }

    private func buildTiles(for section: MenuBarOrganizerSection,
                            items: [MenuBarOrganizerSavedItem]) -> [MenuBarLayoutTileDescriptor] {
        var result = items.map { item in
            let isLive = organizer.liveItemIDs.isEmpty || organizer.liveItemIDs.contains(item.id)
            return MenuBarLayoutTileDescriptor(
                id: item.id,
                displayName: item.displayName,
                statusText: isLive ? nil : text.layoutOfflineTag,
                isLive: isLive,
                isPinned: false,
                preview: organizer.itemPreviews[item.id]
            )
        }
        if section == .visible {
            result.append(MenuBarLayoutTileDescriptor(
                id: Self.pinnedTinaID,
                displayName: text.layoutPinnedTina,
                statusText: nil,
                isLive: true,
                isPinned: true,
                preview: nil
            ))
        }
        return result
    }

    private func noticeMessage(for notice: MenuBarOrganizerLayoutNotice) -> String {
        switch notice {
        case .missingPermission: return text.layoutNeedsPermission
        case .layoutUnavailable: return text.layoutUnavailableNotice
        case .partialApply: return text.layoutPartialNotice
        }
    }
}
