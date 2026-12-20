// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices

/// Serializes all synthetic WindowServer Command-drag gestures across both
/// persistent layout application and floating-bar temporary item reveals so
/// two paths never interleave `leftMouseDown`/`leftMouseUp` events.
@MainActor
final class MenuBarOrganizerDragCoordinator {
    static let shared = MenuBarOrganizerDragCoordinator()

    private var isDragging = false
    private var releaseDrag: (() -> Void)?

    var isActive: Bool { isDragging || releaseDrag != nil }

    func flushPendingMouseUp() {
        let release = releaseDrag
        releaseDrag = nil
        release?()
    }

    enum Side { case before, after }

    /// Refuses overlapping Command-drags and flushes mouseUp on cancellation.
    func drag(_ item: MenuBarOrganizerFloatingItems.Window,
              relativeTo anchor: MenuBarOrganizerFloatingItems.Window, side: Side,
              holdDuration: Duration = .milliseconds(55),
              canProceed: () -> Bool = { true }) async -> Bool {
        guard !isDragging, !Task.isCancelled, canProceed(),
              AXIsProcessTrusted(), CGPreflightPostEventAccess(),
              NSEvent.pressedMouseButtons == 0,
              let windowField = CGEventField(rawValue: 0x33),
              let source = CGEventSource(stateID: .hidSystemState) else {
            return false
        }
        let x = side == .before ? anchor.frame.minX : anchor.frame.maxX - 1
        let point = CGPoint(x: x, y: anchor.frame.midY)
        guard let down = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown,
                                 mouseCursorPosition: point, mouseButton: .left),
              let up = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp,
                               mouseCursorPosition: point, mouseButton: .left) else {
            return false
        }
        source.localEventsSuppressionInterval = 0
        down.flags = [.maskCommand]
        up.flags = []
        for (event, window) in [(down, item.id), (up, anchor.id)] {
            let value = Int64(window)
            event.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: value)
            event.setIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent, value: value)
            event.setIntegerValueField(windowField, value: value)
        }

        isDragging = true
        releaseDrag = {
            up.post(tap: .cghidEventTap)
            up.postToPid(item.pid)
        }
        defer {
            flushPendingMouseUp()
            isDragging = false
        }
        down.post(tap: .cghidEventTap)
        down.postToPid(item.pid)
        try? await Task.sleep(for: holdDuration)
        return true
    }
}

/// Keeps a single user-selected status item visible while its native menu is open.
@MainActor
final class MenuBarOrganizerTemporaryItem {
    typealias Items = MenuBarOrganizerFloatingItems
    enum Outcome { case completed, unavailable, cancelled, restoreFailed }

    private let dragCoordinator: MenuBarOrganizerDragCoordinator
    private var cancelled = false
    private var quitDeadline: ContinuousClock.Instant?
    private var press: Task<Items.Activation, Never>?

    init(dragCoordinator: MenuBarOrganizerDragCoordinator? = nil) {
        self.dragCoordinator = dragCoordinator ?? .shared
    }

    func cancelActivation() {
        cancelled = true
        press?.cancel()
        dragCoordinator.flushPendingMouseUp()
    }

    func prepareForTermination() {
        cancelActivation()
        quitDeadline = .now + .seconds(1)
    }

    func flushPendingMouseUp() {
        dragCoordinator.flushPendingMouseUp()
    }

    func run(item: Items.Window, section: Items.Section, rightArea: CGRect, display: CGRect,
             isCurrent: () -> Bool, canRestore: () -> Bool) async -> Outcome {
        guard !cancelled, isCurrent() else { return .cancelled }
        guard Items.allowed, let before = Items.windows(),
              let liveItem = before.first(where: { item.identifies($0) }),
              case let originalAnchors = section.restoreAnchors(for: liveItem, in: before),
              !originalAnchors.isEmpty,
              let anchor = before.first(where: { $0.id == section.control && $0.pid == section.ownerPID }),
              section.hasSafeSlot(for: liveItem, after: anchor, in: rightArea),
              await drag(liveItem, relativeTo: anchor, side: .after) else { return .unavailable }

        var outcome: Outcome = .unavailable
        if let visible = await waitForItem(liveItem, satisfying: { item, windows in
            section.isSafelyRevealed(item, in: windows, rightArea: rightArea)
        }),
           !cancelled, isCurrent() {
            let menuZone = CGRect(x: display.minX, y: display.minY, width: display.width,
                                  height: min(display.height, rightArea.height + 18))
            if let baseline = Self.interfaceWindows(pid: visible.pid, near: menuZone) {
                let task = Task.detached(priority: .userInitiated) { Items.press(visible) }
                press = task
                let pressed = await task.value
                press = nil
                if pressed == .sent {
                    outcome = .completed
                    guard await waitForInterface(pid: liveItem.pid, near: menuZone, baseline: baseline) else {
                        AppLog.error(.menuBarFloatingBar, "Cannot confirm that the status-item menu has closed")
                        return .restoreFailed
                    }
                }
            }
        }

        if await restore(liveItem, section: section, anchors: originalAnchors, canRestore: canRestore) {
            return cancelled ? .cancelled : outcome
        }
        AppLog.error(.menuBarFloatingBar, "Could not restore status item from its temporary visible position")
        return .restoreFailed
    }

    private func restore(_ item: Items.Window, section: Items.Section, anchors: [Items.Window],
                         canRestore: () -> Bool) async -> Bool {
        for _ in 0..<3 {
            for _ in 0..<20 where NSEvent.pressedMouseButtons != 0 || !canRestore() {
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard NSEvent.pressedMouseButtons == 0, canRestore() else { return false }
            guard let windows = Items.windows() else {
                try? await Task.sleep(for: .milliseconds(95))
                continue
            }
            if NSRunningApplication(processIdentifier: item.pid) == nil { return true }
            guard let current = windows.first(where: { item.identifies($0) }),
                  let anchor = section.liveReturnAnchor(from: anchors, in: windows) else { return false }
            if section.hasReturned(current, before: anchor, in: windows) { return true }
            guard await drag(current, relativeTo: anchor, side: .before) else { return false }
            if await waitForItem(current, satisfying: { resolved, windows in
                section.hasReturned(resolved, before: anchor, in: windows)
            }) != nil { return true }
        }
        return NSRunningApplication(processIdentifier: item.pid) == nil
    }

    private func waitForItem(_ item: Items.Window, satisfying condition: (Items.Window, [Items.Window]) -> Bool) async -> Items.Window? {
        var prior: Items.Window?
        for _ in 0..<12 {
            try? await Task.sleep(for: .milliseconds(45))
            guard let windows = Items.windows() else { prior = nil; continue }
            let current = windows.first(where: { item.identifies($0) })
            if let current, current == prior, condition(current, windows) { return current }
            prior = current
        }
        return nil
    }

    private func waitForInterface(pid: pid_t, near menuZone: CGRect, baseline: Set<CGWindowID>) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(120)
        // Give slower popovers (Electron, SwiftUI MenuBarExtra, VPN clients)
        // ~2.1s to materialize before concluding that no interface opened.
        var openingPolls = 30
        var closedPolls = 0
        while ContinuousClock.now < min(deadline, quitDeadline ?? deadline), NSRunningApplication(processIdentifier: pid) != nil {
            try? await Task.sleep(for: .milliseconds(70))
            guard let windows = Self.interfaceWindows(pid: pid, near: menuZone) else { closedPolls = 0; continue }
            if !windows.subtracting(baseline).isEmpty {
                openingPolls = 0
                closedPolls = 0
            } else if openingPolls > 0 {
                openingPolls -= 1
            } else if NSEvent.pressedMouseButtons == 0 {
                closedPolls += 1
                if closedPolls >= 3 { return true }
            }
        }
        return NSRunningApplication(processIdentifier: pid) == nil
    }

    private static func interfaceWindows(pid: pid_t, near menuZone: CGRect) -> Set<CGWindowID>? {
        guard let entries = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else { return nil }
        return Set(entries.compactMap { entry in
            guard entry[kCGWindowOwnerPID as String] as? pid_t == pid,
                  let rawID = (entry[kCGWindowNumber as String] as? NSNumber)?.intValue,
                  let id = MenuBarOrganizerLayout.validWindowID(rawID),
                  let layer = entry[kCGWindowLayer as String] as? Int,
                  let frame = entry[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = frame["X"], let y = frame["Y"], let width = frame["Width"], let height = frame["Height"],
                  width > 0, height > 0 else { return nil }
            let rect = CGRect(x: x, y: y, width: width, height: height)
            return Items.isPopupInterfaceWindow(layer: layer, rect: rect, menuZone: menuZone) ? id : nil
        })
    }

    private func drag(_ item: Items.Window, relativeTo anchor: Items.Window,
                      side: MenuBarOrganizerDragCoordinator.Side) async -> Bool {
        await dragCoordinator.drag(item, relativeTo: anchor, side: side, holdDuration: .milliseconds(50), canProceed: {
            quitDeadline.map { .now < $0 } ?? true
        })
    }
}
