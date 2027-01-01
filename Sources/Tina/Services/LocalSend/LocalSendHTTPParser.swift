// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

struct LocalSendHTTPParser {
    enum Failure: Error { case invalid, unknownRoute, consumer }
    struct Head {
        let route: String
        let query: [String: String]
        let length: Int64? // nil means chunked
        let expectsContinue: Bool
    }

    private var buffer = Data()
    private var scanned = 0
    private static let separator = Data("\r\n\r\n".utf8)
    private static let crlf = Data("\r\n".utf8)

    private mutating func takeLine(ending: Data, limit: Int) throws -> String? {
        let start = buffer.startIndex + max(0, scanned - ending.count + 1)
        guard let range = buffer.range(of: ending, in: start..<buffer.endIndex) else {
            guard buffer.count < limit else { throw Failure.invalid }
            scanned = buffer.count
            return nil
        }
        guard range.upperBound - buffer.startIndex <= limit,
              let line = String(data: buffer[..<range.lowerBound], encoding: .utf8) else { throw Failure.invalid }
        buffer.removeFirst(range.upperBound - buffer.startIndex)
        scanned = 0
        return line
    }

    mutating func readHead(_ data: Data) throws -> Head? {
        buffer.append(data)
        guard let text = try takeLine(ending: Self.separator, limit: 32 * 1024) else { return nil }
        let lines = text.components(separatedBy: "\r\n")
        let request = lines[0].components(separatedBy: " ")
        guard request.count == 3, request[2] == "HTTP/1.1",
              request[1].utf8.allSatisfy({ (33...126).contains($0) }), !request[1].contains("#") else { throw Failure.invalid }
        let target = request[1].split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        // LocalSend 1.17 uses v1/info for manual IP discovery, then switches to the returned version.
        let legacyInfo = request[0] == "GET" && target[0] == "/api/localsend/v1/info"
        let prefix = legacyInfo ? "/api/localsend/v1/" : "/api/localsend/v2/"
        let route = String(target[0].dropFirst(prefix.count))
        guard target[0].hasPrefix(prefix), ["info", "register", "prepare-upload", "upload", "cancel"].contains(route),
              request[0] == (route == "info" ? "GET" : "POST") else { throw Failure.unknownRoute }
        var query = [String: String]()
        if target.count == 2 {
            for pair in target[1].split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                guard parts.count == 2, let key = parts[0].removingPercentEncoding, !key.isEmpty,
                      let value = parts[1].removingPercentEncoding, query[key] == nil else { throw Failure.invalid }
                query[key] = value
            }
        }
        let fields = try Self.headers(lines)
        let length = try Self.length(fields, defaultLength: route == "cancel" || route == "info" ? 0 : nil)
        let expect = fields["expect"]
        guard expect == nil || expect == "100-continue", route != "info" || length == 0 else { throw Failure.invalid }
        return Head(route: route, query: query, length: length, expectsContinue: expect != nil)
    }

    private static func headers(_ lines: [String]) throws -> [String: String] {
        var fields = [String: String]()
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":"), colon != line.startIndex,
                  line[..<colon].utf8.allSatisfy({
                      (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0)
                          || "!#$%&'*+-.^_`|~".utf8.contains($0)
                  }),
                  line.utf8.allSatisfy({ $0 == 9 || ($0 >= 32 && $0 != 127) }) else { throw Failure.invalid }
            let key = line[..<colon].lowercased()
            guard ["content-length", "transfer-encoding", "expect"].contains(key) else { continue }
            guard fields[key] == nil else { throw Failure.invalid }
            fields[key] = line[line.index(after: colon)...].trimmingCharacters(in: CharacterSet(charactersIn: " \t")).lowercased()
        }
        return fields
    }

    private static func length(_ fields: [String: String], defaultLength: Int64?) throws -> Int64? {
        let length: Int64?
        if let encoding = fields["transfer-encoding"] {
            guard encoding == "chunked", fields["content-length"] == nil else { throw Failure.invalid }
            length = nil
        } else if let raw = fields["content-length"] {
            guard raw.utf8.allSatisfy({ (48...57).contains($0) }), let size = Int64(raw) else { throw Failure.invalid }
            length = size
        } else if let defaultLength {
            length = defaultLength
        } else { throw Failure.invalid }
        return length
    }

    private var responseStatus: Int?
    private var untilClose = false

    mutating func readResponse(_ data: Data, eof: Bool, body: inout Data) throws -> Int? {
        var payload = data
        if responseStatus == nil {
            buffer.append(data)
            guard let text = try takeLine(ending: Self.separator, limit: 32 * 1024) else { return nil }
            let lines = text.components(separatedBy: "\r\n")
            let statusLine = lines[0].split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false)
            guard statusLine.count >= 2, statusLine[0] == "HTTP/1.1" || statusLine[0] == "HTTP/1.0",
                  statusLine[1].utf8.count == 3, let status = Int(statusLine[1]), (200...599).contains(status)
            else { throw Failure.invalid }
            let fields = try Self.headers(lines)
            untilClose = status != 204 && fields["content-length"] == nil && fields["transfer-encoding"] == nil
            let length = try Self.length(fields, defaultLength: 0)
            guard status != 204 || length == 0 else { throw Failure.invalid }
            responseStatus = status
            try beginBody(length: length, limit: 512 * 1024)
            payload = buffer
            buffer = Data()
        }
        if untilClose {
            guard payload.count <= budget else { throw Failure.invalid }
            budget -= Int64(payload.count)
            body.append(payload)
            return eof ? responseStatus : nil
        }
        guard try readBody(payload, consume: { body.append($0) }) else { return nil }
        guard buffer.isEmpty else { throw Failure.invalid }
        return responseStatus
    }

    private enum Phase { case size, bytes(Int64), delimiter, end }
    private var phase = Phase.size
    private var budget: Int64 = 0
    private var chunked = false

    mutating func beginBody(_ head: Head, limit: Int64) throws {
        let cap: Int64
        switch head.route {
        case "upload": cap = limit
        case "prepare-upload": cap = min(limit, LocalSendSupport.prepareBodyLimit)
        default: cap = min(limit, 256 * 1024)
        }
        try beginBody(length: head.length, limit: cap)
    }

    private mutating func beginBody(length: Int64?, limit: Int64) throws {
        budget = limit
        guard (length ?? 0) <= budget else { throw Failure.invalid }
        chunked = length == nil
        if let length { phase = .bytes(length) }
    }

    mutating func readBody(_ data: Data, consume: (Data) throws -> Void) throws -> Bool {
        // Data.removeFirst advances the slice but can retain every prior byte
        // when appending. Only carry an unfinished framing line across reads.
        if buffer.isEmpty {
            buffer = data
        } else if !data.isEmpty {
            buffer = Data(buffer)
            buffer.append(data)
        }
        while true {
            switch phase {
            case .size:
                guard let line = try takeLine(ending: Self.crlf, limit: 1024) else { return false }
                guard line.utf8.allSatisfy({ (32...126).contains($0) }),
                      let size = line.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false).first,
                      size.allSatisfy(\.isHexDigit), let count = Int64(size, radix: 16), count <= budget else { throw Failure.invalid }
                phase = count == 0 ? .end : .bytes(count)
            case .bytes(let remaining):
                if remaining == 0 {
                    if !chunked { return true }
                    phase = .delimiter
                    continue
                }
                guard !buffer.isEmpty else { return false }
                let count = min(remaining, Int64(buffer.count))
                do { try consume(Data(buffer.prefix(Int(count)))) } catch { throw Failure.consumer }
                buffer.removeFirst(Int(count))
                budget -= count
                phase = .bytes(remaining - count)
            case .delimiter, .end:
                guard buffer.count >= 2 else { return false }
                guard buffer.starts(with: Self.crlf) else { throw Failure.invalid }
                buffer.removeFirst(2)
                if case .end = phase { return true }
                phase = .size
            }
        }
    }
}
