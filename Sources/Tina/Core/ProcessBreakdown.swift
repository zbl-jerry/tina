// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// Per-app usage shown in the System section and metric details.
enum BreakdownKind {
    case cpu, gpu, memory, energy, network

    func processRefreshInterval(configuredMonitorInterval: Int) -> TimeInterval {
        switch self {
        case .cpu, .gpu, .energy:
            return TimeInterval(Defaults.sanitizedMonitorInterval(configuredMonitorInterval))
        case .memory, .network:
            return 4
        }
    }

    func emptyProcessText(isLoading: Bool, language: AppLanguage) -> String {
        let strings = Strings.localized(language)
        if isLoading { return strings.breakdownMeasuring }
        switch self {
        case .energy: return strings.energyAppsIdle
        case .network: return strings.networkAppsIdle
        case .cpu, .gpu, .memory: return Self.noProcessData(language)
        }
    }

    private static func noProcessData(_ language: AppLanguage) -> String {
        switch language {
        case .enUS: return "No process data available"
        case .nl: return "Geen procesgegevens beschikbaar"
        case .ptBR: return "Nenhum dado de processo disponível"
        case .tr: return "İşlem verisi yok"
        case .ru: return "Нет данных о процессах"
        case .es: return "No hay datos de procesos disponibles"
        case .sk: return "Údaje o procesoch nie sú k dispozícii"
        case .cs: return "Údaje o procesech nejsou k dispozici"
        case .de: return "Keine Prozessdaten verfügbar"
        case .fr: return "Aucune donnée sur les processus"
        case .it: return "Nessun dato sui processi disponibile"
        case .ja: return "プロセスのデータがありません"
        case .ko: return "프로세스 데이터가 없습니다"
        case .uk: return "Немає даних про процеси"
        case .zhHans: return "暂无进程数据"
        case .zhTW: return "暫無程序資料"
        case .zhHK: return "暫無程序資料"
        case .ca: return "No hi ha dades de processos disponibles"
        }
    }
}
