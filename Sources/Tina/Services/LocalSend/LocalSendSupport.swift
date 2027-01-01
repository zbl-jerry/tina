// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CommonCrypto
import CryptoKit
import Foundation
import Security

enum LocalSendSupport {
    static let previewLimit = 16 * 1024
    static let maxFileCount = 10_000
    static let prepareBodyLimit: Int64 = 4 * 1024 * 1024

    static func isIgnoredSystemFile(_ name: String) -> Bool {
        name == ".DS_Store" || name == ".localized" || name.hasPrefix("._")
    }

    static func parseHashtag(_ raw: String) -> UInt8? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("#") else { return nil }
        let suffix = trimmed.dropFirst()
        guard let octet = UInt8(suffix), String(octet) == suffix else { return nil }
        return octet
    }

    static func localHashtag(from ips: [String]) -> String? {
        for ip in ips where isLocalIP(ip) && !ip.hasPrefix("127.") {
            if let last = ip.split(separator: ".").last { return "#\(last)" }
        }
        return nil
    }

    static func validManualInput(_ input: String, hasLocalIP: Bool) -> Bool {
        if parseHashtag(input) != nil { return hasLocalIP }
        return validHost(input)
    }

    static func resolveManualTargets(_ input: String, localIPs: [String]) -> [String] {
        if let octet = parseHashtag(input) {
            var seen = Set<String>()
            var candidates: [String] = []
            for ip in localIPs where isLocalIP(ip) && !ip.hasPrefix("127.") {
                let parts = ip.split(separator: ".")
                guard parts.count == 4 else { continue }
                let target = "\(parts[0]).\(parts[1]).\(parts[2]).\(octet)"
                if target != ip, isLocalIP(target), seen.insert(target).inserted {
                    candidates.append(target)
                }
            }
            return candidates
        }
        return resolveLocalHost(input).map { [$0] } ?? []
    }

    static func activeIPv4Addresses() -> [String] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let head else { return [] }
        defer { freeifaddrs(head) }
        var seen = Set<String>()
        var result: [String] = []
        let required = UInt32(IFF_UP | IFF_RUNNING)
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        for node in sequence(first: head, next: { $0.pointee.ifa_next }) {
            let item = node.pointee
            guard item.ifa_flags & required == required,
                  item.ifa_flags & UInt32(IFF_LOOPBACK | IFF_POINTOPOINT) == 0,
                  let addr = item.ifa_addr, addr.pointee.sa_family == AF_INET else { continue }
            var sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
            guard inet_ntop(AF_INET, &sin, &buffer, socklen_t(INET_ADDRSTRLEN)) != nil else { continue }
            let ip = String(cString: buffer)
            if isLocalIP(ip) && !ip.hasPrefix("169.254.") && seen.insert(ip).inserted {
                result.append(ip)
            }
        }
        return result
    }

    static func isVPNActive() -> Bool {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let head else { return false }
        defer { freeifaddrs(head) }
        let required = UInt32(IFF_UP | IFF_RUNNING)
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        for node in sequence(first: head, next: { $0.pointee.ifa_next }) {
            let item = node.pointee
            guard item.ifa_flags & required == required, let addr = item.ifa_addr else { continue }
            let name = String(cString: item.ifa_name)
            guard name.hasPrefix("utun") || name.hasPrefix("ppp") || name.hasPrefix("ipsec") else { continue }
            if addr.pointee.sa_family == AF_INET {
                var sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                if inet_ntop(AF_INET, &sin, &buffer, socklen_t(INET_ADDRSTRLEN)) != nil {
                    let ip = String(cString: buffer)
                    if !ip.hasPrefix("169.254.") && !ip.hasPrefix("127.") { return true }
                }
            }
        }
        return false
    }

    static func formatISO8601(_ ts: timespec) -> String? {
        guard ts.tv_sec > 0 else { return nil }
        let date = Date(timeIntervalSince1970: Double(ts.tv_sec) + Double(ts.tv_nsec) / 1_000_000_000.0)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    static func parseISO8601(_ value: String) -> timespec? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        guard let date = withFraction.date(from: value) ?? standard.date(from: value) else { return nil }
        let interval = date.timeIntervalSince1970
        guard interval > 0, interval < 4_102_444_800 else { return nil }
        let sec = Int(interval)
        let nsec = Int((interval - Double(sec)) * 1_000_000_000.0)
        return timespec(tv_sec: sec, tv_nsec: max(0, min(999_999_999, nsec)))
    }

    static func sanitizedRelativePath(_ name: String) -> String? {
        let path = name.precomposedStringWithCanonicalMapping
        // Split on actual slash bytes even when a combining mark follows a slash.
        let parts = path.utf8.split(separator: 47, omittingEmptySubsequences: false)
        guard (1...32).contains(parts.count), parts.allSatisfy({ (1...255).contains($0.count) }),
              !path.unicodeScalars.contains(where: {
                  $0 == ":" || $0 == "\\" || $0.properties.generalCategory == .control
              }), parts.allSatisfy({ !$0.elementsEqual(".".utf8) && !$0.elementsEqual("..".utf8) }) else { return nil }
        return path
    }

    static func isLocalIP(_ ip: String) -> Bool {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4, parts.allSatisfy({ part in
            guard let octet = UInt8(part) else { return false }
            return String(octet) == part
        }), let first = UInt8(parts[0]), let second = UInt8(parts[1]) else { return false }
        return first == 10 || first == 127 || (first == 172 && (16...31).contains(second))
            || (first == 192 && second == 168) || (first == 169 && second == 254)
    }

    // Only resolve local mDNS hostnames. The pinned endpoint always uses the
    // validated numeric address, so it cannot change during the TLS request.
    static func validHost(_ host: String) -> Bool {
        if isLocalIP(host) || host == "localhost" { return true }
        guard host.lowercased().hasSuffix(".local"), host.utf8.count <= 253 else { return false }
        return host.split(separator: ".", omittingEmptySubsequences: false).allSatisfy { label in
            (1...63).contains(label.utf8.count) && label.first != "-" && label.last != "-"
                && label.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
        }
    }

    static func resolveLocalHost(_ host: String) -> String? {
        if isLocalIP(host) { return host }
        if host == "localhost" { return "127.0.0.1" }
        guard validHost(host) else { return nil }
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_STREAM
        var head: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host + ".", nil, &hints, &head) == 0, let head else { return nil }
        defer { freeaddrinfo(head) }
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        for node in sequence(first: head, next: { $0.pointee.ai_next }) {
            let entry = node.pointee
            guard getnameinfo(entry.ai_addr, entry.ai_addrlen, &buffer, socklen_t(buffer.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(cString: buffer)
            if isLocalIP(ip) { return ip }
        }
        return nil
    }

    static func deviceName(_ raw: String) -> String {
        String(raw.components(separatedBy: .newlines).joined().trimmingCharacters(in: .whitespaces).prefix(64))
    }

    static func effectiveDeviceName(defaults: UserDefaults = .standard) -> String {
        let configured = deviceName(defaults.string(forKey: DefaultsKey.localSendDeviceName) ?? "")
        if !configured.isEmpty { return configured }
        let host = deviceName(Host.current().localizedName ?? "Mac")
        return host.isEmpty ? "Mac" : host
    }

    static func message(_ files: [String: LocalSendFileDto]) -> String? {
        guard files.count == 1, let file = files.values.first, file.fileType == "text/plain",
              let text = file.preview, text.utf8.count <= previewLimit, text.utf8.count == file.size else { return nil }
        return text
    }

    static func revealTargets(urls: [URL], folder: URL?) -> [URL] {
        guard let folder else { return urls }
        let root = folder.standardizedFileURL.pathComponents
        var seen = Set<String>()
        var targets: [URL] = []
        for url in urls {
            let components = url.standardizedFileURL.pathComponents
            let target: URL
            if components.count > root.count && Array(components.prefix(root.count)) == root {
                target = folder.appendingPathComponent(components[root.count])
            } else {
                target = url
            }
            if seen.insert(target.path).inserted { targets.append(target) }
        }
        return targets
    }

    static func fileSystemPath(_ url: URL) throws -> String {
        let path = url.path
        guard url.isFileURL, path.hasPrefix("/"), !path.utf8.contains(0) else { throw LocalSendFailure.invalid }
        // Bypass only the system-owned aliases, never resolve user-controlled links.
        return path.hasPrefix("/var/") || path.hasPrefix("/tmp/") ? "/private" + path : path
    }

    static func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}

struct LocalSendPIN: Codable {
    private let algorithm: String
    private let iterations: UInt32
    private let salt: Data
    private let hash: Data
    private let createdAt: Date

    init(_ pin: String) throws {
        var bytes = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, 16, &bytes) == errSecSuccess else { throw LocalSendFailure.storage }
        algorithm = "PBKDF2-HMAC-SHA256"
        iterations = 100_000
        createdAt = Date()
        salt = Data(bytes)
        hash = try Self.derive(pin, salt: bytes, iterations: iterations)
    }

    func matches(_ pin: String) -> Bool {
        guard algorithm == "PBKDF2-HMAC-SHA256", iterations == 100_000, salt.count == 16, hash.count == 32,
              let candidate = try? Self.derive(pin, salt: Array(salt), iterations: iterations) else { return false }
        return timingsafe_bcmp(Array(hash), Array(candidate), 32) == 0
    }

    static func isValid(_ pin: String) -> Bool {
        (4...6).contains(pin.utf8.count) && pin.utf8.allSatisfy { (48...57).contains($0) }
    }

    private static func derive(_ pin: String, salt: [UInt8], iterations: UInt32) throws -> Data {
        guard isValid(pin) else { throw LocalSendFailure.invalid }
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pin, pin.utf8.count, salt, salt.count,
                                          CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations, &bytes, 32)
        guard status == kCCSuccess else { throw LocalSendFailure.storage }
        return Data(bytes)
    }
}
