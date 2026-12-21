// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import CoreGraphics

enum MenuBarOrganizerTests {
    static func run(_ suite: TestSuite) {
        let rightOfNotch = CGRect(x: 680, y: 876, width: 520, height: 24)
        func slot(_ x: CGFloat, _ width: CGFloat = 30, y: CGFloat = 876) -> CGRect {
            CGRect(x: x, y: y, width: width, height: 24)
        }
        func layout(control: CGRect? = nil,
                    hidden: CGRect? = nil,
                    always: CGRect? = nil, tina: CGRect? = nil) -> MenuBarOrganizerLayout {
            // Default: compact invisible spacer immediately left of a 38pt
            // visible toggle, both inside the right-of-notch area.
            let spacer = hidden ?? slot(924, 16)
            let toggle = control ?? slot(spacer.maxX, 38, y: spacer.minY)
            return MenuBarOrganizerLayout(area: rightOfNotch, displayMinX: 0,
                                          control: toggle,
                                          hiddenDivider: spacer,
                                          alwaysHiddenDivider: always ?? slot(840), protectedItem: tina ?? slot(1100))
        }
        suite.expect(MenuBarOrganizerMode.all.toggled == .normalHidden
                         && MenuBarOrganizerMode.normalHidden.toggled == .alwaysHidden
                         && MenuBarOrganizerMode.alwaysHidden.toggled == .normalHidden,
                     "the normal toggle opens only the hidden section, not the always-hidden section")
        suite.expect(layout().control == slot(940, 38)
                         && layout().hiddenDivider == slot(924, 16)
                         && layout().hiddenDivider.maxX == layout().control.minX,
                     "the compact toggle is a separate status item immediately right of the invisible spacer")
        suite.expect(layout(hidden: slot(-500, 1470)).control == slot(970, 38)
                         && layout(hidden: slot(-500, 1470), always: slot(-540)).canKeep(.normalHidden),
                     "folding widens only the invisible spacer while the compact toggle stays on screen")
        let interleavedToggle = slot(954, 38)
        let interleavedSpacer = slot(900, 16)
        let interleavedLayout = layout(control: interleavedToggle, hidden: interleavedSpacer)
        suite.expect(interleavedLayout.control == interleavedToggle
                         && interleavedLayout.hiddenDivider == interleavedSpacer
                         && interleavedLayout.canKeep(.all)
                         && interleavedLayout.failureReason(for: .all) == nil,
                     "accept a spacer left of the toggle when another app's icon is ordered between them")
        let interleavedFolded = MenuBarOrganizerLayout(
            area: rightOfNotch, displayMinX: 0,
            control: interleavedToggle,
            hiddenDivider: CGRect(x: -500, y: 876, width: 1416, height: 24),
            alwaysHiddenDivider: slot(-540),
            protectedItem: slot(1100))
        suite.expect(interleavedFolded.canKeep(.normalHidden)
                         && interleavedFolded.failureReason(for: .normalHidden) == nil,
                     "folding remains valid when an interleaved icon sits between the spacer and toggle")
        suite.expect(layout().canKeep(.all), "native section order leaves the organizer and Tina accessible")
        suite.expect(!layout(tina: slot(900)).canKeep(.all), "refuse a separator that would hide Tina")
        suite.expect(!layout(always: slot(980)).canKeep(.all), "refuse crossed dividers")
        suite.expect(!layout(hidden: slot(0, 16, y: 0)).canKeep(.all), "refuse an unplaced or system-disallowed spacer")
        suite.expect(!layout(control: slot(670, 38), hidden: slot(632, 16)).canKeep(.all),
                     "refuse a toggle that overlaps the notch")
        suite.expect(!layout(control: slot(920, 38), hidden: slot(924, 16)).canKeep(.all)
                         && layout(control: slot(920, 38), hidden: slot(924, 16)).failureReason(for: .all) == "hidden_divider_right_of_control",
                     "refuse a hidden spacer that overlaps or sits right of the toggle")
        suite.expect(layout(hidden: slot(-500, 1470), always: slot(-540)).canKeep(.normalHidden),
                     "the normal spacer may cover the screen's left edge and push out the other divider")
        suite.expect(!layout(hidden: slot(-500, 1470), always: slot(1000)).canKeep(.normalHidden),
                     "the always-hidden divider cannot cross into the visible section while folded")
        suite.expect(layout(always: slot(-500, 1370)).canKeep(.alwaysHidden),
                     "the always-hidden divider alone may push left while the normal section is available")
        suite.expect(!layout().canKeep(.normalHidden) && !layout().canKeep(.alwaysHidden),
                     "restore compact layout when AppKit does not expand the requested divider")
        suite.expect(!layout(always: slot(620, 250)).canKeep(.alwaysHidden),
                     "a divider under the notch is too short if some of the display is still uncovered")
        suite.expect(!layout(control: slot(670, 38), hidden: slot(-500, 1170)).canKeep(.normalHidden),
                     "a collapsed toggle partly under the notch fails closed")
        suite.expect(layout().failureReason(for: .all) == nil
                         && layout(hidden: slot(0, 16, y: 0)).failureReason(for: .all) == "control_not_in_slot"
                         && layout().failureReason(for: .normalHidden) == "hidden_divider_not_covering_left"
                         && layout(tina: slot(900)).failureReason(for: .all) == "hidden_divider_right_of_protected_item",
                     "layout failureReason identifies the exact rejected placement predicate")
        let fullHD = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        suite.expect(MenuBarOrganizerLayout.isMenuBarSlidOffTop(
                         control: CGRect(x: 1206, y: 1079, width: 38, height: 24),
                         screens: [fullHD]),
                     "menu bar slid above top edge in full screen or auto-hide is recognized as transient hiding")
        suite.expect(MenuBarOrganizerLayout.isMenuBarSlidOffTop(
                         control: CGRect(x: 1206, y: 1068, width: 38, height: 24),
                         screens: [fullHD]),
                     "menu bar mid-slide above top edge is recognized as transient hiding")
        suite.expect(!MenuBarOrganizerLayout.isMenuBarSlidOffTop(
                         control: CGRect(x: 1206, y: 1056, width: 38, height: 24),
                         screens: [fullHD]),
                     "normal visible menu bar is never treated as slid off top")
        suite.expect(!MenuBarOrganizerLayout.isMenuBarSlidOffTop(
                         control: CGRect(x: 0, y: 0, width: 38, height: 24),
                         screens: [fullHD]),
                     "unplaced control at screen origin is never treated as slid off top")
        suite.expect(!MenuBarOrganizerLayout.isMenuBarSlidOffTop(
                         control: CGRect(x: 2100, y: 1079, width: 38, height: 24),
                         screens: [fullHD]),
                     "control horizontally outside all screens is never treated as slid off top")
        let externalDisplay = CGRect(x: 1920, y: 0, width: 2560, height: 1440)
        suite.expect(!MenuBarOrganizerLayout.screenTopologyChanged(from: [fullHD], to: [fullHD]),
                     "Dock or visibleFrame-only updates without display frame changes keep topology unchanged")
        suite.expect(!MenuBarOrganizerLayout.screenTopologyChanged(from: [fullHD, externalDisplay],
                                                                   to: [externalDisplay, fullHD]),
                     "display topology comparison ignores NSScreen ordering differences")
        suite.expect(MenuBarOrganizerLayout.screenTopologyChanged(from: [fullHD], to: [externalDisplay])
                         && MenuBarOrganizerLayout.screenTopologyChanged(from: [fullHD], to: [fullHD, externalDisplay]),
                     "resolution changes or added displays are detected as topology changes")
        let leftDisplay = fullHD.offsetBy(dx: -1920, dy: 0)
        let toggle = CGRect(x: 1230, y: 1056, width: 38, height: 24)
        suite.expect(MenuBarOrganizerLayout.screenIndex(for: toggle, in: [leftDisplay, fullHD]) == 1
                     && MenuBarOrganizerLayout.screenIndex(for: toggle, in: [leftDisplay]) == nil,
                     "the compact toggle chooses its own display even when the wide spacer overlaps a neighbor")
        let jitteredArea = MenuBarOrganizerLayout.areaWithVerticalTolerance(
            CGRect(x: 0, y: 1056, width: 1920, height: 24), topTolerance: 6)
        let foldedToggle = CGRect(x: 1220, y: 1056, width: 38, height: 24)
        let foldedSpacer = CGRect(x: -2636, y: 1056, width: 3856, height: 24)
        let offscreenAlways = CGRect(x: -2966, y: 1056, width: 40, height: 24)
        let jitteredLayout = MenuBarOrganizerLayout(
            area: jitteredArea, displayMinX: 0,
            control: foldedToggle, hiddenDivider: foldedSpacer,
            alwaysHiddenDivider: offscreenAlways,
            protectedItem: CGRect(x: 1606, y: 1059, width: 121, height: 24))
        suite.expect(jitteredLayout.canKeep(.normalHidden) && jitteredLayout.failureReason(for: .normalHidden) == nil,
                     "minor upward status-item jitter stays within menu bar slot tolerance")
        let displacedProtected = MenuBarOrganizerLayout(
            area: jitteredArea, displayMinX: 0,
            control: foldedToggle, hiddenDivider: foldedSpacer,
            alwaysHiddenDivider: offscreenAlways,
            protectedItem: CGRect(x: 1606, y: 1000, width: 121, height: 24))
        suite.expect(!displacedProtected.canKeep(.normalHidden),
                     "vertical top tolerance must not loosen lower menu bar boundary checks")
        suite.expect(MenuBarOrganizerLayout.validWindowID(nil) == nil
                         && MenuBarOrganizerLayout.validWindowID(-1) == nil
                         && MenuBarOrganizerLayout.validWindowID(0) == nil
                         && MenuBarOrganizerLayout.validWindowID(4_294_967_296) == nil
                         && MenuBarOrganizerLayout.validWindowID(Int.max) == nil
                         && MenuBarOrganizerLayout.validWindowID(1) == 1
                         && MenuBarOrganizerLayout.validWindowID(Int(UInt32.max)) == UInt32.max,
                     "window ID conversion rejects negative, zero, and >UInt32.max values without trapping")
        let sideBySideRight = CGRect(x: 1920, y: 0, width: 2560, height: 1440)
        let stackedBelow = CGRect(x: 0, y: 1080, width: 1920, height: 1080)
        suite.expect(MenuBarOrganizerLayout.hasUniqueMenuBarRow(for: fullHD, barHeight: 24, otherDisplayBounds: [])
                         && MenuBarOrganizerLayout.hasUniqueMenuBarRow(for: fullHD, barHeight: 24, otherDisplayBounds: [stackedBelow])
                         && !MenuBarOrganizerLayout.hasUniqueMenuBarRow(for: fullHD, barHeight: 24, otherDisplayBounds: [sideBySideRight]),
                     "unique menu bar row check detects side-by-side top-aligned displays while allowing stacked displays")
        suite.expect(MenuBarOrganizerLayout.hidingWidth(screenWidths: [1900, .nan, 2400, .infinity]) == 4800
                         && MenuBarOrganizerLayout.hidingWidth(screenWidths: [8000]) == 10_000,
                     "the longest screen controls a bounded finite spacer width")
        let foldedGeometry = layout(hidden: slot(-500, 1470), always: slot(-540))
        let clampedGeometry = layout(hidden: slot(42, 1216), always: slot(-218))
        suite.expect(foldedGeometry.geometryFingerprint != clampedGeometry.geometryFingerprint,
                     "geometry fingerprint distinguishes a full-cover fold from a clamped transient frame")
        var gate = MenuBarOrganizerValidationGate(requiredFailures: 3)
        suite.expect(!gate.record(failure: "hidden_divider_not_covering_left", fingerprint: "a")
                         && gate.consecutiveFailures == 1,
                     "the first failing geometry is treated as transient")
        suite.expect(!gate.record(failure: "hidden_divider_not_covering_left", fingerprint: "b")
                         && gate.consecutiveFailures == 1 && gate.totalConsecutiveFailures == 2,
                     "a changed failing geometry from AppKit or another menu bar manager resets the stability window")
        suite.expect(!gate.record(failure: "hidden_divider_not_covering_left", fingerprint: "b")
                         && gate.consecutiveFailures == 2,
                     "the same failure increments across consecutive checks")
        suite.expect(gate.record(failure: "hidden_divider_not_covering_left", fingerprint: "b"),
                     "a persistent failure reaches the safety restore threshold")
        gate.reset()
        suite.expect(gate.consecutiveFailures == 0 && gate.totalConsecutiveFailures == 0
                         && !gate.record(failure: nil, fingerprint: "b"),
                     "a healthy validation clears pending failures")
        var unstableGate = MenuBarOrganizerValidationGate(requiredFailures: 3, maximumUnstableFailures: 6)
        var unstableRestored = false
        for index in 0..<5 {
            unstableRestored = unstableGate.record(failure: "hidden_divider_not_covering_left",
                                                   fingerprint: "frame-\(index)")
            suite.expect(!unstableRestored, "changing transient frames do not escalate early")
        }
        suite.expect(unstableGate.record(failure: "hidden_divider_not_covering_left", fingerprint: "frame-5"),
                     "continuously changing geometry cannot suppress the safety restore forever")
        floatingItems(suite)
        floatingPlacement(suite)
        controlIcons(suite)
        persistentLayout(suite)
        layoutBackdropAndPreviews(suite)
    }

    private static func persistentLayout(_ suite: TestSuite) {
        typealias ItemID = MenuBarOrganizerItemID
        typealias SavedItem = MenuBarOrganizerSavedItem
        typealias SavedLayout = MenuBarOrganizerSavedLayout
        typealias Planner = MenuBarOrganizerLayoutPlanner
        typealias Window = MenuBarOrganizerFloatingItems.Window

        let snip = SavedItem(identity: ItemID(bundleID: "com.Snipaste", itemName: "Item-0", occurrence: 0), displayName: "Snipaste")
        let clash = SavedItem(identity: ItemID(bundleID: "io.clash", itemName: "Item-0", occurrence: 0), displayName: "Clash")
        let rect = SavedItem(identity: ItemID(bundleID: "com.Rectangle", itemName: "", occurrence: 0), displayName: "Rectangle")
        let offline = SavedItem(identity: ItemID(bundleID: "com.OfflineApp", itemName: "", occurrence: 0), displayName: "Offline")

        var layout = SavedLayout(visible: [snip, clash], hidden: [rect], alwaysHidden: [offline])
        let encoded = layout.encode()
        suite.expect(!encoded.isEmpty && SavedLayout.decode(encoded) == layout,
                     "saved menu bar layout round-trips cleanly through JSON")
        suite.expect(SavedLayout.decode("not valid json").isEmpty && SavedLayout.decode("").isEmpty,
                     "empty or corrupt saved layout decodes safely to empty")

        // Moving between sections and inserting before a specific item.
        let moved = layout.moving(itemID: clash.id, to: .hidden, before: rect.id)
        suite.expect(moved.visible == [snip] && moved.hidden == [clash, rect] && moved.alwaysHidden == [offline],
                     "moving an item into another section inserts before the drop target without duplicating")
        let shifted = moved.shifting(itemID: clash.id, by: 1)
        suite.expect(shifted.hidden == [rect, clash],
                     "shifting reorders items within their section")

        // Merging a live snapshot preserves offline items in their saved sections.
        let liveSnapshot = SavedLayout(visible: [clash], hidden: [snip, rect], alwaysHidden: [])
        let merged = layout.mergingLiveSnapshot(liveSnapshot)
        suite.expect(merged.visible == [clash] && merged.hidden == [snip, rect] && merged.alwaysHidden == [offline],
                     "merging a live snapshot updates running items while keeping offline saved items")

        // Reconciling preserves saved order/sections and appends newly discovered apps.
        let newcomer = SavedItem(identity: ItemID(bundleID: "com.NewApp", itemName: "", occurrence: 0), displayName: "NewApp")
        let liveWithNew = SavedLayout(visible: [newcomer, rect, snip], hidden: [clash], alwaysHidden: [])
        let reconciled = layout.reconcilingWithLive(liveWithNew)
        suite.expect(reconciled.visible == [snip, clash, newcomer]
                         && reconciled.hidden == [rect]
                         && reconciled.alwaysHidden == [offline],
                     "reconciling keeps saved section assignments and appends newly seen items")

        // Live classification separates alwaysHidden / hidden / visible, excludes Tina, ghost items, and Clock/BentoBox.
        let ownerPID: pid_t = 42
        let menuBar = CGRect(x: 0, y: 0, width: 1800, height: 24)
        func win(_ id: CGWindowID, x: CGFloat, y: CGFloat = 0, w: CGFloat = 32, pid: pid_t, owner: String, name: String = "", onScreen: Bool = true) -> Window {
            Window(id: id, pid: pid, name: name, owner: owner, frame: CGRect(x: x, y: y, width: w, height: 24), onScreen: onScreen)
        }
        let windows = [
            win(1, x: 700, w: 24, pid: ownerPID, owner: "Tina"), // alwaysHiddenDivider
            win(2, x: 900, w: 24, pid: ownerPID, owner: "Tina"), // hidden spacer
            win(3, x: 924, w: 38, pid: ownerPID, owner: "Tina"), // compact control toggle
            win(4, x: 640, pid: 101, owner: "OfflineApp"), // alwaysHidden
            win(5, x: 780, pid: 102, owner: "Rectangle"), // hidden
            win(6, x: 1020, pid: 103, owner: "Snipaste", name: "Item-0"), // visible
            win(7, x: 1200, pid: 104, owner: "ControlCenter", name: "WiFi"), // movable CC visible
            win(8, x: 1700, pid: 104, owner: "ControlCenter", name: "BentoBox-0"), // immovable
            win(9, x: 1740, w: 60, pid: 104, owner: "ControlCenter", name: "Clock"), // immovable
            win(10, x: 0, pid: 105, owner: "Ghost", onScreen: false), // unplaced ghost
        ]
        let bundles: [pid_t: String] = [
            101: "com.OfflineApp",
            102: "com.Rectangle",
            103: "com.Snipaste",
            104: "com.apple.controlcenter",
            105: "com.Ghost",
        ]
        let classified = Planner.classify(windows: windows, bundleIDs: bundles, ownerPID: ownerPID,
                                          hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar)
        let snap = Planner.snapshot(from: classified)
        suite.expect(snap.alwaysHidden.map(\.identity.bundleID) == ["com.OfflineApp"]
                         && snap.hidden.map(\.identity.bundleID) == ["com.Rectangle"]
                         && snap.visible.map(\.identity.bundleID) == ["com.Snipaste", "com.apple.controlcenter"],
                     "live classification places each movable item in its section and excludes Tina, ghosts, Clock, and BentoBox")

        // Regression: another app can be ordered between the invisible spacer
        // and the compact toggle when their saved preferred positions interleave.
        let interleavedWindows = [
            windows[0],
            win(2, x: 900, w: 16, pid: ownerPID, owner: "Tina"), // hidden spacer
            win(91, x: 916, w: 38, pid: 202, owner: "OrbStack"), // interleaved foreign icon
            win(3, x: 954, w: 38, pid: ownerPID, owner: "Tina"), // compact toggle
            windows[3],
            windows[4],
            windows[5],
            windows[6],
        ]
        let interleavedBundles = bundles.merging([202: "dev.kdrag0n.MacVirt"]) { first, _ in first }
        let interleavedClassified = Planner.classify(
            windows: interleavedWindows, bundleIDs: interleavedBundles, ownerPID: ownerPID,
            hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar
        )
        suite.expect(Planner.hasValidDividers(in: interleavedWindows, ownerPID: ownerPID,
                                              hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar)
                         && interleavedClassified.first(where: { $0.window.id == 91 })?.section == .visible
                         && interleavedClassified.first(where: { $0.window.id == 6 })?.section == .visible
                         && interleavedClassified.first(where: { $0.window.id == 5 })?.section == .hidden,
                     "an icon interleaved between the spacer and toggle keeps hiding valid and stays visible")
        suite.expect(Planner.verifySectionPlacement(
                         expectedBySection: [.visible: [win(91, x: 916, w: 38, pid: 202, owner: "OrbStack"),
                                                         windows[5], windows[6]],
                                             .hidden: [windows[4]], .alwaysHidden: [windows[3]]],
                         in: interleavedWindows, ownerPID: ownerPID, hiddenDivider: 2, control: 3,
                         alwaysHiddenDivider: 1, menuBar: menuBar),
                     "post-apply verification accepts visible items in the gap between spacer and toggle")

        // Relaxed fallback matching works even if Screen Recording changes itemName between saved and live.
        let savedWithoutName = SavedLayout(visible: [SavedItem(identity: ItemID(bundleID: "com.Snipaste", itemName: "", occurrence: 0), displayName: "Snipaste")],
                                           hidden: [], alwaysHidden: [])
        let matched = Planner.matchLiveWindows(desired: savedWithoutName, classified: classified)
        suite.expect(matched[.visible]?.map(\.id) == [6],
                     "live matching falls back to bundleID and occurrence when window title availability changes")

        // Multi-item apps (e.g. Control Center WiFi/Bluetooth/Sound all at occurrence=0)
        // must never steal each other's slots or drop offline siblings.
        let ccWifi = SavedItem(identity: ItemID(bundleID: "com.apple.controlcenter", itemName: "WiFi", occurrence: 0), displayName: "WiFi")
        let ccBluetooth = SavedItem(identity: ItemID(bundleID: "com.apple.controlcenter", itemName: "Bluetooth", occurrence: 0), displayName: "Bluetooth")
        let ccSound = SavedItem(identity: ItemID(bundleID: "com.apple.controlcenter", itemName: "Sound", occurrence: 0), displayName: "Sound")
        let ccSaved = SavedLayout(visible: [ccWifi], hidden: [ccBluetooth], alwaysHidden: [])
        let ccLiveOnlyBluetooth = SavedLayout(visible: [ccSound], hidden: [ccBluetooth], alwaysHidden: [])
        let ccMerged = ccSaved.mergingLiveSnapshot(ccLiveOnlyBluetooth)
        suite.expect(ccMerged.visible.contains(ccWifi) && ccMerged.visible.contains(ccSound) && ccMerged.hidden == [ccBluetooth],
                     "merging a live snapshot preserves offline multi-item siblings sharing occurrence 0")
        let ccReconciled = ccSaved.reconcilingWithLive(ccLiveOnlyBluetooth)
        suite.expect(ccReconciled.visible == [ccWifi, ccSound] && ccReconciled.hidden == [ccBluetooth],
                     "reconciling keeps offline Control Center WiFi separate from live Bluetooth and Sound")

        // Two-phase matching gives global exact matches priority over fallback and refuses ambiguous fallbacks.
        let oneDrivePersonal = win(20, x: 1020, pid: 201, owner: "OneDrive", name: "Personal")
        let oneDriveWork = win(21, x: 1060, pid: 201, owner: "OneDrive", name: "Work")
        let oneDriveWindows = [
            win(1, x: 700, w: 24, pid: ownerPID, owner: "Tina"),
            win(2, x: 900, w: 24, pid: ownerPID, owner: "Tina"),
            win(3, x: 924, w: 38, pid: ownerPID, owner: "Tina"),
            oneDrivePersonal,
            oneDriveWork,
        ]
        let oneDriveClassified = Planner.classify(
            windows: oneDriveWindows, bundleIDs: [201: "com.microsoft.OneDrive"],
            ownerPID: ownerPID, hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar
        )
        let ambiguousSaved = SavedLayout(
            visible: [SavedItem(identity: ItemID(bundleID: "com.microsoft.OneDrive", itemName: "", occurrence: 0), displayName: "OneDrive")],
            hidden: [], alwaysHidden: []
        )
        let ambiguousMatch = Planner.matchLiveWindowsDetailed(desired: ambiguousSaved, classified: oneDriveClassified)
        suite.expect((ambiguousMatch.matchedBySection[.visible]?.isEmpty == true) && ambiguousMatch.ambiguousCount == 1,
                     "ambiguous unnamed fallback across multiple live items from the same app is skipped instead of guessed")

        let prioritySaved = SavedLayout(
            visible: [SavedItem(identity: ItemID(bundleID: "com.microsoft.OneDrive", itemName: "", occurrence: 0), displayName: "OneDrive")],
            hidden: [SavedItem(identity: ItemID(bundleID: "com.microsoft.OneDrive", itemName: "Personal", occurrence: 0), displayName: "OneDrive")],
            alwaysHidden: []
        )
        let priorityMatch = Planner.matchLiveWindowsDetailed(desired: prioritySaved, classified: oneDriveClassified)
        suite.expect(priorityMatch.matchedBySection[.hidden]?.map(\.id) == [20]
                         && priorityMatch.matchedBySection[.visible]?.map(\.id) == [21]
                         && priorityMatch.ambiguousCount == 0,
                     "global exact match runs before unique fallback so later sections cannot have exact matches stolen")

        // Side-by-side display filtering excludes onscreen items outside this display's menuBar
        // and blocks ambiguous offscreen-left items when allowOffscreenLeft is false.
        let dualDisplayWindows = windows + [
            win(30, x: 2000, pid: 301, owner: "RightMonitorApp", onScreen: true),
            win(31, x: -300, pid: 302, owner: "LeftMonitorApp", onScreen: true),
            win(32, x: -400, pid: 303, owner: "OffscreenLeftApp", onScreen: false),
        ]
        let dualBundles = bundles.merging([301: "com.Right", 302: "com.Left", 303: "com.OffscreenLeft"]) { a, _ in a }
        let singleRowClassified = Planner.classify(
            windows: dualDisplayWindows, bundleIDs: dualBundles, ownerPID: ownerPID,
            hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar, allowOffscreenLeft: true
        )
        let sharedRowClassified = Planner.classify(
            windows: dualDisplayWindows, bundleIDs: dualBundles, ownerPID: ownerPID,
            hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar, allowOffscreenLeft: false
        )
        suite.expect(!singleRowClassified.contains(where: { $0.window.id == 30 || $0.window.id == 31 })
                         && singleRowClassified.contains(where: { $0.window.id == 32 })
                         && !sharedRowClassified.contains(where: { $0.window.id == 32 }),
                     "classification filters out onscreen items on neighboring monitors and gates offscreen-left items on row uniqueness")

        // Divider health and post-apply whole-bar placement verification.
        suite.expect(Planner.hasValidDividers(in: windows, ownerPID: ownerPID, hiddenDivider: 2, control: 3,
                                              alwaysHiddenDivider: 1, menuBar: menuBar)
                         && !Planner.hasValidDividers(in: [windows[0]], ownerPID: ownerPID, hiddenDivider: 2, control: 3,
                                                      alwaysHiddenDivider: 1, menuBar: menuBar)
                         && !Planner.hasValidDividers(in: [windows[0], windows[1], win(3, x: 880, w: 38, pid: ownerPID, owner: "Tina")],
                                                      ownerPID: ownerPID, hiddenDivider: 2, control: 3,
                                                      alwaysHiddenDivider: 1, menuBar: menuBar),
                     "hasValidDividers distinguishes healthy dividers from missing, crossing, or incomplete anchors")
        for offset: CGFloat in [3, 4] {
            let dividers = [windows[0],
                            win(2, x: 900, y: offset, w: 24, pid: ownerPID, owner: "Tina"),
                            win(3, x: 924, y: offset, w: 38, pid: ownerPID, owner: "Tina")]
            suite.expect(Planner.hasValidDividers(in: dividers, ownerPID: ownerPID, hiddenDivider: 2, control: 3,
                                                  alwaysHiddenDivider: 1, menuBar: menuBar) == (offset == 3),
                         "divider validation tolerates three points of vertical jitter but rejects four")
            let blocker = win(99, x: 840, y: offset, pid: 101, owner: "Blocker")
            suite.expect(Planner.isAlreadyPlaced(windows[4], leftOf: windows[1], in: [blocker],
                                                  sectionBounds: 700...900, movingAwayIDs: [],
                                                  requireAdjacent: true) == (offset == 4),
                         "placement detects an intervening item within three points vertically")
        }
        suite.expect(Planner.verifySectionPlacement(
                         expectedBySection: [.visible: [windows[5], windows[6]], .hidden: [windows[4]], .alwaysHidden: [windows[3]]],
                         in: windows, ownerPID: ownerPID, hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar)
                         && !Planner.verifySectionPlacement(
                             expectedBySection: [.visible: [windows[6], windows[5]]],
                             in: windows, ownerPID: ownerPID, hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar)
                         && !Planner.verifySectionPlacement(
                             expectedBySection: [.hidden: [windows[5]]],
                             in: windows, ownerPID: ownerPID, hiddenDivider: 2, control: 3, alwaysHiddenDivider: 1, menuBar: menuBar),
                     "post-apply verification confirms both target section membership and left-to-right ordering")

        // Visible items already in order to the right of the toggle need no moves.
        let wifi = windows[6]
        let snipWin = windows[5]
        let visibleBounds = CGFloat(962)...CGFloat.greatestFiniteMagnitude
        suite.expect(Planner.isAlreadyPlaced(wifi, leftOf: nil, in: windows, sectionBounds: visibleBounds, movingAwayIDs: [], requireAdjacent: false)
                         && Planner.isAlreadyPlaced(snipWin, leftOf: wifi, in: windows, sectionBounds: visibleBounds, movingAwayIDs: [], requireAdjacent: false),
                     "visible items already right of the divider in order are recognized as placed without unnecessary drags")
        let interleavedVisibleBounds = CGFloat(916)...CGFloat.greatestFiniteMagnitude
        let foreignInGap = win(91, x: 916, w: 38, pid: 202, owner: "OrbStack")
        suite.expect(Planner.isAlreadyPlaced(foreignInGap, leftOf: nil, in: interleavedWindows,
                                             sectionBounds: interleavedVisibleBounds,
                                             movingAwayIDs: [], requireAdjacent: false),
                     "an icon already in the gap before the toggle counts as visible without being dragged")

        suite.expect(Planner.placementAttemptCount == 3
                         && Planner.placementHoldDurationMs(attempt: 0) == 55
                         && Planner.placementHoldDurationMs(attempt: 1) > Planner.placementHoldDurationMs(attempt: 0)
                         && Planner.placementHoldDurationMs(attempt: 2) > Planner.placementHoldDurationMs(attempt: 1),
                     "placement retries escalate Command-drag hold duration progressively")
        let failureSummary = Planner.describePlacementFailure(
            owner: "Logoer",
            section: .hidden,
            reason: "placement_unconfirmed",
            itemFrame: CGRect(x: 920, y: 0, width: 24, height: 24),
            anchorFrame: CGRect(x: 1180, y: 0, width: 4, height: 24),
            bounds: 700...1180
        )
        suite.expect(failureSummary.contains("Logoer")
                         && failureSummary.contains("reason=placement_unconfirmed")
                         && failureSummary.contains("item=920,24")
                         && failureSummary.contains("anchor=1180,4")
                         && failureSummary.contains("bounds=700..1180"),
                     "placement failure diagnostic reports reason, item/anchor geometry, and section bounds")

        layout = layout.removing(itemID: offline.id)
        suite.expect(layout.alwaysHidden.isEmpty, "removing an offline item drops it from the saved layout")

        // Live drag reordering within a section and across sections.
        let dragStart = SavedLayout(visible: [snip, clash, rect], hidden: [offline], alwaysHidden: [])
        let dragRight = dragStart.reorderingForDrag(itemID: snip.id, to: .visible, overTargetID: rect.id)
        suite.expect(dragRight.visible == [clash, rect, snip],
                     "dragging an item right within a section places it after the hovered target")
        let dragLeft = dragRight.reorderingForDrag(itemID: snip.id, to: .visible, overTargetID: clash.id)
        suite.expect(dragLeft.visible == [snip, clash, rect],
                     "dragging an item left within a section places it before the hovered target")
        let dragCross = dragStart.reorderingForDrag(itemID: clash.id, to: .hidden, overTargetID: offline.id)
        suite.expect(dragCross.visible == [snip, rect] && dragCross.hidden == [clash, offline],
                     "dragging an item across sections over a target inserts it before that target")
        let dragToEmpty = dragStart.reorderingForDrag(itemID: rect.id, to: .alwaysHidden, overTargetID: nil)
        suite.expect(dragToEmpty.visible == [snip, clash] && dragToEmpty.alwaysHidden == [rect],
                     "dragging an item into an empty section appends it to that section")
        let dragSameSectionStrip = dragStart.reorderingForDrag(itemID: snip.id, to: .visible, overTargetID: nil)
        suite.expect(dragSameSectionStrip == dragStart,
                     "hovering the strip background of the item's current section does not jump its order")

        // Rebuilding layout from AppKit container ID arrays preserves metadata and deduplicates.
        let rebuilt = dragStart.rebuilding(
            visibleIDs: [rect.id, snip.id, rect.id],
            hiddenIDs: [clash.id],
            alwaysHiddenIDs: [offline.id]
        )
        suite.expect(rebuilt.visible == [rect, snip]
                         && rebuilt.hidden == [clash]
                         && rebuilt.alwaysHidden == [offline],
                     "rebuilding from AppKit container IDs preserves saved items and removes duplicate IDs")
        let rebuiltMissing = dragStart.rebuilding(
            visibleIDs: [snip.id],
            hiddenIDs: [],
            alwaysHiddenIDs: []
        )
        suite.expect(rebuiltMissing.totalItemCount == dragStart.totalItemCount,
                     "rebuilding defensively preserves any saved item not reported by a container")
    }

    private static func layoutBackdropAndPreviews(_ suite: TestSuite) {
        func makeSolidImage(width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8) -> CGImage {
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            let pr = UInt8((Int(r) * Int(a)) / 255)
            let pg = UInt8((Int(g) * Int(a)) / 255)
            let pb = UInt8((Int(b) * Int(a)) / 255)
            for idx in stride(from: 0, to: bytes.count, by: 4) {
                bytes[idx] = pr
                bytes[idx + 1] = pg
                bytes[idx + 2] = pb
                bytes[idx + 3] = a
            }
            let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
            let ctx = bytes.withUnsafeMutableBytes { ptr in
                CGContext(data: ptr.baseAddress, width: width, height: height, bitsPerComponent: 8,
                          bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo)!
            }
            return ctx.makeImage()!
        }

        let oliveImage = makeSolidImage(width: 32, height: 8, r: 120, g: 138, b: 100, a: 255)
        let olive = MenuBarOrganizerBackdrop.averageColor(from: oliveImage, source: .menuBarWindow)
        suite.expect(olive != nil && abs((olive?.red ?? 0) - 120.0 / 255.0) < 0.03
                         && abs((olive?.green ?? 0) - 138.0 / 255.0) < 0.03
                         && abs((olive?.blue ?? 0) - 100.0 / 255.0) < 0.03
                         && olive?.isDark == true
                         && olive?.source == .menuBarWindow
                         && olive?.materialOverlayOpacity == 0.20,
                     "menu bar backdrop sampling recovers the olive-green menu bar average color and source material opacity")

        let wallpaperBackdrop = MenuBarOrganizerBackdrop.averageColor(from: oliveImage, source: .desktopWallpaper)
        suite.expect(wallpaperBackdrop?.materialOverlayOpacity == 0.50,
                     "desktop wallpaper fallback backdrop uses Ice's 0.50 soft-light material opacity")

        let transparentImage = makeSolidImage(width: 24, height: 24, r: 255, g: 255, b: 255, a: 0)
        let whiteGlyph = makeSolidImage(width: 24, height: 24, r: 255, g: 255, b: 255, a: 255)
        let blackGlyph = makeSolidImage(width: 24, height: 24, r: 10, g: 10, b: 10, a: 255)
        suite.expect(!MenuBarOrganizerBackdrop.hasVisiblePixels(transparentImage)
                         && MenuBarOrganizerBackdrop.hasVisiblePixels(whiteGlyph),
                     "empty transparent status item captures are rejected while visible glyphs pass")

        let whiteLum = MenuBarOrganizerBackdrop.averageGlyphLuminance(of: [whiteGlyph]) ?? 0
        let blackLum = MenuBarOrganizerBackdrop.averageGlyphLuminance(of: [blackGlyph]) ?? 1
        suite.expect(whiteLum > 0.95 && blackLum < 0.1,
                     "glyph luminance distinguishes white and dark menu bar icons")

        let brightCaptured = MenuBarOrganizerBackdrop(red: 0.95, green: 0.95, blue: 0.95)
        let darkCaptured = MenuBarOrganizerBackdrop(red: 0.08, green: 0.08, blue: 0.10)
        suite.expect(MenuBarOrganizerBackdrop.resolved(captured: olive, glyphLuminance: whiteLum, systemIsDark: false) == olive,
                     "captured menu bar color with healthy contrast is preserved directly")
        suite.expect(MenuBarOrganizerBackdrop.resolved(captured: brightCaptured, glyphLuminance: whiteLum, systemIsDark: false) == .fallbackDark,
                     "white icons guard against an overly bright captured backdrop by falling back to dark")
        suite.expect(MenuBarOrganizerBackdrop.resolved(captured: darkCaptured, glyphLuminance: blackLum, systemIsDark: true) == .fallbackLight,
                     "dark icons guard against an overly dark captured backdrop by falling back to light")
        suite.expect(MenuBarOrganizerBackdrop.resolved(captured: nil, glyphLuminance: whiteLum, systemIsDark: false) == .fallbackDark
                         && MenuBarOrganizerBackdrop.resolved(captured: nil, glyphLuminance: blackLum, systemIsDark: true) == .fallbackLight,
                     "missing backdrop capture chooses contrast from the captured glyph luminance")

        // Preview display sizing keeps wide menu bar items proportional and fallback app icons compact square.
        let widePreview = MenuBarOrganizerItemPreview(
            image: NSImage(cgImage: whiteGlyph, size: NSSize(width: 82, height: 24)),
            isMenuBarCapture: true,
            naturalSize: CGSize(width: 82, height: 24)
        )
        suite.expect(widePreview.displaySize(maxHeight: 34, maxWidth: 180) == CGSize(width: 82, height: 24),
                     "wide captured menu bar widgets keep their 1:1 native aspect ratio")

        let notchedPreview = MenuBarOrganizerItemPreview(
            image: NSImage(cgImage: whiteGlyph, size: NSSize(width: 40, height: 37)),
            isMenuBarCapture: true,
            naturalSize: CGSize(width: 40, height: 37)
        )
        let notchedSize = notchedPreview.displaySize(maxHeight: 40, maxWidth: 180)
        suite.expect(notchedSize == CGSize(width: 40, height: 37),
                     "notched display menu bar items render at native 1:1 size inside the 48pt strip")

        let fallbackIcon = MenuBarOrganizerItemPreview(
            image: NSImage(cgImage: whiteGlyph, size: NSSize(width: 512, height: 512)),
            isMenuBarCapture: false,
            naturalSize: CGSize(width: 22, height: 22)
        )
        suite.expect(fallbackIcon.displaySize() == CGSize(width: 22, height: 22),
                     "fallback app icons render at a compact 22x22 size")
    }

    private static func controlIcons(_ suite: TestSuite) {
        typealias Icon = MenuBarOrganizerControlIcon
        let alwaysAvailable: (String) -> Bool = { $0 != "not.a.real.symbol" }
        suite.expect(Icon.resolvedSymbolName(for: nil, collapsed: true, exists: alwaysAvailable) == "chevron.left"
                         && Icon.resolvedSymbolName(for: "", collapsed: false, exists: alwaysAvailable) == "chevron.right"
                         && Icon.resolvedSymbolName(for: "chevron", collapsed: true, exists: alwaysAvailable) == "chevron.left",
                     "empty or default preference resolves to directional chevrons")
        suite.expect(Icon.resolvedSymbolName(for: "chevron.2", collapsed: true, exists: alwaysAvailable) == "chevron.left.2"
                         && Icon.resolvedSymbolName(for: "chevron.2", collapsed: false, exists: alwaysAvailable) == "chevron.right.2"
                         && Icon.resolvedSymbolName(for: "arrow", collapsed: true, exists: alwaysAvailable) == "arrow.left"
                         && Icon.resolvedSymbolName(for: "arrow", collapsed: false, exists: alwaysAvailable) == "arrow.right",
                     "directional presets flip between collapsed and expanded states")
        suite.expect(Icon.resolvedSymbolName(for: "ellipsis", collapsed: true, exists: alwaysAvailable) == "ellipsis"
                         && Icon.resolvedSymbolName(for: "ellipsis", collapsed: false, exists: alwaysAvailable) == "ellipsis"
                         && Icon.resolvedSymbolName(for: "dot", collapsed: true, exists: alwaysAvailable) == "circle.fill"
                         && Icon.preset(for: "dot")?.symbolConfiguration != nil,
                     "ellipsis and dot presets stay symmetrical and dot uses a compact configuration")
        suite.expect(Icon.resolvedSymbolName(for: "  star.fill \n", collapsed: true, exists: alwaysAvailable) == "star.fill"
                         && Icon.customSymbolName(for: " star.fill ") == "star.fill"
                         && Icon.customSymbolName(for: "ellipsis") == "",
                     "custom SF Symbol names are trimmed and distinguished from built-in presets")
        suite.expect(Icon.resolvedSymbolName(for: "not.a.real.symbol", collapsed: true, exists: alwaysAvailable) == "chevron.left"
                         && Icon.resolvedSymbolName(for: "not.a.real.symbol", collapsed: false, exists: alwaysAvailable) == "chevron.right",
                     "unavailable custom symbols fall back to the default chevron")
        suite.expect(Icon.allCases.allSatisfy { Icon.image(for: $0.rawValue, collapsed: true, accessibilityDescription: nil) != nil
                                                && Icon.image(for: $0.rawValue, collapsed: false, accessibilityDescription: nil) != nil },
                     "every built-in organizer control icon preset renders on this Mac")
    }

    private static func floatingItems(_ suite: TestSuite) {
        typealias Items = MenuBarOrganizerFloatingItems
        let organizerPID: pid_t = 42
        let menuBar = CGRect(x: 0, y: 100, width: 1200, height: 24)
        let section = Items.Section(hiddenDivider: 1, alwaysHiddenDivider: 2, control: 11, menuBar: menuBar, ownerPID: organizerPID)
        func window(_ id: CGWindowID, x: CGFloat, y: CGFloat = 100, width: CGFloat = 24,
                    pid: pid_t = 73, onScreen: Bool = false) -> Items.Window {
            Items.Window(id: id, pid: pid, name: "item", owner: "test",
                         frame: CGRect(x: x, y: y, width: width, height: 24), onScreen: onScreen)
        }
        let hidden = window(1, x: -900, width: 2000, pid: organizerPID)
        let always = window(2, x: -1016, pid: organizerPID)
        let ordinary = window(3, x: -980)
        let next = window(4, x: -944)
        suite.expect(section.hidden(in: [hidden, always, window(3, x: -980, y: 103),
                                         window(4, x: -944, y: 104)]).map(\.id) == [3],
                     "floating bar accepts three points of vertical jitter but rejects four")
        let excluded = [window(5, x: -1040), window(6, x: 1120, onScreen: true),
                        window(7, x: -980, y: 0), window(8, x: -980, pid: organizerPID),
                        window(9, x: -915), window(10, x: -1008)]
        suite.expect(section.hidden(in: [next, always, ordinary, hidden] + excluded).map(\.id) == [3, 4],
                     "floating bar orders the current display's normal hidden items and excludes both neighboring sections")
        suite.expect(section.hidden(in: [hidden, ordinary]).isEmpty,
                     "an unverified always-hidden boundary leaves the floating bar empty")
        suite.expect(section.hidden(in: [always, ordinary]).isEmpty,
                     "an unverified normal-hidden boundary leaves the floating bar empty")
        suite.expect(section.hidden(in: [hidden, window(2, x: -880, pid: organizerPID), ordinary]).isEmpty,
                     "reversed dividers leave the floating bar empty")
        suite.expect(section.hidden(in: [hidden, window(2, x: -1016), ordinary]).isEmpty,
                     "another process cannot supply the always-hidden boundary")
        suite.expect(section.hidden(in: [window(1, x: 924, pid: organizerPID), always, ordinary]).isEmpty,
                     "a compact separator means the native section is open")
        let aliased = Items.Section(hiddenDivider: 1, alwaysHiddenDivider: 1, control: 11, menuBar: menuBar, ownerPID: organizerPID)
        suite.expect(aliased.hidden(in: [hidden, always, ordinary]).isEmpty,
                     "one divider cannot stand in for two section boundaries")
        suite.expect(section.restoreAnchor(for: ordinary, in: [next, always, ordinary, hidden]) == next,
                     "moving a hidden item records its immediate right neighbor for restoration")
        suite.expect(section.restoreAnchor(for: next, in: [next, always, ordinary, hidden]) == hidden,
                     "the rightmost item returns directly next to the hidden divider")
        suite.expect(section.restoreAnchor(for: ordinary, in: [next, always, hidden]) == nil,
                     "an item that disappeared after preview must never be moved")
        suite.expect(section.hasReturned(ordinary, before: next, in: [next, always, ordinary, hidden]),
                     "returning to the original immediate neighbor verifies native order")
        suite.expect(!section.hasReturned(ordinary, before: hidden, in: [next, always, ordinary, hidden]),
                     "returning anywhere in the hidden section is insufficient to verify order")
        suite.expect(section.liveReturnAnchor(next, in: [hidden, always, ordinary]) == hidden,
                     "when the original neighbor exits, fall back only to the verified hidden divider")
        let third = window(12, x: -920, width: 20)
        let hiddenThree = [ordinary, next, third, always, hidden]
        let multiAnchors = section.restoreAnchors(for: ordinary, in: hiddenThree)
        suite.expect(multiAnchors.map(\.id) == [4, 12, 1]
                         && section.liveReturnAnchor(from: multiAnchors, in: [ordinary, third, always, hidden]) == third,
                     "temporary restoration keeps two neighbors and falls back to the second neighbor when the first quits")
        let popupZone = CGRect(x: 0, y: 0, width: 1920, height: 42)
        let popupLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let statusLevel = Int(CGWindowLevelForKey(.statusWindow))
        let floatingLevel = Int(CGWindowLevelForKey(.floatingWindow))
        let normalLevel = Int(CGWindowLevelForKey(.normalWindow))
        suite.expect(Items.isPopupInterfaceWindow(layer: popupLevel, rect: CGRect(x: 1000, y: 24, width: 220, height: 300), menuZone: popupZone)
                         && Items.isPopupInterfaceWindow(layer: statusLevel, rect: CGRect(x: 1000, y: 24, width: 280, height: 320), menuZone: popupZone)
                         && Items.isPopupInterfaceWindow(layer: floatingLevel, rect: CGRect(x: 1000, y: 26, width: 320, height: 400), menuZone: popupZone)
                         && !Items.isPopupInterfaceWindow(layer: normalLevel, rect: CGRect(x: 1000, y: 26, width: 800, height: 600), menuZone: popupZone)
                         && !Items.isPopupInterfaceWindow(layer: floatingLevel, rect: CGRect(x: 1000, y: 300, width: 320, height: 400), menuZone: popupZone),
                     "popup interface detection recognizes native menus and bar-anchored floating popovers while ignoring regular windows")
        let rightArea = CGRect(x: 900, y: 98, width: 300, height: 28)
        let wideSpacer = window(1, x: -1200, width: 2000, pid: organizerPID)
        let alwaysDivider = window(2, x: -1250, pid: organizerPID)
        func compactToggle(endingAt x: CGFloat, pid: pid_t = 42, onScreen: Bool = true) -> Items.Window {
            window(11, x: x - MenuBarOrganizerLayout.controlWidth, width: MenuBarOrganizerLayout.controlWidth,
                   pid: pid, onScreen: onScreen)
        }
        let minimumEdge = rightArea.minX + MenuBarOrganizerLayout.controlWidth + ordinary.frame.width
        suite.expect(section.hasSafeSlot(for: ordinary, after: compactToggle(endingAt: minimumEdge), in: rightArea)
                     && !section.hasSafeSlot(for: ordinary, after: compactToggle(endingAt: minimumEdge - 1), in: rightArea),
                     "revealing a hidden icon requires space for both the icon and the shifted compact toggle")
        suite.expect(!section.hasSafeSlot(for: ordinary, after: compactToggle(endingAt: 1000, onScreen: false), in: rightArea)
                     && !section.hasSafeSlot(for: ordinary, after: compactToggle(endingAt: 1000, pid: 73), in: rightArea)
                     && !section.hasSafeSlot(for: ordinary, after: window(1, x: 962, width: 38, pid: organizerPID, onScreen: true), in: rightArea),
                     "reject an offscreen, foreign or non-toggle anchor during a floating reveal")
        let revealed = window(3, x: 950, onScreen: true)
        func safeAfterDrag(_ edge: CGFloat, pid: pid_t = 42) -> Bool {
            let live = [wideSpacer, alwaysDivider, compactToggle(endingAt: edge, pid: pid), revealed]
            return section.isSafelyRevealed(revealed, in: live, rightArea: rightArea)
        }
        suite.expect(safeAfterDrag(950) && !safeAfterDrag(937) && !safeAfterDrag(956)
                     && !safeAfterDrag(950, pid: 73),
                     "check the live compact toggle still fits and is owned and left of the icon before a temporary press")
        suite.expect(Items.matches(ordinary.frame.insetBy(dx: 4, dy: 1), window: ordinary.frame),
                     "an AX status button can be inset within its window")
        suite.expect(!Items.matches(next.frame, window: ordinary.frame),
                     "adjacent items of the same size cannot share an AX match")
        suite.expect(!Items.matches(ordinary.frame.insetBy(dx: -4, dy: 0), window: ordinary.frame),
                     "an overlapping AX item wider than the status window cannot match")
    }

    private static func floatingPlacement(_ suite: TestSuite) {
        let visible = CGRect(x: -1280, y: 0, width: 1280, height: 880)
        let anchor = CGRect(x: -200, y: 880, width: 24, height: 24)
        let size = CGSize(width: 200, height: 46)
        func placement(avoiding island: CGRect? = nil, size requestedSize: CGSize? = nil) -> CGRect? {
            MenuBarOrganizerFloatingBar.placement(size: requestedSize ?? size, within: visible,
                                                   anchor: anchor, avoiding: island)
        }
        let standard = placement()
        suite.expect(standard.map { visible.contains($0) && $0.maxY < anchor.minY && $0.maxX == anchor.maxX } == true,
                     "the floating bar stays on its display to the left of the primary display")
        let island = CGRect(x: -500, y: 790, width: 260, height: 114)
        suite.expect(placement(avoiding: island).map { visible.contains($0) && !$0.intersects(island)
                         && $0.maxY == standard?.maxY } == true,
                     "the floating bar shifts along the menu bar to avoid the pinned island")
        let wideIsland = CGRect(x: visible.minX, y: 700, width: visible.width, height: 204)
        suite.expect(placement(avoiding: wideIsland).map { visible.contains($0) && $0.maxY < wideIsland.minY } == true,
                     "the floating bar moves below a pinned island that leaves no room beside it")
        suite.expect(placement(avoiding: visible) == nil,
                     "native expansion remains available when no floating bar fits around the pinned island")
        suite.expect(placement(size: CGSize(width: 4000, height: size.height)).map { visible.contains($0) } == true,
                     "a wide icon row is constrained to the current display")
    }
}
