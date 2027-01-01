// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

/// Copy for typing sounds across Settings, the menu panel, and the menu bar.
struct TypingSoundStrings {
    static func localized(_ language: AppLanguage) -> Self { Self(language) }
    let title: String
    let description: String
    let active: String
    let paused: String
    let muted: String
    let masterVolume: String
    let keyboardVolume: String
    let mouseVolume: String
    let output: String
    let followSystem: String
    let outputDisconnected: String
    let modifierKeys: String
    let mouseClicks: String
    let pauseOnMedia: String
    let showStatus: String
    let excludedApps: String
    let exclusionHint: String
    let keyboardPack: String
    let mousePack: String
    let builtInPack: String
    let importPack: String
    let importHint: String
    let importFailed: String
    let removePack: String
    let removeHint: String
    let removeFailed: String

    static func shortcutToggle(_ language: AppLanguage) -> String {
        switch language {
        case .zhHans: return "启用快捷键"
        case .zhTW, .zhHK: return "啟用快速鍵"
        case .ja: return "ショートカットを有効にする"
        case .ko: return "단축키 사용"
        case .de: return "Kurzbefehl aktivieren"
        case .fr: return "Activer le raccourci"
        case .es: return "Activar atajo"
        case .it: return "Abilita abbreviazione"
        case .ptBR: return "Ativar atalho"
        case .ru: return "Включить сочетание клавиш"
        case .uk: return "Увімкнути комбінацію клавіш"
        case .tr: return "Kısayolu etkinleştir"
        case .nl: return "Sneltoets inschakelen"
        case .cs: return "Povolit klávesovou zkratku"
        case .sk: return "Povoliť klávesovú skratku"
        case .ca: return "Activa la drecera"
        case .enUS: return "Enable shortcut"
        }
    }
}

extension TypingSoundStrings {
    init(_ language: AppLanguage) {
        switch language {
        case .enUS, .nl, .cs, .ca: self = .enUS
        case .ptBR: self = .ptBR
        case .tr: self = .tr
        case .ru: self = .ru
        case .es: self = .es
        case .sk: self = .sk
        case .de: self = .de
        case .fr: self = .fr
        case .it: self = .it
        case .ja: self = .ja
        case .ko: self = .ko
        case .uk: self = .uk
        case .zhHans: self = .zhHans
        case .zhTW: self = .zhTW
        case .zhHK: self = .zhHK
        }
    }

    private static let enUS = TypingSoundStrings(
        title: "Typing sounds",
        description: "Play a sound when you type or click. Tina does not read or save what you type.",
        active: "Typing sounds on",
        paused: "Typing sounds paused",
        muted: "Typing sounds muted",
        masterVolume: "Overall volume",
        keyboardVolume: "Keyboard volume",
        mouseVolume: "Mouse volume",
        output: "Output device",
        followSystem: "Follow system",
        outputDisconnected: "Selected device disconnected",
        modifierKeys: "Play modifier keys",
        mouseClicks: "Play mouse clicks",
        pauseOnMedia: "Pause while media is playing",
        showStatus: "Show status in the menu bar",
        excludedApps: "Excluded apps",
        exclusionHint: "Do not play sounds when one of these apps is in front.",
        keyboardPack: "Keyboard sound pack",
        mousePack: "Mouse sound pack",
        builtInPack: "Built-in",
        importPack: "Import sound pack…",
        importHint: "Choose a folder containing config.json and its WAV or MP3 files.",
        importFailed: "Could not import this sound pack. Check its format and make sure it is not already imported.",
        removePack: "Remove sound pack?",
        removeHint: "This removes Tina’s local copy. The original folder is not changed.",
        removeFailed: "Could not remove this sound pack."
    )

    private static let ptBR = TypingSoundStrings(
        title: "Sons de digitação",
        description: "Reproduza um som ao digitar ou clicar. O Tina não lê nem salva o que você digita.",
        active: "Sons de digitação ligados",
        paused: "Sons de digitação pausados",
        muted: "Sons de digitação silenciados",
        masterVolume: "Volume geral",
        keyboardVolume: "Volume do teclado",
        mouseVolume: "Volume do mouse",
        output: "Dispositivo de saída",
        followSystem: "Seguir o sistema",
        outputDisconnected: "Dispositivo selecionado desconectado",
        modifierKeys: "Reproduzir sons das teclas modificadoras",
        mouseClicks: "Reproduzir cliques do mouse",
        pauseOnMedia: "Pausar durante a reprodução de mídia",
        showStatus: "Mostrar status na barra de menus",
        excludedApps: "Apps excluídos",
        exclusionHint: "Não reproduzir sons quando um destes apps estiver em primeiro plano.",
        keyboardPack: "Pacote de sons do teclado",
        mousePack: "Pacote de sons do mouse",
        builtInPack: "Integrado",
        importPack: "Importar pacote de sons…",
        importHint: "Escolha uma pasta que contenha config.json e os arquivos WAV ou MP3.",
        importFailed: "Não foi possível importar este pacote. Confira o formato e verifique se ele já foi importado.",
        removePack: "Remover pacote de sons?",
        removeHint: "Isso remove a cópia local do Tina. A pasta original não será alterada.",
        removeFailed: "Não foi possível remover este pacote de sons."
    )

    private static let tr = TypingSoundStrings(
        title: "Yazma sesleri",
        description: "Yazarken veya tıklarken ses çalınır. Tina yazdıklarınızı okumaz veya kaydetmez.",
        active: "Yazma sesleri açık",
        paused: "Yazma sesleri duraklatıldı",
        muted: "Yazma sesleri kapalı",
        masterVolume: "Genel ses düzeyi",
        keyboardVolume: "Klavye ses düzeyi",
        mouseVolume: "Fare ses düzeyi",
        output: "Çıkış aygıtı",
        followSystem: "Sistemi izle",
        outputDisconnected: "Seçili aygıtın bağlantısı kesildi",
        modifierKeys: "Değiştirici tuşların sesini çal",
        mouseClicks: "Fare tıklamalarının sesini çal",
        pauseOnMedia: "Medya oynatılırken duraklat",
        showStatus: "Durumu menü çubuğunda göster",
        excludedApps: "Hariç tutulan uygulamalar",
        exclusionHint: "Bu uygulamalardan biri ön plandayken ses çalma.",
        keyboardPack: "Klavye ses paketi",
        mousePack: "Fare ses paketi",
        builtInPack: "Yerleşik",
        importPack: "Ses paketi içe aktar…",
        importHint: "config.json ile WAV veya MP3 dosyalarını içeren bir klasör seçin.",
        importFailed: "Ses paketi içe aktarılamadı. Biçimini ve paketin daha önce içe aktarılıp aktarılmadığını kontrol edin.",
        removePack: "Ses paketi kaldırılsın mı?",
        removeHint: "Tina’nın yerel kopyası kaldırılır. Özgün klasör değişmez.",
        removeFailed: "Ses paketi kaldırılamadı."
    )

    private static let ru = TypingSoundStrings(
        title: "Звуки при наборе",
        description: "Воспроизводит звуки при наборе текста или щелчках. Tina не читает и не сохраняет ваш ввод.",
        active: "Звуки при наборе включены",
        paused: "Звуки при наборе приостановлены",
        muted: "Звуки при наборе выключены",
        masterVolume: "Общая громкость",
        keyboardVolume: "Громкость клавиатуры",
        mouseVolume: "Громкость мыши",
        output: "Устройство вывода",
        followSystem: "Как в системе",
        outputDisconnected: "Выбранное устройство отключено",
        modifierKeys: "Озвучивать клавиши-модификаторы",
        mouseClicks: "Озвучивать щелчки мыши",
        pauseOnMedia: "Приостанавливать при воспроизведении медиа",
        showStatus: "Показывать состояние в строке меню",
        excludedApps: "Исключённые приложения",
        exclusionHint: "Не воспроизводить звуки, когда одно из этих приложений активно.",
        keyboardPack: "Набор звуков клавиатуры",
        mousePack: "Набор звуков мыши",
        builtInPack: "Встроенный",
        importPack: "Импортировать набор звуков…",
        importHint: "Выберите папку с файлом config.json и файлами WAV или MP3.",
        importFailed: "Не удалось импортировать набор. Проверьте его формат и убедитесь, что набор ещё не импортирован.",
        removePack: "Удалить набор звуков?",
        removeHint: "Будет удалена локальная копия Tina. Исходная папка не изменится.",
        removeFailed: "Не удалось удалить набор звуков."
    )

    private static let es = TypingSoundStrings(
        title: "Sonidos de escritura",
        description: "Reproduce un sonido al escribir o hacer clic. Tina no lee ni guarda lo que escribes.",
        active: "Sonidos de escritura activados",
        paused: "Sonidos de escritura en pausa",
        muted: "Sonidos de escritura silenciados",
        masterVolume: "Volumen general",
        keyboardVolume: "Volumen del teclado",
        mouseVolume: "Volumen del ratón",
        output: "Dispositivo de salida",
        followSystem: "Seguir al sistema",
        outputDisconnected: "Dispositivo seleccionado desconectado",
        modifierKeys: "Reproducir las teclas modificadoras",
        mouseClicks: "Reproducir los clics del ratón",
        pauseOnMedia: "Pausar durante la reproducción multimedia",
        showStatus: "Mostrar el estado en la barra de menús",
        excludedApps: "Apps excluidas",
        exclusionHint: "No reproducir sonidos cuando una de estas apps esté en primer plano.",
        keyboardPack: "Paquete de sonidos del teclado",
        mousePack: "Paquete de sonidos del ratón",
        builtInPack: "Integrado",
        importPack: "Importar paquete de sonidos…",
        importHint: "Elige una carpeta con config.json y sus archivos WAV o MP3.",
        importFailed: "No se pudo importar el paquete. Comprueba su formato y que no se haya importado ya.",
        removePack: "¿Eliminar el paquete de sonidos?",
        removeHint: "Se eliminará la copia local de Tina. La carpeta original no se modificará.",
        removeFailed: "No se pudo eliminar el paquete de sonidos."
    )

    private static let sk = TypingSoundStrings(
        title: "Zvuky pri písaní",
        description: "Prehráva zvuky pri písaní alebo klikaní. Tina nečíta ani neukladá to, čo píšete.",
        active: "Zvuky pri písaní sú zapnuté",
        paused: "Zvuky pri písaní sú pozastavené",
        muted: "Zvuky pri písaní sú stlmené",
        masterVolume: "Celková hlasitosť",
        keyboardVolume: "Hlasitosť klávesnice",
        mouseVolume: "Hlasitosť myši",
        output: "Výstupné zariadenie",
        followSystem: "Podľa systému",
        outputDisconnected: "Vybrané zariadenie je odpojené",
        modifierKeys: "Prehrávať zvuky modifikačných klávesov",
        mouseClicks: "Prehrávať kliknutia myši",
        pauseOnMedia: "Pozastaviť počas prehrávania médií",
        showStatus: "Zobrazovať stav v lište",
        excludedApps: "Vylúčené aplikácie",
        exclusionHint: "Neprehrávať zvuky, keď je niektorá z týchto aplikácií v popredí.",
        keyboardPack: "Balík zvukov klávesnice",
        mousePack: "Balík zvukov myši",
        builtInPack: "Vstavaný",
        importPack: "Importovať balík zvukov…",
        importHint: "Vyberte priečinok so súborom config.json a jeho súbormi WAV alebo MP3.",
        importFailed: "Balík sa nepodarilo importovať. Skontrolujte jeho formát a či už nebol importovaný.",
        removePack: "Odstrániť balík zvukov?",
        removeHint: "Odstráni sa lokálna kópia v Tine. Pôvodný priečinok sa nezmení.",
        removeFailed: "Balík zvukov sa nepodarilo odstrániť."
    )

    private static let de = TypingSoundStrings(
        title: "Tippgeräusche",
        description: "Spielt beim Tippen oder Klicken einen Ton ab. Tina liest oder speichert nicht, was du tippst.",
        active: "Tippgeräusche eingeschaltet",
        paused: "Tippgeräusche pausiert",
        muted: "Tippgeräusche stumm",
        masterVolume: "Gesamtlautstärke",
        keyboardVolume: "Tastaturlautstärke",
        mouseVolume: "Mauslautstärke",
        output: "Ausgabegerät",
        followSystem: "Systemausgabe verwenden",
        outputDisconnected: "Ausgewähltes Gerät getrennt",
        modifierKeys: "Modifikatortasten vertonen",
        mouseClicks: "Mausklicks vertonen",
        pauseOnMedia: "Bei Medienwiedergabe pausieren",
        showStatus: "Status in der Menüleiste anzeigen",
        excludedApps: "Ausgeschlossene Apps",
        exclusionHint: "Keine Töne abspielen, wenn eine dieser Apps im Vordergrund ist.",
        keyboardPack: "Klangpaket für die Tastatur",
        mousePack: "Klangpaket für die Maus",
        builtInPack: "Integriert",
        importPack: "Klangpaket importieren…",
        importHint: "Wähle einen Ordner mit config.json und den zugehörigen WAV- oder MP3-Dateien.",
        importFailed: "Das Klangpaket konnte nicht importiert werden. Prüfe das Format und ob es bereits importiert wurde.",
        removePack: "Klangpaket entfernen?",
        removeHint: "Tinas lokale Kopie wird entfernt. Der ursprüngliche Ordner bleibt unverändert.",
        removeFailed: "Das Klangpaket konnte nicht entfernt werden."
    )

    private static let fr = TypingSoundStrings(
        title: "Sons de frappe",
        description: "Émet un son quand vous tapez ou cliquez. Tina ne lit pas et ne conserve pas votre saisie.",
        active: "Sons de frappe activés",
        paused: "Sons de frappe en pause",
        muted: "Sons de frappe coupés",
        masterVolume: "Volume général",
        keyboardVolume: "Volume du clavier",
        mouseVolume: "Volume de la souris",
        output: "Périphérique de sortie",
        followSystem: "Suivre le système",
        outputDisconnected: "Périphérique sélectionné déconnecté",
        modifierKeys: "Émettre un son pour les touches de modification",
        mouseClicks: "Émettre un son pour les clics de souris",
        pauseOnMedia: "Mettre en pause pendant la lecture de médias",
        showStatus: "Afficher l’état dans la barre des menus",
        excludedApps: "Apps exclues",
        exclusionHint: "Ne pas émettre de son si l’une de ces apps est au premier plan.",
        keyboardPack: "Pack sonore du clavier",
        mousePack: "Pack sonore de la souris",
        builtInPack: "Intégré",
        importPack: "Importer un pack sonore…",
        importHint: "Choisissez un dossier contenant config.json et ses fichiers WAV ou MP3.",
        importFailed: "Impossible d’importer ce pack sonore. Vérifiez son format et s’il a déjà été importé.",
        removePack: "Supprimer ce pack sonore ?",
        removeHint: "La copie locale de Tina sera supprimée. Le dossier d’origine restera intact.",
        removeFailed: "Impossible de supprimer ce pack sonore."
    )

    private static let it = TypingSoundStrings(
        title: "Suoni di digitazione",
        description: "Riproduce un suono quando digiti o fai clic. Tina non legge né salva ciò che digiti.",
        active: "Suoni di digitazione attivi",
        paused: "Suoni di digitazione in pausa",
        muted: "Suoni di digitazione disattivati",
        masterVolume: "Volume generale",
        keyboardVolume: "Volume della tastiera",
        mouseVolume: "Volume del mouse",
        output: "Dispositivo di uscita",
        followSystem: "Segui il sistema",
        outputDisconnected: "Dispositivo selezionato disconnesso",
        modifierKeys: "Riproduci i suoni dei tasti modificatori",
        mouseClicks: "Riproduci i clic del mouse",
        pauseOnMedia: "Sospendi durante la riproduzione multimediale",
        showStatus: "Mostra lo stato nella barra dei menu",
        excludedApps: "App escluse",
        exclusionHint: "Non riprodurre suoni quando una di queste app è in primo piano.",
        keyboardPack: "Pacchetto di suoni della tastiera",
        mousePack: "Pacchetto di suoni del mouse",
        builtInPack: "Integrato",
        importPack: "Importa pacchetto di suoni…",
        importHint: "Scegli una cartella con config.json e i relativi file WAV o MP3.",
        importFailed: "Impossibile importare il pacchetto. Controlla il formato e verifica che non sia già stato importato.",
        removePack: "Rimuovere il pacchetto di suoni?",
        removeHint: "Verrà rimossa la copia locale di Tina. La cartella originale non cambierà.",
        removeFailed: "Impossibile rimuovere il pacchetto di suoni."
    )

    private static let ja = TypingSoundStrings(
        title: "タイピング音",
        description: "キーを打ったりクリックしたりすると音が鳴ります。Tinaは入力した内容を読み取ったり保存したりしません。",
        active: "タイピング音：オン",
        paused: "タイピング音：一時停止中",
        muted: "タイピング音：消音",
        masterVolume: "全体の音量",
        keyboardVolume: "キーボードの音量",
        mouseVolume: "マウスの音量",
        output: "出力装置",
        followSystem: "システムに従う",
        outputDisconnected: "選択した装置は未接続です",
        modifierKeys: "修飾キーの音を鳴らす",
        mouseClicks: "マウスのクリック音を鳴らす",
        pauseOnMedia: "メディアの再生中は一時停止",
        showStatus: "メニューバーに状態を表示",
        excludedApps: "対象外のアプリ",
        exclusionHint: "これらのアプリが最前面にある間は音を鳴らしません。",
        keyboardPack: "キーボードのサウンドパック",
        mousePack: "マウスのサウンドパック",
        builtInPack: "内蔵",
        importPack: "サウンドパックを読み込む…",
        importHint: "config.jsonとWAVまたはMP3ファイルが入ったフォルダを選んでください。",
        importFailed: "サウンドパックを読み込めませんでした。形式が正しいか、すでに読み込まれていないか確認してください。",
        removePack: "サウンドパックを削除しますか？",
        removeHint: "Tina内のコピーを削除します。元のフォルダは変更されません。",
        removeFailed: "サウンドパックを削除できませんでした。"
    )

    private static let ko = TypingSoundStrings(
        title: "타이핑 소리",
        description: "타이핑하거나 클릭할 때 소리를 재생합니다. Tina는 입력 내용을 읽거나 저장하지 않습니다.",
        active: "타이핑 소리 켜짐",
        paused: "타이핑 소리 일시 정지됨",
        muted: "타이핑 소리 음소거됨",
        masterVolume: "전체 음량",
        keyboardVolume: "키보드 음량",
        mouseVolume: "마우스 음량",
        output: "출력 기기",
        followSystem: "시스템 설정 따르기",
        outputDisconnected: "선택한 기기의 연결이 끊어짐",
        modifierKeys: "보조 키 소리 재생",
        mouseClicks: "마우스 클릭 소리 재생",
        pauseOnMedia: "미디어 재생 중에는 일시 정지",
        showStatus: "메뉴 막대에 상태 표시",
        excludedApps: "제외된 앱",
        exclusionHint: "이 앱 중 하나가 맨 앞에 있을 때 소리를 재생하지 않습니다.",
        keyboardPack: "키보드 소리 팩",
        mousePack: "마우스 소리 팩",
        builtInPack: "내장",
        importPack: "소리 팩 가져오기…",
        importHint: "config.json과 해당 WAV 또는 MP3 파일이 들어 있는 폴더를 선택하세요.",
        importFailed: "소리 팩을 가져올 수 없습니다. 형식이 올바른지, 이미 가져온 팩인지 확인하세요.",
        removePack: "소리 팩을 제거할까요?",
        removeHint: "Tina가 보관하는 복사본을 삭제합니다. 원본 폴더는 변경되지 않습니다.",
        removeFailed: "소리 팩을 제거할 수 없습니다."
    )

    private static let uk = TypingSoundStrings(
        title: "Звуки під час набору",
        description: "Відтворює звуки під час набору тексту або клацання. Tina не читає й не зберігає введений текст.",
        active: "Звуки під час набору ввімкнено",
        paused: "Звуки під час набору призупинено",
        muted: "Звуки під час набору вимкнено",
        masterVolume: "Загальна гучність",
        keyboardVolume: "Гучність клавіатури",
        mouseVolume: "Гучність миші",
        output: "Пристрій виводу",
        followSystem: "Як у системі",
        outputDisconnected: "Вибраний пристрій від’єднано",
        modifierKeys: "Озвучувати клавіші-модифікатори",
        mouseClicks: "Озвучувати клацання миші",
        pauseOnMedia: "Призупиняти під час відтворення медіа",
        showStatus: "Показувати стан у смузі меню",
        excludedApps: "Виключені програми",
        exclusionHint: "Не відтворювати звуки, коли одна з цих програм на передньому плані.",
        keyboardPack: "Пакунок звуків клавіатури",
        mousePack: "Пакунок звуків миші",
        builtInPack: "Вбудований",
        importPack: "Імпортувати пакунок звуків…",
        importHint: "Виберіть папку з файлом config.json і файлами WAV або MP3.",
        importFailed: "Не вдалося імпортувати пакунок. Перевірте формат і переконайтеся, що пакунок ще не імпортовано.",
        removePack: "Вилучити пакунок звуків?",
        removeHint: "Локальну копію Tina буде вилучено. Початкова папка не зміниться.",
        removeFailed: "Не вдалося вилучити пакунок звуків."
    )

    private static let zhHans = TypingSoundStrings(
        title: "打字音效",
        description: "打字或点击时播放音效。Tina 不会读取或保存你输入的内容。",
        active: "打字音效已开启",
        paused: "打字音效已暂停",
        muted: "打字音效已静音",
        masterVolume: "总音量",
        keyboardVolume: "键盘音量",
        mouseVolume: "鼠标音量",
        output: "输出设备",
        followSystem: "跟随系统",
        outputDisconnected: "所选设备已断开",
        modifierKeys: "播放修饰键音效",
        mouseClicks: "播放鼠标点击音效",
        pauseOnMedia: "播放媒体时暂停",
        showStatus: "在菜单栏显示状态",
        excludedApps: "排除的 App",
        exclusionHint: "这些 App 在前台时不播放音效。",
        keyboardPack: "键盘音效包",
        mousePack: "鼠标音效包",
        builtInPack: "内置",
        importPack: "导入音效包…",
        importHint: "选择包含 config.json 及其 WAV 或 MP3 文件的文件夹。",
        importFailed: "无法导入音效包。请检查格式，并确认尚未导入此音效包。",
        removePack: "移除音效包？",
        removeHint: "仅移除 Tina 的本地副本，不会改动原文件夹。",
        removeFailed: "无法移除此音效包。"
    )

    private static let zhTW = TypingSoundStrings(
        title: "打字音效",
        description: "打字或點擊時播放音效。Tina 不會讀取或儲存你輸入的內容。",
        active: "打字音效已開啟",
        paused: "打字音效已暫停",
        muted: "打字音效已靜音",
        masterVolume: "總音量",
        keyboardVolume: "鍵盤音量",
        mouseVolume: "滑鼠音量",
        output: "輸出裝置",
        followSystem: "跟隨系統",
        outputDisconnected: "所選裝置已中斷連線",
        modifierKeys: "播放修飾鍵音效",
        mouseClicks: "播放滑鼠點擊音效",
        pauseOnMedia: "播放媒體時暫停",
        showStatus: "在選單列顯示狀態",
        excludedApps: "排除的 App",
        exclusionHint: "這些 App 在前景時不播放音效。",
        keyboardPack: "鍵盤音效包",
        mousePack: "滑鼠音效包",
        builtInPack: "內建",
        importPack: "匯入音效包…",
        importHint: "選擇包含 config.json 及其 WAV 或 MP3 檔案的資料夾。",
        importFailed: "無法匯入音效包。請檢查格式，並確認尚未匯入這個音效包。",
        removePack: "移除音效包？",
        removeHint: "只會移除 Tina 的本機副本，不會更改原始資料夾。",
        removeFailed: "無法移除這個音效包。"
    )

    private static let zhHK = TypingSoundStrings(
        title: "打字音效",
        description: "打字或點擊時播放音效。Tina 不會讀取或儲存你輸入的內容。",
        active: "打字音效已開啟",
        paused: "打字音效已暫停",
        muted: "打字音效已靜音",
        masterVolume: "總音量",
        keyboardVolume: "鍵盤音量",
        mouseVolume: "滑鼠音量",
        output: "輸出裝置",
        followSystem: "跟隨系統",
        outputDisconnected: "所選裝置已中斷連接",
        modifierKeys: "播放修飾鍵音效",
        mouseClicks: "播放滑鼠點擊音效",
        pauseOnMedia: "播放媒體時暫停",
        showStatus: "在選單列顯示狀態",
        excludedApps: "排除的 App",
        exclusionHint: "這些 App 在前景時不播放音效。",
        keyboardPack: "鍵盤音效套件",
        mousePack: "滑鼠音效套件",
        builtInPack: "內置",
        importPack: "匯入音效套件…",
        importHint: "選擇包含 config.json 及其 WAV 或 MP3 檔案的資料夾。",
        importFailed: "未能匯入音效套件。請檢查格式，並確認尚未匯入此套件。",
        removePack: "移除音效套件？",
        removeHint: "只會移除 Tina 的本機副本，不會更改原有資料夾。",
        removeFailed: "未能移除此音效套件。"
    )
}
