// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Carbon.HIToolbox
import CryptoKit
import Foundation

/// A standard time-based one-time password algorithm (RFC 6238). The raw
/// values match the names a setup link uses, so parsing and display read from
/// one place.
enum TOTPAlgorithm: String, Codable, CaseIterable, Identifiable {
    case sha1 = "SHA1"
    case sha256 = "SHA256"
    case sha512 = "SHA512"

    var id: String { rawValue }

    /// Accepts the spellings providers actually write, including the
    /// hyphenated form some setup pages use.
    init?(linkValue: String) {
        let normalized = linkValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: "-", with: "")
        self.init(rawValue: normalized)
    }
}

/// One saved account. The secret is deliberately absent: it lives in the
/// Keychain under the account's id, so this model can be encoded into the
/// preferences file without carrying the credential with it.
struct TOTPAccount: Identifiable, Codable, Equatable {
    static let maximumNameLength = 120
    static let allowedDigits = [6, 8]
    static let allowedPeriodRange = 1...3600

    var id: UUID
    var name: String
    var issuer: String
    var algorithm: TOTPAlgorithm
    var digits: Int
    var period: Int
    var shortcut: String?

    init(id: UUID = UUID(),
         name: String,
         issuer: String = "",
         algorithm: TOTPAlgorithm = .sha1,
         digits: Int = 6,
         period: Int = 30,
         shortcut: String? = nil) {
        self.id = id
        self.name = name
        self.issuer = issuer
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.shortcut = shortcut
    }

    /// Parsed global shortcut for pasting this code, or nil when unassigned or malformed.
    var globalShortcut: GlobalShortcut? {
        shortcut.flatMap(GlobalShortcut.init(storageValue:))
    }

    /// Primary label shown for the row, using `"{issuer} - {emailPrefix}"`
    /// when both are present and `name` does not already carry the issuer
    /// prefix, falling back to whichever side is non-empty.
    var displayName: String {
        let cleanName = TOTPSupport.sanitizeLabel(name)
        let cleanIssuer = TOTPSupport.sanitizeLabel(issuer)
        guard !cleanName.isEmpty else { return cleanIssuer }
        guard !cleanIssuer.isEmpty else { return cleanName }
        let issuerPrefix = "\(cleanIssuer) - "
        if cleanName.range(of: issuerPrefix, options: [.anchored, .caseInsensitive]) != nil {
            return cleanName
        }
        return TOTPSupport.defaultImportedName(account: cleanName, issuer: cleanIssuer)
    }

    var isWellFormed: Bool {
        let cleanName = TOTPSupport.sanitizeLabel(name)
        let cleanIssuer = TOTPSupport.sanitizeLabel(issuer)
        return !(cleanName.isEmpty && cleanIssuer.isEmpty)
            && cleanName.count <= Self.maximumNameLength
            && cleanIssuer.count <= Self.maximumNameLength
            && Self.allowedDigits.contains(digits)
            && Self.allowedPeriodRange.contains(period)
    }
}

/// The parts of a parsed `otpauth://totp/...` link, before an account id is
/// assigned. `secret` stays in memory only for the length of the add flow.
struct TOTPImportedAccount: Equatable {
    let name: String
    let issuer: String
    let secret: Data
    let algorithm: TOTPAlgorithm
    let digits: Int
    let period: Int

    var account: TOTPAccount {
        TOTPAccount(name: name, issuer: issuer,
                    algorithm: algorithm, digits: digits, period: period)
    }
}

/// Why a setup link or a manual entry could not be accepted. No case carries
/// the secret or the link text: errors are shown to the person and may end up
/// in a log, and neither belongs there.
enum TOTPError: Error, Equatable {
    case notOTPAuth
    case unsupportedType
    case missingSecret
    case invalidSecret
    case invalidDigits
    case invalidPeriod
    case invalidAlgorithm
    case invalidLabel
    case malformed
    case invalidName
    case storageFailed
}

/// One entry in an unencrypted TOTP backup file.
struct TOTPBackupEntry: Codable, Equatable {
    var name: String
    var issuer: String
    var secret: String
    var algorithm: TOTPAlgorithm
    var digits: Int
    var period: Int
    var shortcut: String?

    init(name: String,
         issuer: String = "",
         secret: String,
         algorithm: TOTPAlgorithm = .sha1,
         digits: Int = TOTPSupport.defaultDigits,
         period: Int = TOTPSupport.defaultPeriod,
         shortcut: String? = nil) {
        self.name = name
        self.issuer = issuer
        self.secret = secret
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.shortcut = shortcut
    }
}

/// Plaintext JSON envelope written by Export and accepted by Import.
struct TOTPBackupDocument: Codable, Equatable {
    static let currentVersion = 1

    var version: Int
    var accounts: [TOTPBackupEntry]
}

/// A validated account parsed from a backup file, ready to be added to the service.
struct TOTPBackupImportedAccount: Equatable {
    let account: TOTPImportedAccount
    let shortcut: GlobalShortcut?
}

enum TOTPBackupImportError: Error, Equatable {
    case invalidFile
    case unsupportedVersion
    case noAccounts
}

struct TOTPBackupImportSummary: Equatable {
    let imported: Int
    let skipped: Int
    let failed: Int
}

/// Where secrets live. The app defaults to a local owner-only file store with
/// one-time migration from legacy Keychain items; tests use an in-memory double.
protocol TOTPSecretStore {
    func secret(for id: UUID) -> Data?
    func save(_ secret: Data, for id: UUID) -> Bool
    /// False only when the item may still exist. The row is kept in that case,
    /// so the list never claims a secret was removed while it is on the Mac.
    @discardableResult
    func delete(_ id: UUID) -> Bool
}

/// Why the per-account paste hotkeys can or cannot register or fire right now.
/// The Carbon service evaluates this before every attempt so the guard order
/// and the diagnostic token written to the log stay in one place.
enum TOTPHotkeyGate: String, Equatable {
    case ready
    case featureUnavailable = "feature_unavailable"
    case stopped = "not_running"
    case recordingShortcut = "shortcut_capture"

    static func evaluate(running: Bool,
                         featureAvailable: Bool,
                         recordingShortcut: Bool) -> TOTPHotkeyGate {
        if !featureAvailable { return .featureUnavailable }
        if !running { return .stopped }
        if recordingShortcut { return .recordingShortcut }
        return .ready
    }
}

/// Everything about the authenticator that can be decided without a window or
/// a keychain: Base32, the `otpauth` grammar and the RFC 6238 calculation.
/// The service adds persistence around it.
enum TOTPSupport {
    static let defaultDigits = 6
    static let defaultPeriod = 30
    static let maximumSecretBytes = 128
    static let minimumSecretBytes = 5
    static let maximumLinkLength = 4096

    private static let recognizedParameters: Set<String> = [
        "secret", "issuer", "algorithm", "digits", "period",
    ]

    private static let base32Alphabet: [Character: UInt8] = {
        var map: [Character: UInt8] = [:]
        for (index, scalar) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".unicodeScalars.enumerated() {
            map[Character(scalar)] = UInt8(index)
        }
        return map
    }()

    // MARK: - Base32 (RFC 4648)

    /// Decodes a Base32 secret as providers write it in setup links. Case,
    /// spaces and hyphens are tolerated because people paste keys by hand;
    /// padding is accepted only at the end. Nil means the text is not Base32.
    static func base32Decode(_ input: String) -> Data? {
        var cleaned = String()
        cleaned.reserveCapacity(input.count)
        var sawPadding = false
        for character in input.uppercased() {
            if character.isWhitespace || character == "-" { continue }
            if character == "=" {
                sawPadding = true
                continue
            }
            if sawPadding { return nil }
            cleaned.append(character)
        }
        guard !cleaned.isEmpty, cleaned.count <= maximumLinkLength else { return nil }

        var buffer: UInt32 = 0
        var bitCount = 0
        var output = Data()
        output.reserveCapacity(cleaned.count * 5 / 8)
        for character in cleaned {
            guard let value = base32Alphabet[character] else { return nil }
            buffer = (buffer << 5) | UInt32(value)
            bitCount += 5
            if bitCount >= 8 {
                bitCount -= 8
                output.append(UInt8((buffer >> UInt32(bitCount)) & 0xff))
                buffer &= bitCount == 0 ? 0 : (1 << UInt32(bitCount)) - 1
            }
        }
        return output.isEmpty ? nil : output
    }

    /// Encodes bytes as unpadded Base32. Used only to put a parsed link's
    /// secret back into the manual form, so the person can review what will be
    /// saved.
    static func base32Encode(_ data: Data) -> String {
        guard !data.isEmpty else { return "" }
        var output = String()
        output.reserveCapacity((data.count * 8 + 4) / 5)
        var buffer: UInt32 = 0
        var bitCount = 0
        for byte in data {
            buffer = (buffer << 8) | UInt32(byte)
            bitCount += 8
            while bitCount >= 5 {
                bitCount -= 5
                let index = Int((buffer >> UInt32(bitCount)) & 0x1f)
                output.append(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")[index])
            }
            buffer &= bitCount == 0 ? 0 : (1 << UInt32(bitCount)) - 1
        }
        if bitCount > 0 {
            let index = Int((buffer << UInt32(5 - bitCount)) & 0x1f)
            output.append(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")[index])
        }
        return output
    }

    // MARK: - RFC 6238

    /// The number of whole time steps since the Unix epoch.
    static func counter(at date: Date, period: Int) -> UInt64 {
        let cycle = max(1, period)
        let seconds = date.timeIntervalSince1970
        guard seconds > 0 else { return 0 }
        return UInt64(floor(seconds / Double(cycle)))
    }

    /// Whole seconds left in the current step. The value is `period` at the
    /// instant a step begins, so a countdown never shows zero while the code
    /// on screen still works.
    static func secondsRemaining(at date: Date, period: Int) -> Int {
        let cycle = max(1, period)
        let seconds = max(0, floor(date.timeIntervalSince1970))
        let elapsed = Int(seconds.truncatingRemainder(dividingBy: Double(cycle)))
        return cycle - elapsed
    }

    /// Generates the code for a counter with HMAC and dynamic truncation, the
    /// calculation RFC 6238 specifies on top of RFC 4226.
    static func code(secret: Data, counter: UInt64, digits: Int, algorithm: TOTPAlgorithm) -> String {
        guard !secret.isEmpty, let modulus = modulus(for: digits) else { return "" }
        var bigEndianCounter = counter.bigEndian
        let message = withUnsafeBytes(of: &bigEndianCounter) { Data($0) }
        let key = SymmetricKey(data: secret)
        let mac: Data
        switch algorithm {
        case .sha1:
            mac = Data(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: key))
        case .sha256:
            mac = Data(HMAC<SHA256>.authenticationCode(for: message, using: key))
        case .sha512:
            mac = Data(HMAC<SHA512>.authenticationCode(for: message, using: key))
        }
        guard mac.count >= 20 else { return "" }
        let offset = Int(mac[mac.count - 1] & 0x0f)
        guard offset + 4 <= mac.count else { return "" }
        let value = (UInt32(mac[offset] & 0x7f) << 24)
            | (UInt32(mac[offset + 1]) << 16)
            | (UInt32(mac[offset + 2]) << 8)
            | UInt32(mac[offset + 3])
        let number = UInt64(value) % modulus
        let text = String(number)
        return String(repeating: "0", count: max(0, digits - text.count)) + text
    }

    static func code(secret: Data, at date: Date, digits: Int, period: Int,
                     algorithm: TOTPAlgorithm) -> String {
        code(secret: secret,
             counter: counter(at: date, period: period),
             digits: digits,
             algorithm: algorithm)
    }

    private static func modulus(for digits: Int) -> UInt64? {
        switch digits {
        case 6: return 1_000_000
        case 8: return 100_000_000
        default: return nil
        }
    }

    // MARK: - Display

    /// Splits a code in half for reading, as authenticator apps do. The
    /// clipboard receives the ungrouped digits.
    static func grouped(_ code: String) -> String {
        guard code.count > 1 else { return code }
        let middle = code.index(code.startIndex, offsetBy: code.count / 2)
        return code[..<middle] + " " + code[middle...]
    }

    /// The dots a row shows before the person reveals the code.
    static func maskedCode(digits: Int) -> String {
        let count = max(1, digits)
        guard count > 1 else { return "•" }
        let half = count / 2
        let left = String(repeating: "•", count: half)
        let right = String(repeating: "•", count: count - half)
        return left + " " + right
    }

    // MARK: - Setup links

    /// Parses the `otpauth://totp/...` link a service shows next to its QR
    /// code. Unknown parameters are ignored for forward compatibility; a
    /// duplicated parameter is refused, because silently choosing one would
    /// hide that the two disagree.
    static func parse(_ raw: String) -> Result<TOTPImportedAccount, TOTPError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(.notOTPAuth) }
        guard trimmed.count <= maximumLinkLength else { return .failure(.malformed) }
        guard let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "otpauth"
        else { return .failure(.notOTPAuth) }
        guard components.host?.lowercased() == "totp" else { return .failure(.unsupportedType) }

        var parameters: [String: String] = [:]
        for item in components.queryItems ?? [] {
            let key = item.name.lowercased()
            guard recognizedParameters.contains(key) else { continue }
            guard parameters[key] == nil else { return .failure(.malformed) }
            parameters[key] = item.value ?? ""
        }

        guard let rawSecret = parameters["secret"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !rawSecret.isEmpty
        else { return .failure(.missingSecret) }
        guard let secret = base32Decode(rawSecret),
              secret.count >= minimumSecretBytes,
              secret.count <= maximumSecretBytes
        else { return .failure(.invalidSecret) }

        let encodedPath = components.percentEncodedPath
        let decodedPath = encodedPath.removingPercentEncoding ?? encodedPath
        var label = decodedPath
        if label.hasPrefix("/") { label.removeFirst() }

        var issuerFromLabel = ""
        var account = label
        if let colon = label.firstIndex(of: ":") {
            issuerFromLabel = String(label[..<colon])
            account = String(label[label.index(after: colon)...])
        }
        account = sanitizeLabel(account)
        issuerFromLabel = sanitizeLabel(issuerFromLabel)
        let issuerFromQuery = sanitizeLabel(parameters["issuer"] ?? "")
        let issuer = issuerFromQuery.isEmpty ? issuerFromLabel : issuerFromQuery
        let name = defaultImportedName(account: account, issuer: issuer)
        guard !name.isEmpty else { return .failure(.invalidLabel) }

        let algorithm: TOTPAlgorithm
        if let raw = parameters["algorithm"], !raw.isEmpty {
            guard let parsed = TOTPAlgorithm(linkValue: raw) else {
                return .failure(.invalidAlgorithm)
            }
            algorithm = parsed
        } else {
            algorithm = .sha1
        }

        let digits: Int
        if let raw = parameters["digits"], !raw.isEmpty {
            guard let parsed = Int(raw), TOTPAccount.allowedDigits.contains(parsed) else {
                return .failure(.invalidDigits)
            }
            digits = parsed
        } else {
            digits = defaultDigits
        }

        let period: Int
        if let raw = parameters["period"], !raw.isEmpty {
            guard let parsed = Int(raw),
                  TOTPAccount.allowedPeriodRange.contains(parsed)
            else { return .failure(.invalidPeriod) }
            period = parsed
        } else {
            period = defaultPeriod
        }

        return .success(TOTPImportedAccount(name: name, issuer: issuer, secret: secret,
                                           algorithm: algorithm, digits: digits, period: period))
    }

    /// Trims a label and drops control characters, which would otherwise be
    /// pasted into a row or a settings file. Length is capped so one link
    /// cannot make the list unusable.
    static func sanitizeLabel(_ raw: String) -> String {
        let filtered = raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
        let text = String(String.UnicodeScalarView(filtered))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count > TOTPAccount.maximumNameLength else { return text }
        return String(text.prefix(TOTPAccount.maximumNameLength))
    }

    /// Builds the default display name for an imported setup link using
    /// `"{issuer} - {emailPrefix}"` when an issuer is present, extracting the
    /// local part before `@` for email account labels.
    static func defaultImportedName(account: String, issuer: String) -> String {
        let cleanAccount = sanitizeLabel(account)
        let cleanIssuer = sanitizeLabel(issuer)
        guard !cleanIssuer.isEmpty else { return cleanAccount }
        let accountPart = emailPrefix(from: cleanAccount)
        if accountPart.isEmpty
            || accountPart.caseInsensitiveCompare(cleanIssuer) == .orderedSame {
            return cleanIssuer
        }
        return sanitizeLabel("\(cleanIssuer) - \(accountPart)")
    }

    /// Returns the prefix before the first `@` when non-empty, otherwise
    /// returns `account` unchanged (e.g. a leading-`@` handle).
    static func emailPrefix(from account: String) -> String {
        guard let atIndex = account.firstIndex(of: "@") else { return account }
        let prefix = account[..<atIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        return prefix.isEmpty ? account : prefix
    }

    /// Whether a manually typed name is usable. The secret is validated by the
    /// service through `base32Decode`, so both entry paths share one rule.
    static func validatedName(_ name: String, issuer: String) -> String? {
        let cleanName = sanitizeLabel(name)
        let cleanIssuer = sanitizeLabel(issuer)
        guard !(cleanName.isEmpty && cleanIssuer.isEmpty) else { return nil }
        return cleanName.isEmpty ? cleanIssuer : cleanName
    }

    // MARK: - QR payloads

    /// Picks the first valid `otpauth://totp/...` account among decoded QR
    /// payloads. When none parses as TOTP but at least one began with
    /// `otpauth://`, returns that specific error so the user sees why it was
    /// refused (for instance, HOTP or a malformed secret). Returns nil when
    /// none of the payloads is an otpauth link.
    static func importFromQRPayloads(_ payloads: [String]) -> Result<TOTPImportedAccount, TOTPError>? {
        var firstOTPAuthError: TOTPError?
        for payload in payloads {
            for candidate in payload.split(whereSeparator: \.isNewline) {
                switch parse(String(candidate)) {
                case .success(let imported):
                    return .success(imported)
                case .failure(.notOTPAuth):
                    continue
                case .failure(let error):
                    if firstOTPAuthError == nil { firstOTPAuthError = error }
                }
            }
        }
        return firstOTPAuthError.map(Result.failure)
    }

    // MARK: - Recommended shortcuts

    /// Recommended paste shortcuts: Command + Shift + 1..9, then 0, matching
    /// the keyboard number row while covering all digits 0-9.
    static let recommendedShortcutKeyCodes: [Int64] = [
        Int64(kVK_ANSI_1), Int64(kVK_ANSI_2), Int64(kVK_ANSI_3), Int64(kVK_ANSI_4),
        Int64(kVK_ANSI_5), Int64(kVK_ANSI_6), Int64(kVK_ANSI_7), Int64(kVK_ANSI_8),
        Int64(kVK_ANSI_9), Int64(kVK_ANSI_0),
    ]

    static let recommendedShortcuts: [GlobalShortcut] = recommendedShortcutKeyCodes.map {
        GlobalShortcut(keyCode: $0, modifiers: [.shift, .command])
    }

    /// Returns the first unused Command + Shift + 0-9 combination that is not
    /// already assigned to another account and passes `isAvailable`.
    static func recommendedShortcut(
        for accountID: UUID? = nil,
        in accounts: [TOTPAccount],
        isAvailable: (GlobalShortcut) -> Bool = { _ in true }
    ) -> GlobalShortcut? {
        let taken = Set(accounts.compactMap { account -> GlobalShortcut? in
            if let accountID, account.id == accountID { return nil }
            return account.globalShortcut
        })
        return recommendedShortcuts.first { candidate in
            !taken.contains(candidate) && isAvailable(candidate)
        }
    }

    // MARK: - Registration audit

    /// Accounts whose saved paste shortcut failed to register with macOS, in
    /// account order. Accounts without a shortcut are never listed, and the
    /// lookup is injected so the rule stays testable without the audit
    /// singleton or Carbon.
    static func failedShortcutAccounts(in accounts: [TOTPAccount],
                                       isFailed: (String) -> Bool) -> [TOTPAccount] {
        accounts.filter { account in
            account.globalShortcut != nil
                && isFailed(TOTPAuthenticatorService.shortcutStorageKey(account.id))
        }
    }

    // MARK: - Unencrypted backup

    static let maximumBackupBytes = 10 * 1024 * 1024

    /// Encodes accounts into an unencrypted, pretty-printed JSON backup document.
    static func encodeBackup(_ entries: [TOTPBackupEntry]) -> Data? {
        let document = TOTPBackupDocument(version: TOTPBackupDocument.currentVersion,
                                          accounts: entries)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(document)
    }

    /// Parses an unencrypted TOTP backup. Accepts Tina's JSON envelope, a bare
    /// JSON array of entries, or a newline-separated list of `otpauth://totp/...`
    /// setup links.
    static func parseBackup(_ data: Data) -> Result<[TOTPBackupImportedAccount], TOTPBackupImportError> {
        guard !data.isEmpty, data.count <= maximumBackupBytes else {
            return .failure(.invalidFile)
        }

        let decoder = JSONDecoder()
        if let document = try? decoder.decode(TOTPBackupDocument.self, from: data) {
            guard document.version >= 1, document.version <= TOTPBackupDocument.currentVersion else {
                return .failure(.unsupportedVersion)
            }
            let validated = document.accounts.compactMap(validateBackupEntry)
            return validated.isEmpty ? .failure(.noAccounts) : .success(validated)
        }

        if let entries = try? decoder.decode([TOTPBackupEntry].self, from: data) {
            let validated = entries.compactMap(validateBackupEntry)
            return validated.isEmpty ? .failure(.noAccounts) : .success(validated)
        }

        if let text = String(data: data, encoding: .utf8) {
            var parsed: [TOTPBackupImportedAccount] = []
            for rawLine in text.split(whereSeparator: \.isNewline) {
                let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty || line.hasPrefix("#") { continue }
                if case .success(let imported) = parse(line) {
                    parsed.append(TOTPBackupImportedAccount(account: imported, shortcut: nil))
                }
            }
            if !parsed.isEmpty {
                return .success(parsed)
            }
        }

        return .failure(.invalidFile)
    }

    private static func validateBackupEntry(_ entry: TOTPBackupEntry) -> TOTPBackupImportedAccount? {
        guard validatedName(entry.name, issuer: entry.issuer) != nil else { return nil }
        guard let secret = base32Decode(entry.secret),
              secret.count >= minimumSecretBytes,
              secret.count <= maximumSecretBytes
        else { return nil }
        guard TOTPAccount.allowedDigits.contains(entry.digits),
              TOTPAccount.allowedPeriodRange.contains(entry.period)
        else { return nil }
        let cleanName = sanitizeLabel(entry.name)
        let cleanIssuer = sanitizeLabel(entry.issuer)
        let shortcut = entry.shortcut.flatMap(GlobalShortcut.init(storageValue:)).flatMap {
            $0.isValid ? $0 : nil
        }
        return TOTPBackupImportedAccount(
            account: TOTPImportedAccount(
                name: cleanName.isEmpty ? cleanIssuer : cleanName,
                issuer: cleanIssuer,
                secret: secret,
                algorithm: entry.algorithm,
                digits: entry.digits,
                period: entry.period
            ),
            shortcut: shortcut
        )
    }
}
