// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import ScreenCaptureKit

struct MenuBarOrganizerFloatingItems {
    struct Window: Equatable, Sendable {
        let id: CGWindowID
        let pid: pid_t
        let name: String
        let owner: String
        let frame: CGRect
        let onScreen: Bool

        func identifies(_ other: Self) -> Bool {
            id == other.id && pid == other.pid && name == other.name && owner == other.owner
        }
    }

    struct Section: Equatable, Sendable {
        let hiddenDivider: CGWindowID
        let alwaysHiddenDivider: CGWindowID
        let control: CGWindowID
        let menuBar: CGRect
        let ownerPID: pid_t

        func hidden(in windows: [Window]) -> [Window] {
            guard let (hidden, always) = dividers(in: windows) else { return [] }
            return windows.filter { item in
                item.pid > 0 && item.pid != ownerPID && !item.onScreen
                    && item.frame.width <= 512 && matchesMenuBar(item.frame)
                    && item.frame.minX >= always.frame.maxX - 0.5
                    && item.frame.maxX <= hidden.frame.minX + 0.5
            }.sorted { $0.frame.minX < $1.frame.minX }
        }

        func restoreAnchor(for item: Window, in windows: [Window]) -> Window? {
            restoreAnchors(for: item, in: windows).first
        }

        /// Returns up to two immediate right neighbors inside the hidden section
        /// (plus the verified hidden divider as final fallback) so temporary
        /// item restoration survives a single neighbor quitting.
        func restoreAnchors(for item: Window, in windows: [Window]) -> [Window] {
            let items = hidden(in: windows)
            guard let index = items.firstIndex(of: item) else { return [] }
            var anchors = Array(items.dropFirst(index + 1).prefix(2))
            if let divider = windows.first(where: { $0.id == hiddenDivider && $0.pid == ownerPID }) {
                anchors.append(divider)
            }
            return anchors
        }

        func liveReturnAnchor(_ original: Window, in windows: [Window]) -> Window? {
            liveReturnAnchor(from: [original], in: windows)
        }

        func liveReturnAnchor(from candidates: [Window], in windows: [Window]) -> Window? {
            let currentHidden = hidden(in: windows)
            for candidate in candidates {
                if candidate.id == hiddenDivider && candidate.pid == ownerPID {
                    if let divider = dividers(in: windows)?.0 { return divider }
                } else if let same = currentHidden.first(where: { candidate.identifies($0) }) {
                    return same
                }
            }
            return dividers(in: windows)?.0
        }

        func hasReturned(_ item: Window, before anchor: Window, in windows: [Window]) -> Bool {
            guard let returned = hidden(in: windows).first(where: { item.identifies($0) }) else { return false }
            return restoreAnchor(for: returned, in: windows).map { anchor.identifies($0) } == true
        }

        func hasSafeSlot(for item: Window, after anchor: Window, in rightArea: CGRect) -> Bool {
            guard anchor.id == control, anchor.pid == ownerPID, anchor.onScreen,
                  matchesMenuBar(anchor.frame) else { return false }
            // Inserting on the right pushes the compact toggle left by the
            // item's width, so both the toggle and the revealed item must fit.
            let width = MenuBarOrganizerLayout.controlWidth + item.frame.width
            let proposed = CGRect(x: anchor.frame.maxX - width, y: anchor.frame.minY,
                                  width: width, height: max(anchor.frame.height, item.frame.height))
            return rightArea.contains(proposed)
        }

        func isSafelyRevealed(_ item: Window, in windows: [Window], rightArea: CGRect) -> Bool {
            guard item.onScreen, matchesMenuBar(item.frame), rightArea.contains(item.frame),
                  let toggle = windows.first(where: { $0.id == control && $0.pid == ownerPID }),
                  toggle.onScreen, matchesMenuBar(toggle.frame),
                  dividers(in: windows) != nil else { return false }
            return item.frame.minX >= toggle.frame.maxX - 0.5
                && rightArea.contains(toggle.frame)
        }

        private func dividers(in windows: [Window]) -> (Window, Window)? {
            guard let hidden = windows.first(where: { $0.id == hiddenDivider && $0.pid == ownerPID }),
                  let always = windows.first(where: { $0.id == alwaysHiddenDivider && $0.pid == ownerPID }),
                  matchesMenuBar(hidden.frame), matchesMenuBar(always.frame),
                  hidden.frame.width >= menuBar.width,
                  hidden.frame.maxX > menuBar.minX, hidden.frame.maxX <= menuBar.maxX,
                  always.frame.maxX <= hidden.frame.minX else { return nil }
            return (hidden, always)
        }

        private func matchesMenuBar(_ frame: CGRect) -> Bool {
            MenuBarOrganizerLayoutPlanner.matchesMenuBar(frame, menuBar: menuBar)
        }
    }

    struct Preview: Sendable {
        let window: Window
        let image: CGImage
        let label: String
    }

    enum Activation: Sendable {
        case sent, unavailable
    }

    static func previews(in section: Section, rightArea: CGRect, scale: CGFloat) async -> [Preview] {
        guard allowed else { return [] }
        guard let available = windows(),
              let anchor = available.first(where: { $0.id == section.control && $0.pid == section.ownerPID }) else { return [] }
        let candidates = section.hidden(in: available).filter { section.hasSafeSlot(for: $0, after: anchor, in: rightArea) }
        guard !candidates.isEmpty,
              let shareable = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false),
              !Task.isCancelled else { return [] }
        let byID = Dictionary(shareable.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        var result: [Preview] = []
        for candidate in candidates.prefix(32) {
            guard !Task.isCancelled else { return [] }
            guard let window = byID[candidate.id], window.owningApplication?.processID == candidate.pid,
                  let (item, label) = target(for: candidate), advertisesPress(item) else { continue }
            let clampedScale = max(1, scale)
            let config = SCStreamConfiguration()
            config.width = max(1, Int(ceil(candidate.frame.width * clampedScale)))
            config.height = max(1, Int(ceil(candidate.frame.height * clampedScale)))
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            let filter = SCContentFilter(desktopIndependentWindow: window)
            guard let image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) else { continue }
            result.append(Preview(window: candidate, image: image, label: label))
        }
        return result
    }

    static var allowed: Bool {
        AXIsProcessTrusted() && CGPreflightScreenCaptureAccess() && CGPreflightPostEventAccess()
    }

    /// Invoke the AX element after the live status window has reached the screen.
    static func press(_ window: Window) -> Activation {
        guard AXIsProcessTrusted(), let (item, _) = target(for: window),
              advertisesPress(item), !Task.isCancelled else { return .unavailable }
        let status = AXUIElementPerformAction(item, kAXPressAction as CFString)
        // A native popup can be tracking already when AX times out.
        return status == .success || status == .cannotComplete ? .sent : .unavailable
    }

    static func matches(_ item: CGRect, window: CGRect) -> Bool {
        !item.isEmpty && abs(item.midX - window.midX) <= 3 && abs(item.midY - window.midY) <= 3
            && window.insetBy(dx: -3, dy: -3).contains(item)
    }

    static func windows() -> [Window]? {
        let level = Int(CGWindowLevelForKey(.statusWindow))
        guard let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] else { return nil }
        return windows.compactMap { entry in
            guard entry[kCGWindowLayer as String] as? Int == level,
                  let rawID = (entry[kCGWindowNumber as String] as? NSNumber)?.intValue,
                  let id = MenuBarOrganizerLayout.validWindowID(rawID),
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = bounds["X"], let y = bounds["Y"],
                  let width = bounds["Width"], let height = bounds["Height"] else { return nil }
            return Window(id: id, pid: pid, name: entry[kCGWindowName as String] as? String ?? "",
                          owner: entry[kCGWindowOwnerName as String] as? String ?? "",
                          frame: CGRect(x: x, y: y, width: width, height: height),
                          onScreen: entry[kCGWindowIsOnscreen as String] as? Bool ?? false)
        }
    }

    /// Identifies on-screen popup menus and status popovers belonging to a
    /// temporarily revealed status item. Covers native menus (`.popUpMenuWindow`),
    /// status popovers (`.statusWindow`), and floating/modal tray popovers
    /// (e.g. SwiftUI `MenuBarExtra(.window)` and Electron tray panels) anchored
    /// near `menuZone`, while ignoring regular document windows at normal layer.
    static func isPopupInterfaceWindow(layer: Int, rect: CGRect, menuZone: CGRect) -> Bool {
        guard rect.width > 0, rect.height > 0 else { return false }
        let popupLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let floatingLevel = Int(CGWindowLevelForKey(.floatingWindow))
        let horizontallyNearBar = rect.maxX > menuZone.minX && rect.minX < menuZone.maxX
        if layer == popupLevel {
            return horizontallyNearBar
        }
        guard layer >= floatingLevel, layer < popupLevel, horizontallyNearBar else {
            return false
        }
        // Status/popover panels open directly below (or overlapping) the menu
        // bar band rather than sitting in the middle of the desktop.
        return rect.minY >= menuZone.minY + 5 && rect.minY <= menuZone.maxY + 24
    }

    private static func target(for window: Window) -> (AXUIElement, String)? {
        let app = AXUIElementCreateApplication(window.pid)
        AXUIElementSetMessagingTimeout(app, 0.12)
        guard let bar = element(read(app, kAXExtrasMenuBarAttribute)),
              let children = read(bar, kAXChildrenAttribute) as? [AXUIElement], children.count <= 64 else { return nil }
        let matching = children.filter { child in
            read(child, kAXRoleAttribute) as? String == kAXMenuBarItemRole
                && rect(child).map { matches($0, window: window.frame) } == true
        }
        guard matching.count == 1, let item = matching.first else { return nil }
        let label = [kAXDescriptionAttribute, kAXTitleAttribute].compactMap { read(item, $0) as? String }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
        guard let label = label ?? (window.owner.isEmpty ? nil : window.owner) else { return nil }
        return (item, label)
    }

    private static func advertisesPress(_ item: AXUIElement) -> Bool {
        var actions: CFArray?
        return AXUIElementCopyActionNames(item, &actions) == .success
            && (actions as? [String])?.contains(kAXPressAction) == true
    }

    private static func read(_ item: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(item, attribute as CFString, &value) == .success ? value : nil
    }

    private static func element(_ raw: CFTypeRef?) -> AXUIElement? {
        guard let raw, CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(raw, to: AXUIElement.self)
    }

    private static func rect(_ item: AXUIElement) -> CGRect? {
        guard let position = read(item, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = read(item, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &point),
              AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &extent) else { return nil }
        return CGRect(origin: point, size: extent)
    }
}
