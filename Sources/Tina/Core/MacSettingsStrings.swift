// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

struct MacSettingsStrings {
    fileprivate(set) var title: String
    let hubDescription: String
    let caption: String
    let current: String
    let save: String
    let apply: String
    let undo: String
    let empty: String
    let failed: String
}

extension FeatureStrings {
    static func macSettings(_ language: AppLanguage) -> MacSettingsStrings {
        switch language {
        case .nl:
            var text = MacSettingsStrings.enUS
            text.title = "Mac-instellingen"
            return text
        case .cs:
            var text = MacSettingsStrings.enUS
            text.title = "Nastavení Macu"
            return text
        case .ca:
            var text = MacSettingsStrings.enUS
            text.title = "Configuració del Mac"
            return text
        case .enUS: return .enUS
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .sk: return .sk
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        case .uk: return .uk
        }
    }
}

extension MacSettingsStrings {
    static let enUS = MacSettingsStrings(
        title: "macOS Settings Snapshot",
        hubDescription: "Save everyday macOS settings, compare them with this Mac and apply only what differs.",
        caption: "Only user-level settings are read and written. No administrator rights, no privacy permissions, nothing system-wide.",
        current: "Current values",
        save: "Save Snapshot",
        apply: "Apply",
        undo: "Undo Last Apply",
        empty: "No snapshots yet.",
        failed: "Some values could not be written."
    )

    static let ptBR = MacSettingsStrings(
        title: "Instantâneo de configurações do macOS",
        hubDescription: "Guarde configurações do dia a dia do macOS, compare com este Mac e aplique apenas o que difere.",
        caption: "Apenas configurações de usuário são lidas e gravadas. Sem direitos de administrador, sem permissões de privacidade, nada do sistema inteiro.",
        current: "Valores atuais",
        save: "Guardar instantâneo",
        apply: "Aplicar",
        undo: "Desfazer última aplicação",
        empty: "Ainda não há instantâneos.",
        failed: "Alguns valores não puderam ser gravados."
    )

    static let tr = MacSettingsStrings(
        title: "macOS Ayarları Anlık Görüntüsü",
        hubDescription: "Günlük macOS ayarlarını kaydedin, bu Mac ile karşılaştırın ve yalnızca farklı olanları uygulayın.",
        caption: "Yalnızca kullanıcı ayarları okunur ve yazılır. Yönetici hakkı, gizlilik izni veya sistem geneli değişiklik yok.",
        current: "Geçerli değerler",
        save: "Anlık görüntü kaydet",
        apply: "Uygula",
        undo: "Son uygulamayı geri al",
        empty: "Henüz anlık görüntü yok.",
        failed: "Bazı değerler yazılamadı."
    )

    static let ru = MacSettingsStrings(
        title: "Снимок настроек macOS",
        hubDescription: "Сохраняйте повседневные настройки macOS, сравнивайте с этим Mac и применяйте только отличия.",
        caption: "Читаются и записываются только пользовательские настройки. Без прав администратора, без разрешений конфиденциальности, ничего системного.",
        current: "Текущие значения",
        save: "Сохранить снимок",
        apply: "Применить",
        undo: "Отменить последнее применение",
        empty: "Снимков пока нет.",
        failed: "Некоторые значения не удалось записать."
    )

    static let es = MacSettingsStrings(
        title: "Instantánea de ajustes de macOS",
        hubDescription: "Guarda ajustes cotidianos de macOS, compáralos con este Mac y aplica solo lo que difiere.",
        caption: "Solo se leen y escriben ajustes de usuario. Sin derechos de administrador, sin permisos de privacidad, nada para todo el sistema.",
        current: "Valores actuales",
        save: "Guardar instantánea",
        apply: "Aplicar",
        undo: "Deshacer última aplicación",
        empty: "Aún no hay instantáneas.",
        failed: "Algunos valores no se pudieron escribir."
    )

    static let sk = MacSettingsStrings(
        title: "Snímka nastavení macOS",
        hubDescription: "Uložte každodenné nastavenia macOS, porovnajte ich s týmto Macom a použite iba rozdiely.",
        caption: "Čítajú a zapisujú sa iba používateľské nastavenia. Bez práv správcu, bez povolení ochrany súkromia, nič systémové.",
        current: "Aktuálne hodnoty",
        save: "Uložiť snímku",
        apply: "Použiť",
        undo: "Vrátiť posledné použitie",
        empty: "Zatiaľ žiadne snímky.",
        failed: "Niektoré hodnoty sa nepodarilo zapísať."
    )

    static let de = MacSettingsStrings(
        title: "macOS-Einstellungs-Snapshot",
        hubDescription: "Speichern Sie alltägliche macOS-Einstellungen, vergleichen Sie sie mit diesem Mac und wenden Sie nur Abweichungen an.",
        caption: "Nur Benutzereinstellungen werden gelesen und geschrieben. Keine Administratorrechte, keine Datenschutzberechtigungen, nichts systemweit.",
        current: "Aktuelle Werte",
        save: "Snapshot speichern",
        apply: "Anwenden",
        undo: "Letzte Anwendung rückgängig",
        empty: "Noch keine Snapshots.",
        failed: "Einige Werte konnten nicht geschrieben werden."
    )

    static let fr = MacSettingsStrings(
        title: "Instantané des réglages macOS",
        hubDescription: "Enregistrez des réglages macOS du quotidien, comparez-les à ce Mac et n’appliquez que les différences.",
        caption: "Seuls des réglages utilisateur sont lus et écrits. Aucun droit d’administrateur, aucune autorisation de confidentialité, rien à l’échelle du système.",
        current: "Valeurs actuelles",
        save: "Enregistrer l’instantané",
        apply: "Appliquer",
        undo: "Annuler la dernière application",
        empty: "Aucun instantané.",
        failed: "Certaines valeurs n’ont pas pu être écrites."
    )

    static let it = MacSettingsStrings(
        title: "Istantanea impostazioni macOS",
        hubDescription: "Salva impostazioni macOS quotidiane, confrontale con questo Mac e applica solo le differenze.",
        caption: "Vengono lette e scritte solo impostazioni utente. Nessun diritto di amministratore, nessuna autorizzazione alla privacy, nulla a livello di sistema.",
        current: "Valori attuali",
        save: "Salva istantanea",
        apply: "Applica",
        undo: "Annulla ultima applicazione",
        empty: "Nessuna istantanea.",
        failed: "Alcuni valori non sono stati scritti."
    )

    static let ja = MacSettingsStrings(
        title: "macOS 設定スナップショット",
        hubDescription: "日常的な macOS 設定を保存し、この Mac と比較して差分だけを適用します。",
        caption: "読み書きするのはユーザー設定だけです。管理者権限、プライバシー許可、システム全体の変更は行いません。",
        current: "現在の値",
        save: "スナップショットを保存",
        apply: "適用",
        undo: "最後の適用を取り消す",
        empty: "スナップショットはまだありません。",
        failed: "一部の値を書き込めませんでした。"
    )

    static let ko = MacSettingsStrings(
        title: "macOS 설정 스냅샷",
        hubDescription: "일상적인 macOS 설정을 저장하고 이 Mac과 비교해 다른 항목만 적용합니다.",
        caption: "사용자 설정만 읽고 씁니다. 관리자 권한, 개인정보 보호 권한, 시스템 전체 변경은 없습니다.",
        current: "현재 값",
        save: "스냅샷 저장",
        apply: "적용",
        undo: "마지막 적용 취소",
        empty: "아직 스냅샷이 없습니다.",
        failed: "일부 값을 쓰지 못했습니다."
    )

    static let zhHans = MacSettingsStrings(
        title: "macOS 设置快照",
        hubDescription: "保存常用的 macOS 设置，与这台 Mac 对比，只应用有差异的项。",
        caption: "只读写用户级设置。不需要管理员权限，不涉及隐私权限，不修改系统级内容。",
        current: "当前值",
        save: "保存快照",
        apply: "应用",
        undo: "撤销上次应用",
        empty: "还没有快照。",
        failed: "部分值无法写入。"
    )

    static let zhTW = MacSettingsStrings(
        title: "macOS 設定快照",
        hubDescription: "儲存常用的 macOS 設定，與這台 Mac 比較，只套用有差異的項目。",
        caption: "只讀寫使用者層級設定。不需要管理員權限，不涉及隱私權限，不修改系統層級內容。",
        current: "目前值",
        save: "儲存快照",
        apply: "套用",
        undo: "復原上次套用",
        empty: "還沒有快照。",
        failed: "部分值無法寫入。"
    )

    static let zhHK = MacSettingsStrings(
        title: "macOS 設定快照",
        hubDescription: "儲存常用的 macOS 設定，與這台 Mac 比較，只套用有差異的項目。",
        caption: "只讀寫使用者層級設定。不需要管理員權限，不涉及隱私權限，不修改系統層級內容。",
        current: "目前值",
        save: "儲存快照",
        apply: "套用",
        undo: "復原上次套用",
        empty: "還沒有快照。",
        failed: "部分值無法寫入。"
    )

    static let uk = MacSettingsStrings(
        title: "Знімок налаштувань macOS",
        hubDescription: "Зберігайте повсякденні налаштування macOS, порівнюйте з цим Mac і застосовуйте лише відмінності.",
        caption: "Читаються й записуються лише користувацькі налаштування. Без прав адміністратора, без дозволів конфіденційності, нічого системного.",
        current: "Поточні значення",
        save: "Зберегти знімок",
        apply: "Застосувати",
        undo: "Скасувати останнє застосування",
        empty: "Знімків ще немає.",
        failed: "Деякі значення не вдалося записати."
    )

    static func noChanges(language: AppLanguage) -> String {
        switch language {
        case .enUS: return "This Mac’s settings already match the snapshot. There are no changes to apply."
        case .nl: return "De instellingen op deze Mac komen al overeen met de momentopname. Er zijn geen wijzigingen om toe te passen."
        case .ptBR: return "As configurações deste Mac já correspondem ao instantâneo. Não há alterações para aplicar."
        case .tr: return "Bu Mac’in ayarları anlık görüntüyle zaten aynı. Uygulanacak değişiklik yok."
        case .ru: return "Настройки этого Mac уже совпадают со снимком. Применять изменения не нужно."
        case .es: return "Los ajustes de este Mac ya coinciden con la instantánea. No hay cambios que aplicar."
        case .sk: return "Nastavenia tohto Macu sa už zhodujú so snímkou. Nie je potrebné použiť žiadne zmeny."
        case .cs: return "Nastavení tohoto Macu se už shodují se snímkem. Není třeba použít žádné změny."
        case .de: return "Die Einstellungen dieses Mac stimmen bereits mit dem Snapshot überein. Es gibt keine Änderungen anzuwenden."
        case .fr: return "Les réglages de ce Mac correspondent déjà à l’instantané. Aucune modification à appliquer."
        case .it: return "Le impostazioni di questo Mac corrispondono già all’istantanea. Non ci sono modifiche da applicare."
        case .ja: return "このMacの設定はすでにスナップショットと一致しています。適用する変更はありません。"
        case .ko: return "이 Mac의 설정이 이미 스냅샷과 일치합니다. 적용할 변경 사항이 없습니다."
        case .uk: return "Налаштування цього Mac уже збігаються зі знімком. Застосовувати зміни не потрібно."
        case .zhHans: return "这台 Mac 的设置已与快照一致，无需应用更改。"
        case .zhTW, .zhHK: return "這台 Mac 的設定已與快照一致，無需套用變更。"
        case .ca: return "La configuració d’aquest Mac ja coincideix amb la instantània. No hi ha canvis per aplicar."
        }
    }

    static func boolLabel(_ enabled: Bool, language: AppLanguage) -> String {
        switch language {
        case .zhHans: return enabled ? "开启" : "关闭"
        case .zhTW, .zhHK: return enabled ? "開啟" : "關閉"
        case .ja: return enabled ? "オン" : "オフ"
        case .ko: return enabled ? "켬" : "끔"
        case .de: return enabled ? "Ein" : "Aus"
        case .fr: return enabled ? "Activé" : "Désactivé"
        case .es: return enabled ? "Activado" : "Desactivado"
        case .it: return enabled ? "Attivo" : "Disattivo"
        case .ptBR: return enabled ? "Ativado" : "Desativado"
        case .ru: return enabled ? "Вкл." : "Выкл."
        case .uk: return enabled ? "Увімк." : "Вимк."
        case .tr: return enabled ? "Açık" : "Kapalı"
        case .nl: return enabled ? "Aan" : "Uit"
        case .cs, .sk: return enabled ? "Zapnuto" : "Vypnuto"
        case .ca: return enabled ? "Activat" : "Desactivat"
        case .enUS: return enabled ? "On" : "Off"
        }
    }

    static func settingName(for setting: MacSetting, language: AppLanguage) -> String {
        switch (setting, language) {
        case (.dockAutoHide, .zhHans): return "自动隐藏程序坞"
        case (.dockAutoHide, .zhTW), (.dockAutoHide, .zhHK): return "自動隱藏 Dock"
        case (.dockAutoHide, .ja): return "Dock を自動的に隠す"
        case (.dockAutoHide, .ko): return "Dock 자동 가리기"
        case (.dockAutoHide, .de): return "Dock automatisch ausblenden"
        case (.dockAutoHide, .fr): return "Masquer automatiquement le Dock"
        case (.dockAutoHide, .es): return "Ocultar automáticamente el Dock"
        case (.dockAutoHide, .it): return "Nascondi automaticamente il Dock"
        case (.dockAutoHide, .ptBR): return "Ocultar Dock automaticamente"
        case (.dockAutoHide, .ru): return "Автоскрытие Dock"
        case (.dockAutoHide, .uk): return "Автоприховування Dock"
        case (.dockAutoHide, .tr): return "Dock’u otomatik gizle"
        case (.dockAutoHide, .nl): return "Dock automatisch verbergen"
        case (.dockAutoHide, .cs): return "Automaticky skrývat Dock"
        case (.dockAutoHide, .sk): return "Automaticky skrývať Dock"
        case (.dockAutoHide, .ca): return "Oculta el Dock automàticament"
        case (.dockAutoHide, _): return "Automatically hide Dock"

        case (.dockOrientation, .zhHans): return "程序坞位置"
        case (.dockOrientation, .zhTW), (.dockOrientation, .zhHK): return "Dock 位置"
        case (.dockOrientation, .ja): return "Dock の位置"
        case (.dockOrientation, .ko): return "Dock 위치"
        case (.dockOrientation, .de): return "Dock-Position"
        case (.dockOrientation, .fr): return "Position du Dock"
        case (.dockOrientation, .es): return "Posición del Dock"
        case (.dockOrientation, .it): return "Posizione del Dock"
        case (.dockOrientation, .ptBR): return "Posição do Dock"
        case (.dockOrientation, .ru): return "Расположение Dock"
        case (.dockOrientation, .uk): return "Розташування Dock"
        case (.dockOrientation, .tr): return "Dock konumu"
        case (.dockOrientation, .nl): return "Positie van Dock"
        case (.dockOrientation, .cs): return "Poloha Docku"
        case (.dockOrientation, .sk): return "Poloha Docku"
        case (.dockOrientation, .ca): return "Posició del Dock"
        case (.dockOrientation, _): return "Dock position"

        case (.dockMinimizeEffect, .zhHans): return "最小化窗口效果"
        case (.dockMinimizeEffect, .zhTW), (.dockMinimizeEffect, .zhHK): return "縮小視窗效果"
        case (.dockMinimizeEffect, .ja): return "ウィンドウをしまうエフェクト"
        case (.dockMinimizeEffect, .ko): return "윈도우 최소화 효과"
        case (.dockMinimizeEffect, .de): return "Minimieren-Effekt"
        case (.dockMinimizeEffect, .fr): return "Effet de réduction"
        case (.dockMinimizeEffect, .es): return "Efecto al minimizar"
        case (.dockMinimizeEffect, .it): return "Effetto di riduzione"
        case (.dockMinimizeEffect, .ptBR): return "Efeito ao minimizar"
        case (.dockMinimizeEffect, .ru): return "Эффект сворачивания"
        case (.dockMinimizeEffect, .uk): return "Ефект згортання"
        case (.dockMinimizeEffect, .tr): return "Küçültme efekti"
        case (.dockMinimizeEffect, .nl): return "Minimaliseereffect"
        case (.dockMinimizeEffect, .cs): return "Efekt minimalizace"
        case (.dockMinimizeEffect, .sk): return "Efekt minimalizácie"
        case (.dockMinimizeEffect, .ca): return "Efecte de minimització"
        case (.dockMinimizeEffect, _): return "Minimize effect"

        case (.finderShowHidden, .zhHans): return "访达显示隐藏文件"
        case (.finderShowHidden, .zhTW), (.finderShowHidden, .zhHK): return "Finder 顯示隱藏檔案"
        case (.finderShowHidden, .ja): return "Finder で隠しファイルを表示"
        case (.finderShowHidden, .ko): return "Finder에서 숨긴 파일 보기"
        case (.finderShowHidden, .de): return "Versteckte Dateien im Finder"
        case (.finderShowHidden, .fr): return "Fichiers masqués dans le Finder"
        case (.finderShowHidden, .es): return "Archivos ocultos en Finder"
        case (.finderShowHidden, .it): return "File nascosti nel Finder"
        case (.finderShowHidden, .ptBR): return "Arquivos ocultos no Finder"
        case (.finderShowHidden, .ru): return "Скрытые файлы в Finder"
        case (.finderShowHidden, .uk): return "Приховані файли у Finder"
        case (.finderShowHidden, .tr): return "Finder’da gizli dosyalar"
        case (.finderShowHidden, .nl): return "Verborgen bestanden in Finder"
        case (.finderShowHidden, .cs): return "Skryté soubory ve Finderu"
        case (.finderShowHidden, .sk): return "Skryté súbory vo Finderi"
        case (.finderShowHidden, .ca): return "Fitxers ocults al Finder"
        case (.finderShowHidden, _): return "Show hidden files in Finder"

        case (.finderShowExtensions, .zhHans): return "显示所有文件扩展名"
        case (.finderShowExtensions, .zhTW), (.finderShowExtensions, .zhHK): return "顯示所有副檔名"
        case (.finderShowExtensions, .ja): return "すべてのファイル拡張子を表示"
        case (.finderShowExtensions, .ko): return "모든 파일 확장자 보기"
        case (.finderShowExtensions, .de): return "Alle Dateierweiterungen anzeigen"
        case (.finderShowExtensions, .fr): return "Afficher toutes les extensions"
        case (.finderShowExtensions, .es): return "Mostrar todas las extensiones"
        case (.finderShowExtensions, .it): return "Mostra tutte le estensioni"
        case (.finderShowExtensions, .ptBR): return "Mostrar todas as extensões"
        case (.finderShowExtensions, .ru): return "Показывать расширения файлов"
        case (.finderShowExtensions, .uk): return "Показувати розширення файлів"
        case (.finderShowExtensions, .tr): return "Tüm dosya uzantılarını göster"
        case (.finderShowExtensions, .nl): return "Toon alle bestandsextensies"
        case (.finderShowExtensions, .cs): return "Zobrazovat přípony souborů"
        case (.finderShowExtensions, .sk): return "Zobrazovať prípony súborov"
        case (.finderShowExtensions, .ca): return "Mostra totes les extensions"
        case (.finderShowExtensions, _): return "Show all filename extensions"

        case (.finderShowPathBar, .zhHans): return "访达路径栏"
        case (.finderShowPathBar, .zhTW), (.finderShowPathBar, .zhHK): return "Finder 路徑列"
        case (.finderShowPathBar, .ja): return "Finder のパスバー"
        case (.finderShowPathBar, .ko): return "Finder 경로 막대"
        case (.finderShowPathBar, .de): return "Finder-Pfadleiste"
        case (.finderShowPathBar, .fr): return "Barre du chemin d’accès"
        case (.finderShowPathBar, .es): return "Barra de ruta en Finder"
        case (.finderShowPathBar, .it): return "Barra del percorso nel Finder"
        case (.finderShowPathBar, .ptBR): return "Barra de caminho no Finder"
        case (.finderShowPathBar, .ru): return "Строка пути в Finder"
        case (.finderShowPathBar, .uk): return "Рядок шляху у Finder"
        case (.finderShowPathBar, .tr): return "Finder yol çubuğu"
        case (.finderShowPathBar, .nl): return "Padbalk in Finder"
        case (.finderShowPathBar, .cs): return "Řádek cesty ve Finderu"
        case (.finderShowPathBar, .sk): return "Lišta cesty vo Finderi"
        case (.finderShowPathBar, .ca): return "Barra de ruta al Finder"
        case (.finderShowPathBar, _): return "Finder path bar"

        case (.keyboardRepeatRate, .zhHans): return "按键重复速率"
        case (.keyboardRepeatRate, .zhTW), (.keyboardRepeatRate, .zhHK): return "按鍵重複速率"
        case (.keyboardRepeatRate, .ja): return "キーのリピート速度"
        case (.keyboardRepeatRate, .ko): return "키 반복 속도"
        case (.keyboardRepeatRate, .de): return "Tastenwiederholrate"
        case (.keyboardRepeatRate, .fr): return "Vitesse de répétition des touches"
        case (.keyboardRepeatRate, .es): return "Velocidad de repetición de teclas"
        case (.keyboardRepeatRate, .it): return "Velocità di ripetizione tasti"
        case (.keyboardRepeatRate, .ptBR): return "Velocidade de repetição de tecla"
        case (.keyboardRepeatRate, .ru): return "Скорость повтора клавиш"
        case (.keyboardRepeatRate, .uk): return "Швидкість повтору клавіш"
        case (.keyboardRepeatRate, .tr): return "Tuş yineleme hızı"
        case (.keyboardRepeatRate, .nl): return "Toetsherhalingssnelheid"
        case (.keyboardRepeatRate, .cs): return "Rychlost opakování kláves"
        case (.keyboardRepeatRate, .sk): return "Rýchlosť opakovania klávesov"
        case (.keyboardRepeatRate, .ca): return "Velocitat de repetició de tecles"
        case (.keyboardRepeatRate, _): return "Key repeat rate"

        case (.keyboardRepeatDelay, .zhHans): return "重复前延迟"
        case (.keyboardRepeatDelay, .zhTW), (.keyboardRepeatDelay, .zhHK): return "重複前延遲"
        case (.keyboardRepeatDelay, .ja): return "リピート入力認識までの時間"
        case (.keyboardRepeatDelay, .ko): return "반복 지연 시간"
        case (.keyboardRepeatDelay, .de): return "Verzögerung bis zur Wiederholung"
        case (.keyboardRepeatDelay, .fr): return "Pause avant répétition"
        case (.keyboardRepeatDelay, .es): return "Retraso hasta la repetición"
        case (.keyboardRepeatDelay, .it): return "Ritardo prima della ripetizione"
        case (.keyboardRepeatDelay, .ptBR): return "Atraso até a repetição"
        case (.keyboardRepeatDelay, .ru): return "Задержка перед повтором"
        case (.keyboardRepeatDelay, .uk): return "Затримка перед повтором"
        case (.keyboardRepeatDelay, .tr): return "Yineleme gecikmesi"
        case (.keyboardRepeatDelay, .nl): return "Vertraging vóór herhaling"
        case (.keyboardRepeatDelay, .cs): return "Prodleva před opakováním"
        case (.keyboardRepeatDelay, .sk): return "Oneskorenie pred opakovaním"
        case (.keyboardRepeatDelay, .ca): return "Retard abans de la repetició"
        case (.keyboardRepeatDelay, _): return "Delay until repeat"

        case (.screenshotLocation, .zhHans): return "系统截屏保存位置"
        case (.screenshotLocation, .zhTW), (.screenshotLocation, .zhHK): return "系統截圖儲存位置"
        case (.screenshotLocation, .ja): return "スクリーンショットの保存先"
        case (.screenshotLocation, .ko): return "스크린샷 저장 위치"
        case (.screenshotLocation, .de): return "Speicherort für Bildschirmfotos"
        case (.screenshotLocation, .fr): return "Emplacement des captures d’écran"
        case (.screenshotLocation, .es): return "Ubicación de capturas de pantalla"
        case (.screenshotLocation, .it): return "Posizione istantanee schermo"
        case (.screenshotLocation, .ptBR): return "Local das capturas de tela"
        case (.screenshotLocation, .ru): return "Папка для снимков экрана"
        case (.screenshotLocation, .uk): return "Папка для знімків екрана"
        case (.screenshotLocation, .tr): return "Ekran görüntüsü konumu"
        case (.screenshotLocation, .nl): return "Locatie voor schermafbeeldingen"
        case (.screenshotLocation, .cs): return "Umístění snímků obrazovky"
        case (.screenshotLocation, .sk): return "Umiestnenie snímok obrazovky"
        case (.screenshotLocation, .ca): return "Ubicació de les captures"
        case (.screenshotLocation, _): return "Screenshot save location"

        case (.screenshotFormat, .zhHans): return "系统截屏格式"
        case (.screenshotFormat, .zhTW), (.screenshotFormat, .zhHK): return "系統截圖格式"
        case (.screenshotFormat, .ja): return "スクリーンショットの形式"
        case (.screenshotFormat, .ko): return "스크린샷 형식"
        case (.screenshotFormat, .de): return "Format für Bildschirmfotos"
        case (.screenshotFormat, .fr): return "Format des captures d’écran"
        case (.screenshotFormat, .es): return "Formato de capturas de pantalla"
        case (.screenshotFormat, .it): return "Formato istantanee schermo"
        case (.screenshotFormat, .ptBR): return "Formato das capturas de tela"
        case (.screenshotFormat, .ru): return "Формат снимков экрана"
        case (.screenshotFormat, .uk): return "Формат знімків екрана"
        case (.screenshotFormat, .tr): return "Ekran görüntüsü biçimi"
        case (.screenshotFormat, .nl): return "Indeling van schermafbeeldingen"
        case (.screenshotFormat, .cs): return "Formát snímků obrazovky"
        case (.screenshotFormat, .sk): return "Formát snímok obrazovky"
        case (.screenshotFormat, .ca): return "Format de les captures"
        case (.screenshotFormat, _): return "Screenshot format"
        }
    }
}
