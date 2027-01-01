// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import SwiftUI

final class WhiteboardPanel: NSPanel {
    override var canBecomeKey: Bool { !ignoresMouseEvents }
    override func performClose(_ sender: Any?) { ScreenshotWhiteboard.shared.finish() }
}

final class WhiteboardCanvas: NSView {
    let model: ScreenshotEditorModel
    private var drag = ScreenshotSupport.EditorDrag()
    private var lastPoint: CGPoint?
    private var owner: ScreenshotWhiteboard { .shared }
    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { true }

    init(model: ScreenshotEditorModel) {
        self.model = model
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    private var zoom: CGFloat {
        min(bounds.width / model.imageSize.width, bounds.height / model.imageSize.height)
    }

    private var imageRect: CGRect {
        let size = model.imageSize
        return CGRect(x: (bounds.width - size.width * zoom) / 2,
                      y: (bounds.height - size.height * zoom) / 2,
                      width: size.width * zoom, height: size.height * zoom)
    }

    private func drawInk(_ context: CGContext) {
        ScreenshotRenderer.drawAnnotations(model.annotations, in: context,
            blurSources: model.blurSources, imageSize: model.imageSize, scale: model.scale,
            annotationShadowsEnabled: model.annotationShadowsEnabled,
            spotlightDimStrength: model.spotlightDimStrength)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: imageRect)
        context.translateBy(x: imageRect.minX, y: imageRect.minY)
        context.scaleBy(x: zoom, y: zoom)
        if !owner.transparent {
            context.saveGState()
            context.translateBy(x: 0, y: model.imageSize.height)
            context.scaleBy(x: 1, y: -1)
            context.draw(model.baseImage, in: CGRect(origin: .zero, size: model.imageSize))
            context.restoreGState()
        }
        drawInk(context)
    }

    func rendered() -> CGImage? {
        let base = model.baseImage
        return ScreenshotWhiteboardSupport.bitmap(width: base.width, height: base.height) { context in
            context.draw(base, in: CGRect(origin: .zero, size: model.imageSize))
            context.translateBy(x: 0, y: model.imageSize.height)
            context.scaleBy(x: 1, y: -1)
            drawInk(context)
        }
    }

    private func pixel(_ location: CGPoint) -> CGPoint {
        CGPoint(x: min(model.imageSize.width, max(0, (location.x - imageRect.minX) / zoom)),
                y: min(model.imageSize.height, max(0, (location.y - imageRect.minY) / zoom)))
    }

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        guard imageRect.contains(location), !owner.desktop else { return }
        model.currentDisplayZoom = zoom
        drag.begin(at: location)
        let point = pixel(location)
        lastPoint = point
        model.beginDrag(at: point)
    }

    override func mouseDragged(with event: NSEvent) {
        guard lastPoint != nil else { return }
        let location = convert(event.locationInWindow, from: nil)
        drag.update(to: location)
        let point = pixel(location)
        lastPoint = point
        model.continueDrag(to: point)
    }

    override func mouseUp(with event: NSEvent) {
        guard lastPoint != nil else { return }
        let location = convert(event.locationInWindow, from: nil)
        drag.update(to: location)
        lastPoint = pixel(location)
        endStroke()
    }

    func endStroke() {
        guard let point = lastPoint else { return }
        lastPoint = nil
        model.endDrag(at: point, isTap: drag.isTap(for: model.tool))
        if let id = model.editingTextID { owner.editText(model, id: id) }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command), !owner.desktop else { return false }
        guard !event.isARepeat, lastPoint == nil else { return true }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "s": owner.save()
        case "c" where event.modifierFlags.contains(.shift): model.copiedMarks = model.picked
        case "v" where event.modifierFlags.contains(.shift): model.pasteMarks(model.copiedMarks)
        case "d": model.pasteMarks(model.picked)
        case "c": owner.copyCanvas()
        case "z": event.modifierFlags.contains(.shift) ? model.redo() : model.undo()
        case "w": owner.finish()
        case "p": owner.printCanvas()
        default: return false
        }
        return true
    }

    override func scrollWheel(with event: NSEvent) {
        guard !owner.desktop, lastPoint == nil, event.scrollingDeltaY != 0 else { return }
        let step = event.scrollingDeltaY > 0 ? 1 : -1
        if event.modifierFlags.contains(.option) {
            model.cycleNib(step)
        } else if model.tool != .redact && model.picked.first?.tool != .redact {
            model.pen.opacity = min(1, max(0.05, model.pen.opacity + CGFloat(step) * 0.05))
        }
    }

    override func keyDown(with event: NSEvent) {
        guard !owner.desktop, !event.isARepeat else { return }
        if event.keyCode == 53 {
            if lastPoint != nil { endStroke() } else { owner.finish() }
            return
        }
        guard lastPoint == nil else { return }
        let bindings = ScreenshotLocalShortcut.Bindings(
            UserDefaults.standard.string(forKey: ScreenshotLocalShortcut.storageKey))
        let input = GlobalShortcut(keyCode: Int64(event.keyCode), modifiers: .init(eventFlags: event.modifierFlags))
        let custom = bindings.owner(input, in: .editor)
        let original = ScreenshotLocalShortcut.original(input, in: .editor)
        if custom == nil, bindings.displaced(original, by: input),
           [.thinner, .thicker, .toggleLine, .increment, .decrement].contains(original) { return }
        let action = custom ?? original
        switch action {
        case .thinner, .thicker:
            model.cycleNib(action == .thinner ? -1 : 1)
            return
        case .toggleLine where model.tool == .line || model.tool == .arrow:
            model.tool = model.tool == .line ? .arrow : .line
            return
        case .decrement, .increment:
            if model.tool == .counter {
                let step = action == .decrement ? -1 : 1
                model.pen.start = min(9999, max(1, model.pen.start + step))
                return
            }
        default: break
        }
        if [51, 117].contains(event.keyCode) { model.deleteSelected(); return }
        let defaults = UserDefaults.standard
        if let tool = ScreenshotSupport.Tool.shortcutTool(
            keyCode: Int64(event.keyCode), modifiers: GlobalShortcutModifiers(eventFlags: event.modifierFlags),
            number: event.characters?.first.flatMap { Int(String($0)) },
            orderRaw: defaults.string(forKey: DefaultsKey.screenshotToolOrder),
            bindingsRaw: defaults.string(forKey: DefaultsKey.screenshotToolShortcuts),
            enabled: defaults.bool(forKey: DefaultsKey.screenshotToolShortcutsEnabled),
            capsLockOn: event.modifierFlags.contains(.capsLock)), ScreenshotWhiteboard.allowed(tool) {
            model.tool = tool
        }
    }
}

struct WhiteboardBar: View {
    @ObservedObject var owner: ScreenshotWhiteboard
    @ObservedObject var model: ScreenshotEditorModel
    @State private var inspecting = false
    private var s: ScreenshotFeatureStrings { owner.strings }
    private var labels: ScreenshotWhiteboardStrings { owner.labels }

    var body: some View {
        HStack(spacing: 8) {
            if owner.transparent {
                Button(action: owner.toggleDesktop) {
                    Label(owner.desktop ? labels.desktop : labels.draw,
                          systemImage: owner.desktop ? "cursorarrow" : "pencil")
                }
                .frame(width: 144)
                .help(owner.desktop ? labels.draw : labels.desktop)
                Button(owner.hidden ? labels.show : labels.hide,
                       systemImage: owner.hidden ? "eye.slash" : "eye", action: owner.toggleHidden)
                    .labelStyle(.iconOnly)
            }
            tools.frame(width: 118)
            Button(ScreenshotBrushStrings.current.styles, systemImage: "slider.horizontal.3") {
                inspecting.toggle()
            }
            .labelStyle(.iconOnly)
            .help(ScreenshotBrushStrings.current.styles)
            .popover(isPresented: $inspecting, arrowEdge: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ScreenshotBrushInspector(model: model, strings: s, whiteboard: true)
                        Button(s.done) { inspecting = false }
                    }.padding()
                }.frame(width: 390, height: 510)
            }
            Group {
                Button(L10n.shared.s.menuUndo, systemImage: "arrow.uturn.backward", action: model.undo)
                    .disabled(!model.canUndo)
                Button(L10n.shared.s.menuRedo, systemImage: "arrow.uturn.forward", action: model.redo)
                    .disabled(!model.canRedo)
                Button(L10n.shared.s.actionClear, systemImage: "trash", action: owner.clear)
                    .disabled(model.annotations.isEmpty)
            }.labelStyle(.iconOnly)
            Menu {
                Button(s.saveButton) { owner.save() }
                if owner.transparent { Button(labels.composite, action: owner.saveWithScreen) }
                Button(s.copyButton, action: owner.copyCanvas)
                Button(s.pinButton, action: owner.pin)
                Button(labels.printLabel, action: owner.printCanvas)
            } label: {
                Label(s.saveButton, systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
            }.fixedSize()
            Button(L10n.shared.s.menuClose, systemImage: "xmark.circle", action: owner.finish)
        }
        .padding(8)
        .fixedSize()
        .modifier(ScreenshotBrushMemory(model: model))
    }

    private var tools: some View {
        Menu {
            ForEach(ScreenshotSupport.Tool.ordered(from: UserDefaults.standard.string(
                forKey: DefaultsKey.screenshotToolOrder)), id: \.self) { tool in
                if ScreenshotWhiteboard.allowed(tool) {
                    Button(tool.screenshotTitle(s), systemImage: tool.screenshotSymbolName) { model.erasing = false; model.tool = tool }
                }
            }
            Text("\(s.toolBlur) / 🔍 · \(labels.source)").disabled(true)
            Toggle(s.blurStyleErase, isOn: $model.erasing)
            Button("\(FeatureStrings.hostsProfiles(L10n.shared.language).duplicate)  (⌘D)",
                   systemImage: "plus.square.on.square") { model.pasteMarks(model.picked) }
                .disabled(model.picked.isEmpty)
            if !owner.transparent { Button(s.pastedImage, action: owner.importImage) }
            Divider()
            Picker(s.colorLabel, selection: $model.color) {
                ForEach(model.palette.colors.compactMap(ScreenshotSupport.ColorID.init(rawValue:)), id: \.self) { color in
                    Text(s.watermarkColorName(color)).tag(color)
                }
            }
            Picker(s.strokeLabel, selection: $model.stroke) {
                ForEach(ScreenshotSupport.StrokeID.allCases, id: \.self) { stroke in
                    Text("\(Int(stroke.width)) pt").tag(stroke)
                }
            }
            Toggle(s.shadowLabel, isOn: $model.annotationShadowsEnabled)
        } label: {
            Label(model.erasing ? s.blurStyleErase : model.tool.screenshotTitle(s),
                  systemImage: model.erasing ? "eraser" : model.tool.screenshotSymbolName)
        }.fixedSize()
    }
}
