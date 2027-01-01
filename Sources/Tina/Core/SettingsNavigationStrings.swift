// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

struct SettingsNavigationStrings {
    let go: String
    let back: String
    let forward: String
    /// The names macOS gives its own sidebar command in each language.
    let showSidebar: String
    let hideSidebar: String
    let clearSearch: String
    let sectionPinned: String
    let sectionWorkspace: String
    let sectionPreferences: String
    let workspaceTitle: String
    let workspaceDescription: String
    let workspaceDevOps: String
    let workspaceContent: String
    let workspaceMaintenance: String
    let keyboardDomainTitle: String
    let keyboardDomainDescription: String
    let windowsDockDescription: String
    let filesDomainDescription: String
    let soundDomainDescription: String
    let pinAction: String
    let unpinAction: String
    let movePinUp: String
    let movePinDown: String
    let pinLimitReached: String
    let overviewTitle: String
    let openSettings: String
    let statusEnabled: String
    let statusOff: String

    static func localized(_ language: AppLanguage) -> Self {
        switch language {
        case .enUS:
            return Self(
                go: "Go", back: "Back", forward: "Forward",
                showSidebar: "Show Sidebar", hideSidebar: "Hide Sidebar",
                clearSearch: "Clear Search",
                sectionPinned: "Pinned", sectionWorkspace: "Workspace", sectionPreferences: "Preferences",
                workspaceTitle: "Management Tools",
                workspaceDescription: "Open installed editors, lists and system managers. Pin frequent tools to the sidebar.",
                workspaceDevOps: "Dev & System", workspaceContent: "Content & Automation",
                workspaceMaintenance: "Maintenance & Diagnostics",
                keyboardDomainTitle: "Keyboard & Input",
                keyboardDomainDescription: "Key behavior, input source switching, and quit protection.",
                windowsDockDescription: "Window switching, tiling layouts, Dock previews, and pinning.",
                filesDomainDescription: "Clipboard history, Finder actions, Shelf, and URL cleanup.",
                soundDomainDescription: "Per-app volume, output switching, captions, and audio controls.",
                pinAction: "Pin to Sidebar", unpinAction: "Unpin from Sidebar",
                movePinUp: "Move Up", movePinDown: "Move Down",
                pinLimitReached: "Up to 8 pinned items. Unpin one to add another.",
                overviewTitle: "Overview", openSettings: "Open Settings",
                statusEnabled: "On", statusOff: "Off")
        case .nl:
            return Self(
                go: "Ga", back: "Vorige", forward: "Volgende",
                showSidebar: "Toon navigatiekolom", hideSidebar: "Verberg navigatiekolom",
                clearSearch: "Zoekopdracht wissen",
                sectionPinned: "Vastgezet", sectionWorkspace: "Werkruimte", sectionPreferences: "Voorkeuren",
                workspaceTitle: "Beheertools",
                workspaceDescription: "Open geïnstalleerde editors, lijsten en systeembeheer. Zet veelgebruikte tools vast in de navigatiekolom.",
                workspaceDevOps: "Ontwikkeling & systeem", workspaceContent: "Inhoud & automatisering",
                workspaceMaintenance: "Onderhoud & diagnose",
                keyboardDomainTitle: "Toetsenbord & invoer",
                keyboardDomainDescription: "Toetsgedrag, invoerbron wisselen en stopbeveiliging.",
                windowsDockDescription: "Vensterwisselaar, vensterindeling, Dock-voorvertoning en vastpinnen.",
                filesDomainDescription: "Klembordgeschiedenis, Finder-acties, Plank en URL-opschoning.",
                soundDomainDescription: "Volume per app, uitvoer wisselen, ondertitels en geluidsregeling.",
                pinAction: "Zet vast in navigatiekolom", unpinAction: "Maak los uit navigatiekolom",
                movePinUp: "Omhoog verplaatsen", movePinDown: "Omlaag verplaatsen",
                pinLimitReached: "Maximaal 8 vastgezette items. Maak er eerst een los.",
                overviewTitle: "Overzicht", openSettings: "Open instellingen",
                statusEnabled: "Aan", statusOff: "Uit")
        case .ptBR:
            return Self(
                go: "Ir", back: "Voltar", forward: "Avançar",
                showSidebar: "Mostrar Barra Lateral", hideSidebar: "Ocultar Barra Lateral",
                clearSearch: "Limpar busca",
                sectionPinned: "Fixados", sectionWorkspace: "Espaço de Trabalho", sectionPreferences: "Preferências",
                workspaceTitle: "Ferramentas de Gestão",
                workspaceDescription: "Abra editores, listas e gerenciadores instalados. Fixe as ferramentas mais usadas na barra lateral.",
                workspaceDevOps: "Dev e Sistema", workspaceContent: "Conteúdo e Automação",
                workspaceMaintenance: "Manutenção e Diagnóstico",
                keyboardDomainTitle: "Teclado e Entrada",
                keyboardDomainDescription: "Comportamento de teclas, troca de idioma e proteção ao encerrar.",
                windowsDockDescription: "Alternador de janelas, layouts, pré-visualização do Dock e fixação.",
                filesDomainDescription: "Histórico da área de transferência, ações do Finder, Prateleira e limpeza de URL.",
                soundDomainDescription: "Volume por app, troca de saída, legendas e controles de áudio.",
                pinAction: "Fixar na Barra Lateral", unpinAction: "Desafixar da Barra Lateral",
                movePinUp: "Mover para Cima", movePinDown: "Mover para Baixo",
                pinLimitReached: "Até 8 itens fixados. Desafixe um para adicionar outro.",
                overviewTitle: "Visão Geral", openSettings: "Abrir Ajustes",
                statusEnabled: "Ativo", statusOff: "Desativado")
        case .tr:
            return Self(
                go: "Git", back: "Geri", forward: "İleri",
                showSidebar: "Kenar Çubuğunu Göster", hideSidebar: "Kenar Çubuğunu Gizle",
                clearSearch: "Aramayı temizle",
                sectionPinned: "Sabitlenenler", sectionWorkspace: "Çalışma Alanı", sectionPreferences: "Tercihler",
                workspaceTitle: "Yönetim Araçları",
                workspaceDescription: "Yüklü düzenleyicileri, listeleri ve sistem yöneticilerini açın. Sık kullanılanları kenar çubuğuna sabitleyin.",
                workspaceDevOps: "Geliştirme ve Sistem", workspaceContent: "İçerik ve Otomasyon",
                workspaceMaintenance: "Bakım ve Tanılama",
                keyboardDomainTitle: "Klavye ve Giriş",
                keyboardDomainDescription: "Tuş davranışı, klavye kaynağı geçişi ve kapatma koruması.",
                windowsDockDescription: "Pencere değiştirici, yerleşimler, Dock önizlemesi ve sabitleme.",
                filesDomainDescription: "Pano geçmişi, Finder eylemleri, Raf ve URL temizleme.",
                soundDomainDescription: "Uygulama başına ses, çıkış değiştirme, altyazılar ve ses kontrolleri.",
                pinAction: "Kenar Çubuğuna Sabitle", unpinAction: "Kenar Çubuğundan Kaldır",
                movePinUp: "Yukarı Taşı", movePinDown: "Aşağı Taşı",
                pinLimitReached: "En fazla 8 sabitlenmiş öğe. Yenisini eklemek için birini kaldırın.",
                overviewTitle: "Genel Bakış", openSettings: "Ayarları Aç",
                statusEnabled: "Açık", statusOff: "Kapalı")
        case .ru:
            return Self(
                go: "Переход", back: "Назад", forward: "Вперёд",
                showSidebar: "Показать боковое меню", hideSidebar: "Скрыть боковое меню",
                clearSearch: "Очистить поиск",
                sectionPinned: "Закреплённые", sectionWorkspace: "Рабочая область", sectionPreferences: "Параметры",
                workspaceTitle: "Инструменты управления",
                workspaceDescription: "Установленные редакторы, списки и системные утилиты. Закрепляйте частые инструменты в боковом меню.",
                workspaceDevOps: "Разработка и система", workspaceContent: "Контент и автоматизация",
                workspaceMaintenance: "Обслуживание и диагностика",
                keyboardDomainTitle: "Клавиатура и ввод",
                keyboardDomainDescription: "Поведение клавиш, переключение раскладки и защита от закрытия.",
                windowsDockDescription: "Переключатель окон, раскладки, предпросмотр Dock и закрепление.",
                filesDomainDescription: "История буфера обмена, действия Finder, Полка и очистка URL.",
                soundDomainDescription: "Громкость приложений, переключение выхода, субтитры и звук.",
                pinAction: "Закрепить в боковом меню", unpinAction: "Открепить из бокового меню",
                movePinUp: "Переместить вверх", movePinDown: "Переместить вниз",
                pinLimitReached: "Не более 8 закреплённых пунктов. Сначала открепите один.",
                overviewTitle: "Обзор", openSettings: "Открыть настройки",
                statusEnabled: "Вкл.", statusOff: "Выкл.")
        case .es:
            return Self(
                go: "Ir", back: "Atrás", forward: "Adelante",
                showSidebar: "Mostrar barra lateral", hideSidebar: "Ocultar barra lateral",
                clearSearch: "Borrar búsqueda",
                sectionPinned: "Fijados", sectionWorkspace: "Espacio de trabajo", sectionPreferences: "Preferencias",
                workspaceTitle: "Herramientas de gestión",
                workspaceDescription: "Abre editores, listas y gestores instalados. Fija las herramientas frecuentes en la barra lateral.",
                workspaceDevOps: "Desarrollo y sistema", workspaceContent: "Contenido y automatización",
                workspaceMaintenance: "Mantenimiento y diagnóstico",
                keyboardDomainTitle: "Teclado y entrada",
                keyboardDomainDescription: "Comportamiento de teclas, cambio de idioma y protección de cierre.",
                windowsDockDescription: "Selector de ventanas, diseños, vista previa del Dock y fijación.",
                filesDomainDescription: "Historial del portapapeles, acciones de Finder, Estante y limpieza de URL.",
                soundDomainDescription: "Volumen por app, cambio de salida, subtítulos y controles de audio.",
                pinAction: "Fijar en la barra lateral", unpinAction: "Quitar de la barra lateral",
                movePinUp: "Subir", movePinDown: "Bajar",
                pinLimitReached: "Hasta 8 elementos fijados. Quita uno para añadir otro.",
                overviewTitle: "Resumen", openSettings: "Abrir ajustes",
                statusEnabled: "Activo", statusOff: "Desactivado")
        case .ca:
            return Self(
                go: "Ves‑hi", back: "Enrere", forward: "Endavant",
                showSidebar: "Mostra la barra lateral", hideSidebar: "Oculta la barra lateral",
                clearSearch: "Esborra la cerca",
                sectionPinned: "Fixats", sectionWorkspace: "Espai de treball", sectionPreferences: "Preferències",
                workspaceTitle: "Eines de gestió",
                workspaceDescription: "Obre editors, llistes i gestors instal·lats. Fixa les eines freqüents a la barra lateral.",
                workspaceDevOps: "Desenvolupament i sistema", workspaceContent: "Contingut i automatització",
                workspaceMaintenance: "Manteniment i diagnòstic",
                keyboardDomainTitle: "Teclat i entrada",
                keyboardDomainDescription: "Comportament de tecles, canvi d’idioma i protecció de tancament.",
                windowsDockDescription: "Selector de finestres, disposicions, previsualització del Dock i fixació.",
                filesDomainDescription: "Historial del porta-retalls, accions del Finder, Prestatge i neteja d’URL.",
                soundDomainDescription: "Volum per app, canvi de sortida, subtítols i controls d’àudio.",
                pinAction: "Fixa a la barra lateral", unpinAction: "Desfixa de la barra lateral",
                movePinUp: "Puja", movePinDown: "Baixa",
                pinLimitReached: "Fins a 8 elements fixats. Desfixa’n un per afegir-ne un altre.",
                overviewTitle: "Resum", openSettings: "Obre la configuració",
                statusEnabled: "Activat", statusOff: "Desactivat")
        case .sk:
            return Self(
                go: "Prejsť", back: "Späť", forward: "Vpred",
                showSidebar: "Zobraziť postranný panel", hideSidebar: "Skryť postranný panel",
                clearSearch: "Vymazať vyhľadávanie",
                sectionPinned: "Pripnuté", sectionWorkspace: "Pracovná plocha", sectionPreferences: "Predvoľby",
                workspaceTitle: "Nástroje na správu",
                workspaceDescription: "Otvorte nainštalované editory, zoznamy a správcov systému. Časté nástroje pripnite do panela.",
                workspaceDevOps: "Vývoj a systém", workspaceContent: "Obsah a automatizácia",
                workspaceMaintenance: "Údržba a diagnostika",
                keyboardDomainTitle: "Klávesnica a vstup",
                keyboardDomainDescription: "Správanie klávesov, prepínanie rozloženia a ochrana pred zatvorením.",
                windowsDockDescription: "Prepínač okien, rozloženie, náhľady v Docku a pripínanie okien.",
                filesDomainDescription: "História schránky, akcie Findera, Polička a čistenie URL.",
                soundDomainDescription: "Hlasitosť aplikácií, prepínanie výstupu, titulky a ovládanie zvuku.",
                pinAction: "Pripnúť do panela", unpinAction: "Odopnúť z panela",
                movePinUp: "Posunúť nahor", movePinDown: "Posunúť nadol",
                pinLimitReached: "Najviac 8 pripnutých položiek. Najprv jednu odopnite.",
                overviewTitle: "Prehľad", openSettings: "Otvoriť nastavenia",
                statusEnabled: "Zapnuté", statusOff: "Vypnuté")
        case .cs:
            return Self(
                go: "Přejít", back: "Zpět", forward: "Vpřed",
                showSidebar: "Zobrazit boční panel", hideSidebar: "Skrýt boční panel",
                clearSearch: "Vymazat hledání",
                sectionPinned: "Připnuté", sectionWorkspace: "Pracovní plocha", sectionPreferences: "Předvolby",
                workspaceTitle: "Nástroje pro správu",
                workspaceDescription: "Otevřete nainstalované editory, seznamy a správce systému. Časté nástroje připněte do panelu.",
                workspaceDevOps: "Vývoj a systém", workspaceContent: "Obsah a automatizace",
                workspaceMaintenance: "Údržba a diagnostika",
                keyboardDomainTitle: "Klávesnice a vstup",
                keyboardDomainDescription: "Chování kláves, přepínání rozložení a ochrana před zavřením.",
                windowsDockDescription: "Přepínač oken, rozvržení, náhledy v Docku a připínání oken.",
                filesDomainDescription: "Historie schránky, akce Finderu, Polička a čištění URL.",
                soundDomainDescription: "Hlasitost aplikací, přepínání výstupu, titulky a ovládání zvuku.",
                pinAction: "Připnout do panelu", unpinAction: "Odepnout z panelu",
                movePinUp: "Posunout nahoru", movePinDown: "Posunout dolů",
                pinLimitReached: "Nejvíce 8 připnutých položek. Nejprve jednu odepněte.",
                overviewTitle: "Přehled", openSettings: "Otevřít nastavení",
                statusEnabled: "Zapnuto", statusOff: "Vypnuto")
        case .de:
            return Self(
                go: "Gehe zu", back: "Zurück", forward: "Vorwärts",
                showSidebar: "Seitenleiste einblenden", hideSidebar: "Seitenleiste ausblenden",
                clearSearch: "Suche löschen",
                sectionPinned: "Angeheftet", sectionWorkspace: "Arbeitsbereich", sectionPreferences: "Einstellungen",
                workspaceTitle: "Verwaltungstools",
                workspaceDescription: "Installierte Editoren, Listen und Systemmanager öffnen. Häufige Tools in der Seitenleiste anheften.",
                workspaceDevOps: "Entwicklung & System", workspaceContent: "Inhalte & Automation",
                workspaceMaintenance: "Wartung & Diagnose",
                keyboardDomainTitle: "Tastatur & Eingabe",
                keyboardDomainDescription: "Tastenverhalten, Eingabequellen-Wechsel und Beenden-Schutz.",
                windowsDockDescription: "Fensterwechsel, Layouts, Dock-Vorschau und Fenster anpinnen.",
                filesDomainDescription: "Zwischenablage, Finder-Aktionen, Ablage und URL-Bereinigung.",
                soundDomainDescription: "Lautstärke pro App, Ausgabegerät, Untertitel und Audiosteuerung.",
                pinAction: "In Seitenleiste anheften", unpinAction: "Aus Seitenleiste lösen",
                movePinUp: "Nach oben", movePinDown: "Nach unten",
                pinLimitReached: "Maximal 8 angeheftete Einträge. Löse erst einen.",
                overviewTitle: "Übersicht", openSettings: "Einstellungen öffnen",
                statusEnabled: "Ein", statusOff: "Aus")
        case .fr:
            return Self(
                go: "Aller", back: "Précédent", forward: "Suivant",
                showSidebar: "Afficher la barre latérale", hideSidebar: "Masquer la barre latérale",
                clearSearch: "Effacer la recherche",
                sectionPinned: "Épinglés", sectionWorkspace: "Espace de travail", sectionPreferences: "Préférences",
                workspaceTitle: "Outils de gestion",
                workspaceDescription: "Ouvrez les éditeurs, listes et gestionnaires installés. Épinglez les outils fréquents dans la barre latérale.",
                workspaceDevOps: "Développement et système", workspaceContent: "Contenu et automatisation",
                workspaceMaintenance: "Maintenance et diagnostic",
                keyboardDomainTitle: "Clavier et saisie",
                keyboardDomainDescription: "Comportement des touches, changement de clavier et protection de fermeture.",
                windowsDockDescription: "Sélecteur de fenêtres, dispositions, aperçus du Dock et épinglage.",
                filesDomainDescription: "Historique du presse-papiers, actions Finder, Étagère et nettoyage d’URL.",
                soundDomainDescription: "Volume par app, sortie audio, sous-titres et commandes sonores.",
                pinAction: "Épingler à la barre latérale", unpinAction: "Retirer de la barre latérale",
                movePinUp: "Monter", movePinDown: "Descendre",
                pinLimitReached: "8 éléments épinglés maximum. Retirez-en un d’abord.",
                overviewTitle: "Aperçu", openSettings: "Ouvrir les réglages",
                statusEnabled: "Activé", statusOff: "Désactivé")
        case .it:
            return Self(
                go: "Vai", back: "Indietro", forward: "Avanti",
                showSidebar: "Mostra barra laterale", hideSidebar: "Nascondi barra laterale",
                clearSearch: "Cancella ricerca",
                sectionPinned: "Fissati", sectionWorkspace: "Area di lavoro", sectionPreferences: "Preferenze",
                workspaceTitle: "Strumenti di gestione",
                workspaceDescription: "Apri editor, elenchi e gestori di sistema installati. Fissa gli strumenti frequenti nella barra laterale.",
                workspaceDevOps: "Sviluppo e sistema", workspaceContent: "Contenuti e automazione",
                workspaceMaintenance: "Manutenzione e diagnostica",
                keyboardDomainTitle: "Tastiera e input",
                keyboardDomainDescription: "Comportamento dei tasti, cambio tastiera e protezione chiusura.",
                windowsDockDescription: "Cambio finestre, layout, anteprime Dock e fissaggio finestre.",
                filesDomainDescription: "Cronologia appunti, azioni Finder, Mensola e pulizia URL.",
                soundDomainDescription: "Volume per app, cambio uscita, sottotitoli e controlli audio.",
                pinAction: "Fissa nella barra laterale", unpinAction: "Rimuovi dalla barra laterale",
                movePinUp: "Sposta su", movePinDown: "Sposta giù",
                pinLimitReached: "Massimo 8 elementi fissati. Rimuovine uno prima.",
                overviewTitle: "Panoramica", openSettings: "Apri impostazioni",
                statusEnabled: "Attivo", statusOff: "Disattivo")
        case .ja:
            return Self(
                go: "移動", back: "戻る", forward: "進む",
                showSidebar: "サイドバーを表示", hideSidebar: "サイドバーを非表示",
                clearSearch: "検索をクリア",
                sectionPinned: "ピン留め", sectionWorkspace: "ワークスペース", sectionPreferences: "環境設定",
                workspaceTitle: "管理ツール",
                workspaceDescription: "インストール済みのエディタや一覧、システム管理を開きます。よく使うツールはサイドバーにピン留めできます。",
                workspaceDevOps: "開発とシステム", workspaceContent: "コンテンツと自動化",
                workspaceMaintenance: "メンテナンスと診断",
                keyboardDomainTitle: "キーボードと入力",
                keyboardDomainDescription: "キー動作、入力ソースの自動切替、誤終了防止。",
                windowsDockDescription: "ウィンドウ切替、レイアウト、Dock プレビュー、最前面固定。",
                filesDomainDescription: "クリップボード履歴、Finder 操作、シェルフ、URL クリーンアップ。",
                soundDomainDescription: "アプリ別音量、出力切替、ライブキャプション、オーディオ設定。",
                pinAction: "サイドバーにピン留め", unpinAction: "ピン留めを解除",
                movePinUp: "上へ移動", movePinDown: "下へ移動",
                pinLimitReached: "ピン留めは最大 8 件までです。先に 1 件解除してください。",
                overviewTitle: "概要", openSettings: "設定を開く",
                statusEnabled: "オン", statusOff: "オフ")
        case .ko:
            return Self(
                go: "이동", back: "뒤로", forward: "앞으로",
                showSidebar: "사이드바 보기", hideSidebar: "사이드바 가리기",
                clearSearch: "검색어 지우기",
                sectionPinned: "고정됨", sectionWorkspace: "작업 공간", sectionPreferences: "환경설정",
                workspaceTitle: "관리 도구",
                workspaceDescription: "설치된 편집기, 목록 및 시스템 관리 도구를 엽니다. 자주 쓰는 도구는 사이드바에 고정하세요.",
                workspaceDevOps: "개발 및 시스템", workspaceContent: "콘텐츠 및 자동화",
                workspaceMaintenance: "유지보수 및 진단",
                keyboardDomainTitle: "키보드 및 입력",
                keyboardDomainDescription: "키 동작, 입력 소스 자동 전환 및 종료 보호.",
                windowsDockDescription: "창 전환기, 레이아웃, Dock 미리보기 및 창 고정.",
                filesDomainDescription: "클립보드 기록, Finder 작업, 선반 및 URL 정리.",
                soundDomainDescription: "앱별 볼륨, 출력 전환, 실시간 자막 및 오디오 제어.",
                pinAction: "사이드바에 고정", unpinAction: "사이드바에서 고정 해제",
                movePinUp: "위로 이동", movePinDown: "아래로 이동",
                pinLimitReached: "최대 8개까지 고정할 수 있습니다. 먼저 하나를 해제하세요.",
                overviewTitle: "개요", openSettings: "설정 열기",
                statusEnabled: "켬", statusOff: "끔")
        case .uk:
            return Self(
                go: "Перейти", back: "Назад", forward: "Уперед",
                showSidebar: "Показати бічну панель", hideSidebar: "Сховати бічну панель",
                clearSearch: "Очистити пошук",
                sectionPinned: "Закріплені", sectionWorkspace: "Робоча область", sectionPreferences: "Налаштування",
                workspaceTitle: "Інструменти керування",
                workspaceDescription: "Установлені редактори, списки й системні менеджери. Закріплюйте часті інструменти на бічній панелі.",
                workspaceDevOps: "Розробка і система", workspaceContent: "Контент і автоматизація",
                workspaceMaintenance: "Обслуговування і діагностика",
                keyboardDomainTitle: "Клавіатура і введення",
                keyboardDomainDescription: "Поведінка клавіш, перемикання розкладки й захист від закриття.",
                windowsDockDescription: "Перемикач вікон, макети, попередній перегляд Dock і закріплення.",
                filesDomainDescription: "Історія буфера обміну, дії Finder, Полиця й очищення URL.",
                soundDomainDescription: "Гучність програм, перемикання виходу, субтитри та керування звуком.",
                pinAction: "Закріпити на бічній панелі", unpinAction: "Відкріпити з бічної панелі",
                movePinUp: "Перемістити вгору", movePinDown: "Перемістити вниз",
                pinLimitReached: "Не більше 8 закріплених елементів. Спершу відкріпіть один.",
                overviewTitle: "Огляд", openSettings: "Відкрити налаштування",
                statusEnabled: "Увімк.", statusOff: "Вимк.")
        case .zhHans:
            return Self(
                go: "前往", back: "后退", forward: "前进",
                showSidebar: "显示边栏", hideSidebar: "隐藏边栏",
                clearSearch: "清空搜索",
                sectionPinned: "已固定", sectionWorkspace: "工作台", sectionPreferences: "偏好设置",
                workspaceTitle: "管理工具",
                workspaceDescription: "集中打开已安装的编辑、列表与系统管理工具，点按图钉可将常用项固定到侧栏。",
                workspaceDevOps: "开发与运维", workspaceContent: "内容与自动化",
                workspaceMaintenance: "维护与诊断",
                keyboardDomainTitle: "键盘与输入",
                keyboardDomainDescription: "按键行为、自动切换输入法与防误触保护。",
                windowsDockDescription: "窗口切换、分屏布局、程序坞预览与窗口置顶。",
                filesDomainDescription: "剪贴板历史、访达增强、暂存架与链接清理。",
                soundDomainDescription: "各 App 音量混音、音频设备切换、实时字幕与音效控制。",
                pinAction: "固定到侧栏", unpinAction: "取消固定",
                movePinUp: "上移", movePinDown: "下移",
                pinLimitReached: "最多可固定 8 项，请先取消一项后再添加。",
                overviewTitle: "本领域概览", openSettings: "前往设置",
                statusEnabled: "已开启", statusOff: "未开启")
        case .zhTW, .zhHK:
            return Self(
                go: "前往", back: "上一頁", forward: "下一頁",
                showSidebar: "顯示側邊欄", hideSidebar: "隱藏側邊欄",
                clearSearch: "清除搜尋",
                sectionPinned: "已釘選", sectionWorkspace: "工作台", sectionPreferences: "偏好設定",
                workspaceTitle: "管理工具",
                workspaceDescription: "集中開啟已安裝的編輯、清單與系統管理工具，點按圖釘可將常用項目釘選至側邊欄。",
                workspaceDevOps: "開發與維運", workspaceContent: "內容與自動化",
                workspaceMaintenance: "維護與診斷",
                keyboardDomainTitle: "鍵盤與輸入",
                keyboardDomainDescription: "按鍵行為、自動切換輸入法與防誤觸保護。",
                windowsDockDescription: "視窗切換、分割版面、Dock 預覽與視窗置頂。",
                filesDomainDescription: "剪貼簿記錄、Finder 增強、暫存架與連結清理。",
                soundDomainDescription: "各 App 音量混音、音訊裝置切換、即時字幕與音效控制。",
                pinAction: "釘選至側邊欄", unpinAction: "取消釘選",
                movePinUp: "上移", movePinDown: "下移",
                pinLimitReached: "最多可釘選 8 個項目，請先取消一項再新增。",
                overviewTitle: "本領域概覽", openSettings: "前往設定",
                statusEnabled: "已開啟", statusOff: "未開啟")
        }
    }
}
