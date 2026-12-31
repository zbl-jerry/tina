// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit

/// The Command Bar explicitly requests the clipboard. A device's send buttons
/// only suggest content of the requested kind, once, while opening the sheet.
enum LocalSendClipboard: Equatable {
    enum Mode { case files, text, commandBar }
    case files([URL])
    case png(Data)
    case text(String)

    static func load(_ mode: Mode, then completion: @escaping (Self?) -> Void) {
        GeneralPasteboardAccess.shared.async(timeout: 2, { _ in
            read(from: NSPasteboard.general, mode: mode)
        }, then: completion)
    }

    static func read(from board: NSPasteboard, mode: Mode) -> Self? {
        let change = board.changeCount
        let types = board.types ?? []
        let names = types.map(\.rawValue)
        if mode != .commandBar {
            guard !ClipboardHistorySensitiveText.isConcealed(names),
                  !ClipboardHistorySensitiveText.isTransient(names) else { return nil }
        }
        let result: Self?
        // A Finder selection can also advertise its names as plain text.
        if types.contains(.fileURL) || names.contains("NSFilenamesPboardType") {
            guard mode != .text,
                  let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
                  let selection = LocalSendPayload.selection(urls) else { return nil }
            result = .files(selection)
        } else if mode != .text, let png = image(from: board, types: types) {
            result = .png(png)
        } else {
            guard mode != .files else { return nil }
            let text: String?
            if mode == .text, types.contains(.png) || types.contains(.tiff) {
                // Spreadsheet cells often include an image as well as tabular text.
                text = ClipboardHistoryPasteboardText.cellText(from: board, types: types)
            } else {
                text = board.string(forType: .string) ?? board.string(forType: .URL)
            }
            guard let text, !text.isEmpty else { return nil }
            if mode == .text {
                guard text.count <= ClipboardHistoryEditing.maxCharacters else { return nil }
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, !ClipboardHistorySensitiveText.looksSensitive(trimmed) else { return nil }
            }
            result = .text(text)
        }
        return board.changeCount == change ? result : nil
    }

    private static func image(from board: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Data? {
        if types.contains(.png), let png = board.data(forType: .png), !png.isEmpty { return png }
        guard types.contains(.tiff), let tiff = board.data(forType: .tiff),
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }
}
