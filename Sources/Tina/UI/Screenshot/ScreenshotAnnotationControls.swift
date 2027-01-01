// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI
import UniformTypeIdentifiers

struct ScreenshotAnnotationControls: View {
    @ObservedObject var model: ScreenshotEditorModel
    let controller: ScreenshotEditorController
    let strings: ScreenshotFeatureStrings
    let commit: () -> Void
    @State private var open = false
    @State private var comparing = false
    private var labels: ScreenshotAnnotationStrings { .current }

    var body: some View {
        HStack(spacing: 8) {
            if model.outputBlocked {
                HStack(spacing: 8) {
                    if model.refreshing {
                        ProgressView().controlSize(.small)
                    } else if let old = model.previousFrame {
                        Image(systemName: "eye.trianglebadge.exclamationmark")
                            .foregroundStyle(.orange)
                            .accessibilityHidden(true)
                        Text(labels.reviewBanner)
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                            .help("\(labels.reviewBanner) (\(old.image.width)×\(old.image.height) → \(model.baseImage.width)×\(model.baseImage.height))")
                        Button { comparing.toggle() } label: {
                            Image(systemName: "rectangle.lefthalf.inset.filled")
                        }
                        .help(labels.compare)
                        .accessibilityLabel(labels.compare)
                        .popover(isPresented: $comparing) {
                            if let original = model.previousPreview() {
                                Image(decorative: original, scale: 1).resizable().scaledToFit()
                                    .frame(width: 440, height: 300)
                            }
                        }
                        if let id = model.review.remaining.first {
                            HStack(spacing: 2) {
                                Button { model.nudgeReview(-1, 0) } label: { Image(systemName: "arrow.left") }
                                    .help("←").accessibilityLabel("←")
                                Button { model.nudgeReview(1, 0) } label: { Image(systemName: "arrow.right") }
                                    .help("→").accessibilityLabel("→")
                                Button { model.nudgeReview(0, -1) } label: { Image(systemName: "arrow.up") }
                                    .help("↑").accessibilityLabel("↑")
                                Button { model.nudgeReview(0, 1) } label: { Image(systemName: "arrow.down") }
                                    .help("↓").accessibilityLabel("↓")
                            }
                            Button("\(labels.review) (\(model.review.remaining.count))") {
                                model.review.approve(id)
                                model.selectedID = model.review.remaining.first
                            }
                            .buttonStyle(.borderedProminent)
                        } else {
                            Button(strings.done) { model.finishReview(accept: true) }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    Button(strings.cancel) { controller.cancelRefresh() }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.orange.opacity(0.45), lineWidth: 1))
            } else {
                Button { commit(); open.toggle() } label: { Image(systemName: "slider.horizontal.3") }
                    .accessibilityLabel(ScreenshotBrushStrings.current.styles)
                    .help(ScreenshotBrushStrings.current.styles)
                    .popover(isPresented: $open) { inspector }
                Button { commit(); model.hideNotes.toggle() } label: {
                    Image(systemName: model.hideNotes ? "eye.slash" : "eye")
                }
                .accessibilityLabel(ScreenshotBrushStrings.current.styles)
                Button { commit(); controller.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .help("F5")
                    .accessibilityLabel(labels.repair)
                if controller.onConfirm != nil {
                    Button(strings.done) { commit(); controller.confirm() }.buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button(strings.backdropImageButton) { open = false; controller.replaceFrame() }
                    Button(strings.pinButton + " + " + strings.backdropLabel) { controller.pin(withBackdrop: true) }
                }
                if AppFeature.screenOCR.isAvailable {
                    HStack {
                        Button(L10n.shared.s.ocrName) { open = false; controller.recognize(codes: false) }
                        Button(L10n.shared.s.qrScanName) { open = false; controller.recognize(codes: true) }
                    }
                }
                Divider()
                ScreenshotBrushInspector(model: model, strings: strings, whiteboard: false)
                Divider()
                Text(labels.warning).font(.caption).fixedSize(horizontal: false, vertical: true)
                Button(FeatureStrings.recentCaptures(L10n.shared.language).title) {
                    RecentCaptureService.shared.showHistoryWindow()
                }
            }.padding()
        }.frame(width: 390, height: 510)
    }

}

struct ScreenshotBrushInspector: View {
    @ObservedObject var model: ScreenshotEditorModel
    let strings: ScreenshotFeatureStrings
    let whiteboard: Bool
    private var labels: ScreenshotAnnotationStrings { .current }
    private var brush: ScreenshotBrushStrings { .current }
    @State private var candidate: ScreenshotAnnotationPalette?
    @State private var invalid: Int?

    var body: some View {
        objectTools
        Divider()
        palette
    }

    @ViewBuilder private var objectTools: some View {
        let tool = model.picked.first?.tool ?? model.tool
        HStack {
            Button("⌘⇧C") { model.copiedMarks = model.picked }.disabled(model.picked.isEmpty)
            Button("⌘⇧V") { model.pasteMarks(model.copiedMarks) }.disabled(model.copiedMarks.isEmpty)
            Button { model.pasteMarks(model.picked) } label: { Image(systemName: "plus.square.on.square") }
            Button { model.erasing.toggle() } label: {
                Image(systemName: model.erasing ? "eraser.fill" : "eraser")
            }
            if tool == .line || tool == .arrow {
                Button("⇄") { model.updateSelected { $0.points.reverse() } }
            }
        }
        if tool == .line { Toggle("⦿—⦿—⦿", isOn: $model.polyline) }
        if tool == .arrow { Toggle("↔", isOn: $model.pen.doubleArrow) }
        if [.rect, .ellipse, .line, .arrow, .freehand].contains(tool) {
            Picker(strings.strokeLabel, selection: $model.pen.pattern) {
                Text("━━━━").tag(ScreenshotAnnotationStyle.Pattern.solid)
                Text("━ ━ ━").tag(ScreenshotAnnotationStyle.Pattern.dashed)
                Text("• • • •").tag(ScreenshotAnnotationStyle.Pattern.dotted)
            }.pickerStyle(.segmented)
        }
        if [.highlight, .pixelate].contains(tool) {
            Picker(strings.strokeLabel, selection: $model.pen.shape) {
                Text(strings.toolRect).tag(ScreenshotAnnotationStyle.Shape.box)
                Text(strings.toolEllipse).tag(ScreenshotAnnotationStyle.Shape.oval)
                Text(strings.toolFreehand).tag(ScreenshotAnnotationStyle.Shape.brush)
            }
        }
        if tool == .pixelate {
            Button(labels.repair) { model.blurStyle = .erase }
        }
        if tool == .counter {
            Stepper("\(strings.toolCounter) #\(model.pen.group)", value: $model.pen.group, in: 1...99)
            Stepper("± \(model.pen.start)", value: $model.pen.start, in: 1...9999)
        }
        if [.text, .rect, .ellipse, .highlight, .sticker].contains(tool) {
            Slider(value: $model.pen.rotation, in: -180...180, step: 5) { Text(strings.watermarkRotationLabel) }
        }
        if tool == .text {
            Toggle(strings.backdropLabel, isOn: $model.pen.textBackground)
            Slider(value: $model.pen.outline, in: 0...12) { Text(strings.strokeLabel) }
            HStack {
                ForEach(ScreenshotSupport.ColorID.allCases, id: \.self) { color in
                    Button { model.pen.outlineColor = color.rawValue } label: { dot(color) }
                }
            }
        }
        if tool == .rect {
            Toggle(strings.backdropCornersLabel, isOn: $model.pen.rounded)
        }
        if tool == .rect && !whiteboard {
            Slider(value: $model.pen.magnification, in: 1...5, step: 0.25) { Text("🔍 ×") }
            if model.pen.magnification > 1 {
                Slider(value: $model.pen.bubbleOffset.x, in: -model.imageSize.width...model.imageSize.width) { Text("↔") }
                Slider(value: $model.pen.bubbleOffset.y, in: -model.imageSize.height...model.imageSize.height) { Text("↕") }
                Toggle(strings.toolLine, isOn: $model.pen.connector)
            }
        }
        if whiteboard {
            if tool == .arrow {
                Picker(strings.arrowStyleLabel, selection: $model.arrowStyle) {
                    ForEach(ScreenshotSupport.ArrowStyleID.allCases, id: \.self) { style in
                        Text(strings.arrowStyleTitle(style)).tag(style)
                    }
                }
            }
            if tool == .text {
                Picker(strings.fontSizeLabel, selection: $model.textSize) {
                    ForEach(ScreenshotSupport.textSizes, id: \.self) { size in Text("\(size)").tag(size) }
                }
            }
            HStack {
                Button(strings.sendBackward) { model.moveSelected(.backward) }
                Button(strings.bringForward) { model.moveSelected(.forward) }
            }.disabled(model.picked.isEmpty)
        }
        if ![.redact, .pixelate].contains(tool) {
            Slider(value: $model.pen.opacity, in: 0.05...1) { Text(strings.watermarkOpacityLabel) }
            Picker(strings.strokeLabel, selection: $model.stroke) {
                ForEach(ScreenshotSupport.StrokeID.allCases, id: \.self) { stroke in
                    Text("\(Int(stroke.width)) pt").tag(stroke)
                }
            }.pickerStyle(.segmented)
                .background(BrushWheel { model.cycleNib($0) })
            nibs
            Text(brush.wheel).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var nibs: some View {
        HStack {
            Text(brush.nib + " [ ]")
            Button("+") { model.nibs.append((model.color, model.stroke, model.pen)) }
                .disabled(model.nibs.count >= 5)
                .accessibilityLabel(brush.new + " " + brush.nib)
            ForEach(model.nibs.indices, id: \.self) { i in
                let nib = model.nibs[i]
                Button {
                    model.color = nib.0
                    model.stroke = nib.1
                    model.pen = nib.2
                } label: { dot(nib.0).opacity(nib.2.opacity) }
                .accessibilityLabel("\(brush.nib) \(i + 1) · \(strings.watermarkColorName(nib.0)) · \(Int(nib.1.width)) pt")
            }
            Button("−") { model.nibs.removeLast() }.disabled(model.nibs.isEmpty)
                .accessibilityLabel(strings.backdropDeletePreset + " " + brush.nib)
        }.controlSize(.small)
    }

    private func dot(_ id: ScreenshotSupport.ColorID) -> some View {
        Circle().fill(Color(nsColor: ScreenshotRenderer.nsColor(id))).frame(width: 16, height: 16)
            .overlay(Circle().strokeBorder(.secondary, lineWidth: 0.5))
            .accessibilityLabel(strings.watermarkColorName(id))
    }

    @ViewBuilder private var palette: some View {
        HStack {
            TextField(brush.palette, text: $model.palette.name)
            Button(brush.new) {
                let name = ScreenshotAnnotationPreferences.copyName(brush.palette, among: model.savedPalettes)
                model.palette = .init(name: name, colors: [model.color.rawValue])
                invalid = nil
            }
            Button(L10n.shared.s.shortcutReset) {
                model.palette.colors = ScreenshotSupport.ColorID.allCases.map(\.rawValue)
            }
        }
        HStack {
            ForEach(model.palette.colors, id: \.self) { color in
                Button { model.color = .sanitized(color) } label: {
                    dot(.sanitized(color)).padding(2)
                        .overlay(Circle().stroke(model.color.rawValue == color ? Color.primary : .clear))
                }.buttonStyle(.plain).draggable(color)
                    .dropDestination(for: String.self) { values, _ in
                        guard let first = values.first, let i = model.palette.colors.firstIndex(of: first),
                              let j = model.palette.colors.firstIndex(of: color) else { return false }
                        model.palette.colors.remove(at: i)
                        model.palette.colors.insert(first, at: j)
                        return true
                    }
                    .contextMenu {
                        Button(strings.sendBackward) { shift(color, -1) }
                            .disabled(color == model.palette.colors.first)
                        Button(strings.bringForward) { shift(color, 1) }
                            .disabled(color == model.palette.colors.last)
                        Button(L10n.shared.s.actionClear) { model.palette.colors.removeAll { $0 == color } }
                            .disabled(model.palette.colors.count == 1)
                    }
            }
            Menu("+") {
                ForEach(ScreenshotSupport.ColorID.allCases, id: \.self) { color in
                    Button { model.palette.colors.append(color.rawValue) } label: { Text(strings.watermarkColorName(color)) }
                        .disabled(model.palette.colors.contains(color.rawValue))
                }
            }.fixedSize().accessibilityLabel("+ " + strings.colorLabel)
        }.background(BrushWheel { step in
            guard ![.redact, .pixelate].contains(model.picked.first?.tool ?? model.tool) else { return }
            model.pen.opacity = min(1, max(0.05, model.pen.opacity + CGFloat(step) * 0.05))
        })
        HStack {
            Button(strings.saveButton) { savePalette(model.palette) }
            Menu(brush.palette + " (\(model.savedPalettes.count)/16)") {
                ForEach(model.savedPalettes, id: \.name) { item in
                    Button(item.name) { model.palette = item; invalid = nil }
                }
                Divider()
                Menu(strings.backdropDeletePreset) {
                    ForEach(model.savedPalettes, id: \.name) { item in
                        Button(item.name) { model.savedPalettes.removeAll { $0.name == item.name } }
                    }
                }
            }.disabled(model.savedPalettes.isEmpty)
        }
        HStack {
            Button(brush.load) { loadPalette() }
            Button(brush.export) { exportPalette() }
            if let data = try? JSONEncoder().encode(model.palette),
               (try? ScreenshotAnnotationPalette.decode(data, allowed: Self.colors)) != nil {
                ShareLink(item: SharedPalette(data: data), preview: SharePreview(model.palette.name)) {
                    Label(strings.shareButton, systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
                }
            }
        }
        if let invalid { Text("⚠ \(brush.invalid) · JSON #\(invalid)").foregroundStyle(.orange) }
        if let candidate {
            let existing = model.savedPalettes.first { $0.name == candidate.name }
            preview(existing ?? model.palette)
            preview(candidate, prefix: "→ ")
            HStack {
                if existing != nil {
                    Button(strings.saveButton) { savePalette(candidate) }
                }
                Button(strings.saveAsButton) { savePalette(candidate, asCopy: true) }
                Button(strings.cancel) { self.candidate = nil }
            }
        }
    }

    private func preview(_ palette: ScreenshotAnnotationPalette, prefix: String = "") -> some View {
        HStack {
            Text(prefix + palette.name)
            ForEach(palette.colors, id: \.self) { color in dot(.sanitized(color)) }
        }
    }

    private func shift(_ color: String, _ delta: Int) {
        guard let index = model.palette.colors.firstIndex(of: color),
              model.palette.colors.indices.contains(index + delta) else { return }
        model.palette.colors.swapAt(index, index + delta)
    }

    static let colors = Set(ScreenshotSupport.ColorID.allCases.map(\.rawValue))

    private func validated(_ data: Data) -> ScreenshotAnnotationPalette? {
        invalid = nil
        do {
            return try ScreenshotAnnotationPalette.decode(data, allowed: Self.colors)
        } catch {
            invalid = (error as? ScreenshotAnnotationPalette.Invalid)?.position ?? 0
            return nil
        }
    }

    private func savePalette(_ item: ScreenshotAnnotationPalette, asCopy: Bool = false) {
        guard let data = try? JSONEncoder().encode(item), var copy = validated(data) else { return }
        if !asCopy, let index = model.savedPalettes.firstIndex(where: { $0.name == item.name }) {
            model.savedPalettes[index] = copy
        } else {
            guard model.savedPalettes.count < ScreenshotAnnotationPreferences.paletteLimit else {
                invalid = 0
                return
            }
            copy.name = ScreenshotAnnotationPreferences.copyName(item.name, among: model.savedPalettes)
            model.savedPalettes.append(copy)
        }
        model.palette = copy
        candidate = nil
    }

    private func choose(_ panel: NSSavePanel) -> Bool {
        panel.level = .modalPanel
        let accepted = whiteboard ? ScreenshotWhiteboard.shared.choosePalette(panel) : panel.runModal() == .OK
        return accepted && AppFeature.screenshot.isAvailable
    }

    private func loadPalette() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard choose(panel), let url = panel.url else { return }
        candidate = nil
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              let handle = try? FileHandle(forReadingFrom: url) else { invalid = 0; return }
        defer { try? handle.close() }
        candidate = validated((try? handle.read(upToCount: 4097)) ?? Data())
    }

    private func exportPalette() {
        guard let data = try? JSONEncoder().encode(model.palette), validated(data) != nil else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = brush.palette + ".json"
        guard choose(panel), let url = panel.url else { return }
        do { try data.write(to: url, options: .atomic) } catch { invalid = 0 }
    }
}

private struct SharedPalette: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }
            .suggestedFileName("Palette.json")
    }
}

/// Popovers have a separate window from the editor's scroll monitor.
private struct BrushWheel: NSViewRepresentable {
    let step: (Int) -> Void

    final class Region: NSView {
        var step: ((Int) -> Void)?
        var monitor: Any?
        var last: TimeInterval = 0

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, let window = self.window, event.window === window,
                      self.visibleRect.contains(self.convert(event.locationInWindow, from: nil)),
                      event.scrollingDeltaY != 0 else { return event }
                if event.momentumPhase.isEmpty && event.timestamp - self.last > 0.08 {
                    self.last = event.timestamp
                    self.step?(event.scrollingDeltaY > 0 ? 1 : -1)
                }
                return nil
            }
        }
    }

    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ view: Region, context: Context) { view.step = step }
}

/// Attach to the host, so closing an inspector doesn't stop shortcut or
/// toolbar changes from being remembered.
struct ScreenshotBrushMemory: ViewModifier {
    @ObservedObject var model: ScreenshotEditorModel
    @AppStorage(ScreenshotAnnotationPreferences.key) private var raw = ""
    private typealias Preferences = ScreenshotAnnotationPreferences
    private typealias Nib = ScreenshotAnnotationNib

    private var preferences: Preferences {
        Preferences.decode(raw, colors: ScreenshotBrushInspector.colors,
                           strokes: Set(ScreenshotSupport.StrokeID.allCases.map(\.rawValue)),
                           tools: Set(ScreenshotSupport.Tool.editorTools.map(\.rawValue))) ?? Preferences()
    }

    private var brush: Nib {
        Nib(color: model.color.rawValue, stroke: model.stroke.rawValue,
            pattern: model.pen.pattern, opacity: model.pen.opacity)
    }

    private var nibs: [Nib] {
        model.nibs.map { Nib(color: $0.0.rawValue, stroke: $0.1.rawValue,
                             pattern: $0.2.pattern, opacity: $0.2.opacity) }
    }

    private func save(_ change: (inout Preferences) -> Void) {
        var next = preferences
        change(&next)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(next) else { return }
        let value = String(decoding: data, as: UTF8.self)
        if value != raw { raw = value }
    }

    private func restoreBrush() {
        guard model.selectedID == nil, let saved = preferences.brushes[model.tool.rawValue] else { return }
        model.color = .sanitized(saved.color)
        model.stroke = .sanitized(saved.stroke)
        model.pen = saved.applying(to: model.pen)
    }

    private func restoreLibrary() {
        let saved = preferences
        if let current = saved.current, model.palette != current { model.palette = current }
        if model.savedPalettes != saved.saved { model.savedPalettes = saved.saved }
        if nibs != saved.nibs { install(saved.nibs) }
    }

    private func install(_ items: [Nib]) {
        model.nibs = items.map {
            (.sanitized($0.color), .sanitized($0.stroke), $0.applying(to: model.pen))
        }
    }

    func body(content: Content) -> some View {
        content
            .onAppear { restoreLibrary(); restoreBrush() }
            .onChange(of: raw) { restoreLibrary() }
            .onChange(of: model.tool) { restoreBrush() }
            .onChange(of: model.pen) { if !model.nibs.isEmpty { install(nibs) } }
            .onChange(of: brush) {
                guard model.selectedID == nil, model.tool != .select, !model.outputBlocked else { return }
                save { $0.brushes[model.tool.rawValue] = brush }
            }
            .onChange(of: nibs) { save { $0.nibs = nibs } }
            .onChange(of: model.savedPalettes) { save { $0.saved = model.savedPalettes } }
            .onChange(of: model.palette) {
                guard let data = try? JSONEncoder().encode(model.palette),
                      (try? ScreenshotAnnotationPalette.decode(data, allowed: ScreenshotBrushInspector.colors)) != nil
                else { return }
                save { $0.current = model.palette }
            }
    }
}
