// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import CoreGraphics
import ScreenCaptureKit

/// Scans live menu bar status items (with optional ScreenCaptureKit icon
/// previews) and rearranges them to match a persisted layout using WindowServer
/// Command-drag events.
@MainActor
final class MenuBarOrganizerLayoutApplier {
    typealias Items = MenuBarOrganizerFloatingItems
    typealias Planner = MenuBarOrganizerLayoutPlanner

    struct LiveCapture {
        let classified: [Planner.ClassifiedItem]
        let snapshot: MenuBarOrganizerSavedLayout
        let previews: [String: MenuBarOrganizerItemPreview]
        let backdrop: MenuBarOrganizerBackdrop?
        let glyphLuminance: Double?
    }

    struct Anchors: Equatable, Sendable {
        let displayID: CGDirectDisplayID
        let hiddenDivider: CGWindowID
        let control: CGWindowID
        let alwaysHiddenDivider: CGWindowID
        let menuBar: CGRect
        let ownerPID: pid_t
        let scale: CGFloat
        let hasUniqueMenuBarRow: Bool
    }

    enum ApplyOutcome: Equatable {
        case applied
        case missingPermission
        case layoutUnavailable
        case partial
        case cancelled
    }

    private let dragCoordinator: MenuBarOrganizerDragCoordinator

    init(dragCoordinator: MenuBarOrganizerDragCoordinator? = nil) {
        self.dragCoordinator = dragCoordinator ?? .shared
    }

    static var canMoveItems: Bool {
        AXIsProcessTrusted() && CGPreflightPostEventAccess()
    }

    func flushPendingMouseUp() {
        dragCoordinator.flushPendingMouseUp()
    }

    static func bundleIDMap(for windows: [Items.Window]) -> [pid_t: String] {
        var map: [pid_t: String] = [:]
        for pid in Set(windows.map(\.pid)) where pid > 0 {
            if let bundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier, !bundle.isEmpty {
                map[pid] = bundle
            }
        }
        return map
    }

    static func appIcon(bundleID: String, pid: pid_t?) -> NSImage? {
        if let pid, let app = NSRunningApplication(processIdentifier: pid), let icon = app.icon {
            return icon
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return nil
    }

    static func captureLive(anchors: Anchors, captureWindowImages: Bool) async -> LiveCapture? {
        guard let windows = Items.windows(),
              Planner.hasValidDividers(in: windows, ownerPID: anchors.ownerPID,
                                       hiddenDivider: anchors.hiddenDivider,
                                       control: anchors.control,
                                       alwaysHiddenDivider: anchors.alwaysHiddenDivider,
                                       menuBar: anchors.menuBar) else { return nil }
        // On side-by-side displays sharing the same Quartz top band, offscreen
        // hidden items cannot be unambiguously attributed while collapsed.
        if !anchors.hasUniqueMenuBarRow,
           let hidden = windows.first(where: { $0.id == anchors.hiddenDivider && $0.pid == anchors.ownerPID }),
           hidden.frame.width >= anchors.menuBar.width {
            return nil
        }
        let bundles = bundleIDMap(for: windows)
        let classified = Planner.classify(windows: windows, bundleIDs: bundles, ownerPID: anchors.ownerPID,
                                          hiddenDivider: anchors.hiddenDivider,
                                          control: anchors.control,
                                          alwaysHiddenDivider: anchors.alwaysHiddenDivider,
                                          menuBar: anchors.menuBar,
                                          allowOffscreenLeft: anchors.hasUniqueMenuBarRow)

        var previews: [String: MenuBarOrganizerItemPreview] = [:]
        var capturedByWindow: [CGWindowID: MenuBarOrganizerItemPreview] = [:]
        var backdrop: MenuBarOrganizerBackdrop?
        var glyphLuminance: Double?
        if captureWindowImages, CGPreflightScreenCaptureAccess(), !classified.isEmpty {
            let scale = max(1, anchors.scale)
            let targets = classified.map(\.window)
            let displayID = anchors.displayID
            let barHeight = anchors.menuBar.height
            let captured = await Task.detached(priority: .userInitiated) {
                await Self.captureWindowPreviews(targets, displayID: displayID,
                                                 menuBarHeight: barHeight, scale: scale)
            }.value
            capturedByWindow = captured.previews
            backdrop = captured.backdrop
            glyphLuminance = captured.glyphLuminance
        }

        for entry in classified {
            if let shot = capturedByWindow[entry.window.id] {
                previews[entry.saved.id] = shot
            } else if let fallback = appIcon(bundleID: entry.saved.identity.bundleID, pid: entry.window.pid) {
                previews[entry.saved.id] = MenuBarOrganizerItemPreview(
                    image: fallback,
                    isMenuBarCapture: false,
                    naturalSize: CGSize(width: 22, height: 22)
                )
            }
        }
        return LiveCapture(classified: classified, snapshot: Planner.snapshot(from: classified),
                           previews: previews, backdrop: backdrop, glyphLuminance: glyphLuminance)
    }

    private struct PreviewCaptureBundle: @unchecked Sendable {
        let previews: [CGWindowID: MenuBarOrganizerItemPreview]
        let backdrop: MenuBarOrganizerBackdrop?
        let glyphLuminance: Double?
    }

    private static func captureWindowPreviews(_ targets: [Items.Window],
                                              displayID: CGDirectDisplayID,
                                              menuBarHeight: CGFloat,
                                              scale: CGFloat) async -> PreviewCaptureBundle {
        guard let shareable = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false),
              !Task.isCancelled else {
            return PreviewCaptureBundle(previews: [:], backdrop: nil, glyphLuminance: nil)
        }
        let byID = Dictionary(shareable.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        var images: [CGWindowID: MenuBarOrganizerItemPreview] = [:]
        var capturedCGImages: [CGImage] = []
        for candidate in targets.prefix(48) {
            guard !Task.isCancelled else { break }
            guard let scWindow = byID[candidate.id],
                  scWindow.owningApplication?.processID == candidate.pid else { continue }
            let config = SCStreamConfiguration()
            config.width = max(1, Int(ceil(candidate.frame.width * scale)))
            config.height = max(1, Int(ceil(candidate.frame.height * scale)))
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            let filter = SCContentFilter(desktopIndependentWindow: scWindow)
            if let cgImage = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config),
               MenuBarOrganizerBackdrop.hasVisiblePixels(cgImage) {
                capturedCGImages.append(cgImage)
                let nsImage = NSImage(cgImage: cgImage, size: candidate.frame.size)
                images[candidate.id] = MenuBarOrganizerItemPreview(
                    image: nsImage,
                    isMenuBarCapture: true,
                    naturalSize: candidate.frame.size
                )
            }
        }
        let glyphLuminance = MenuBarOrganizerBackdrop.averageGlyphLuminance(of: capturedCGImages)
        let backdrop = await captureMenuBarBackdrop(shareable: shareable, displayID: displayID,
                                                    menuBarHeight: menuBarHeight)
        return PreviewCaptureBundle(previews: images, backdrop: backdrop, glyphLuminance: glyphLuminance)
    }

    /// Samples the display's real menu bar color following Ice's 3-tier strategy:
    /// 1. The WindowServer `Menubar` window on the display (right quarter).
    /// 2. The Dock `Wallpaper` window on the display (top-right strip).
    /// 3. Display composite fallback excluding status/menu overlays.
    private static func captureMenuBarBackdrop(shareable: SCShareableContent,
                                               displayID: CGDirectDisplayID,
                                               menuBarHeight: CGFloat) async -> MenuBarOrganizerBackdrop? {
        guard !Task.isCancelled else { return nil }
        let displayBounds = CGDisplayBounds(displayID)
        let containment = displayBounds.insetBy(dx: -2, dy: -2)
        let mainMenuLayer = Int(CGWindowLevelForKey(.mainMenuWindow))

        // Tier 1: WindowServer Menubar window (exact native menu bar surface).
        if let menuBarWindow = shareable.windows.first(where: { win in
            win.isOnScreen
                && win.windowLayer == mainMenuLayer
                && win.title == "Menubar"
                && win.frame.width >= 100 && win.frame.height >= 4
                && containment.contains(win.frame)
        }) {
            let w = menuBarWindow.frame.width
            let h = menuBarWindow.frame.height
            let rect = CGRect(x: (w * 0.75).rounded(.down), y: 0,
                              width: max(16, (w * 0.25).rounded(.down)),
                              height: min(4, h))
            if let sampled = await sampleWindowStrip(menuBarWindow, localRect: rect, source: .menuBarWindow) {
                return sampled
            }
        }

        // Tier 2: Dock Wallpaper window (top-right strip).
        if let wallpaperWindow = shareable.windows.first(where: { win in
            win.owningApplication?.bundleIdentifier == "com.apple.dock"
                && win.title?.hasPrefix("Wallpaper") == true
                && win.frame.width >= 100 && win.frame.height >= 4
                && containment.contains(win.frame)
        }) {
            let w = wallpaperWindow.frame.width
            let h = wallpaperWindow.frame.height
            let rect = CGRect(x: (w * 0.50).rounded(.down), y: 0,
                              width: max(16, (w * 0.50).rounded(.down)),
                              height: min(4, h))
            if let sampled = await sampleWindowStrip(wallpaperWindow, localRect: rect, source: .desktopWallpaper) {
                return sampled
            }
        }

        // Tier 3: Display composite fallback excluding status/menu windows.
        // Never fall back to another display when `displayID` is absent.
        guard let display = shareable.displays.first(where: { $0.displayID == displayID }) else {
            return nil
        }
        let excluded = shareable.windows.filter { $0.windowLayer >= mainMenuLayer }
        let displayWidth = CGFloat(display.width)
        let displayHeight = CGFloat(display.height)
        guard displayWidth >= 100, displayHeight >= 24 else { return nil }
        let stripHeight = min(max(20, menuBarHeight), displayHeight)
        let sampleRect = CGRect(
            x: (displayWidth * 0.62).rounded(.down),
            y: 0,
            width: max(40, (displayWidth * 0.34).rounded(.down)),
            height: stripHeight
        )
        let config = SCStreamConfiguration()
        config.sourceRect = sampleRect
        config.width = 32
        config.height = 4
        config.showsCursor = false
        config.colorSpaceName = CGColorSpace.sRGB
        let filter = SCContentFilter(display: display, excludingWindows: excluded)
        guard let cgImage = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) else {
            return nil
        }
        return MenuBarOrganizerBackdrop.averageColor(from: cgImage, source: .displayComposite)
    }

    private static func sampleWindowStrip(_ window: SCWindow,
                                          localRect: CGRect,
                                          source: MenuBarOrganizerBackdrop.Source) async -> MenuBarOrganizerBackdrop? {
        guard !Task.isCancelled else { return nil }
        let config = SCStreamConfiguration()
        config.sourceRect = localRect
        config.width = 32
        config.height = 4
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.colorSpaceName = CGColorSpace.sRGB
        let filter = SCContentFilter(desktopIndependentWindow: window)
        guard let cgImage = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) else {
            return nil
        }
        return MenuBarOrganizerBackdrop.averageColor(from: cgImage, source: source)
    }

    /// Rearranges live menu bar items to match `desired` across the three
    /// organizer sections. Caller must ensure the organizer is expanded (`.all`)
    /// so all dividers are compact and on-screen.
    func apply(desired: MenuBarOrganizerSavedLayout,
               anchors: Anchors,
               isInteractive: () -> Bool = { true }) async -> ApplyOutcome {
        guard !desired.isEmpty else { return .applied }
        guard Self.canMoveItems else { return .missingPermission }
        var initialWindows: [Items.Window]?
        for attempt in 0..<3 {
            guard !Task.isCancelled else { return .cancelled }
            guard isInteractive(), let windows = Items.windows() else {
                AppLog.warning(.menuBarLayout, "organizer_apply_unavailable stage=initial reason=windows_or_interactive")
                return .layoutUnavailable
            }
            if Planner.hasValidDividers(in: windows, ownerPID: anchors.ownerPID,
                                        hiddenDivider: anchors.hiddenDivider,
                                        control: anchors.control,
                                        alwaysHiddenDivider: anchors.alwaysHiddenDivider,
                                        menuBar: anchors.menuBar) {
                initialWindows = windows
                break
            }
            guard attempt < 2 else {
                AppLog.warning(.menuBarLayout,
                               "organizer_apply_unavailable stage=initial reason=invalid_dividers anchors=hidden:\(anchors.hiddenDivider),control:\(anchors.control),always:\(anchors.alwaysHiddenDivider) menuBar=\(Int(anchors.menuBar.minX)),\(Int(anchors.menuBar.minY)) \(Int(anchors.menuBar.width))x\(Int(anchors.menuBar.height)) owned=\(Self.ownedWindowSummary(windows, ownerPID: anchors.ownerPID))")
                return .layoutUnavailable
            }
            // A divider window can still be settling after an expand, screen
            // wake, or external menu bar manager rearrangement. Retry briefly
            // before declaring the anchor geometry unusable.
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard let initialWindows else { return .layoutUnavailable }

        let bundles = Self.bundleIDMap(for: initialWindows)
        let classified = Planner.classify(windows: initialWindows, bundleIDs: bundles, ownerPID: anchors.ownerPID,
                                          hiddenDivider: anchors.hiddenDivider,
                                          control: anchors.control,
                                          alwaysHiddenDivider: anchors.alwaysHiddenDivider,
                                          menuBar: anchors.menuBar,
                                          allowOffscreenLeft: anchors.hasUniqueMenuBarRow)
        guard !classified.isEmpty else { return .applied }

        let matchResult = Planner.matchLiveWindowsDetailed(desired: desired, classified: classified)
        let matchedBySection = matchResult.matchedBySection
        let targetSectionByID: [CGWindowID: MenuBarOrganizerSection] = {
            var map: [CGWindowID: MenuBarOrganizerSection] = [:]
            for (section, list) in matchedBySection {
                for window in list { map[window.id] = section }
            }
            return map
        }()

        var hadFailure = matchResult.ambiguousCount > 0
        if matchResult.ambiguousCount > 0 {
            AppLog.notice(.menuBarLayout,
                          "Skipped \(matchResult.ambiguousCount) ambiguous menu bar item(s) during layout apply")
        }

        // Process sections right-to-left: visible -> hidden -> alwaysHidden.
        // Build each section from its rightmost item back toward the left.
        let sectionOrder: [MenuBarOrganizerSection] = [.visible, .hidden, .alwaysHidden]
        for section in sectionOrder {
            guard !Task.isCancelled else { return .cancelled }
            guard Self.canMoveItems else { return .missingPermission }
            guard isInteractive() else { return .cancelled }
            let sectionTargets = matchedBySection[section] ?? []
            guard !sectionTargets.isEmpty else { continue }

            var currentOrderAnchor: Items.Window?
            let movingAwayIDs = Set(targetSectionByID.compactMap { id, dest in dest != section ? id : nil })
            let requireAdjacent = section != .visible

            for target in sectionTargets.reversed() {
                guard !Task.isCancelled else { return .cancelled }
                guard Self.canMoveItems else { return .missingPermission }
                guard isInteractive() else { return .cancelled }
                guard await waitForMouseRelease(isInteractive: isInteractive) else { return .cancelled }

                var moved = false
                var placedWindow: Items.Window?
                var lastFailureReason = "unknown"
                var lastItemFrame: CGRect?
                var lastAnchorFrame: CGRect?
                var lastBounds: ClosedRange<CGFloat>?

                for attempt in 0..<Planner.placementAttemptCount {
                    guard !Task.isCancelled else { return .cancelled }
                    guard Self.canMoveItems else { return .missingPermission }
                    guard isInteractive() else { return .cancelled }

                    // Re-read fresh window frames on every attempt so retries
                    // never drag against stale anchor or target coordinates.
                    guard let live = Items.windows(),
                          let currentItem = live.first(where: { target.identifies($0) }),
                          let liveHidden = live.first(where: { $0.id == anchors.hiddenDivider && $0.pid == anchors.ownerPID }),
                          let liveControl = live.first(where: { $0.id == anchors.control && $0.pid == anchors.ownerPID }),
                          let liveAlways = live.first(where: { $0.id == anchors.alwaysHiddenDivider && $0.pid == anchors.ownerPID }) else {
                        lastFailureReason = "missing_live_window"
                        break
                    }
                    let neighbor = currentOrderAnchor.flatMap { savedAnchor in
                        live.first(where: { savedAnchor.identifies($0) })
                    }
                    let divider = section == .alwaysHidden ? liveAlways : liveHidden
                    let orderAnchor = neighbor ?? (section == .visible ? nil : divider)
                    let bounds = Self.sectionBounds(for: section, hidden: liveHidden, always: liveAlways)
                    let dragAnchor = orderAnchor ?? (section == .visible ? liveControl : liveHidden)
                    lastItemFrame = currentItem.frame
                    lastAnchorFrame = dragAnchor.frame
                    lastBounds = bounds

                    if Planner.isAlreadyPlaced(currentItem, leftOf: orderAnchor, in: live,
                                               sectionBounds: bounds, movingAwayIDs: movingAwayIDs,
                                               requireAdjacent: requireAdjacent) {
                        moved = true
                        placedWindow = currentItem
                        break
                    }

                    // The first visible item goes to the right of the compact
                    // toggle. Every subsequent item goes before its ordered neighbor.
                    let holdMs = Planner.placementHoldDurationMs(attempt: attempt)
                    guard await dragCoordinator.drag(currentItem,
                                                     relativeTo: dragAnchor,
                                                     side: orderAnchor == nil ? .after : .before,
                                                     holdDuration: .milliseconds(holdMs),
                                                     canProceed: isInteractive) else {
                        if !Self.canMoveItems { return .missingPermission }
                        if Task.isCancelled || !isInteractive() { return .cancelled }
                        lastFailureReason = "drag_rejected"
                        break
                    }
                    if let confirmed = await waitForPlacement(item: currentItem,
                                                              orderAnchor: orderAnchor,
                                                              section: section, anchors: anchors,
                                                              movingAwayIDs: movingAwayIDs,
                                                              requireAdjacent: requireAdjacent) {
                        moved = true
                        placedWindow = confirmed
                        break
                    }
                    lastFailureReason = "placement_unconfirmed"
                    if attempt + 1 < Planner.placementAttemptCount {
                        try? await Task.sleep(for: .milliseconds(80))
                    }
                }
                if moved, let placedWindow {
                    currentOrderAnchor = placedWindow
                } else {
                    AppLog.notice(
                        .menuBarLayout,
                        Planner.describePlacementFailure(
                            owner: target.owner,
                            section: section,
                            reason: lastFailureReason,
                            itemFrame: lastItemFrame,
                            anchorFrame: lastAnchorFrame,
                            bounds: lastBounds
                        )
                    )
                    hadFailure = true
                }
            }
        }

        // Post-apply whole-bar verification: ensure dividers remain intact and
        // earlier sections were not disturbed by subsequent drags.
        guard !Task.isCancelled else { return .cancelled }
        var verifiedWindows: [Items.Window]?
        for attempt in 0..<3 {
            guard !Task.isCancelled else { return .cancelled }
            guard let windows = Items.windows() else {
                AppLog.warning(.menuBarLayout, "organizer_apply_unavailable stage=post reason=no_windows")
                return .layoutUnavailable
            }
            if Planner.hasValidDividers(in: windows, ownerPID: anchors.ownerPID,
                                        hiddenDivider: anchors.hiddenDivider,
                                        control: anchors.control,
                                        alwaysHiddenDivider: anchors.alwaysHiddenDivider,
                                        menuBar: anchors.menuBar) {
                verifiedWindows = windows
                break
            }
            guard attempt < 2 else {
                AppLog.warning(.menuBarLayout,
                               "organizer_apply_unavailable stage=post reason=invalid_dividers owned=\(Self.ownedWindowSummary(windows, ownerPID: anchors.ownerPID))")
                return .layoutUnavailable
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard let verifiedWindows else { return .layoutUnavailable }
        if !hadFailure && !Planner.verifySectionPlacement(expectedBySection: matchedBySection,
                                                          in: verifiedWindows,
                                                          ownerPID: anchors.ownerPID,
                                                          hiddenDivider: anchors.hiddenDivider,
                                                          control: anchors.control,
                                                          alwaysHiddenDivider: anchors.alwaysHiddenDivider,
                                                          menuBar: anchors.menuBar) {
            AppLog.notice(.menuBarLayout, "Post-apply menu bar layout verification detected section or order mismatch")
            hadFailure = true
        }
        return hadFailure ? .partial : .applied
    }

    private static func ownedWindowSummary(_ windows: [Items.Window], ownerPID: pid_t) -> String {
        windows.compactMap { window -> String? in
            guard window.pid == ownerPID else { return nil }
            return "\(window.id):\(Int(window.frame.minX)),\(Int(window.frame.minY)) \(Int(window.frame.width))x\(Int(window.frame.height)) on=\(window.onScreen)"
        }.joined(separator: ";")
    }

    private static func sectionBounds(for section: MenuBarOrganizerSection,
                                      hidden: Items.Window,
                                      always: Items.Window) -> ClosedRange<CGFloat> {
        switch section {
        case .visible:
            // The visible side begins at the spacer's right edge. Normally
            // that abuts the compact toggle; when AppKit interleaves another
            // app's icon between them, that icon is still on the visible side.
            return hidden.frame.maxX...CGFloat.greatestFiniteMagnitude
        case .hidden:
            return always.frame.maxX...max(always.frame.maxX, hidden.frame.minX)
        case .alwaysHidden:
            return -CGFloat.greatestFiniteMagnitude...always.frame.minX
        }
    }

    private func waitForMouseRelease(isInteractive: () -> Bool) async -> Bool {
        for _ in 0..<40 {
            if Task.isCancelled || !isInteractive() { return false }
            if NSEvent.pressedMouseButtons == 0 { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return !Task.isCancelled && isInteractive() && NSEvent.pressedMouseButtons == 0
    }

    private func waitForPlacement(item: Items.Window, orderAnchor: Items.Window?,
                                  section: MenuBarOrganizerSection, anchors: Anchors,
                                  movingAwayIDs: Set<CGWindowID>, requireAdjacent: Bool) async -> Items.Window? {
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(45))
            if Task.isCancelled { return nil }
            guard let live = Items.windows(),
                  let currentItem = live.first(where: { item.identifies($0) }),
                  let liveHidden = live.first(where: { $0.id == anchors.hiddenDivider && $0.pid == anchors.ownerPID }),
                  let liveAlways = live.first(where: { $0.id == anchors.alwaysHiddenDivider && $0.pid == anchors.ownerPID }) else {
                continue
            }
            let anchor = orderAnchor.flatMap { previous in live.first(where: { previous.identifies($0) }) }
            if orderAnchor != nil && anchor == nil { continue }
            let bounds = Self.sectionBounds(for: section, hidden: liveHidden, always: liveAlways)
            if Planner.isAlreadyPlaced(currentItem, leftOf: anchor, in: live,
                                       sectionBounds: bounds, movingAwayIDs: movingAwayIDs,
                                       requireAdjacent: requireAdjacent) {
                return currentItem
            }
        }
        return nil
    }
}
