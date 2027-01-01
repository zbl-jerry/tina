// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

private struct LocalSendTestError: Error {
    let line: Int
}

private func checkLocalSend(_ condition: Bool, line: Int = #line) throws {
    if !condition { throw LocalSendTestError(line: line) }
}

private func expectLocalSendFailure(_ expected: LocalSendFailure, line: Int = #line, _ run: () throws -> Void) throws {
    do { try run() }
    catch let error as LocalSendFailure where error == expected { return }
    throw LocalSendTestError(line: line)
}

func testLocalSendSupport() throws {
    let valid = LocalSendSupport.sanitizedRelativePath("A/e\u{301}.txt")
    try checkLocalSend(valid?.utf8.elementsEqual("A/é.txt".utf8) == true)
    for path in ["", "/a", "a/", "a//b", "../b", "a/./b", "a/..", "a:b", "a\\b", "a\0b", "a\nb",
                 String(repeating: "é", count: 128), String(repeating: "a/", count: 32) + "b"] {
        try checkLocalSend(LocalSendSupport.sanitizedRelativePath(path) == nil)
    }
    for ip in ["127.0.0.1", "10.0.0.0", "192.168.0.1", "172.16.0.1", "172.31.255.255", "169.254.1.2"] {
        try checkLocalSend(LocalSendSupport.isLocalIP(ip))
    }
    for ip in ["172.15.0.0", "172.32.1.2", "8.8.8.8", "::1", "localhost", "127.1", "010.0.0.1", "10.0.0.256",
               "10.0.0.1\0x", "10.0.0.1 ", "+10.0.0.1"] {
        try checkLocalSend(!LocalSendSupport.isLocalIP(ip))
    }
    try checkLocalSend(LocalSendSupport.deviceName(" \n A\r\nB \t") == "AB")
    try checkLocalSend(LocalSendSupport.deviceName(" \n").isEmpty)
    try checkLocalSend(LocalSendSupport.deviceName(String(repeating: "猫", count: 65)).count == 64)
    let nameSuiteID = "com.tina.tests.localsend.name.\(UUID().uuidString)"
    if let nameDefaults = UserDefaults(suiteName: nameSuiteID) {
        defer { nameDefaults.removePersistentDomain(forName: nameSuiteID) }
        try checkLocalSend(!LocalSendSupport.effectiveDeviceName(defaults: nameDefaults).isEmpty)
        nameDefaults.set("  Studio Mac \n", forKey: DefaultsKey.localSendDeviceName)
        try checkLocalSend(LocalSendSupport.effectiveDeviceName(defaults: nameDefaults) == "Studio Mac")
    }
    let revealRoot = URL(fileURLWithPath: "/tmp/downloads", isDirectory: true)
    let revealNested = [
        revealRoot.appendingPathComponent("Album/sub1/a.jpg"),
        revealRoot.appendingPathComponent("Album/sub2/b.jpg"),
        revealRoot.appendingPathComponent("note.txt"),
    ]
    try checkLocalSend(LocalSendSupport.revealTargets(urls: revealNested, folder: revealRoot)
                       == [revealRoot.appendingPathComponent("Album"), revealRoot.appendingPathComponent("note.txt")])
    for pin in ["", "123", "1234567", "１２３４", "123a"] {
        try checkLocalSend(!LocalSendPIN.isValid(pin))
        try expectLocalSendFailure(.invalid) { _ = try LocalSendPIN(pin) }
    }
    try checkLocalSend(["0123", "01234", "012345"].allSatisfy(LocalSendPIN.isValid))
    let encoded = try JSONEncoder().encode(LocalSendPIN("012345"))
    let pin = try JSONDecoder().decode(LocalSendPIN.self, from: encoded)
    try checkLocalSend(pin.matches("012345") && !pin.matches("012344") && !pin.matches("012345\0"))
    let other = try JSONEncoder().encode(LocalSendPIN("012345"))
    let salt = { (data: Data) in (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["salt"] as? String }
    try checkLocalSend(salt(encoded) != nil && salt(other) != salt(encoded))

    try checkLocalSend(LocalSendSupport.parseHashtag("#123") == 123
                       && LocalSendSupport.parseHashtag("#0") == 0
                       && LocalSendSupport.parseHashtag("#256") == nil
                       && LocalSendSupport.parseHashtag("123") == nil)
    try checkLocalSend(LocalSendSupport.localHashtag(from: ["127.0.0.1", "192.168.1.42"]) == "#42")
    try checkLocalSend(LocalSendSupport.validManualInput("#42", hasLocalIP: true)
                       && !LocalSendSupport.validManualInput("#42", hasLocalIP: false))
    try checkLocalSend(LocalSendSupport.resolveManualTargets("#99", localIPs: ["192.168.1.42", "10.0.0.5"])
                       == ["192.168.1.99", "10.0.0.99"])
    try checkLocalSend(LocalSendSupport.isIgnoredSystemFile(".DS_Store")
                       && LocalSendSupport.isIgnoredSystemFile("._photo.jpg")
                       && LocalSendSupport.isIgnoredSystemFile(".localized")
                       && !LocalSendSupport.isIgnoredSystemFile("photo.jpg"))

    let text = String(repeating: "é", count: 8192)
    for value in [text, text + "x"] {
        let plan = try LocalSendOutgoingFile.prepare(.text(value), cancelled: { false }, progress: { _ in })
        try checkLocalSend(plan.count == 1 && plan[0].url == nil && plan[0].data == Data(value.utf8))
        let dto = plan[0].dto
        try checkLocalSend(dto.fileName == dto.id + ".txt" && dto.size == value.utf8.count && dto.sha256 == nil)
        let hashed = try LocalSendOutgoingFile.prepare(.text(value), includeChecksum: true, cancelled: { false }, progress: { _ in })
        try checkLocalSend(hashed[0].dto.sha256?.count == 64)
        try checkLocalSend(dto.preview == (value == text ? text : nil))
        try checkLocalSend(LocalSendSupport.message([dto.id: dto]) == dto.preview)
        try checkLocalSend(LocalSendSupport.message(["a": dto, "b": dto]) == nil)
    }
    let mismatch = LocalSendFileDto(id: "1", fileName: "t.txt", size: 1, fileType: "text/plain", preview: "é")
    try checkLocalSend(LocalSendSupport.message(["1": mismatch]) == nil)
    let first = URL(fileURLWithPath: "/tmp/first"), second = URL(fileURLWithPath: "/tmp/second")
    try checkLocalSend(LocalSendPayload.selection([first, second, first]) == [first, second])
    try checkLocalSend(LocalSendPayload.selection([]) == nil)
    for invalid in ["file:///", "file://remote/tmp/sample", "file:///tmp/../secret", "https://example.com/file"] {
        try checkLocalSend(LocalSendPayload.selection([first, URL(string: invalid)!]) == nil)
    }
    try checkLocalSend(LocalSendPayload.capture(Data("hello".utf8)) == nil)
    try testLocalSendDisk()
}

private func testLocalSendDisk() throws {
    let manager = FileManager.default
    let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    defer { try? manager.removeItem(at: root) }
    let source = root.appendingPathComponent("Folder/sub", isDirectory: true)
    try manager.createDirectory(at: source, withIntermediateDirectories: true)
    let bytes = Data("abc".utf8)
    let original = source.appendingPathComponent("a.txt")
    try bytes.write(to: original)
    // System junk files inside directories must be skipped automatically.
    try Data("junk".utf8).write(to: source.appendingPathComponent(".DS_Store"))
    try Data("junk".utf8).write(to: source.appendingPathComponent("._a.txt"))
    try Data("junk".utf8).write(to: source.appendingPathComponent(".localized"))
    let expectedMTime = Date(timeIntervalSince1970: 1_700_000_000)
    try manager.setAttributes([.modificationDate: expectedMTime], ofItemAtPath: original.path)
    try manager.createSymbolicLink(at: source.appendingPathComponent("loop"), withDestinationURL: root)
    let urls = [root.appendingPathComponent("Folder")]
    let dirSource = try LocalSendSource(urls[0])
    let fileSource = try LocalSendSource(original)
    try checkLocalSend(dirSource.isDirectory && dirSource.size == 0)
    try checkLocalSend(!fileSource.isDirectory && fileSource.size == Int64(bytes.count))
    var progress = [Double]()
    let defaultPlan = try LocalSendOutgoingFile.prepare(.bind(urls), cancelled: { false }, progress: { progress.append($0) })
    try checkLocalSend(defaultPlan.count == 1 && progress.last == 1 && defaultPlan[0].dto.sha256 == nil
                       && defaultPlan[0].dto.metadata?.modified != nil)
    let plan = try LocalSendOutgoingFile.prepare(.bind(urls), includeChecksum: true, cancelled: { false }, progress: { _ in })
    try checkLocalSend(plan.count == 1 && plan[0].url?.resolvingSymlinksInPath() == original.resolvingSymlinksInPath())
    let dto = plan[0].dto
    try checkLocalSend(dto.fileName == "Folder/sub/a.txt" && dto.fileType == "text/plain")
    try checkLocalSend(dto.sha256 == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    // Partial retry skips already-uploaded relative paths.
    let secondFile = source.appendingPathComponent("b.txt")
    try Data("def".utf8).write(to: secondFile)
    let remainingPlan = try LocalSendOutgoingFile.prepare(.bind(urls), skipRelativePaths: ["Folder/sub/a.txt"],
                                                          cancelled: { false }, progress: { _ in })
    try checkLocalSend(remainingPlan.map(\.dto.fileName) == ["Folder/sub/b.txt"])
    try manager.removeItem(at: secondFile)
    try expectLocalSendFailure(.cancelled) {
        _ = try LocalSendOutgoingFile.prepare(.bind(urls), cancelled: { true }, progress: { _ in })
    }
    try expectLocalSendFailure(.tooManyFiles) {
        _ = try LocalSendOutgoingFile.prepare(.bind(Array(repeating: original, count: LocalSendSupport.maxFileCount + 1)),
                                              cancelled: { false }, progress: { _ in })
    }
    let selected = root.appendingPathComponent("selected.txt")
    try bytes.write(to: selected)
    let initial = try LocalSendPayload.bind([selected])
    try manager.moveItem(at: selected, to: root.appendingPathComponent("selected-moved.txt"))
    try Data("xyz".utf8).write(to: selected)
    guard case .files(let existing) = initial else { throw LocalSendTestError(line: #line) }
    let appended = try LocalSendPayload.bind([original], keeping: existing)
    for payload in [initial, appended] {
        try expectLocalSendFailure(.sourceChanged) {
            _ = try LocalSendOutgoingFile.prepare(payload, cancelled: { false }, progress: { _ in })
        }
    }
    let fresh = try LocalSendOutgoingFile.prepare(.bind([selected]), includeChecksum: true, cancelled: { false }, progress: { _ in })
    try checkLocalSend(fresh.count == 1 && fresh[0].dto.sha256 != dto.sha256)
    let large = root.appendingPathComponent("large")
    try Data().write(to: large)
    let handle = try FileHandle(forWritingTo: large)
    try handle.truncate(atOffset: 64 * 1024 * 1024 + 1)
    try handle.close()
    let big = try LocalSendOutgoingFile.prepare(.bind([large]), includeChecksum: true, cancelled: { false }, progress: { _ in })
    try checkLocalSend(big.first?.dto.size == 64 * 1024 * 1024 + 1 && big.first?.dto.sha256 == nil)

    func partials() throws -> [String] { try manager.contentsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".partial") } }
    try Data("existing".utf8).write(to: original)
    for i in 1...2 {
        let writer = try LocalSendWriter(folder: root, file: dto)
        try writer.write(bytes.prefix(1))
        LocalSendWriter.cleanup(folder: root)
        try checkLocalSend(partials().count == 1)
        try writer.write(bytes.dropFirst())
        let saved = try writer.finish()
        try checkLocalSend(saved.lastPathComponent == "a (\(i)).txt" && (try Data(contentsOf: saved)) == bytes)
        let attrs = try manager.attributesOfItem(atPath: saved.path)
        let savedMTime = attrs[.modificationDate] as? Date
        try checkLocalSend(savedMTime != nil && abs(savedMTime!.timeIntervalSince(expectedMTime)) < 2)
        try checkLocalSend(Data(contentsOf: original) == Data("existing".utf8))
    }
    let short = try LocalSendWriter(folder: root, file: dto)
    try expectLocalSendFailure(.invalid) { _ = try short.finish() }
    let long = try LocalSendWriter(folder: root, file: dto)
    try expectLocalSendFailure(.invalid) { try long.write(Data(count: 4)) }
    let corrupt = try LocalSendWriter(folder: root, file: dto)
    try corrupt.write(Data(count: 3))
    try expectLocalSendFailure(.checksum) { _ = try corrupt.finish() }
    let cancelled = try LocalSendWriter(folder: root, file: dto)
    cancelled.cancel()
    cancelled.cancel()
    try checkLocalSend(partials().isEmpty)
    let link = root.appendingPathComponent("link")
    try manager.createSymbolicLink(at: link, withDestinationURL: source)
    for name in ["link", "link/escaped"] {
        let file = LocalSendFileDto(id: "0", fileName: name, size: 0, fileType: "text/plain")
        try expectLocalSendFailure(.storage) { _ = try LocalSendWriter(folder: root, file: file).finish() }
    }
    try checkLocalSend(!manager.fileExists(atPath: source.appendingPathComponent("escaped").path))
    try checkLocalSend(partials().isEmpty)
    let inbox = root.appendingPathComponent("inbox", isDirectory: true)
    let moved = root.appendingPathComponent("moved", isDirectory: true)
    try manager.createDirectory(at: inbox, withIntermediateDirectories: false)
    let pending = try LocalSendWriter(folder: inbox, file: dto)
    try pending.write(bytes)
    try manager.moveItem(at: inbox, to: moved)
    try manager.createSymbolicLink(at: inbox, withDestinationURL: source)
    try expectLocalSendFailure(.storage) { _ = try pending.finish() }
    try checkLocalSend(manager.contentsOfDirectory(atPath: moved.path).isEmpty)
    try expectLocalSendFailure(.storage) { _ = try LocalSendWriter(folder: inbox, file: dto) }

    // A symlinked ancestor directory (e.g. ~/Downloads -> external SSD) must work for send and receive.
    let realParent = root.appendingPathComponent("real-parent", isDirectory: true)
    let linkedParent = root.appendingPathComponent("linked-parent")
    let nestedInbox = realParent.appendingPathComponent("drop", isDirectory: true)
    try manager.createDirectory(at: nestedInbox, withIntermediateDirectories: true)
    try manager.createSymbolicLink(at: linkedParent, withDestinationURL: realParent)
    let linkedInbox = linkedParent.appendingPathComponent("drop", isDirectory: true)
    let viaLinked = try LocalSendWriter(folder: linkedInbox, file: dto)
    try viaLinked.write(bytes)
    let savedViaLinked = try viaLinked.finish()
    try checkLocalSend(try Data(contentsOf: savedViaLinked) == bytes)
    let linkedPlan = try LocalSendOutgoingFile.prepare(.bind([savedViaLinked]), cancelled: { false }, progress: { _ in })
    try checkLocalSend(linkedPlan.count == 1 && (try linkedPlan[0].openSource()) != nil)

    let saved = root.appendingPathComponent("previous.txt")
    try manager.moveItem(at: original, to: saved)
    try bytes.write(to: original)
    try expectLocalSendFailure(.storage) { _ = try plan[0].openSource() }
    try manager.removeItem(at: original)
    try manager.createSymbolicLink(at: original, withDestinationURL: saved)
    try expectLocalSendFailure(.storage) { _ = try plan[0].openSource() }

    let fake = ".tina-localsend-\(UUID().uuidString).partial"
    try bytes.write(to: root.appendingPathComponent(fake))
    let stale = ".tina-localsend-\(UUID().uuidString).partial"
    let path = root.appendingPathComponent(stale).path
    try bytes.write(to: URL(fileURLWithPath: path))
    try checkLocalSend(setxattr(path, "com.tina.localsend.partial", stale, stale.utf8.count, 0, 0) == 0)
    LocalSendWriter.cleanup(folder: root)
    try checkLocalSend(partials() == [fake])
}
