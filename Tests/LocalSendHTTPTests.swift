// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation
import Network

func testLocalSendHTTP() throws {
    typealias Parser = LocalSendHTTPParser
    struct Failure: Error { let line: Int }
    func check(_ condition: Bool, line: Int = #line) throws {
        if !condition { throw Failure(line: line) }
    }
    func reject(_ operation: () throws -> Void, line: Int = #line) throws {
        do { try operation() } catch is Parser.Failure { return }
        throw Failure(line: line)
    }
    func request(_ fields: String, route: String = "upload", method: String = "POST") -> Data {
        Data("\(method) /api/localsend/v2/\(route) HTTP/1.1\r\nHost: localhost\r\n\(fields)\r\n".utf8)
    }
    for (route, method) in [("cancel", "POST"), ("info", "GET")] {
        var parser = Parser()
        let head = try parser.readHead(request("", route: route, method: method))
        try check(head?.route == route && head?.length == 0)
    }
    // LocalSend 1.17 probes v1 even when both peers speak v2. Only GET info is compatible.
    var legacy = Parser()
    try check(try legacy.readHead(Data("GET /api/localsend/v1/info?fingerprint=mobile HTTP/1.1\r\n\r\n".utf8))?.route == "info")
    for route in ["info", "prepare-upload", "upload", "register", "cancel"] {
        var parser = Parser()
        try reject { _ = try parser.readHead(Data("POST /api/localsend/v1/\(route) HTTP/1.1\r\nContent-Length: 0\r\n\r\n".utf8)) }
    }
    for (route, method) in [("upload", "GET"), ("info", "POST"), ("other", "POST"),
                            ("cancel?a=1&%61=2", "POST"), ("cancel?token=%ZZ", "POST")] {
        var parser = Parser()
        try reject { _ = try parser.readHead(request("", route: route, method: method)) }
    }
    for fields in ["", "Content-Length: -1", "Content-Length: +2", "Content-Length: 9223372036854775808",
                   "Content-Length: 0\r\ncontent-length: 1", "Content-Length : 1", "Content-Length: 0\r\nExpect: unknown",
                   "Transfer-Encoding: gzip", "Transfer-Encoding: chunked\r\nContent-Length: 1"] {
        var parser = Parser()
        try reject { _ = try parser.readHead(request(fields + "\r\n")) }
    }
    var header = Parser()
    let padding = 32768 - request("Content-Length: 0\r\nX: \r\n").count
    let exact = request("Content-Length: 0\r\nX: " + String(repeating: "a", count: padding) + "\r\n")
    try check(try header.readHead(exact) != nil)
    var oversized = Parser()
    try reject { _ = try oversized.readHead(exact.dropLast(2) + Data("x\r\n".utf8)) }

    let chunked = request("transfer-encoding: Chunked\r\nExpect: 100-continue\r\n", route: "upload?token=a%2Bb%3D&fileId=1")
    var fragmented = Parser()
    var head: Parser.Head?
    for byte in chunked { head = try fragmented.readHead(Data([byte])) }
    guard let head else { throw Failure(line: #line) }
    try check(head.expectsContinue && head.query == ["token": "a+b=", "fileId": "1"])
    try fragmented.beginBody(head, limit: 5)
    var output = Data()
    let chunks = Data("2;x=1\r\nab\r\n3\r\ncde\r\n0\r\n\r\n".utf8)
    for (index, byte) in chunks.enumerated() {
        let done = try fragmented.readBody(Data([byte])) { output.append($0) }
        try check(done == (index == chunks.count - 1))
    }
    try check(output == Data("abcde".utf8))
    for invalid in ["2\r\nab\r\n4\r\n", "1\r\naXX", "0\r\nXX", "-1\r\n", "FFFFFFFFFFFFFFFF\r\n",
                    "\r\n", String(repeating: "a", count: 1024)] {
        var parser = Parser()
        try parser.beginBody(head, limit: 5)
        try reject { _ = try parser.readBody(Data(invalid.utf8)) { _ in } }
    }
    var fixed = Parser()
    let packet = request("Content-Length: 4\r\n") + Data([0, 255])
    guard let upload = try fixed.readHead(packet) else { throw Failure(line: #line) }
    try reject { try fixed.beginBody(upload, limit: 3) }
    try fixed.beginBody(upload, limit: 4)
    output.removeAll()
    try check(try !fixed.readBody(Data()) { output.append($0) })
    try check(output == Data([0, 255]))
    try check(try fixed.readBody(Data([1, 2])) { output.append($0) })
    try check(output == Data([0, 255, 1, 2]))
    var json = Parser()
    guard let register = try json.readHead(request("Content-Length: 262145\r\n", route: "register")) else {
        throw Failure(line: #line)
    }
    try reject { try json.beginBody(register, limit: .max) }
    var largePrepare = Parser()
    guard let prepareOk = try largePrepare.readHead(request("Content-Length: 350000\r\n", route: "prepare-upload")) else {
        throw Failure(line: #line)
    }
    try largePrepare.beginBody(prepareOk, limit: .max)
    var hugePrepare = Parser()
    guard let prepareTooBig = try hugePrepare.readHead(request("Content-Length: 4194305\r\n", route: "prepare-upload")) else {
        throw Failure(line: #line)
    }
    try reject { try hugePrepare.beginBody(prepareTooBig, limit: .max) }

    try check(LocalSendHTTPServer.ipv4Address(of: .ipv4(IPv4Address("192.168.1.5")!)) == "192.168.1.5")
    if let scoped = IPv4Address("169.254.1.2%en0") {
        try check(LocalSendHTTPServer.ipv4Address(of: .ipv4(scoped)) == "169.254.1.2")
    }
    try check(LocalSendHTTPServer.ipv4Address(of: .ipv6(IPv6Address("::ffff:192.168.1.5")!)) == "192.168.1.5")
    try check(LocalSendHTTPServer.ipv4Address(of: .ipv6(IPv6Address("::ffff:8.8.8.8")!)) == nil)
    try check(LocalSendHTTPServer.ipv4Address(of: .ipv4(IPv4Address("8.8.8.8")!)) == nil)
    try check(LocalSendHTTPServer.ipv4Address(of: .ipv6(IPv6Address("::1")!)) == nil)
}
