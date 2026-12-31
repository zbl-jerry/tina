// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import CryptoKit
import Foundation
import Security

/// A missing or unusable TLS identity never enables plaintext.
enum LocalSendCredentials {
    case https(LocalSendIdentity)
    case http(String)

    var transport: LocalSendTransport {
        switch self {
        case .https: return .https
        case .http: return .http
        }
    }

    var deviceID: String {
        switch self {
        case .https(let identity): return identity.fingerprint
        case .http(let id): return id
        }
    }

    static func load(for transport: LocalSendTransport, root: URL, defaults: UserDefaults = .standard,
                     reset: Bool = false) throws -> Self {
        if transport == .https { return .https(try LocalSendIdentity.load(root: root, reset: reset)) }
        if !reset, let id = defaults.string(forKey: DefaultsKey.localSendHTTPDeviceID),
           id.utf8.count == 64, id.allSatisfy(\.isHexDigit) { return .http(id) }
        let id = LocalSendSupport.hex(SHA256.hash(data: Data(UUID().uuidString.utf8))).uppercased()
        defaults.set(id, forKey: DefaultsKey.localSendHTTPDeviceID)
        return .http(id)
    }
}

/// SecIdentityCreate pairs the in-memory objects without importing either into a keychain.
struct LocalSendIdentity {
    let secIdentity: SecIdentity
    let fingerprint: String

    static func fingerprint(of trust: SecTrust) -> String? {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = chain.first, valid(leaf, skew: 600) else { return nil }
        return digest(leaf)
    }

    private static func digest(_ cert: SecCertificate) -> String {
        LocalSendSupport.hex(SHA256.hash(data: SecCertificateCopyData(cert) as Data)).uppercased()
    }

    static func valid(_ cert: SecCertificate, remaining: TimeInterval = 0, skew: TimeInterval = 0) -> Bool {
        let fields = [kSecOIDX509V1ValidityNotBefore, kSecOIDX509V1ValidityNotAfter]
        guard let issuer = SecCertificateCopyNormalizedIssuerSequence(cert),
              let subject = SecCertificateCopyNormalizedSubjectSequence(cert), CFEqual(issuer, subject),
              let values = SecCertificateCopyValues(cert, fields as CFArray, nil) as? [String: [String: Any]],
              let start = values[fields[0] as String]?[kSecPropertyKeyValue as String] as? Double,
              let end = values[fields[1] as String]?[kSecPropertyKeyValue as String] as? Double else { return false }
        let now = Date.timeIntervalSinceReferenceDate
        return start - skew <= now && now + remaining < end
    }

    static func load(root: URL?, reset: Bool = false) throws -> Self {
        guard let root, PrivateFileStore.createDirectory(at: root) else { throw LocalSendFailure.storage }
        let directory = root.appendingPathComponent("identity", isDirectory: true)
        let manager = FileManager.default
        if !reset && manager.fileExists(atPath: directory.path) {
            let current = try read(directory)
            if valid(current.1, remaining: 86400) { return current.0 }
        }
        let temp = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        guard PrivateFileStore.createDirectory(at: temp) else { throw LocalSendFailure.storage }
        defer { try? manager.removeItem(at: temp) }
        let config = """
        [req]
        distinguished_name=dn
        x509_extensions=v3
        prompt=no
        [dn]
        CN=LocalSend User
        [v3]
        basicConstraints=critical,CA:FALSE
        keyUsage=critical,digitalSignature,keyEncipherment
        extendedKeyUsage=serverAuth,clientAuth
        """
        let configURL = temp.appendingPathComponent("openssl.cnf")
        guard PrivateFileStore.write(Data(config.utf8), to: configURL) else { throw LocalSendFailure.storage }
        try openssl(["genrsa", "2048"], in: temp, to: "key.pem")
        try openssl(["req", "-new", "-x509", "-sha256", "-days", "3650", "-key", "key.pem",
                     "-config", "openssl.cnf"], in: temp, to: "cert.pem")
        try manager.removeItem(at: configURL)
        let (identity, cert) = try read(temp)
        guard valid(cert) else { throw LocalSendFailure.invalid }
        if manager.fileExists(atPath: directory.path) {
            guard renamex_np(temp.path, directory.path, UInt32(RENAME_SWAP)) == 0 else { throw LocalSendFailure.storage }
        } else {
            try manager.moveItem(at: temp, to: directory)
        }
        return identity
    }

    private static func read(_ directory: URL) throws -> (Self, SecCertificate) {
        func der(_ name: String) throws -> CFData {
            let pem = try String(contentsOf: directory.appendingPathComponent(name), encoding: .ascii)
            let body = pem.split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("-----") }
                .joined()
            guard !body.isEmpty, let data = Data(base64Encoded: body, options: .ignoreUnknownCharacters) else {
                throw LocalSendFailure.invalid
            }
            return data as CFData
        }
        let attrs = [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPrivate]
        guard let key = SecKeyCreateWithData(try der("key.pem"), attrs as CFDictionary, nil),
              let cert = SecCertificateCreateWithData(nil, try der("cert.pem")),
              let identity = makeIdentity(cert, key) else { throw LocalSendFailure.invalid }
        return (Self(secIdentity: identity, fingerprint: digest(cert)), cert)
    }

    private static func makeIdentity(_ cert: SecCertificate, _ key: SecKey) -> SecIdentity? {
        #if compiler(>=6.2)
        return SecIdentityCreate(nil, cert, key)
        #else
        // Xcode 16's SDK omits the declaration for this macOS 10.12+ function.
        typealias Create = @convention(c) (CFAllocator?, SecCertificate, SecKey) -> Unmanaged<SecIdentity>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2) /* RTLD_DEFAULT */,
                                 "SecIdentityCreate") else { return nil }
        return unsafeBitCast(symbol, to: Create.self)(nil, cert, key)?.takeRetainedValue()
        #endif
    }

    private static func openssl(_ arguments: [String], in directory: URL, to name: String) throws {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
        process.currentDirectoryURL = directory
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, !data.isEmpty,
              PrivateFileStore.write(data, to: directory.appendingPathComponent(name)) else { throw LocalSendFailure.storage }
    }
}
