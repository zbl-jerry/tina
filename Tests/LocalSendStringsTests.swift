// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

private struct LocalSendStringFailure: Error {
    let detail: String
}

func testLocalSendStrings() throws {
    typealias Key = LocalSendStrings.Key
    guard Key.allCases.count == 158 else {
        throw LocalSendStringFailure(detail: "Unexpected LocalSend key count")
    }
    guard LocalSendStrings.text(.history, language: .enUS) == "Transfer history" else {
        throw LocalSendStringFailure(detail: "Unexpected enUS LocalSend.history")
    }
    guard LocalSendStrings.text(.chooseFiles, language: .enUS) == "Choose files or folders…",
          LocalSendStrings.text(.dropFiles, language: .enUS) == "Drop files or folders here",
          LocalSendStrings.text(.fromClipboard, language: .enUS) == "From clipboard" else {
        throw LocalSendStringFailure(detail: "Unexpected enUS LocalSend send window labels")
    }
    let compactLabels: [Key: String] = [
        .readyToReceive: "可接收", .plainReceive: "明文接收", .disabled: "已关闭", .sendOnly: "仅可发送",
        .addManually: "手动添加…", .manage: "管理…", .change: "更改…", .restoreDefault: "恢复默认",
        .chooseFiles: "选择文件或文件夹…", .dropFiles: "将文件或文件夹拖到这里", .fromClipboard: "来自剪贴板",
        .sendFiles: "发文件", .sendText: "发文字", .searching: "搜索中…", .address: "IP 地址或主机名",
        .emptySearch: "未发现设备，请确认双方连接了同一 Wi-Fi。", .encryptedReceive: "加密接收",
        .setPIN: "设置接收 PIN", .requirePIN: "接收时要求 PIN", .disablePINFirst: "请先关闭接收 PIN",
        .autoCopy: "自动复制收到的文字", .saveFolder: "保存到", .showInPanel: "在菜单栏面板中显示",
        .trustedAutoAccept: "信任并自动保存", .autoSaveEnabled: "已开启自动保存",
        .noTrustedDevices: "暂无可信设备", .untrust: "取消信任",
        .history: "传输历史", .historyEmpty: "暂无传输记录", .historyAll: "全部",
        .historyIncoming: "接收", .historyOutgoing: "发送", .clearHistory: "清空传输历史",
        .showAllHistory: "显示全部", .collapseHistory: "收起",
        .historyHelp: "在这台 Mac 上保留最近 50 条收发记录（仅存元数据，不保存文字内容）。清除记录不会删除文件。",
    ]
    for (key, expected) in compactLabels where LocalSendStrings.text(key, language: .zhHans) != expected {
        throw LocalSendStringFailure(detail: "Unexpected zhHans LocalSend.\(key)")
    }
    let encryption = LocalSendStrings.text(.encryptionHelp, language: .zhHans)
    let policy = LocalSendStrings.text(.policyHelp, language: .zhHans)
    guard encryption.contains("部分使用 HTTP 的设备可能找不到这台 Mac"),
          encryption.contains("关闭后使用 HTTP 明文接收"), encryption.contains("可信局域网"),
          policy.contains("自动保存这台设备发来的文件"), policy.contains("自动接收文字"),
          policy.contains("设备 ID 和来源 IP"), policy.contains("身份可能被冒用"), policy.contains("仅在可信网络"),
          LocalSendStrings.text(.httpReceiveWarning, language: .zhHans).contains("看到接收内容"),
          LocalSendStrings.text(.pinExplanation, language: .zhHans).contains("可信设备也一样") else {
        throw LocalSendStringFailure(detail: "Incomplete zhHans LocalSend security guidance")
    }
    let guidance: Set<Key> = [.sourceChanged, .subtitle, .networkDescription, .networkDenied, .policyHelp,
                              .pinHelp, .resetWarning, .troubleshooting, .privacy,
                              .networkUnknown, .searchDevices, .searching, .foundDevices, .noInterfaces,
                              .multicastFailed, .noListener, .encrypted, .unencrypted, .untrust, .noTrustedDevices,
                              .chooseFiles, .dropFiles, .fromClipboard,
                              .files, .encryptedReceive, .encryptionHelp,
                              .readyToReceive, .plainReceive, .emptySearch, .pinExplanation, .setPIN,
                              .addManually, .manage, .change, .restoreDefault, .trustedAutoAccept,
                              .disablePINFirst, .httpPINUnavailable, .autoSaveEnabled, .httpReceiveWarning,
                              .history, .historyEmpty, .historyAll, .historyIncoming, .historyOutgoing,
                              .historyHelp, .clearHistory, .showAllHistory, .collapseHistory,
                              .localBusy, .clientAuthMissing, .tooManyFiles, .missedRequest, .resend,
                              .waitingForAcceptance, .sendChecksum, .sendChecksumHelp, .alternatePortNotice,
                              .refreshOnPhoneHint, .vpnDetected, .currentIP, .hashtagHint, .lastSeen,
                              .reachabilityBoth, .reachabilityOutboundOnly, .reachabilityInboundOnly,
                              .showMoreFiles, .acceptAndCopy, .forgetDevice,
                              .networkErrorHint, .peerBusyHint, .invalidListHint, .identityMismatchHint,
                              .setupStepPermission, .setupStepSameWifi, .dropToSend]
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
        for key in [Key.searching, .addManually, .manage, .change, .chooseFiles] {
            guard LocalSendStrings.text(key, language: language).hasSuffix("…") else {
                throw LocalSendStringFailure(detail: "Missing ellipsis in \(language.rawValue) LocalSend.\(key)")
            }
        }
        let help = LocalSendStrings.text(.encryptionHelp, language: language)
        let policyHelp = LocalSendStrings.text(.policyHelp, language: language)
        let pin = LocalSendStrings.text(.pinExplanation, language: language)
        guard help.contains("HTTPS"), help.replacingOccurrences(of: "HTTPS", with: "").contains("HTTP"),
              policyHelp.contains("HTTP"), policyHelp.contains("ID"), policyHelp.contains("IP"),
              LocalSendStrings.text(.httpReceiveWarning, language: language).contains("HTTP"),
              help.contains("Mac"), pin.uppercased().contains("PIN"), pin.contains("4–6"),
              LocalSendStrings.text(.emptySearch, language: language).contains("Wi-Fi"),
              LocalSendStrings.text(.readyToReceive, language: language) != LocalSendStrings.text(.plainReceive, language: language) else {
            throw LocalSendStringFailure(detail: "Invalid receive guidance for \(language.rawValue)")
        }
        guard LocalSendStrings.text(.title, language: language) == "LocalSend",
              LocalSendStrings.text(.sendViaLocalSend, language: language).contains("LocalSend"),
              LocalSendStrings.text(.keywords, language: language).contains("LocalSend"),
              LocalSendStrings.text(.keywords, language: language).contains("PIN"),
              LocalSendStrings.text(.noInterfaces, language: language).contains("IPv4"),
              LocalSendStrings.text(.encrypted, language: language) != LocalSendStrings.text(.unencrypted, language: language),
              LocalSendStrings.text(.trustedAutoAccept, language: language) != LocalSendStrings.text(.untrust, language: language),
              LocalSendStrings.text(.httpPINUnavailable, language: language).contains("HTTPS"),
              LocalSendStrings.text(.accept, language: language) != LocalSendStrings.text(.reject, language: language),
              LocalSendStrings.text(.historyHelp, language: language).contains("Mac"),
              LocalSendStrings.text(.historyIncoming, language: language) != LocalSendStrings.text(.historyOutgoing, language: language),
              LocalSendStrings.text(.showAllHistory, language: language) != LocalSendStrings.text(.collapseHistory, language: language),
              LocalSendStrings.text(.sendComplete, language: language) != LocalSendStrings.text(.receiveComplete, language: language) else {
            throw LocalSendStringFailure(detail: "Invalid LocalSend labels for \(language.rawValue)")
        }
    }
}
