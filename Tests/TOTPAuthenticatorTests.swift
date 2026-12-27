// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import CoreImage
import Foundation
import ImageIO

/// The verification-code feature holds two credentials-adjacent contracts:
/// the RFC 6238 calculation and the Keychain boundary. Both are exercised
/// here without a window; the service runs against an in-memory secret store
/// and an isolated preferences domain.
enum TOTPAuthenticatorTests {
    private final class MemoryStore: TOTPSecretStore {
        var values: [UUID: Data] = [:]
        var readCount = 0
        var writeCount = 0
        var failSaves = false
        var failDeletes = false

        func secret(for id: UUID) -> Data? {
            readCount += 1
            return values[id]
        }

        func save(_ secret: Data, for id: UUID) -> Bool {
            writeCount += 1
            guard !failSaves else { return false }
            values[id] = secret
            return true
        }

        func delete(_ id: UUID) -> Bool {
            guard !failDeletes else { return false }
            values[id] = nil
            return true
        }
    }

    private static func bytes(_ text: String) -> Data { Data(text.utf8) }

    private static func date(_ seconds: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    static func run(_ suite: TestSuite) {
        base32(suite)
        rfc6238(suite)
        timing(suite)
        parsing(suite)
        service(suite)
        fileSecretStoreAndMigration(suite)
        backupAndImport(suite)
        shortcuts(suite)
        imageQR(suite)
        display(suite)
    }

    // MARK: - Base32

    private static func base32(_ suite: TestSuite) {
        suite.expect(TOTPSupport.base32Decode("JBSWY3DP") == bytes("Hello"),
                     "Base32 decodes a whole-byte phrase")
        suite.expect(TOTPSupport.base32Decode("jbswy3dp") == bytes("Hello"),
                     "Base32 decoding ignores case")
        suite.expect(TOTPSupport.base32Decode("JBSW Y3DP") == bytes("Hello"),
                     "spaces in a pasted key are ignored")
        suite.expect(TOTPSupport.base32Decode("JBSW-Y3DP") == bytes("Hello"),
                     "hyphens in a pasted key are ignored")
        suite.expect(TOTPSupport.base32Decode("JBSWY3DP====") == bytes("Hello"),
                     "trailing Base32 padding is accepted")
        suite.expect(TOTPSupport.base32Decode("JBSWY3DPEHPK3PXP")?.count == 10,
                     "the common authenticator key length decodes to ten bytes")
        for invalid in ["", "JBSWY3D0", "JBSWY3D1", "JBSWY3D8", "JBSW=Y3DP",
                        "=JBSWY3DP", "££££", "A"] {
            suite.expect(TOTPSupport.base32Decode(invalid) == nil,
                         "\(invalid.debugDescription) is not a Base32 key")
        }

        suite.expect(TOTPSupport.base32Encode(bytes("Hello")) == "JBSWY3DP",
                     "Base32 encoding matches the RFC 4648 example")
        suite.expect(TOTPSupport.base32Encode(Data()) == "",
                     "an empty secret encodes to empty text")
        var allBytes = Data()
        for value in 0...255 { allBytes.append(UInt8(value)) }
        suite.expect(TOTPSupport.base32Decode(TOTPSupport.base32Encode(allBytes)) == allBytes,
                     "every byte value survives an encode and decode round trip")
        suite.expect(TOTPSupport.base32Decode(TOTPSupport.base32Encode(bytes("12345678901234567890")))
                        == bytes("12345678901234567890"),
                     "an ASCII secret survives a round trip")
    }

    // MARK: - RFC 6238 Appendix B

    private static func rfc6238(_ suite: TestSuite) {
        let sha1Secret = bytes("12345678901234567890")
        let sha256Secret = bytes("12345678901234567890123456789012")
        let sha512Secret = bytes(
            "1234567890123456789012345678901234567890123456789012345678901234")

        let vectors: [(time: Int, sha1: String, sha256: String, sha512: String)] = [
            (59, "94287082", "46119246", "90693936"),
            (1111111109, "07081804", "68084774", "25091201"),
            (1111111111, "14050471", "67062674", "99943326"),
            (1234567890, "89005924", "91819424", "93441116"),
            (2000000000, "69279037", "90698825", "38618901"),
            (20000000000, "65353130", "77737706", "47863826"),
        ]
        for vector in vectors {
            let moment = date(vector.time)
            suite.expect(TOTPSupport.code(secret: sha1Secret, at: moment, digits: 8,
                                          period: 30, algorithm: .sha1) == vector.sha1,
                         "SHA1 TOTP matches RFC 6238 at \(vector.time)")
            suite.expect(TOTPSupport.code(secret: sha256Secret, at: moment, digits: 8,
                                          period: 30, algorithm: .sha256) == vector.sha256,
                         "SHA256 TOTP matches RFC 6238 at \(vector.time)")
            suite.expect(TOTPSupport.code(secret: sha512Secret, at: moment, digits: 8,
                                          period: 30, algorithm: .sha512) == vector.sha512,
                         "SHA512 TOTP matches RFC 6238 at \(vector.time)")
        }

        suite.expect(TOTPSupport.code(secret: sha1Secret, at: date(59), digits: 6,
                                      period: 30, algorithm: .sha1) == "287082",
                     "six digits keep the low digits of the same calculation")
        suite.expect(TOTPSupport.code(secret: sha256Secret, at: date(59), digits: 6,
                                      period: 30, algorithm: .sha256) == "119246",
                     "six-digit SHA256 keeps the low digits")
        suite.expect(TOTPSupport.code(secret: sha1Secret, at: date(59), digits: 7,
                                      period: 30, algorithm: .sha1) == "",
                     "an unsupported digit count produces no code")
        suite.expect(TOTPSupport.code(secret: Data(), at: date(59), digits: 6,
                                      period: 30, algorithm: .sha1) == "",
                     "an empty secret produces no code")
    }

    // MARK: - Time steps

    private static func timing(_ suite: TestSuite) {
        suite.expect(TOTPSupport.counter(at: date(0), period: 30) == 0,
                     "the epoch is step zero")
        suite.expect(TOTPSupport.counter(at: date(59), period: 30) == 1,
                     "the last second of a step belongs to that step")
        suite.expect(TOTPSupport.counter(at: date(60), period: 30) == 2,
                     "a new step begins on the boundary")
        suite.expect(TOTPSupport.counter(at: date(-5), period: 30) == 0,
                     "times before the epoch do not wrap the counter")

        suite.expect(TOTPSupport.secondsRemaining(at: date(59), period: 30) == 1,
                     "one second is left at the end of a step")
        suite.expect(TOTPSupport.secondsRemaining(at: date(60), period: 30) == 30,
                     "a fresh step reports the full period")
        suite.expect(TOTPSupport.secondsRemaining(at: date(60), period: 60) == 60,
                     "a custom period reports its own length")
        suite.expect(TOTPSupport.secondsRemaining(at: date(91), period: 60) == 29,
                     "a custom period counts down inside the step")
        suite.expect(TOTPSupport.secondsRemaining(at: date(5), period: 0) == 1,
                     "a zero period is clamped instead of dividing by zero")
    }

    // MARK: - otpauth links

    private static func parsing(_ suite: TestSuite) {
        let link = "otpauth://totp/GitHub:alice%40example.com?secret=JBSWY3DPEHPK3PXP"
            + "&issuer=GitHub&algorithm=SHA256&digits=8&period=60"
        switch TOTPSupport.parse(link) {
        case .success(let imported):
            suite.expect(imported.name == "GitHub - alice",
                         "an imported email account defaults to issuer and email prefix")
            suite.expect(imported.issuer == "GitHub", "the issuer parameter is kept")
            suite.expect(imported.algorithm == .sha256, "the algorithm parameter is read")
            suite.expect(imported.digits == 8, "the digit count is read")
            suite.expect(imported.period == 60, "the period is read")
            suite.expect(imported.secret.count == 10, "the secret is decoded")
        case .failure(let error):
            suite.expect(false, "a complete setup link parses, got \(error)")
        }

        func check(_ raw: String, _ label: String, _ expectation: (TOTPImportedAccount) -> Bool) {
            switch TOTPSupport.parse(raw) {
            case .success(let imported):
                suite.expect(expectation(imported), label)
            case .failure(let error):
                suite.expect(false, "\(label): \(error)")
            }
        }
        check("otpauth://totp/ACME%20Co:bob?secret=JBSWY3DPEHPK3PXP",
              "the label's issuer prefix is combined with a non-email account") {
            $0.issuer == "ACME Co" && $0.name == "ACME Co - bob"
        }
        check("otpauth://totp/alice?secret=JBSWY3DPEHPK3PXP",
              "a label without an issuer is the account name") {
            $0.name == "alice" && $0.issuer.isEmpty
        }
        check("otpauth://totp/alice%40example.com?secret=JBSWY3DPEHPK3PXP",
              "an email without an issuer keeps the full email") {
            $0.name == "alice@example.com" && $0.issuer.isEmpty
        }
        check("otpauth://totp/alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub",
              "a query-only issuer combines with the email prefix") {
            $0.issuer == "GitHub" && $0.name == "GitHub - alice"
        }
        check("otpauth://totp/Google:first.last+work%40sub.company.co.uk?secret=JBSWY3DPEHPK3PXP&issuer=Google",
              "dotted and plus-addressed emails extract the local part before @") {
            $0.issuer == "Google" && $0.name == "Google - first.last+work"
        }
        check("otpauth://totp/Label:alice?secret=JBSWY3DPEHPK3PXP&issuer=Query",
              "the issuer parameter overrides the label prefix") {
            $0.issuer == "Query" && $0.name == "Query - alice"
        }
        check("otpauth://totp/GitHub:GitHub?secret=JBSWY3DPEHPK3PXP&issuer=GitHub",
              "identical issuer and account do not duplicate the issuer") {
            $0.issuer == "GitHub" && $0.name == "GitHub"
        }
        check("otpauth://totp/GitHub:?secret=JBSWY3DPEHPK3PXP",
              "an empty account after a colon falls back to the issuer") {
            $0.issuer == "GitHub" && $0.name == "GitHub"
        }
        check("otpauth://totp/GitHub:abc%40123?secret=JBSWY3DPEHPK3PXP&issuer=GitHub",
              "any non-empty prefix before @ is truncated even without a dot in the suffix") {
            $0.issuer == "GitHub" && $0.name == "GitHub - abc"
        }
        check("otpauth://totp/GitHub:%40alice?secret=JBSWY3DPEHPK3PXP&issuer=GitHub",
              "a leading-@ handle is kept intact when nothing precedes @") {
            $0.issuer == "GitHub" && $0.name == "GitHub - @alice"
        }
        check("otpauth://totp/IssuerOnly?secret=JBSW-Y3DP EHPK-3PXP",
              "spaces and hyphens in the secret are accepted") {
            $0.name == "IssuerOnly"
                && $0.secret == Data([0x48, 0x65, 0x6c, 0x6c, 0x6f, 0x21,
                                      0xde, 0xad, 0xbe, 0xef])
        }
        check("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&image=https%3A%2F%2Fexample.com",
              "unknown parameters are ignored") { $0.name == "a" }
        check("otpauth://totp/%E4%BE%8B%E5%AD%90:alice?secret=JBSWY3DPEHPK3PXP",
              "non-ASCII labels survive percent decoding") {
            $0.issuer == "例子" && $0.name == "例子 - alice"
        }
        check("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&algorithm=sha-1",
              "the hyphenated algorithm spelling is accepted") { $0.algorithm == .sha1 }
        check("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&period=1",
              "the lowest allowed period is accepted") { $0.period == 1 }

        let failures: [(String, TOTPError)] = [
            ("", .notOTPAuth),
            ("https://example.com/totp", .notOTPAuth),
            ("otpauth://hotp/a?secret=JBSWY3DPEHPK3PXP", .unsupportedType),
            ("otpauth://totp/a", .missingSecret),
            ("otpauth://totp/a?secret=", .missingSecret),
            ("otpauth://totp/a?secret=JBSWY3D0", .invalidSecret),
            ("otpauth://totp/a?secret=AA", .invalidSecret),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&digits=7", .invalidDigits),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&digits=x", .invalidDigits),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&period=0", .invalidPeriod),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&period=3601", .invalidPeriod),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&period=x", .invalidPeriod),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&algorithm=MD5", .invalidAlgorithm),
            ("otpauth://totp/?secret=JBSWY3DPEHPK3PXP", .invalidLabel),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&secret=JBSWY3DPEHPK3PXP", .malformed),
            ("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&period=30&period=60", .malformed),
        ]
        for (raw, expected) in failures {
            switch TOTPSupport.parse(raw) {
            case .success:
                suite.expect(false, "\(raw.debugDescription) should fail with \(expected)")
            case .failure(let error):
                suite.expect(error == expected,
                             "\(raw.debugDescription) fails with \(expected), got \(error)")
            }
        }

        suite.expect(TOTPSupport.parse(String(repeating: "a", count: 5000)).failureIsMalformed,
                     "an oversized link is refused before URL parsing")

        suite.expect(TOTPSupport.sanitizeLabel("  a\u{0007}b\n  ") == "ab",
                     "control characters and surrounding whitespace are dropped from labels")
        let long = String(repeating: "x", count: 500)
        suite.expect(TOTPSupport.sanitizeLabel(long).count == TOTPAccount.maximumNameLength,
                     "an overlong label is capped")
        suite.expect(TOTPSupport.defaultImportedName(account: "\(long)@example.com", issuer: long).count
                        == TOTPAccount.maximumNameLength,
                     "an overlong combined imported name stays within maximumNameLength")
        suite.expect(TOTPSupport.emailPrefix(from: "alice@example.com") == "alice",
                     "emailPrefix extracts prefix before @ from a standard email")
        suite.expect(TOTPSupport.emailPrefix(from: "abc@123") == "abc",
                     "emailPrefix truncates at @ even without a dotted domain")
        suite.expect(TOTPSupport.emailPrefix(from: "a @b.com") == "a",
                     "emailPrefix trims whitespace before @")
        suite.expect(TOTPSupport.emailPrefix(from: "a@b@c.com") == "a",
                     "emailPrefix truncates at the first @")
        suite.expect(TOTPSupport.emailPrefix(from: "@alice") == "@alice",
                     "emailPrefix keeps leading-@ handles intact")
        suite.expect(TOTPSupport.validatedName("", issuer: "") == nil,
                     "an account with neither name nor issuer is refused")
        suite.expect(TOTPSupport.validatedName("", issuer: "GitHub") == "GitHub",
                     "an issuer alone becomes the display name")
    }

    // MARK: - Service

    private static func service(_ suite: TestSuite) {
        let domain = "com.tina.tests.totp.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: domain) else {
            suite.expect(false, "the isolated preferences domain could not be opened")
            return
        }
        defer { defaults.removePersistentDomain(forName: domain) }

        let store = MemoryStore()
        let service = TOTPAuthenticatorService(defaults: defaults, store: store)
        service.load()
        suite.expect(service.accounts.isEmpty, "a fresh install has no accounts")

        let secretText = TOTPSupport.base32Encode(bytes("12345678901234567890"))
        let added = service.add(name: "GitHub", issuer: "GitHub", secretText: secretText,
                                algorithm: .sha1, digits: 6, period: 30)
        guard case .success(let account) = added else {
            suite.expect(false, "a valid manual entry is added")
            return
        }
        suite.expect(service.accounts.count == 1, "the account is listed")
        suite.expect(store.values[account.id] == bytes("12345678901234567890"),
                     "the secret is written to the secret store")
        suite.expect(service.code(for: account, at: date(59)) == "287082",
                     "the saved account produces the RFC code")
        suite.expect(service.secondsRemaining(for: account, at: date(59)) == 1,
                     "the saved account reports its countdown")

        let reloaded = TOTPAuthenticatorService(defaults: defaults, store: store)
        reloaded.load()
        suite.expect(reloaded.accounts.map(\.id) == [account.id],
                     "metadata survives a reload")
        suite.expect(reloaded.code(for: account, at: date(59)) == "287082",
                     "the secret is read back from the store")

        suite.expect(service.rename(account.id, name: "Work", issuer: "Acme"),
                     "renaming a valid label succeeds")
        suite.expect(service.accounts.first?.name == "Work"
                        && service.accounts.first?.issuer == "Acme",
                     "the renamed labels are kept")
        suite.expect(!service.rename(account.id, name: "", issuer: ""),
                     "an empty rename is refused")

        let second = TOTPImportedAccount(name: "Second", issuer: "", secret: bytes("second-secret-value"),
                                         algorithm: .sha1, digits: 6, period: 30)
        _ = service.add(second)
        suite.expect(service.accounts.count == 2, "a second account is listed")
        service.move(account.id, by: 1)
        suite.expect(service.accounts.last?.id == account.id, "moving down reorders the list")
        service.move(account.id, by: 10)
        suite.expect(service.accounts.last?.id == account.id,
                     "a move past the end leaves the order alone")
        service.move(account.id, by: -1)
        suite.expect(service.accounts.first?.id == account.id, "moving up reorders the list")

        let failingStore = MemoryStore()
        failingStore.failSaves = true
        let failingDomain = "com.tina.tests.totp.failing.\(UUID().uuidString)"
        guard let failingDefaults = UserDefaults(suiteName: failingDomain) else {
            suite.expect(false, "the isolated failing-preferences domain could not be opened")
            return
        }
        defer { failingDefaults.removePersistentDomain(forName: failingDomain) }
        let failing = TOTPAuthenticatorService(defaults: failingDefaults, store: failingStore)
        failing.load()
        switch failing.add(name: "Nope", issuer: "", secretText: secretText,
                           algorithm: .sha1, digits: 6, period: 30) {
        case .failure(.storageFailed):
            suite.expect(failing.accounts.isEmpty,
                         "a failed Keychain write leaves no half-saved account")
        case .failure(let error):
            suite.expect(false, "a failed Keychain write reports storageFailed, got \(error)")
        case .success:
            suite.expect(false, "a failed Keychain write must not report success")
        }

        for (text, expected) in [("", TOTPError.missingSecret),
                                 ("not-base32!", TOTPError.invalidSecret),
                                 ("AA", TOTPError.invalidSecret)] {
            switch service.add(name: "Bad", issuer: "", secretText: text,
                               algorithm: .sha1, digits: 6, period: 30) {
            case .failure(let error):
                suite.expect(error == expected, "manual entry \(text.debugDescription) reports \(expected)")
            case .success:
                suite.expect(false, "manual entry \(text.debugDescription) must be refused")
            }
        }
        suite.expect(service.add(name: "", issuer: "", secretText: secretText,
                                 algorithm: .sha1, digits: 6, period: 30).failureIsInvalidName,
                     "a nameless entry is refused")
        suite.expect(service.add(name: "Bad", issuer: "", secretText: secretText,
                                 algorithm: .sha1, digits: 7, period: 30).failureIsInvalidDigits,
                     "an invalid digit count is refused")
        suite.expect(service.add(name: "Bad", issuer: "", secretText: secretText,
                                 algorithm: .sha1, digits: 6, period: 0).failureIsInvalidPeriod,
                     "an invalid period is refused")

        // An account whose Keychain item disappears is reported, not hidden.
        store.values[account.id] = nil
        let orphan = TOTPAuthenticatorService(defaults: defaults, store: store)
        orphan.load()
        guard let orphanAccount = orphan.accounts.first(where: { $0.id == account.id }) else {
            suite.expect(false, "the orphaned account is still listed")
            return
        }
        suite.expect(orphan.code(for: orphanAccount, at: date(60)) == nil,
                     "an account without its secret produces no code")
        suite.expect(!orphan.hasSecret(for: orphanAccount.id),
                     "the missing secret is reported")

        // Put the secret back so the delete case starts from a complete row.
        store.values[account.id] = bytes("12345678901234567890")
        store.failDeletes = true
        service.delete(account.id)
        suite.expect(store.values[account.id] != nil
                        && service.accounts.contains { $0.id == account.id },
                     "a failed secret deletion keeps the row instead of orphaning the secret")
        store.failDeletes = false
        service.delete(account.id)
        suite.expect(store.values[account.id] == nil, "deleting removes the stored secret")
        suite.expect(!service.accounts.contains { $0.id == account.id },
                     "deleting removes the row")

        // Absent or damaged metadata decodes to nothing instead of throwing.
        suite.expect(TOTPAuthenticatorService.decodeAccounts(nil).isEmpty,
                     "missing metadata is an empty list")
        suite.expect(TOTPAuthenticatorService.decodeAccounts("not json").isEmpty,
                     "damaged metadata is an empty list")
        let duplicate = TOTPAccount(id: account.id, name: "One")
        let encoded = (try? JSONEncoder().encode([duplicate, duplicate]))
            .flatMap { String(data: $0, encoding: .utf8) }
        suite.expect(TOTPAuthenticatorService.decodeAccounts(encoded).count == 1,
                     "duplicate ids are collapsed on load")
        let invalid = TOTPAccount(name: "Bad", digits: 5)
        let invalidEncoded = (try? JSONEncoder().encode([invalid]))
            .flatMap { String(data: $0, encoding: .utf8) }
        suite.expect(TOTPAuthenticatorService.decodeAccounts(invalidEncoded).isEmpty,
                     "a malformed account is dropped on load")
    }

    // MARK: - Local file secret store & Keychain migration

    private static func fileSecretStoreAndMigration(_ suite: TestSuite) {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("tina-totp-store-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let fileURL = folder.appendingPathComponent(TOTPFileSecretStore.fileName)

        let id1 = UUID()
        let id2 = UUID()
        let secret1 = bytes("12345678901234567890")
        let secret2 = bytes("second-secret-value")

        let fileStore = TOTPFileSecretStore(fileURL: fileURL, containerURL: folder)
        suite.expect(fileStore.secret(for: id1) == nil,
                     "a fresh file store returns nil without creating a file")
        suite.expect(!FileManager.default.fileExists(atPath: fileURL.path),
                     "reading an empty store does not create a file on disk")

        suite.expect(fileStore.save(secret1, for: id1),
                     "saving a secret to the file store succeeds")
        suite.expect(fileStore.secret(for: id1) == secret1,
                     "the saved secret is immediately readable")
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
           let mode = attrs[.posixPermissions] as? NSNumber {
            suite.expect((mode.uint16Value & 0o777) == 0o600,
                         "the secrets file is created with owner-only 0600 permissions")
        } else {
            suite.expect(false, "the secrets file should exist on disk after save")
        }

        // Reloading from disk reads the persisted secret.
        let reloadedFileStore = TOTPFileSecretStore(fileURL: fileURL, containerURL: folder)
        suite.expect(reloadedFileStore.secret(for: id1) == secret1,
                     "secrets survive reloading from the local file store")

        // Migration from legacy Keychain store happens once and never reads legacy again.
        let legacy = MemoryStore()
        legacy.values[id2] = secret2
        let migrating = TOTPMigratingSecretStore(primary: reloadedFileStore, legacy: legacy)
        suite.expect(migrating.secret(for: id2) == secret2,
                     "a legacy secret is read via fallback on first access")
        suite.expect(legacy.readCount == 1,
                     "the legacy store was read once for the unmigrated account")

        // Simulate app restart/upgrade with a fresh primary and migrating store.
        let afterUpgradePrimary = TOTPFileSecretStore(fileURL: fileURL, containerURL: folder)
        let afterUpgrade = TOTPMigratingSecretStore(primary: afterUpgradePrimary, legacy: legacy)
        suite.expect(afterUpgrade.secret(for: id2) == secret2,
                     "after restart the migrated secret is read from the local file store")
        suite.expect(legacy.readCount == 1,
                     "after migration, restarting never touches the legacy Keychain store again")

        // Newly saved secrets go only to primary, never to legacy.
        let id3 = UUID()
        let secret3 = bytes("brand-new-secret-key")
        suite.expect(afterUpgrade.save(secret3, for: id3),
                     "saving a new secret through the migrating store succeeds")
        suite.expect(legacy.writeCount == 0 && legacy.values[id3] == nil,
                     "new secrets are written only to local storage, never to Keychain")

        // Deleting removes from both primary and legacy.
        suite.expect(afterUpgrade.delete(id2),
                     "deleting a migrated secret succeeds")
        suite.expect(afterUpgradePrimary.secret(for: id2) == nil && legacy.values[id2] == nil,
                     "deleting removes the secret from both local storage and legacy Keychain")
    }

    // MARK: - Unencrypted backup & import

    private static func backupAndImport(_ suite: TestSuite) {
        let domainA = "com.tina.tests.totp.backup.a.\(UUID().uuidString)"
        let domainB = "com.tina.tests.totp.backup.b.\(UUID().uuidString)"
        guard let defaultsA = UserDefaults(suiteName: domainA),
              let defaultsB = UserDefaults(suiteName: domainB)
        else {
            suite.expect(false, "isolated backup domains could not be opened")
            return
        }
        defer {
            defaultsA.removePersistentDomain(forName: domainA)
            defaultsB.removePersistentDomain(forName: domainB)
        }

        let storeA = MemoryStore()
        let serviceA = TOTPAuthenticatorService(defaults: defaultsA, store: storeA)
        serviceA.load()

        let cmdShift1 = GlobalShortcut(keyCode: Int64(kVK_ANSI_1), modifiers: [.shift, .command])
        let secret1 = TOTPSupport.base32Encode(bytes("12345678901234567890"))
        let secret2 = TOTPSupport.base32Encode(bytes("12345678901234567890123456789012"))

        _ = serviceA.add(name: "GitHub - alice", issuer: "GitHub", secretText: secret1,
                         algorithm: .sha1, digits: 6, period: 30, shortcut: cmdShift1)
        _ = serviceA.add(name: "Work", issuer: "Acme", secretText: secret2,
                         algorithm: .sha256, digits: 8, period: 60)

        guard let exported = serviceA.exportBackupData(),
              let exportedText = String(data: exported, encoding: .utf8)
        else {
            suite.expect(false, "exportBackupData produces UTF-8 JSON")
            return
        }
        suite.expect(exportedText.contains(secret1) && exportedText.contains("GitHub - alice"),
                     "the exported backup is unencrypted plaintext JSON containing the Base32 secret")

        // Import into a fresh service restores both accounts, codes, and shortcuts.
        let storeB = MemoryStore()
        let serviceB = TOTPAuthenticatorService(defaults: defaultsB, store: storeB)
        serviceB.load()

        switch serviceB.importBackup(from: exported) {
        case .success(let summary):
            suite.expect(summary == TOTPBackupImportSummary(imported: 2, skipped: 0, failed: 0),
                         "importing into a fresh service restores all accounts")
        case .failure(let error):
            suite.expect(false, "importing valid backup failed with \(error)")
        }

        suite.expect(serviceB.accounts.count == 2, "both imported accounts are listed")
        if serviceB.accounts.count == 2 {
            suite.expect(serviceB.code(for: serviceB.accounts[0], at: date(59)) == "287082",
                         "first restored account produces the exact RFC 6238 code")
            suite.expect(serviceB.accounts[0].globalShortcut == cmdShift1,
                         "restored account keeps its valid shortcut")
            suite.expect(serviceB.accounts[1].algorithm == .sha256
                            && serviceB.accounts[1].digits == 8
                            && serviceB.accounts[1].period == 60,
                         "second restored account keeps custom algorithm, digits and period")
        }

        // Re-importing the same backup skips duplicates instead of doubling rows.
        switch serviceB.importBackup(from: exported) {
        case .success(let summary):
            suite.expect(summary == TOTPBackupImportSummary(imported: 0, skipped: 2, failed: 0),
                         "re-importing the same backup skips existing duplicates")
        case .failure(let error):
            suite.expect(false, "re-importing backup should succeed with skipped count, got \(error)")
        }
        suite.expect(serviceB.accounts.count == 2, "duplicate import does not add extra rows")

        // Importing with a blocked shortcut still imports the account without the shortcut.
        let domainC = "com.tina.tests.totp.backup.c.\(UUID().uuidString)"
        if let defaultsC = UserDefaults(suiteName: domainC) {
            defer { defaultsC.removePersistentDomain(forName: domainC) }
            let serviceC = TOTPAuthenticatorService(defaults: defaultsC, store: MemoryStore())
            serviceC.load()
            _ = serviceC.importBackup(from: exported, isShortcutAvailable: { $0 != cmdShift1 })
            suite.expect(serviceC.accounts.count == 2 && serviceC.accounts.first?.shortcut == nil,
                         "conflicting shortcuts are dropped during import without dropping the account")
        }

        // Importing a plaintext otpauth:// URI list works too.
        let uriList = """
            # Unencrypted TOTP URI export
            otpauth://totp/Example:bob%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=Example

            otpauth://totp/GitHub:alice%40example.com?secret=\(secret1)&issuer=GitHub
            """
        switch serviceB.importBackup(from: Data(uriList.utf8)) {
        case .success(let summary):
            suite.expect(summary == TOTPBackupImportSummary(imported: 1, skipped: 1, failed: 0),
                         "plaintext otpauth URI list imports new entries and skips duplicates")
        case .failure(let error):
            suite.expect(false, "plaintext otpauth URI list should import, got \(error)")
        }

        // Error cases.
        suite.expect(TOTPSupport.parseBackup(Data()) == .failure(.invalidFile),
                     "empty data is refused as invalidFile")
        suite.expect(TOTPSupport.parseBackup(Data("not a backup".utf8)) == .failure(.invalidFile),
                     "unrecognized text is refused as invalidFile")
        let futureVersion = Data("{\"version\":99,\"accounts\":[]}".utf8)
        suite.expect(TOTPSupport.parseBackup(futureVersion) == .failure(.unsupportedVersion),
                     "an unknown future backup version is refused")
        let emptyAccounts = Data("{\"version\":1,\"accounts\":[]}".utf8)
        suite.expect(TOTPSupport.parseBackup(emptyAccounts) == .failure(.noAccounts),
                     "a backup with no valid accounts reports noAccounts")
    }

    // MARK: - Shortcuts

    private static func shortcuts(_ suite: TestSuite) {
        suite.expect(TOTPSupport.recommendedShortcuts.count == 10,
                     "recommended shortcuts cover all ten digits 0-9")
        suite.expect(TOTPSupport.recommendedShortcuts.allSatisfy {
            $0.modifiers == [.shift, .command] && $0.isValid
        }, "every recommended shortcut uses Command + Shift")
        let expectedDigits = [
            kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
            kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9, kVK_ANSI_0,
        ].map(Int64.init)
        suite.expect(TOTPSupport.recommendedShortcuts.map(\.keyCode) == expectedDigits,
                     "recommended shortcuts cover 1..9 and 0 on Command + Shift")

        let domain = "com.tina.tests.totp.shortcuts.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: domain) else {
            suite.expect(false, "the isolated shortcut-preferences domain could not be opened")
            return
        }
        defer { defaults.removePersistentDomain(forName: domain) }

        let store = MemoryStore()
        let service = TOTPAuthenticatorService(defaults: defaults, store: store)
        service.load()

        let secretText = TOTPSupport.base32Encode(bytes("12345678901234567890"))
        guard case .success(let first) = service.add(name: "GitHub", issuer: "GitHub",
                                                     secretText: secretText,
                                                     algorithm: .sha1, digits: 6, period: 30),
              case .success(let second) = service.add(name: "AWS", issuer: "Amazon",
                                                      secretText: secretText,
                                                      algorithm: .sha1, digits: 6, period: 30)
        else {
            suite.expect(false, "two accounts can be created for shortcut tests")
            return
        }
        suite.expect(first.shortcut == nil && first.globalShortcut == nil,
                     "accounts have no shortcut by default")

        let cmdShift1 = GlobalShortcut(keyCode: Int64(kVK_ANSI_1), modifiers: [.shift, .command])
        let cmdShift2 = GlobalShortcut(keyCode: Int64(kVK_ANSI_2), modifiers: [.shift, .command])
        let cmdShift3 = GlobalShortcut(keyCode: Int64(kVK_ANSI_3), modifiers: [.shift, .command])
        suite.expect(service.recommendedShortcut() == cmdShift1,
                     "first recommended shortcut is Command + Shift + 1")

        suite.expect(service.setShortcut(cmdShift1, for: first.id),
                     "a valid shortcut can be assigned to an account")
        suite.expect(service.accounts.first(where: { $0.id == first.id })?.globalShortcut == cmdShift1,
                     "the assigned shortcut is exposed on the account")
        suite.expect(service.account(withShortcut: cmdShift1)?.id == first.id,
                     "an account can be looked up by its shortcut")
        suite.expect(service.recommendedShortcut() == cmdShift2,
                     "recommendations skip shortcuts already taken by another account")
        suite.expect(service.recommendedShortcut(isAvailable: { $0 != cmdShift2 }) == cmdShift3,
                     "recommendations skip shortcuts blocked by system or app conflicts")

        suite.expect(!service.setShortcut(cmdShift1, for: second.id),
                     "two accounts cannot share the same shortcut")
        let bareLetter = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [])
        suite.expect(!service.setShortcut(bareLetter, for: second.id),
                     "an invalid shortcut without modifiers is refused")

        // Registration audit helpers and the shared hotkey gate precedence.
        let failingKey = TOTPAuthenticatorService.shortcutStorageKey(first.id)
        suite.expect(TOTPSupport.failedShortcutAccounts(in: service.accounts,
                                                        isFailed: { $0 == failingKey }).map(\.id) == [first.id],
                     "the audit lists only accounts whose saved shortcut failed to register")
        suite.expect(TOTPSupport.failedShortcutAccounts(in: service.accounts,
                                                        isFailed: { _ in true }).map(\.id) == [first.id],
                     "accounts without a shortcut are never listed as registration failures")
        suite.expect(TOTPSupport.failedShortcutAccounts(in: service.accounts,
                                                        isFailed: { _ in false }).isEmpty,
                     "a passing audit lists no failed verification-code shortcuts")
        suite.expect(TOTPHotkeyGate.evaluate(running: true, featureAvailable: true,
                                             recordingShortcut: false) == .ready,
                     "hotkeys are ready when the feature is running and no recorder is capturing")
        suite.expect(TOTPHotkeyGate.evaluate(running: false, featureAvailable: false,
                                             recordingShortcut: true) == .featureUnavailable,
                     "feature availability is reported before stopped or recording")
        suite.expect(TOTPHotkeyGate.evaluate(running: false, featureAvailable: true,
                                             recordingShortcut: true) == .stopped,
                     "a stopped service is reported before an active recorder")
        suite.expect(TOTPHotkeyGate.evaluate(running: true, featureAvailable: true,
                                             recordingShortcut: true) == .recordingShortcut
                        && TOTPHotkeyGate.recordingShortcut.rawValue == "shortcut_capture",
                     "an active shortcut recorder is reported with its stable log token")

        // Persistence across reload.
        let reloaded = TOTPAuthenticatorService(defaults: defaults, store: store)
        reloaded.load()
        suite.expect(reloaded.accounts.first(where: { $0.id == first.id })?.globalShortcut == cmdShift1,
                     "assigned shortcuts survive a reload")

        // Clearing the shortcut.
        suite.expect(service.setShortcut(nil, for: first.id),
                     "an assigned shortcut can be cleared")
        suite.expect(service.accounts.first(where: { $0.id == first.id })?.globalShortcut == nil,
                     "clearing removes the shortcut from memory")
        let afterClear = TOTPAuthenticatorService(defaults: defaults, store: store)
        afterClear.load()
        suite.expect(afterClear.accounts.first(where: { $0.id == first.id })?.globalShortcut == nil,
                     "clearing persists across reload")
        suite.expect(service.recommendedShortcut() == cmdShift1,
                     "a cleared shortcut becomes available for recommendation again")

        // Exhausting all 10 recommended slots returns nil.
        suite.expect(TOTPSupport.recommendedShortcut(in: [], isAvailable: { _ in false }) == nil,
                     "no recommendation is returned when all Command + Shift + 0-9 slots are occupied")

        // Legacy JSON without a shortcut field decodes with nil shortcut.
        let legacyJSON = """
            [{"id":"\(UUID().uuidString)","name":"Legacy","issuer":"Acme","algorithm":"SHA1","digits":6,"period":30}]
            """
        let legacyDecoded = TOTPAuthenticatorService.decodeAccounts(legacyJSON)
        suite.expect(legacyDecoded.count == 1 && legacyDecoded[0].shortcut == nil,
                     "legacy account metadata without a shortcut field still decodes")

        // Invalid or duplicate shortcuts in stored JSON are sanitized without losing accounts.
        let corruptA = TOTPAccount(name: "Corrupt", shortcut: "not-a-shortcut")
        let dupA = TOTPAccount(name: "DupA", shortcut: cmdShift1.storageValue)
        let dupB = TOTPAccount(name: "DupB", shortcut: cmdShift1.storageValue)
        let encodedMixed = (try? JSONEncoder().encode([corruptA, dupA, dupB]))
            .flatMap { String(data: $0, encoding: .utf8) }
        let decodedMixed = TOTPAuthenticatorService.decodeAccounts(encodedMixed)
        suite.expect(decodedMixed.count == 3
                        && decodedMixed[0].shortcut == nil
                        && decodedMixed[1].globalShortcut == cmdShift1
                        && decodedMixed[2].shortcut == nil,
                     "corrupt and duplicate shortcuts are cleared on load without dropping accounts")
    }

    // MARK: - Image QR recognition

    private static func imageQR(_ suite: TestSuite) {
        let link = "otpauth://totp/GitHub:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub"
        switch TOTPSupport.importFromQRPayloads(["https://example.com", link]) {
        case .success(let imported):
            suite.expect(imported.name == "GitHub - alice" && imported.issuer == "GitHub",
                         "QR payload selection skips non-otpauth links and parses the TOTP entry")
        default:
            suite.expect(false, "a valid TOTP payload among other QR payloads should succeed")
        }
        switch TOTPSupport.importFromQRPayloads(["otpauth://hotp/Test?secret=JBSWY3DPEHPK3PXP"]) {
        case .failure(.unsupportedType):
            suite.expect(true, "an HOTP QR payload reports unsupportedType")
        default:
            suite.expect(false, "an HOTP QR payload should report unsupportedType")
        }
        suite.expect(TOTPSupport.importFromQRPayloads(["https://example.com"]) == nil,
                     "plain URLs yield nil rather than a TOTP parse error")

        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("tina-totp-qr-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            guard let qrImage = makeQRCodeImage(payload: link) else {
                suite.expect(false, "a test QR code image can be generated")
                return
            }
            let pngURL = folder.appendingPathComponent("totp.png")
            let pngData = NSBitmapImageRep(cgImage: qrImage).representation(using: .png, properties: [:])
            suite.expect(pngData != nil, "test QR PNG encodes")
            try pngData?.write(to: pngURL)

            switch TOTPQRImageReader.read(url: pngURL) {
            case .account(let imported):
                suite.expect(imported.name == "GitHub - alice" && imported.issuer == "GitHub",
                             "TOTPQRImageReader decodes an otpauth QR code from a PNG file")
            case let other:
                suite.expect(false, "expected decoded TOTP account from PNG, got \(other)")
            }

            // EXIF-rotated JPEG still decodes.
            let rotatedURL = folder.appendingPathComponent("totp-rotated.jpg")
            let rotatedData = NSMutableData()
            if let dest = CGImageDestinationCreateWithData(rotatedData, "public.jpeg" as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, qrImage, [kCGImagePropertyOrientation: 6] as CFDictionary)
                CGImageDestinationFinalize(dest)
                try (rotatedData as Data).write(to: rotatedURL)
                if case .account(let imported) = TOTPQRImageReader.read(url: rotatedURL) {
                    suite.expect(imported.issuer == "GitHub",
                                 "TOTPQRImageReader decodes an EXIF-rotated JPEG QR code")
                } else {
                    suite.expect(false, "rotated JPEG QR code should decode")
                }
            }

            // Plain URL QR code reports noCodeFound.
            if let plainQR = makeQRCodeImage(payload: "https://example.com"),
               let plainData = NSBitmapImageRep(cgImage: plainQR).representation(using: .png, properties: [:]) {
                let plainURL = folder.appendingPathComponent("plain.png")
                try plainData.write(to: plainURL)
                suite.expect(TOTPQRImageReader.read(url: plainURL) == .noCodeFound,
                             "an image containing a non-otpauth QR code reports noCodeFound")
            }

            // HOTP QR code reports parseError(.unsupportedType).
            if let hotpQR = makeQRCodeImage(payload: "otpauth://hotp/Test?secret=JBSWY3DPEHPK3PXP"),
               let hotpData = NSBitmapImageRep(cgImage: hotpQR).representation(using: .png, properties: [:]) {
                let hotpURL = folder.appendingPathComponent("hotp.png")
                try hotpData.write(to: hotpURL)
                suite.expect(TOTPQRImageReader.read(url: hotpURL) == .parseError(.unsupportedType),
                             "an image containing an HOTP QR code reports unsupportedType")
            }

            // Non-image file reports unreadableImage.
            let textURL = folder.appendingPathComponent("not-an-image.png")
            try Data("hello world".utf8).write(to: textURL)
            suite.expect(TOTPQRImageReader.read(url: textURL) == .unreadableImage,
                         "a corrupt or non-image file reports unreadableImage")
        } catch {
            suite.expect(false, "image QR fixtures failed: \(error)")
        }

        // Verify all 15 localizations for the new strings.
        for language in AppLanguage.allCases {
            let s = FeatureStrings.totpAuthenticator(language)
            let values = [s.scanImage, s.scanImageNoCode, s.scanImageUnreadable,
                          s.pasteShortcutLabel, s.shortcutRecommendedFormat,
                          s.shortcutRecommendHint, s.pasted, s.accessibilityPasteNote,
                          s.exportBackup, s.importBackup, s.exportSuccessFormat,
                          s.exportFailed, s.importSuccessFormat, s.importWithSkippedFormat,
                          s.importAllSkippedFormat, s.importInvalidFile, s.importNoAccounts,
                          s.importFailed]
            suite.expect(values.allSatisfy { !$0.isEmpty && !$0.contains("\u{2014}") },
                         "new verification-code strings are localized without em-dash in \(language.rawValue)")
            suite.expect(s.shortcutRecommendedFormat.contains("%@"),
                         "recommended shortcut format carries %@ in \(language.rawValue)")
            suite.expect(s.exportSuccessFormat.contains("%d")
                            && s.importSuccessFormat.contains("%d")
                            && s.importAllSkippedFormat.contains("%d")
                            && s.importWithSkippedFormat.components(separatedBy: "%d").count == 3,
                         "backup status format strings carry expected %d placeholders in \(language.rawValue)")
        }
    }

    private static func makeQRCodeImage(payload: String) -> CGImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(payload.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        // Add a crisp white quiet zone around the QR code.
        let extent = scaled.extent.insetBy(dx: -40, dy: -40)
        let background = CIImage(color: .white).cropped(to: extent)
        let composed = scaled.composited(over: background)
        let context = CIContext(options: nil)
        return context.createCGImage(composed, from: extent)
    }

    // MARK: - Display

    private static func display(_ suite: TestSuite) {
        suite.expect(TOTPSupport.grouped("123456") == "123 456",
                     "six-digit codes are split in half")
        suite.expect(TOTPSupport.grouped("12345678") == "1234 5678",
                     "eight-digit codes are split in half")
        suite.expect(TOTPSupport.grouped("1") == "1", "a single digit is untouched")
        suite.expect(TOTPSupport.maskedCode(digits: 6) == "••• •••",
                     "the mask follows the digit count")
        suite.expect(TOTPSupport.maskedCode(digits: 8) == "•••• ••••",
                     "an eight-digit mask has four dots per half")
        suite.expect(TOTPSupport.maskedCode(digits: 0) == "•",
                     "a nonsensical digit count still yields a mask")

        suite.expect(TOTPAlgorithm.allCases.map(\.rawValue) == ["SHA1", "SHA256", "SHA512"],
                     "the algorithm list is stable")
        suite.expect(TOTPAlgorithm(linkValue: "sha-512") == .sha512,
                     "the hyphenated link spelling maps to SHA512")

        let account = TOTPAccount(name: "GitHub", issuer: "GitHub")
        let roundTrip = (try? JSONEncoder().encode(account))
            .flatMap { try? JSONDecoder().decode(TOTPAccount.self, from: $0) }
        suite.expect(roundTrip == account, "the account model round trips through JSON")
        suite.expect(!String(data: (try? JSONEncoder().encode(account)) ?? Data(), encoding: .utf8)!
                        .lowercased().contains("secret"),
                     "the encoded account model never mentions a secret")

        suite.expect(TOTPAccount(name: "SpringJill2209@outlook.com", issuer: "Microsoft").displayName
                        == "Microsoft - SpringJill2209",
                     "displayName formats stored email accounts with issuer prefix")
        suite.expect(TOTPAccount(name: "zbl-jerry", issuer: "GitHub").displayName
                        == "GitHub - zbl-jerry",
                     "displayName formats stored non-email accounts with issuer prefix")
        suite.expect(TOTPAccount(name: "GitHub - alice", issuer: "GitHub").displayName
                        == "GitHub - alice",
                     "displayName does not duplicate an existing issuer prefix")
        suite.expect(TOTPAccount(name: "github - alice", issuer: "GitHub").displayName
                        == "github - alice",
                     "displayName matches an existing issuer prefix case-insensitively")
        suite.expect(TOTPAccount(name: "JuiceFS", issuer: "JuiceFS").displayName == "JuiceFS",
                     "displayName deduplicates identical name and issuer")
        suite.expect(TOTPAccount(name: "alice@example.com", issuer: "").displayName
                        == "alice@example.com",
                     "displayName keeps the full account name when issuer is empty")
        suite.expect(TOTPAccount(name: "", issuer: "Aliyun").displayName == "Aliyun",
                     "displayName falls back to issuer when name is empty")
    }
}

private extension Result where Success == TOTPImportedAccount, Failure == TOTPError {
    var failureIsMalformed: Bool {
        if case .failure(.malformed) = self { return true }
        return false
    }
}

private extension Result where Success == TOTPAccount, Failure == TOTPError {
    var failureIsInvalidName: Bool {
        if case .failure(.invalidName) = self { return true }
        return false
    }

    var failureIsInvalidDigits: Bool {
        if case .failure(.invalidDigits) = self { return true }
        return false
    }

    var failureIsInvalidPeriod: Bool {
        if case .failure(.invalidPeriod) = self { return true }
        return false
    }
}
