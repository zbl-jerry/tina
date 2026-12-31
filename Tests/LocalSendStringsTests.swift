// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

private struct LocalSendStringFailure: Error {
    let detail: String
}

func testLocalSendStrings() throws {
    typealias Key = LocalSendStrings.Key
    guard Key.allCases.count == 111 else {
        throw LocalSendStringFailure(detail: "Unexpected LocalSend key count")
    }
    let guidance: Set<Key> = [.sourceChanged, .subtitle, .networkDescription, .networkDenied, .policyHelp,
                              .pinHelp, .resetWarning, .troubleshooting, .privacy,
                              .networkUnknown, .searchDevices, .searching, .foundDevices, .noInterfaces,
                              .multicastFailed, .noListener, .encrypted, .unencrypted, .confirmHTTP,
                              .sendUnencrypted, .files, .useHTTP, .httpWarning, .httpHelp,
                              .disablePINFirst, .httpPINUnavailable]
    for language in AppLanguage.allCases {
        for key in Key.allCases {
            let value = LocalSendStrings.text(key, language: language)
            let label = "\(language.rawValue) LocalSend.\(key)"
            guard !value.isEmpty, value == value.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.contains("%"), !value.contains("{") else {
                throw LocalSendStringFailure(detail: "Expected plain text for \(label)")
            }
            if guidance.contains(key), language != .enUS,
               value == LocalSendStrings.text(key, language: .enUS) {
                throw LocalSendStringFailure(detail: "Untranslated guidance for \(label)")
            }
        }
        for key in [Key.useHTTP, .httpHelp] {
            let value = LocalSendStrings.text(key, language: language)
            guard value.contains("HTTPS"), value.replacingOccurrences(of: "HTTPS", with: "").contains("HTTP") else {
                throw LocalSendStringFailure(detail: "Missing protocol in \(language.rawValue) LocalSend.\(key)")
            }
        }
        guard LocalSendStrings.text(.title, language: language) == "LocalSend",
              LocalSendStrings.text(.sendViaLocalSend, language: language).contains("LocalSend"),
              LocalSendStrings.text(.keywords, language: language).contains("LocalSend"),
              LocalSendStrings.text(.keywords, language: language).contains("PIN"),
              LocalSendStrings.text(.noInterfaces, language: language).contains("IPv4"),
              LocalSendStrings.text(.searching, language: language).hasSuffix("…"),
              LocalSendStrings.text(.encrypted, language: language) != LocalSendStrings.text(.unencrypted, language: language),
              LocalSendStrings.text(.confirmHTTP, language: language).contains("HTTP"),
              !LocalSendStrings.text(.confirmHTTP, language: language).contains("HTTPS"),
              LocalSendStrings.text(.sendUnencrypted, language: language) != LocalSendStrings.text(.send, language: language),
              LocalSendStrings.text(.httpHelp, language: language).uppercased().contains("PIN"),
              LocalSendStrings.text(.httpWarning, language: language).contains("HTTP"),
              LocalSendStrings.text(.httpPINUnavailable, language: language).contains("HTTPS"),
              LocalSendStrings.text(.accept, language: language) != LocalSendStrings.text(.reject, language: language),
              LocalSendStrings.text(.sendComplete, language: language) != LocalSendStrings.text(.receiveComplete, language: language) else {
            throw LocalSendStringFailure(detail: "Invalid LocalSend labels for \(language.rawValue)")
        }
    }
}
