// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation

/// Chinese readings of the changelog the app ships in English.
///
/// `CHANGELOG.md` stays the only list of what changed, and its English wording
/// stays the input `ReleaseChangeAliases` reads to tell which features an entry
/// belongs to. A translation is looked up by the entry's English text when a
/// screen draws it, so the feature routing and the Chinese wording cannot drift
/// apart. An entry with no translation reads in English, and every language
/// other than Chinese reads the English changelog.
enum ReleaseNoteLocalization {
    static func text(_ english: String, language: AppLanguage) -> String {
        switch language {
        case .zhHans:
            return zhHans[english] ?? english
        case .zhTW, .zhHK:
            return zhHant[english] ?? english
        default:
            return english
        }
    }

    /// A `###` section title, as the release-notes screens head a list. The
    /// post-update window's own headings come from `WhatsNewStrings`.
    static func sectionTitle(_ english: String, language: AppLanguage) -> String {
        switch language {
        case .zhHans:
            return zhHansTitles[english] ?? english
        case .zhTW, .zhHK:
            return zhHantTitles[english] ?? english
        default:
            return english
        }
    }

    /// The English entries a language has a reading for. The tests compare
    /// this with the changelog so a release cannot ship an English-only entry
    /// to Chinese readers, and so a removed entry does not leave a stale
    /// translation behind.
    static func translatedKeys(for language: AppLanguage) -> Set<String> {
        switch language {
        case .zhHans:
            return Set(zhHans.keys)
        case .zhTW, .zhHK:
            return Set(zhHant.keys)
        default:
            return []
        }
    }

    private static let zhHans: [String: String] = [
        // 3.26.13
        "The Finder trust-and-open action now shows a checking progress card immediately while it mounts and assesses the selected disk image or app, instead of appearing unresponsive until the confirmation dialog appears.": "访达中的「移除隔离并打开」现在会在挂载并检查所选磁盘映像或 App 时立即显示检查进度卡片，不再等到确认框出现前都看起来毫无反应。",
        "App updates now record download, verification and auto-quit milestones in Tina's log so a slow or interrupted update can be traced.": "Tina 的更新流程现在会把下载、校验和自动退出等关键节点写入日志，便于排查更新缓慢或中断的原因。",
        // 3.26.12
        "The Finder trust-and-open action no longer moves the selected disk image to Trash, refuses to install while the app is already running instead of silently leaving the old version open, and shows a confirmation before launching a newly installed app.": "访达中的「移除隔离并打开」不再将选中的磁盘映像移到废纸篓；检测到 App 正在运行时先提示退出而不再做任何改动，并在打开新安装的 App 前显示确认结果。",
        // 3.26.11
        "Disk Image Installer now adds Remove Quarantine and Open with Tina… to Finder's menu for a single disk image or app bundle, shows the code-signature assessment before asking for confirmation, and installs or replaces the app inside an image before opening it with the download quarantine removed.": "「磁盘映像安装器」现会在访达右键菜单中为单个磁盘映像或 App 提供「用 Tina 移除隔离并打开…」：确认框会显示代码签名检查结果，确认后可安装或替换磁盘映像中的 App，并在打开前移除下载文件的隔离属性。",
        "AI Agents can now estimate costs for Claude Opus 5.6, Claude Sonnet 5.6, GPT-6.2 Cyber and GPT-6.3 Astra Law using the updated built-in price list.": "AI 智能体现可使用更新后的内置价格表，估算 Claude Opus 5.6、Claude Sonnet 5.6、GPT-6.2 Cyber 和 GPT-6.3 Astra Law 的费用。",
        // 3.26.9
        "LocalSend now confirms incoming file and text requests in the Dynamic Island, with the same file selection, save folder, details, trust option and Accept / Reject / Accept and Copy actions as the floating prompt; when the island is unavailable or dismissed, the floating prompt takes over.": "LocalSend 收到文件或文本请求时现会在灵动岛中展开确认卡，可直接选择文件、保存目录、查看详情、信任并自动保存，或拒绝、接受、接受并复制；灵动岛不可用或被收起时自动回退到右上角浮动确认框。",
        // 3.26.8
        "The default shortcut for opening clipboard history is now Command-Shift-V (⇧⌘V) instead of Control-Option-Command-V; a customized shortcut stays unchanged.": "打开剪贴板历史的默认快捷键现为 ⌘⇧V（Command+Shift+V），不再是 ⌃⌥⌘V；已自定义的快捷键保持不变。",
        "In the clipboard history cards shelf, typing now opens the search field immediately even while an input method is still composing, instead of appearing to do nothing until a candidate is committed.": "在剪贴板历史底部卡片条中打字时，即使输入法仍在组合输入，搜索框也会立即展开，不再需要先提交候选词才有反应。",
        // 3.26.7
        "When there are no matches, the Settings sidebar now offers Clear Search and the Kill Process panel offers Clear Filter.": "设置搜索和「结束进程」筛选没有匹配结果时，按钮分别显示「清空搜索」和「清除筛选」。",
        "macOS Settings Snapshot now shows only a Close button and explains when the saved settings already match this Mac.": "当 macOS 设置与快照一致时，Tina 会提示无需应用更改，并只显示「关闭」按钮。",
        "After sampling, the CPU load, GPU usage and memory usage views now show when no process data is available in the System panel and metric details.": "CPU、GPU 和内存采样完成后若没有进程数据，系统面板和指标详情会显示「暂无进程数据」，避免误报耗能状态或一直显示「测量中」。",
        // 3.26.6
        "Destructive confirmation dialogs across Launchpad, Command Bar, Dynamic Island, Recent Captures and Live Captions no longer bind Return to the destructive action, and irreversible bulk or remote deletions now ask for confirmation first.": "启动台、命令栏、灵动岛、最近截图与实时字幕中的破坏性确认弹窗不再将回车键绑定到危险按钮；不可逆的批量或远端删除现需先二次确认。",
        "Verification Code backup export now warns that the JSON file contains unencrypted secrets before saving and offers Show in Finder after export.": "验证码导出备份前现会明确警示文件含未加密明文密钥，导出成功后提供「在访达中显示」快捷按钮。",
        "macOS Settings Snapshot now displays localized setting names and previews changed values and Dock/Finder restarts before applying; Hosts Profiles now asks how to handle unsaved drafts before toggling a profile switch.": "macOS 设置快照现显示本地化名称，并在应用前预览变更项与将重启的程序坞/访达；hosts 配置在存在未保存草稿时切换开关会先询问处理方式。",
        "Screenshot redaction review now explains why export is paused, uses labeled controls and supports arrow keys for nudging covers; Dynamic Island AI Agents no longer exposes raw Claude email addresses in the header.": "截图遮挡复核现明确说明导出暂停原因、补齐图标标签并支持方向键微调遮挡；灵动岛 AI 助手卡片标题不再默认暴露 Claude 账号邮箱。",
        "Improved keyboard navigation, VoiceOver labels, Reduce Motion support, font legibility and empty states across Settings, the menu bar panel, Dynamic Island, Switcher, Launchpad and HUDs.": "全面优化设置、菜单栏面板、灵动岛、窗口切换器、启动台与 HUD 的 Esc/回车键盘导航、旁白朗读标签、减弱动态效果适配、小字号清晰度与空状态引导。",
        "Fixed wrong or mismatched labels across Menu Bar Organizer, Typing Sounds, Usage Statistics, Radial Menu, Window Layout, Clipboard, Homebrew, Developer Storage, Night Warmth and Quick Toggles.": "修复菜单栏整理、打字音效、使用统计、径向菜单、窗口布局、剪贴板、Homebrew、开发者空间、夜间暖色与快捷开关中的多处文案错配与图标重复问题。",
        "Fixed panel utility reset omitting Verification Codes, Typing Sounds showing an accessibility warning while disabled, System CPU/memory breakdowns getting stuck on Measuring, duplicate macOS shortcut conflict messages, silent export/discovery actions and accidental single-click display power-off.": "修复实用工具重置漏掉验证码、打字音效关闭时常驻权限警告、系统 CPU/内存分项卡在「正在测量」、快捷键冲突重复提示、导入导出/查找无反馈，以及单击误关显示器的问题。",
        "Fixed Window Pinning settings layout, checkbox switches inside Settings cards, Window Layout settings buttons snapping the Settings window itself, nested Scratchpad tab close buttons and partial-permission guides dismissing too early.": "修复窗口置顶设置页样式缺失、设置卡片内开关误显示为复选框、窗口布局设置页按钮误操作设置窗口本身、草稿本标签关闭按钮嵌套，以及部分授权引导过早自动消失的问题。",
        // 3.26.5
        "LocalSend now falls back to scanning your local /24 subnet when multicast discovery is blocked or finds no devices, and supports adding peers with short #123 codes while showing your Mac's own #code.": "组播受阻或未搜到设备时，LocalSend 会自动对本机所在 /24 网段并发扫描兜底；支持使用 #123 短码手动添加设备，并在界面展示本机 #码。",
        "LocalSend now keeps up to 50 recent transfer records across sleep and restarts (metadata only; text content is never saved to disk), and sends richer notifications with file counts, sizes, missed-request alerts and Show in Finder / Copy actions.": "LocalSend 在 Mac 睡眠或重启后会保留最近 50 条传输记录（仅存元数据，不保存文字内容）；通知现包含文件数、大小、错过请求提醒以及「在访达中显示 / 复制」快捷按钮。",
        "LocalSend now preserves file modification times, uploads up to three files concurrently, skips .DS_Store and AppleDouble files inside folders, and allows up to 10,000 files per transfer.": "LocalSend 现支持保留文件修改时间、最多 3 文件并发上传、发送文件夹时自动跳过 .DS_Store 与 ._* 系统文件，并将单次传输文件上限提升至 10,000 个。",
        "Sending no longer computes SHA-256 checksums before every transfer by default; an opt-in switch is available under Advanced settings, while receiving continues to verify checksums when provided.": "发送端默认不再预先计算文件 SHA-256 校验和以加快大批量准备速度（可在「高级」设置中按需开启），接收端收到校验和时仍照常校验。",
        "Improved the LocalSend panel, receive prompt and settings: one-click send on device rows, preselection of the last or only online device, 5-minute acceptance timeout, partial-file retry, keyboard shortcuts (Return/Esc) and selective file acceptance in the receive prompt, a 3-step first-enable guide, grouped settings, and a menu-bar drag hint.": "全面优化 LocalSend 面板、接收弹窗与设置页：设备行支持一键发送并预选上次或唯一在线设备、等待对方接受延长至 5 分钟、失败重试仅重发未完成文件、接收弹窗支持回车/Esc 键盘操作与勾选部分文件及切换保存目录、首次启用提供 3 步引导、设置按通用/安全/高级分组，拖至菜单栏图标时展示在线设备浮层提示。",
        "Empty searches now show a live diagnostic checklist (local network permission, current IP, VPN and multicast status) with inline manual adding; non-default ports, reachability hints and actionable error messages are surfaced clearly.": "搜不到设备时改为逐项自检（本地网络权限、当前 IP、VPN、组播状态）并支持面板内就地手动添加；非默认端口、双向可达性与可执行错误操作均清晰提示。",
        "A single failed file in a multi-file receive batch no longer aborts the remaining files, and already received files stay accessible in Finder.": "批量接收时单个文件失败不再中断整批传输，已接收的文件始终可直接「在访达中显示」。",
        "Trusted devices now stay visible while offline with their last-seen time, and explicit transport tracking ensures HTTPS trust never authorizes unencrypted HTTP requests.": "可信设备离线后保留置灰条目与上次在线时间；信任记录现显式区分传输协议，确保 HTTPS 信任不会对明文 HTTP 生效。",
        "Peers that omit client-certificate authentication now report that clearly instead of showing a fingerprint mismatch error.": "对方未要求验证客户端身份时，现明确提示已停止发送，不再误报设备指纹变更。",
        // 3.26.4
        "LocalSend settings now show recent transfers. Filter by direction, reveal files in Finder or copy short messages. History stays in memory only.": "在 LocalSend 设置页查看「传输历史」，可按发送或接收筛选、在访达中显示文件，或复制短消息。历史记录仅保存在内存中。",
        "Click Send files or Send text next to a nearby device to prefill a draft with matching text, images, files or folders from the clipboard. You can edit or remove items before sending.": "点击附近设备旁的「发文件」或「发文字」，Tina 会从剪贴板预填匹配的文字、图片、文件或文件夹。发送前可修改文字或移除项目。",
        "The LocalSend file picker and drop area now make it clear that you can send entire folders.": "LocalSend 的文件选择按钮和拖放区域现在会明确提示可以发送整个文件夹。",
        "When you select both files and folders, LocalSend no longer shows the size of just the individual files as the total.": "修复了同时选择文件和文件夹时，LocalSend 将单独选中的文件大小误显示为总大小的问题。",
        // 3.26.3
        "In LocalSend, turn on Trust and auto-save for a device to save its files and accept its text automatically over HTTP or HTTPS. For HTTP, a change of IP address requires confirmation again.": "在 LocalSend 中为某台设备开启「信任并自动保存」后，Tina 会自动保存它发来的文件、接收文字，HTTP 和 HTTPS 均支持。使用 HTTP 时，设备 IP 地址变化后需要重新确认。",
        "LocalSend now sends and retries without an extra confirmation for HTTP. You can still see which devices use an unencrypted connection in the device list.": "LocalSend 通过 HTTP 发送或重试时不再弹出明文确认框。设备列表仍会标明哪些设备使用未加密连接。",
        "Fixed a LocalSend issue that could cause a phone or another Mac to report that Tina declined a transfer before you had a chance to accept it.": "修复了手机或另一台 Mac 通过 LocalSend 发送文件时，Tina 还没显示接收请求，对方就提示被拒绝的问题。",
        // 3.26.2
        "In LocalSend, click the question mark next to Encrypt incoming transfers to learn why some HTTP devices may have trouble finding your Mac.": "LocalSend 新增了加密接收说明。点击「加密接收」旁的问号，了解部分 HTTP 设备为何可能找不到这台 Mac。",
        "LocalSend settings now put file and text actions on the same row as each nearby device. Switches let you control encryption and automatic acceptance. Your existing settings are preserved.": "LocalSend 设置页中，每台附近设备只占一行，可直接发文件或发文字。二选一的设置改用开关，升级后保留原有选择。",
        "LocalSend now names the recipient in each unencrypted send confirmation. You can set or change your receive PIN in a separate window.": "LocalSend 每次明文发送前都会在确认框标题中显示接收设备名称。接收 PIN 可以在单独的窗口中设置或更改。",
        "When you add a LocalSend device manually, connection errors now appear only in that window. Editing the address or port clears the message.": "手动添加 LocalSend 设备时，连接错误只在添加窗口中显示，修改地址或端口后提示会消失。",
        // 3.26.1
        "Opening LocalSend settings now searches for nearby devices. Search again, see why discovery failed, or send files and text directly from the device list.": "打开 LocalSend 设置页会自动搜索附近设备。你可以重新搜索、查看搜索失败的原因，或直接从设备列表发送文件和文本。",
        "LocalSend records discovery counts and failure reasons in the local log without recording peer names, addresses or message content.": "LocalSend 在本地日志中记录发现的设备数量和失败原因，不记录对端名称、地址或消息内容。",
        "LocalSend now finds HTTP and HTTPS devices together regardless of the receive setting. Each device shows its encryption status, and every unencrypted send or retry requires confirmation.": "无论本机使用哪种接收协议，LocalSend 现在都能同时发现 HTTP 和 HTTPS 设备。列表会标明加密状态，每次明文发送或重试都需要确认。",
        // 3.26.0
        "LocalSend: transfer files, folders and text directly with nearby LocalSend devices over your local network using mutual-TLS HTTPS by default, with optional HTTP for trusted LANs, receive confirmation, PIN protection, trusted-device auto-accept and manual device probing.": "LocalSend：通过局域网与附近的 LocalSend 设备直接互传文件、文件夹和文本，默认采用双向 TLS 的 HTTPS（可在可信局域网手动切换 HTTP），支持接收确认、PIN 码保护、可信设备自动接受和手动探测设备。",
        "Quick send entries and transfer progress for LocalSend: drag files onto the Tina menu bar icon or send from Finder, the Shelf, screenshots and the Command Bar, and follow active transfer progress in the Dynamic Island.": "LocalSend 快捷发送与进度显示：可将文件拖到 Tina 菜单栏图标，或从访达、暂存架、截图预览与编辑器及命令栏发起发送草稿，并在灵动岛实时查看传输进度。",
        // 3.25.2
        "Verification code shortcut failures now appear on the Shortcuts settings page with the account name and a retry button, and the local log records registration, suspension, wake and paste outcomes so a shortcut that stops responding can be diagnosed.": "验证码快捷键注册失败现在会显示在「快捷键」设置页面，并列出账户名称和重试按钮；本地日志会记录注册、挂起、唤醒和粘贴结果，便于诊断快捷键无响应的问题。",
        "Verification code paste shortcuts rebuild their global registrations after sleep, screen unlock and session changes, and whenever the verification code settings page opens, so a shortcut that stopped responding can recover without restarting Tina.": "验证码粘贴快捷键会在睡眠、解锁屏幕和会话切换后，以及打开验证码设置页时重新注册全局快捷键，无响应的快捷键无需重启 Tina 即可恢复。",
        // 3.25.1
        "Main-thread diagnostics only attribute a hitch to a completed operation that lasted at least 40 ms and a quarter of the stall, reporting unknown instead of a misleading short operation name.": "主线程诊断仅在已完成操作的耗时至少达到 40 毫秒且不少于卡顿总时长的四分之一时才将其归因，否则标记为 `unknown`，不再显示误导性的短操作名称。",
        "Update checks time out after 15 seconds instead of waiting up to a minute, so a slow network shows a failure you can retry.": "检查更新的超时时间缩短为 15 秒（原先最长等待一分钟），网络缓慢时会直接提示失败并允许重试。",
        "Usage Stats saves its aggregates on a background queue, so a slow disk or memory-pressure episode no longer blocks the main thread for several seconds.": "使用统计改为在后台队列保存聚合数据，磁盘缓慢或内存压力升高时不再阻塞主线程数秒。",
        "System Monitor retries a failed disk metadata lookup after 30 seconds instead of reusing a blank disk identity for up to an hour, and keeps the mount-table BSD name and whole-disk I/O counters while metadata is missing.": "系统监视器在磁盘元数据查询失败后 30 秒重试，而不再复用空白磁盘标识长达一小时；元数据缺失期间仍保留挂载表中的 BSD 名称和整盘 I/O 计数。",
        // 3.25.0
        "Pinned items in the Settings sidebar can be reordered with drag and drop or with Move Up and Move Down in the context menu.": "设置侧栏中的固定项现可通过拖放或右键菜单中的「上移」「下移」调整顺序。",
        "Tina no longer spends launch time prewarming the app switcher panel, so startup stays responsive while the first ⌘Tab remains instant.": "启动时不再为预热应用切换器面板而阻塞，启动更流畅，首次 ⌘Tab 仍可即时响应。",
        "Opening Settings skips redundant synchronous layout passes, and image caches for Launchpad, wallpaper thumbnails, and recent captures are bounded and released under memory pressure.": "打开设置窗口时会跳过多余的同步布局，启动台、壁纸缩略图和最近捕获的图片缓存也设有上限，并会在内存压力升高时释放。",
        "Main-thread diagnostics attribute completed run-loop work and periodic timers to the active operation instead of unknown, and slow System Monitor samples report a per-stage timing breakdown.": "主线程诊断会把已完成的运行循环操作和周期性定时器归因到当前正在执行的操作，而不再标记为 `unknown`；系统监视器采样过慢时会报告各阶段的耗时明细。",
        "Opening Settings from menu panel tools, Snippet Library, Clipboard History, Radial Menu, Command Bar, the Uninstaller, and About links clears an active sidebar search and expands collapsed sections.": "从菜单面板工具、文本片段库、剪贴板历史、轮盘菜单、命令栏、卸载器和「关于」链接打开设置时，会清除当前侧栏搜索并展开已折叠的分组。",
        "Menu Bar Organizer retries a rejected status item drag with a longer hold and logs the failing geometry when placement still cannot be confirmed.": "菜单栏图标整理在状态项拖放被拒绝后会用更长的按住时间重试，仍无法确认放置位置时会在日志中记录失败的几何信息。",
        // 3.24.1
        "On macOS 27.3, Permissions shows when Accessibility or Full Disk Access applies only to selected apps or folders, and Cleaner, the Uninstaller and the permissions guide respect the limited grant.": "在 macOS 27.3 上，权限设置会在辅助功能或完全磁盘访问权限仅适用于所选 App 或文件夹时予以显示，清理器、卸载器和权限指南也会相应处理受限授权。",
        "Finder cut and paste leaves the original shortcut to Finder when Accessibility cannot read the focused control, such as with a scoped Accessibility grant.": "当辅助功能权限无法读取当前焦点控件时（例如仅授予了所选 App 的辅助功能权限），访达剪切粘贴会把原始快捷键交还给访达。",
        "Main-thread diagnostics attribute nested operations and periodic timers to the active operation instead of unknown.": "主线程诊断会把嵌套操作和周期性定时器归因到当前正在执行的操作，而不再标记为 `unknown`。",
        "Window Layout reports when an app denies Accessibility access instead of moving another window.": "当某个 App 拒绝辅助功能访问时，窗口布局会报告该情况，而不会再移动其他窗口。",
        "Screen Recorder no longer stops recordings or blocks video and image imports when macOS reports zero important-use free space for a disk that still has space.": "当 macOS 把仍有空间的磁盘报告为零可用重要空间时，屏幕录制不再停止录制，也不会阻止导入视频和图片。",
        "Volume Mixer keeps a pending volume change when Finder first starts playing audio.": "访达刚开始播放音频时，音量混合器会保留待生效的音量调整。",
        "Window Pinning stops scanning windows while no windows are pinned and its picker is closed.": "没有固定任何窗口且选择器已关闭时，窗口置顶会停止扫描窗口。",
        "Menu Bar Organizer waits for dividers to settle before restoring saved layouts, retries brief invalid divider readings, and unfolds only after the same rejected geometry persists across consecutive checks.": "菜单栏图标整理会等待分隔线稳定后再恢复已保存的布局，短暂读取到无效分隔线时会重试，只有在连续多次检查中都得到相同的无效几何后才会展开。",
        // 3.24.0
        "Settings now includes a Management Tools workspace that groups installed editors, lists, and system managers in one place, hidden automatically when none are installed.": "设置窗口新增「管理工具」工作台，将已安装的编辑、列表与系统管理工具统一收拢，未安装任何管理工具时自动隐藏。",
        "Pin up to 8 frequent tools, domain pages, or feature sections directly to the Settings sidebar from the toolbar or context menu. Pinned items travel in settings backups and skip uninstalled tools on restore.": "支持通过工具栏或右键菜单将最多 8 个常用工具、领域页或子功能固定到设置侧栏；固定项会随设置备份迁移，恢复时自动跳过未安装项。",
        "Monitor settings now offers quick section jump pills below the pinned live menu bar preview, and installing a feature in the Features hub offers an inline Open Settings action.": "监视设置在顶部固定实时预览下方新增轻量分段跳转芯片；在功能中心安装新功能后，行内会直接提供「前往设置」快捷按钮。",
        "The Settings sidebar now organizes preferences by domain (Energy & Display, Sound, Mouse & Trackpad, Keyboard & Input, Windows & Dock, Clipboard & Files, Screen Capture, and Quick Tools) with shared live status overview legends, reducing full-install sidebar rows from 88 to 17 while keeping search, deep links, and back/forward history intact.": "设置侧栏现按领域聚合偏好设置（能耗与显示、声音、鼠标与触控板、键盘与输入、窗口与程序坞、剪贴板与文件、屏幕捕捉、快捷工具）并配备实时状态概览图例，将全量侧栏从 88 行精简至 17 行，同时完整保留搜索、深链接与前进后退历史。",
        "Sidebar section collapse state now persists across launches locally without entering settings backups, and What's New and Support are reachable directly from About as well as search.": "侧栏分组的折叠状态现会在本机跨会话保留（不计入配置备份）；「新功能」与「支持」收纳至「关于」页内链，同时继续支持搜索与原有入口直达。",
        // 3.23.3
        "Scratchpad restores each note’s selection and scroll position when you switch between long and short notes in Dynamic Island.": "在灵动岛的便笺中切换长短不同的笔记时，每条笔记都会恢复各自的选区和滚动位置。",
        // 3.23.2
        "Menu Bar Organizer keeps hiding working when another app's icon sits between its invisible spacer and toggle, restores saved layouts after startup settles, and places newly created spacers beside the toggle.": "当其他 App 的图标排在菜单栏图标整理的隐形占位条与开关之间时，隐藏功能仍可正常工作；启动布局稳定后会恢复已保存的布局，新建的占位条也会放在开关旁边。",
        // 3.23.1
        "Menu Bar Organizer keeps its toggle icon visible and clickable while the hidden section is collapsed, so hidden icons can be expanded again.": "菜单栏图标整理在隐藏区折叠后仍会保留开关图标并可正常点击，方便再次展开隐藏图标。",
        // 3.23.0
        "Charge Limit now supports Apple Silicon MacBooks whose charging is managed by firmware, including models where the older charging keys are unavailable. Thanks to @fang2401.": "充电上限现在支持由固件管理充电的 Apple Silicon MacBook，包括旧充电接口不可用的机型。感谢 @fang2401。",
        "Charge Limit falls back to the legacy charging keys on macOS 27 when the firmware keys are gated.": "在 macOS 27 上固件接口受系统限制时，充电上限会回退到旧的充电接口。",
        "Charge Limit shows its firmware notice in every supported language.": "充电上限的固件提示现在支持所有界面语言。",
        "Charge Limit releases a firmware-managed limit after a reboot or an update that changes the key layout.": "重启或更新导致充电接口变化后，充电上限会解除由固件管理的限制。",
        // 3.22.0
        "Cleaner now shows disk usage by project and Git worktree. Choose which build files to move to the Trash, or copy or export the report without removing anything.": "清理器新增「开发者空间」，可按项目和 Git 工作树查看磁盘占用。你可以手动选择要移入废纸篓的构建产物，也可以只复制或导出分析报告。",
        "AI Agents can open Developer Storage from a project card when Tina knows the exact working folder.": "AI 智能体识别到确切的工作目录后，你可以从项目卡片打开「开发者空间」。",
        "Menu Bar Organizer now uses its toggle to separate visible and hidden icons, freeing up the space taken by the divider.": "菜单栏图标整理现在用开关按钮分隔显示和隐藏的图标，省去了分隔线占用的空间。",
        "In Monitor settings, you can now drag a metric by its name or the surrounding space to reorder it.": "在监控设置中，拖动指标名称或周围的空白区域即可调整顺序。",
        // 3.21.5
        "App Switcher limits memory used by window previews and checks for changes less often while idle. Thanks to @fang2401.": "应用切换器限制了窗口预览的内存用量，并在空闲时降低检查窗口变化的频率。感谢 @fang2401。",
        "Charge Limit and Fan Control check service status in the background to keep Tina responsive. Thanks to @fang2401.": "充电限制和风扇控制改为在后台检查服务状态，减少 Tina 界面卡顿。感谢 @fang2401。",
        "Quick Toggles applies Dock auto-hide without restarting the Dock. Thanks to @fang2401.": "快捷开关更改 Dock 自动隐藏设置时无需重启 Dock。感谢 @fang2401。",
        "Super key retries unconfirmed changes on each keyboard so it can restore the original mappings when turned off.": "超级键会在各个键盘上重试尚未确认的更改，以便关闭时恢复原来的按键映射。",
        "Cleaning Mode keeps the keyboard locked even when Tina is busy. Press Escape five times to unlock it.": "即使 Tina 忙碌，清洁模式也会保持键盘锁定。连按五次 Escape 即可解锁。",
        "If the Shelf cannot tell whether a file was saved again or replaced by another file, it asks before opening the replacement and checks it again after you confirm.": "如果暂存架无法判断原文件是重新保存了，还是被其他文件替换了，打开前会先询问你，并在确认后再次核对文件。",
        "Screenshot cleanup now recognizes private copies from older versions of Tina and leaves unidentified files alone.": "清理截图时，Tina 现在能识别旧版保存的私有副本，并保留无法识别的文件。",
        // 3.21.4
        "Window screenshot filenames now start with the app name unless the template already starts with %app. Thanks to @fang2401.": "窗口截图文件名现在会以应用名开头。如果模板已以 %app 开头，就不会重复添加。感谢 @fang2401。",
        "App Switcher finds windows opened late in a long session on another desktop. Thanks to @JustinFB.": "应用切换器可以找到长时间使用后在其他桌面新开的窗口。感谢 @JustinFB。",
        "After wake, dimmed displays stay dim and Tina rechecks monitor brightness even when speaker controls are off. Thanks to @maheshsaiganesh.": "唤醒后，调暗的显示器会保持原有亮度。即使关闭了扬声器控制，Tina 也会重新检查显示器亮度。感谢 @maheshsaiganesh。",
        "Shelf files still open after an editor replaces them on save. Tina checks where the original went before accepting the replacement.": "编辑器在保存时替换文件后，仍可从暂存架打开它。Tina 会先核实原文件的去向。",
        "Command Bar picks up recent clipboard changes. Recent Captures refreshes its copy state each time you open it, and screenshots can still copy as images when the file cache is unavailable.": "命令栏会读取剪贴板的最新变化。每次打开最近捕获都会刷新复制状态，文件缓存不可用时也能复制截图图像。",
        "Cleaner runs on schedule with its page open and leaves results for review if you join a scan in progress.": "清理工具页面打开时仍会按计划扫描。如果你在扫描途中打开页面，结果会保留供你检查。",
        "Mouse side buttons search large menus without blocking input and check the focused window again before navigating.": "鼠标侧键搜索大型菜单时不会阻塞输入，导航前会再次核对焦点窗口。",
        "Volume Mixer preserves per-app boosts edited in an older version. Auto Quit handles apps that return no window list.": "音量混合器会保留在旧版中调整的应用音量增益。自动退出可以处理不返回窗口列表的应用。",
        "Agent Usage recognizes the default Claude profile when its settings file is a symbolic link.": "智能体用量可以在默认 Claude 配置文件为符号链接时识别该账户。",
        // 3.21.3
        "Scratchpad reuses the preview of a long note until its text changes.": "便笺在内容未变时会复用长笔记的预览。",
        "Dynamic Island uses shorter capture names in tight spaces and keeps long microphone and recording labels readable.": "灵动岛在空间不足时会缩短截图工具名称，并让较长的麦克风和录制标签保持清晰。",
        "Clipboard History, Command Bar and Text Snippets cancel delayed pastes if the destination changes. A late snippet no longer erases its trigger.": "粘贴目标变化时，剪贴板历史、命令栏和文本片段会取消延迟粘贴。超时的文本片段也不会再删除触发词。",
        "Finder skips late file moves and cancels delayed image pastes when the clipboard or destination changes. The Shelf menu keeps pointing to the original file.": "访达会跳过超时的文件移动，剪贴板或目标变化时会取消延迟的图片粘贴。暂存架菜单始终指向原文件。",
        "Recent Captures shows elapsed time in the app language. Copied screenshots stay in a private cache that removes only files Tina can identify.": "最近捕获会用应用语言显示已过去的时间。复制的截图保存在私有缓存中，清理时只会移除 Tina 能识别的文件。",
        "Tina waits for a stopped video to finish saving before quitting or importing settings. You can quit again after 20 seconds if saving stalls.": "停止录屏后，Tina 会等视频保存完毕再允许退出或导入设置。如果保存卡住，可在 20 秒后再次退出。",
        "Super key restores only its own mappings on each keyboard. A delayed App Switcher shortcut no longer closes windows in two apps.": "超级键只会恢复它在各个键盘上更改过的映射。应用切换器的快捷键即使响应延迟，也不会一次关闭两个应用的窗口。",
        "App Updates keeps excluded apps in local package matching to avoid offering an update for the wrong app. Cleaner resumes scheduled scans after you turn it back on.": "应用更新在本地匹配软件包时会保留已排除的应用，避免给错应用推荐更新。重新打开清理工具后，定时扫描会恢复。",
        "The Features list keeps its scroll position when notices change in quick succession.": "提示连续变化时，功能列表会保留滚动位置。",
        // 3.21.2
        "Clipboard History cards shelf now stays responsive while typing to search and pastes immediately on Return or double-click, eliminating eager off-screen card rebuilds, per-keystroke spring animations, synchronous index folding, and blocking slide-out paste delays.": "剪贴板历史卡片面板在直接输入搜索与回车/双击粘贴时不再卡顿，移除了离屏卡片全量重建、逐字弹簧动画、主线程同步建索引以及阻塞粘贴的滑出等待。",
        // 3.21.1
        "Auto Input Source no longer stops switching for all apps when a background app holds macOS Secure Event Input. Only system password prompts suppress switching, Settings shows the Secure Input status banner, and switch events are logged for diagnostics.": "后台应用持有 macOS 安全输入时，自动切换输入法不再拦截所有应用。现在仅在系统密码弹窗时暂停切换，设置页会显示安全输入状态提示，并记录诊断日志。",
        "Verification Codes displays stored and imported accounts with their issuer prefix again when an issuer is present, without duplicating an existing prefix.": "验证码列表会为已有及导入的账号正常显示供应商前缀，且不会重复拼接已有的前缀。",
        // 3.21.0
        "Click the countdown to cancel a screenshot or recording before it starts.": "点击倒计时即可取消即将开始的截图或录制。",
        "Copy a screenshot directly from Recent Captures. Tina checks that the image and clipboard have not changed before copying.": "可以直接从最近捕获中复制截图。复制前，Tina 会检查图片和剪贴板是否发生变化。",
        "Choose which apps show Dock window previews with an inclusion or exclusion list.": "通过包含或排除列表，选择哪些应用在程序坞显示窗口预览。",
        "Turn off the confirmation after copying text from the screen while keeping feedback for QR codes and empty results.": "可关闭复制屏幕文字后的提示，二维码和未识别到文字时仍会提示。",
        "Scratchpad remembers the selection and scroll position of each note in Dynamic Island until you quit Tina.": "便笺会在退出 Tina 前记住灵动岛中每条笔记的选区和滚动位置。",
        "App Switcher checks fewer background windows and menu bar metrics skip redundant updates.": "应用切换器减少了后台窗口检查，菜单栏指标也会跳过重复更新。",
        "Recording prompts explain audio sources and sharing. The video editor explains how export quality affects resolution and frame rate.": "录制权限提示说明了音源和共享方式。视频编辑器会说明导出质量对分辨率和帧率的影响。",
        "The recorder retries the last frame when the encoder is busy, so a still scene stays visible to the end.": "编码器繁忙时，录屏会重试写入最后一帧，让静止画面保持到结束。",
        "Scheduled Cleaner scans resume after you close the results window. The Shelf tracks original files across moves and restarts.": "关闭结果窗口后，清理工具会恢复定时扫描。暂存架在文件移动或应用重启后仍能追踪原文件。",
        "Command Bar restores the keyboard layout on close and waits for a fresh key press before confirming actions.": "命令栏关闭时会恢复键盘布局，确认操作前需再次按键。",
        "The mixer keeps mute and volume changes when switching outputs. Dynamic Island returns after a menu bar drag and shows boosted volume correctly.": "切换输出设备时，混音器会保留静音和音量调整。拖动菜单栏项目后灵动岛会恢复显示，并正确显示超过 100% 的音量。",
        "App Updates skips ambiguous packages and shows the last check in the selected language. Usage limits refresh when account access changes.": "应用更新会跳过归属不明的软件包，并使用所选语言显示上次检查时间。账号访问权限变化后会刷新用量限额。",
        // 3.20.1
        "Export Verification Codes to an unencrypted backup file and import them again. Import also reads a plaintext list of otpauth links, skips accounts that already exist, and drops a conflicting paste shortcut without losing the account.": "可将验证码导出为未加密的备份文件并再次导入。导入还支持纯文本的 otpauth 链接列表，会跳过已存在的账号，并在粘贴快捷键冲突时只丢弃快捷键而不丢弃账号。",
        "Verification Codes stores secrets in an owner-only file inside Tina's application support folder instead of one Keychain item per account, so upgrades and restarts no longer ask for the login Keychain password. Accounts saved by earlier versions move over the first time they are read.": "验证码将密钥保存在 Tina 应用支持目录下仅本人可读的文件中，而不再为每个账号使用一个钥匙串项目，因此升级和重启后不会再要求输入登录钥匙串密码。旧版本保存的账号会在首次读取时自动迁移。",
        // 3.20.0
        "Paste a Clipboard History item as plain text without losing the previous clipboard contents.": "可将剪贴板历史条目作为纯文本粘贴，并保留原来的剪贴板内容。",
        "Choose Dutch, Czech or Catalan in Settings. Some Tina-specific controls still use English.": "设置中可选择荷兰语、捷克语和加泰罗尼亚语。部分 Tina 专属控件仍显示英文。",
        "The Fast video export preset saves 60 fps recordings at 30 fps. Recordings that end on a still screen keep their full duration.": "快速导出预设会将每秒 60 帧的录屏保存为每秒 30 帧。以静止画面结束的录屏现在会保留完整时长。",
        "Volume mixer offers more boost above 100%. Saved levels keep their loudness even if the slider moves down.": "混音器在 100% 以上提供更强的增益。即使滑块下移，已保存的音量也会保持原来的响度。",
        "Cleaner leaves device support files unchecked and skips automatic removal of DerivedData while Xcode is open.": "清理器不再默认勾选设备支持文件，并在 Xcode 打开时跳过对 DerivedData 的自动清理。",
        "Cut and paste follow the keyboard layout. Super Key respects existing mappings and reconnecting keyboards.": "剪切和粘贴遵循当前键盘布局。超级键会保留已有映射，并在键盘重连后生效。",
        "Double-clicking a Shelf file opens the original item. Clipboard History appears above floating windows.": "双击暂存架文件会打开原始文件。剪贴板历史显示在浮动窗口上方。",
        "Brightness remembers a reconnected monitor with a unique serial number during the same session.": "在同一会话中重新连接具有唯一序列号的显示器时，亮度会恢复到之前的值。",
        "App Updates recognizes more Homebrew names and checks the installed build before offering an update.": "应用更新可识别更多 Homebrew 名称，并会在提示更新前检查已安装的构建号。",
        "Dock previews stay open while you use a context menu. Mouse navigation buttons work in Open and Save dialogs.": "使用右键菜单时程序坞预览会保持打开。鼠标导航键可用于打开和保存对话框。",
        // 3.19.0
        "Turn screenshots into a workspace: select precisely, replay and recapture history, pin and annotate content, draw on a whiteboard, and run output presets. Live captions can now hear both sides of a meeting and export a bilingual transcript.": "把截图变成一个工作区：精确选区、回看与重拍历史、贴图与标注、白板绘制，以及可重复执行的动作预设。实时字幕现在可以同时听到会议双方，并导出一份双语转写。",
        "Screenshot adds an optional precision mode that keeps the selection open after dragging, so edges and position can be adjusted by pixel, the refreshed image reviewed, and the capture confirmed before any output runs.": "截图新增可选的精调模式：拖动后选区保持打开，可逐像素调整边界和位置、复核刷新后的画面，并在任何输出执行前确认。",
        "Capture a display, a region, the front window or an accessible control. Enter a region position and size relative to the display in pixels or points, and review refreshed content before reusing a mask.": "可截取显示器、区域、前台窗口或辅助功能控件。按显示器坐标以像素或点输入区域位置与大小，并在复用遮罩前复核刷新后的内容。",
        "Replay recent screenshots, step through earlier regions and recapture the same area. Opening an older capture does not run its automatic outputs again.": "回看最近截图、在历史区域间翻阅，并在原范围重新捕获。打开旧截图不会再次执行其自动输出。",
        "Pin images, text, rich text or files straight from the clipboard, history, Shelf or a drag. Edit and organize pins, draw on a blank or transparent whiteboard, and use local inputs without Screen Recording access.": "直接从剪贴板、历史、暂存架或拖放贴出图片、文字、富文本或文件。编辑和整理贴图，在空白或透明白板上绘制，本地输入无需屏幕录制权限。",
        "Finish a screenshot by saving, copying, printing, pinning or handing the image to another app. Each destination reports its own result, failed destinations can be retried alone, and unsaved edits survive when a pin cannot be displayed.": "截图完成后可保存、复制、打印、贴图或交给其他应用。每个目标单独报告结果，失败项可单独重试；贴图无法显示时保留未保存的编辑。",
        "Combine a capture source, delay, annotation confirmation and several outputs into a preset, then run it from a shortcut, a hot corner, the command bar or an authorized local command.": "把捕获来源、延时、标注确认和多个输出组合成预设，然后从快捷键、触发角、命令栏或经授权的本地命令运行。",
        "Recognize text, QR codes and barcodes locally from a screenshot, a pin or an image file. Recognized links wait for confirmation before they open.": "在本地从截图、贴图或图片文件识别文字、二维码和条形码。识别出的链接在打开前会先请求确认。",
        "Live captions can listen to system or app audio, a microphone, or both, so a headset user's replies can appear in the transcript. A resizable floating panel controls listening, translation and optional local recording.": "实时字幕可以收听系统或应用音频、麦克风，或同时收听两者，因此戴耳机的用户发言也能进入转写。可调整大小的浮动面板负责收听、翻译和可选的本地录制。",
        "Hide captions while sharing your screen, pause capture, review speaker labels and export a time-aligned bilingual transcript as SRT, Markdown or plain text.": "共享屏幕时隐藏字幕、暂停捕获、复核说话人标签，并把对齐时间轴的双语转写导出为 SRT、Markdown 或纯文本。",
        "Screenshot history, grouped sessions and output actions share the new workspace settings. External access, local commands and pin restoration stay off until you enable them.": "截图历史、分组会话和输出动作共用新的工作区设置。外部访问、本地命令和贴图恢复默认关闭，需手动开启。",
        "Drag-to-capture remains the screenshot default; existing shortcuts, default actions and capture tools keep working without the new precision or workspace features.": "截图默认仍为拖动后立即截取；现有快捷键、默认动作和捕获工具无需启用新的精调或工作区功能即可继续使用。",
        "External screenshot presets keep their authorization when a dated save subfolder such as %year/%month moves to the next day or month. Changing the save folder or subfolder pattern still requires confirming access again.": "当按日期命名的保存子目录（如 %year/%month）跨天或跨月时，外部截图预设不再丢失授权。更改保存文件夹或子目录模式仍需重新确认访问。",
        "A clipboard-based screenshot preset uses the item it read even if the clipboard changes while the output editor is open.": "剪切板来源的截图预设在输出编辑器打开期间即使剪切板变化，也会使用它已读取的内容。",
        "Screenshot preset shortcuts use the same system-shortcut conflict check as other shortcuts, including the plist fallback and the function-key requirement.": "截图预设快捷键与其他快捷键使用相同的系统快捷键冲突检查，包括 plist 回退和功能键要求。",
        "Screenshot copy and OCR destinations report success from Tina's own write, so copying something else during a slow save or recognition no longer marks the destination failed or drops recognized text.": "截图复制与 OCR 目标以 Tina 自己的写入结果判断成功；保存或识别较慢时复制了别的内容，不再把目标标记为失败或丢弃识别文本。",
        "The screenshot element-capture exclusion list travels in settings backups again.": "截图的元素捕获排除列表重新纳入设置备份。",
        "Clearing screenshot history reports success once the index is committed, attempts every file cleanup and no longer reports a committed removal as failed.": "清空截图历史在索引提交后即报告成功，会尝试清理每个文件，不再把已提交的删除报告为失败。",
        "In the screenshot loupe, S toggles scrolling capture instead of nudging the pointer. S, A, D and W nudge only while a selection is being adjusted.": "在截图放大镜下，S 重新用于切换滚动截图，而不再微调指针。仅在调整选区时使用 S、A、D、W 微调。",
        "Screenshot presets that had external access before this update must confirm access once more, because the stored authorization now records the configured folder and subfolder pattern rather than a dated path. The external toggle stays off until it is turned on again.": "本次更新前已开启外部访问的截图预设需要重新确认一次访问，因为存储的授权改为记录配置的文件夹和子目录模式，而不是带日期的路径。重新开启前，外部开关保持关闭。",

        // 3.18.1
        "Volume mixer uses less CPU while an app with an adjusted volume plays. Thanks to @yunusornek.": "调整过音量的应用播放声音时，混音器占用的 CPU 更少。感谢 @yunusornek。",
        "Screen Recorder exports video faster when the encoder supports faster settings.": "录屏工具会在编码器支持时使用更快的设置导出视频。",
        "Tina no longer freezes when a background task saves a preference while the main thread is busy, including when quitting with Super Key enabled. Thanks to @the1pratik.": "主线程繁忙时，后台保存偏好设置不再导致 Tina 卡死，包括启用超级键后退出应用时。感谢 @the1pratik。",
        "On macOS 14 and 15, Quit on Close quits apps again when their last window closes, including apps that keep a hidden window after it closes. Thanks to @marcfusch, @wangsub0424-del, @yahav2305, @Renginiuveidrodis and @Xander-AJ.": "在 macOS 14 和 15 上，「关闭窗口时退出」能在最后一个窗口关闭后退出应用，即使应用还保留隐藏窗口。感谢 @marcfusch、@wangsub0424-del、@yahav2305、@Renginiuveidrodis、@Xander-AJ。",
        "With the Power automation on, a Keep Awake session set to stay on until you turn it off now ends when you unplug the Mac, including after the app restarts. Thanks to @yunusornek, @sjcorp, @Xander-AJ and @Nikhil-Nagendra.": "启用电源自动化后，拔掉电源会结束无限期的保持唤醒会话，重启应用后也生效。感谢 @yunusornek、@sjcorp、@Xander-AJ、@Nikhil-Nagendra。",
        "Clicking an app in the Dock no longer moves all of its windows to the top of the App Switcher list, only the one that takes focus. Thanks to @iva-zhu and @Roconx.": "在程序坞点击应用时，应用切换器只把获得焦点的窗口移到列表顶部。感谢 @iva-zhu、@Roconx。",
        "New File now shows up in Finder on network shares and external disks, including ones connected after the app starts. Thanks to @nimakarimi97 and @tgo-dl.": "访达的「新建文件」现可用于网络共享和外置磁盘，包括启动后才连接的卷。感谢 @nimakarimi97、@tgo-dl。",
        "Cleaner opens a group with thousands of files right away instead of freezing the app. A group shows its 100 largest files first, with a row to show more, and its checkbox shows a dash when only part of the group is selected. Thanks to @SlimeNull.": "清理器打开包含数千个文件的分组时不再卡顿。每组先显示最大的 100 个文件，可按需查看更多。部分选中时，分组复选框显示短横线。感谢 @SlimeNull。",
        "When macOS refuses to turn a display back on, Tina keeps trying on the next wake or lid opening and no longer turns that display off again. Thanks to @araba-u and @Revita1ize.": "若 macOS 拒绝重新点亮显示器，Tina 会在下次唤醒或开盖时重试，且不会再关闭该显示器。感谢 @araba-u、@Revita1ize。",
        "With the Dynamic Island volume indicator on, volume keys pressed while the sound is muted continue from the level it had, as macOS does, instead of starting from zero. Thanks to @chanmuzi and @mirctn.": "开启灵动岛音量指示器后，静音时按音量键会从静音前的音量开始调节，与 macOS 一致。感谢 @chanmuzi、@mirctn。",
        "The icons in the Finder New File menu are white in Dark Mode instead of black and hard to see. Thanks to @hexwarrior6 and @mrallanklein.": "深色模式下，访达「新建文件」菜单的图标改用白色，更容易看清。感谢 @hexwarrior6、@mrallanklein。",
        "App Switcher lists the Premiere Pro project window, and Window Layout shortcuts and the green button work on it. Thanks to @Flittis and @raulpop8.": "应用切换器能列出 Premiere Pro 项目窗口，窗口布局快捷键和绿色按钮也能操作该窗口。感谢 @Flittis、@raulpop8。",
        "Dock Preview, App Switcher and Command Bar also skip the Feishu and Lark watermark overlay when the app's windows are on another desktop or in full screen. Thanks to @guoyida.": "即使飞书和 Lark 的窗口位于其他桌面或处于全屏模式，程序坞预览、应用切换器和命令栏也会忽略水印浮层。感谢 @guoyida。",
        "Screen Recorder saves 30 fps recordings at 30 fps and preserves 60 fps recordings even after long stretches with no motion.": "录屏工具会以 30 帧/秒保存按此帧率录制的视频。即使画面长时间静止，60 帧/秒的录屏仍能保留原帧率。",

        // 3.17.5
        "Closing Settings releases its content and menu bar preview caches, keeps the window's position, size and selected page, and stops permission and secure-input polling until it reopens. Thanks to @fang2401.": "关闭设置窗口时会释放其内容和菜单栏预览缓存，保留窗口位置、尺寸与当前页面，并停止权限与安全输入轮询，重新打开后恢复。感谢 @fang2401。",
        "Menu Bar Organizer restores its saved layout at startup instead of treating the first screen notification as a display change, tolerates small status-item jitter, and logs why a restore was skipped when Accessibility permission is missing. Thanks to @fang2401.": "菜单栏整理器启动时恢复已保存的布局，不再把首次屏幕通知当作显示器变更；容忍状态栏图标的轻微抖动，并在缺少辅助功能权限而跳过恢复时记录原因。感谢 @fang2401。",
        "Self-updates replace the app from a private staging directory, so Finder no longer registers a temporary copy of the New File extension and shows duplicate submenus after updating.": "自更新改为从私有暂存目录替换应用，Finder 不再注册临时副本中的「新建文件」扩展，更新后也不会出现重复的菜单项。",

        // 3.17.4
        "Menu Bar Organizer stays collapsed when other apps restart or resize the Dock without changing physical displays, tolerates minor upward status-item jitter, and automatically re-collapses after real display topology changes or system wake.": "修复其他应用重启或 Dock 尺寸变化触发屏幕参数通知以及状态栏图标轻微上移抖动导致菜单栏整理器自动展开的问题，并在真实显示器拓扑变更或系统唤醒后自动恢复折叠。",
        "Hardened Menu Bar Organizer safety and layout reliability: guarded window ID conversions against integer overflow, serialized native drag gestures with guaranteed cleanup on lock/sleep/Space changes, prevented multi-item apps like Control Center from colliding or losing offline items, added post-apply placement verification and multi-display scoping, improved slow popover tracking, and stopped async update checks from lingering in main-thread watchdog breadcrumbs.": "全面加固菜单栏整理器安全性与布局可靠性：防止窗口编号整数溢出崩溃、统一串行化原生拖拽并在锁屏/休眠/切 Space 时自动清理、修复控制中心等多图标应用串项与离线项丢失、补充应用后整体复核与双屏归属隔离、优化慢弹窗识别与回位，并避免异步更新检查残留主线程卡顿归因。",

        // 3.17.3
        "Menu Bar Organizer stays collapsed when macOS hides the menu bar in full screen or auto-hide mode instead of misreading the off-top control window as broken placement and unfolding.": "修复全屏或自动隐藏菜单栏时菜单栏整理器将上滑收起的图标误判为布局异常并自动展开的问题。",
        "Eliminated false-positive main-thread hang warnings during native menu, drag, and modal panel tracking, and removed redundant post-launch feature sync passes caused by asynchronous initial permission seeding.": "消除打开原生菜单、拖拽或模态窗口时的主线程卡顿误报，并同步初始化启动权限状态以消除启动后的重复全量功能同步。",

        // 3.17.2
        "Added local owner-only rolling diagnostic logs (~/Library/Logs/<bundle id>/) with gzip rotation, 7-day / 10 MB auto-pruning, unified performance tracing, zero-idle main-thread hitch monitoring, and Menu Bar Organizer expansion reason logging.": "新增仅当前用户可读的本地滚动诊断日志（~/Library/Logs/<bundle id>/），支持分级限频、gzip 自动压缩轮转、7 天 / 10 MB 自动清理、统一性能追踪、零空转主线程卡顿监控以及菜单栏整理器自动展开原因日志。",

        // 3.17.1
        "Clicking a card in the clipboard history bottom bar now selects it, and double-clicking pastes it into the previous app; ⌘F expands the search field and focuses it while keeping the current query. Thanks to @fang2401.": "点击剪贴板历史底部栏中的卡片即可选中，双击会将其粘贴回原应用；按 ⌘F 会展开并聚焦搜索框，同时保留当前查询内容。感谢 @fang2401。",

        // 3.17.0
        "Organize clipboard history into custom collections with custom colors and SF Symbol icons; items in collections are preserved across history limits, retention cleanup, and duplicate copies, and can be filtered across the bottom bar, list mode, and menu bar panel.": "剪贴板历史新增自定义合集收藏，支持自选颜色与 SF Symbol 图标；加入合集的条目不受历史上限、过期清理与重复复制影响，并可在底部栏、列表模式与菜单栏面板中按合集筛选。",
        "Upgraded the bottom clipboard bar with a PastePal-style collection strip, drag-to-collection archiving, content type filters, pin-to-stay-open mode, ⌘[/⌘] and ⌃Tab/⇧⌃Tab collection switching, and clearer selection highlights while searching.": "升级底部剪贴板卡片条，新增 PastePal 风格合集标签栏、拖拽卡片至合集收藏、内容类型筛选、固定常驻开关、⌘[/⌘] 与 ⌃Tab/⇧⌃Tab 合集切换，并在搜索时保持清晰选中高亮。",
        "Streamlined Clipboard settings by grouping core options, collection management, and storage controls while collapsing advanced and privacy options by default.": "精简了剪贴板设置页结构，聚焦核心设置、合集管理与存储清理，默认折叠高级与隐私选项。",
        "Formatted newly imported TOTP verification accounts as Issuer - emailPrefix, removed redundant issuer and shortcut caption rows, and added hover tooltips for truncated account names.": "新导入的 TOTP 验证码账号默认按「供应商 - 邮箱前缀」命名，移除冗余的供应商与快捷键提示行，并在名称过长省略时支持鼠标悬停查看完整名称。",
        "Reduced app bundle and DMG installer size by removing unused highlight media, optimizing release build size and stripping binaries, deduplicating icon assets, and using LZMA compression for DMG packaging.": "大幅优化安装包与应用体积：清理未使用的引导媒体资源、启用体积优化与符号剥离、复用图标素材并对 DMG 安装包改用 LZMA 压缩。",

        // 3.16.0
        "Assign per-account global paste shortcuts in TOTP Authenticator to paste the current verification code directly, and import accounts offline from local QR code image files.": "TOTP 验证器支持为单个账号设置全局粘贴快捷键直接粘贴当前验证码，并支持从本地二维码图片文件离线导入账号。",
        "Show a non-activating floating indicator HUD when switching input sources or activating apps in Auto Input Source, with caret-anchored or screen placement and configurable style, size, and duration.": "自动切换输入法新增非抢焦浮动切换指示 HUD，支持跟随输入光标或屏幕/窗口位置显示，并可自定义样式、尺寸与停留时长。",
        "Upgraded the Menu Bar Organizer layout editor with Ice-style visual layout bars for Visible, Hidden, and Always Hidden sections, live cross-section drag reordering, native-aspect icon previews, menu bar backdrop sampling, and instant hover tooltips.": "菜单栏图标整理布局编辑器升级为 Ice 风格可视化布局栏，支持常显、隐藏与始终隐藏区跨区实时拖拽重排、原生比例图标预览、菜单栏背景明暗采样与即时悬停提示。",
        "Streamlined Auto Input Source settings into a simpler layout.": "精简了自动切换输入法设置页布局，配置更清晰直观。",
        "Hosts Profiles editor now aligns its document width to the visible viewport (excluding the line-number ruler and insets) and enables word wrap by default.": "hosts 配置编辑器现在按扣除行号栏与内边距后的可见视口对齐文档宽度，并默认开启自动换行。",

        // 3.15.0
        "View the live /etc/hosts file from a permanent read-only System Hosts item in Hosts Profiles, with copy, refresh, find (⌘F), and highlighted managed-block boundaries.": "hosts 配置左侧顶部常驻只读的「系统 Hosts」项，实时展示当前已生效的 /etc/hosts 内容，支持复制、刷新、查找（⌘F）与托管区块边界高亮。",
        "Edit hosts profiles in a dedicated monospaced code editor with line numbers, syntax highlighting for IP addresses, host names, comments, and managed blocks, ⌘/ comment toggling, ⌥↑/⌥↓ line moving, optional word wrap, clickable validation errors, and a live status bar.": "新增专用 hosts 等宽代码编辑器，支持行号栏、IP/主机名/注释/托管区块语法高亮、⌘/ 切换注释、⌥↑/⌥↓ 移动行、自动换行切换、点击错误行跳转与底部状态栏。",
        "Redesigned Hosts Profiles in Settings and the menu bar panel with SwitchHosts-style toggle switches that update /etc/hosts immediately without extra Apply or Restore buttons; saving (⌘S) applies immediately when a profile is enabled and stays local when disabled.": "参考 SwitchHosts 重构设置页与菜单栏面板的 hosts 配置交互：改用右侧拨动开关，切换即生效，移除多余的应用与恢复按钮；编辑时按 ⌘S 保存，开关打开时立刻生效，关闭时仅保存到本地。",
        "After one administrator approval, Tina grants the current account a macOS ACL on /etc/hosts (keeping 0644 root:wheel) so subsequent switches and saves apply without repeated password prompts.": "首次管理员授权后通过 macOS ACL 为当前用户授予 /etc/hosts 写入权限（同时保持 0644 root:wheel），后续开关切换与保存直接生效，无需重复输入密码。",

        // 3.14.0
        "Persist your Menu Bar Organizer layout across restarts and toggles with a drag-and-drop Visible, Hidden, and Always Hidden editor in Settings.": "菜单栏图标整理支持在设置中通过拖拽可视化编辑常显、隐藏与始终隐藏区，并持久化保存布局配置，关闭再开启或重启后自动恢复。",
        "Customize the Menu Bar Organizer toggle icon with arrow, ellipsis, dot, or any SF Symbol.": "菜单栏图标整理的折叠开关图标支持自定义为箭头、省略号、圆点或任意 SF Symbol。",
        "Brightened the Apple menu logo presets and switched its Settings row icon to the Apple logo.": "优化了 Apple 菜单标志内置样式的配色亮度，并将设置项图标更换为 Apple 标志。",
        "Clicking Show Tina’s icon no longer rebuilds an already-visible status item or breaks Menu Bar Organizer layout validation.": "点击「显示 Tina 图标」不再无条件重建已可见的状态栏图标，避免破坏菜单栏图标整理的分隔线布局。",

        // 3.13.0
        "Search the Features page by name or description and open matching settings.": "在「功能」页面按名称或说明搜索，并打开匹配的设置。",
        "Finder’s New File toolbar button opens a folder chooser so you can confirm where the document goes.": "点击 Finder 工具栏中的「新建文件」会打开文件夹选择器，供你确认文档的保存位置。",
        "Restore a removed New File toolbar button from Finder settings, with guided steps when Finder needs you to finish the placement.": "在 Finder 功能设置中恢复已移除的「新建文件」工具栏按钮。如果需要在 Finder 中手动放置按钮，Tina 会显示操作步骤。",

        // 3.18.0
        "Clicking a reading in the combined menu bar item opens the panel again, so the panel stays within reach when the app icon is hidden. To open a reading's details instead, turn on “Click a metric to open its details” in Monitor settings. Thanks to @Memphizzz, @Valexander7 and @meng-zui.": "点击菜单栏组合项目中的读数会再次打开面板，即使隐藏了应用图标也能使用面板。若要打开对应详情，请在监控设置中启用“点击指标以打开详情”。感谢 @Memphizzz、@Valexander7、@meng-zui。",
        "With “Hide content in full screen” on, Dynamic Island no longer hides in the middle of a file drag, so the place to drop the file stays put. App Switcher also keeps Command-Tab while you drag. Thanks to @Valexander7 and @yusrmuttaqien.": "启用“全屏时隐藏内容”后，拖动文件时灵动岛会保持可见，投放位置也会保持稳定。拖动时仍可用 Command-Tab 切换应用。感谢 @Valexander7、@yusrmuttaqien。",
        "On macOS 27, Dynamic Island opens again by click, swipe or hover when a menu bar item sits at the edge of the notch or behind it. This also holds with “Show outline”, a wider “Notch fit” or “Hide gap below notch” turned on. Thanks to @signingoff-dubey and @Acfufu.": "在 macOS 27 上，即使菜单栏项目位于刘海边缘或后方，仍可点击、轻扫或悬停来打开灵动岛。启用轮廓、加宽刘海贴合范围或隐藏刘海下方间隙时也适用。感谢 @signingoff-dubey、@Acfufu。",
        "The menu bar panel closes when you click outside it while the Quick toggles tab is open. Thanks to @signingoff-dubey.": "打开快捷开关标签页时，点击菜单栏面板外部即可关闭面板。感谢 @signingoff-dubey。",
        "On macOS 27, Dynamic Island in the Notch shape closes with its animation again when it has no activity to show, instead of snapping shut. Thanks to @baniatoren, @Valexander7 and @suhrudsh.": "在 macOS 27 上，刘海形灵动岛在没有活动时会恢复关闭动画。感谢 @baniatoren、@Valexander7、@suhrudsh。",
        "With Focus follows mouse on, a window you close while the pointer is over it stays closed. Thanks to @Okungurov.": "启用焦点跟随鼠标时，即使指针还在窗口上，关闭的窗口也会保持关闭。感谢 @Okungurov。",
        "Opening the menu bar panel over a full-screen app no longer switches to a desktop. Settings opens on the Space you are looking at, including over a full-screen app, and its dropdowns open there too. Thanks to @jng011.": "在全屏应用上打开菜单栏面板时会留在当前空间。设置窗口及其中的下拉菜单也会在当前空间打开。感谢 @jng011。",
        "Pushing a dragged file against the top of the screen makes macOS open Mission Control, which hid Dynamic Island and its Shelf from under the file. The island now stays while you hold a file over it, and hides once the file is dropped or moved away.": "将拖动中的文件推到屏幕顶部触发调度中心时，灵动岛及其暂存架会继续显示，直到放下或移开文件。",
        "A resting Dynamic Island stays in view and keeps its sides when menu bar items sit under it. It steps aside only for the item under the pointer and opens on hover everywhere else. Thanks to @ABHutton and @dusts916.": "菜单栏项目位于静止的灵动岛下方时，灵动岛会保持可见及两侧形状，仅为指针下方的项目让出空间，其他位置仍可悬停打开。感谢 @ABHutton、@dusts916。",
        "The keyboard and mouse buttons keep working in every app while Tina is busy, such as right after the display wakes. Thanks to @GeezusChrotch and @nxbeeeel.": "Tina 忙碌时，例如显示器刚唤醒后，所有应用中的键盘和鼠标按键仍可正常工作。感谢 @GeezusChrotch、@nxbeeeel。",
        "Swipe sideways with two fingers across the top of the open Dynamic Island to change pages. The same gesture works on the page itself outside the music player, where swipes still change tracks. Thanks to @itsonlyjames and @ilim-cell.": "在展开的灵动岛顶部用两指横滑即可切换页面。页面内也支持此手势，音乐播放器内的横滑仍用于切歌。感谢 @itsonlyjames 和 @ilim-cell。",
        "With Click to open, turn on Close when the pointer leaves to close Dynamic Island after your chosen delay. Thanks to @daifuku700 and @suhrudsh.": "使用「点击打开」时，可开启「指针离开时关闭」，让灵动岛按所选延迟自动关闭。感谢 @daifuku700 和 @suhrudsh。",
        "Give the closed Dynamic Island a glass background and adjust its transparency and frost. The glass darkens on hover, and Reduce Transparency keeps the background solid. Thanks to @In-Vitr0.": "收起的灵动岛可使用玻璃背景，并调整透明度和磨砂程度。指针悬停时玻璃会变暗，启用「降低透明度」时背景保持不透明。感谢 @In-Vitr0。",
        "Turn on Show levels at the bottom to see volume, brightness and keyboard light readings below the open Dynamic Island page. The reading stays in the top row when there is too little room or you are choosing a file drop destination. Thanks to @elchuckobar.": "开启「在底部显示读数」后，展开的灵动岛会在页面下方显示音量、亮度和键盘背光读数。空间不足或选择文件拖放目标时，读数仍显示在顶栏。感谢 @elchuckobar。",
        "Port Manager lists local UDP ports without a connected peer alongside listening TCP ports. Thanks to @bebricoOOOOOOf.": "端口管理器除了监听中的 TCP 端口，也会列出没有连接到对端的本机 UDP 端口。感谢 @bebricoOOOOOOf。",
        "Copy an image file in Finder, then open it in the Screenshot Editor from clipboard history. Thanks to @samanyudas.": "在 Finder 中复制图像文件后，可从剪贴板历史用截图编辑器打开它。感谢 @samanyudas。",
        "Join Zoom, Teams and Google Meet calls from the Dynamic Island calendar. An optional Join button stays available during the meeting. Thanks to @samueljim.": "可从灵动岛日历加入 Zoom、Teams 和 Google Meet 会议。可选择在会议进行期间保留「加入」按钮。感谢 @samueljim。",
        "Copy text from screen now has separate shortcuts for copying text and reading QR codes. Select an area to copy its text or QR contents. If the QR code contains a web link, you can open it from the confirmation. Thanks to @vabhinavrao.": "屏幕取词和扫描二维码现在各有独立快捷键。选择一块屏幕区域即可复制文字或二维码内容。若二维码包含网页链接，可从确认提示直接打开。感谢 @vabhinavrao。",
        "Add a description to a clipboard history item from its menu. You can find the item by its description in clipboard history or the Command Bar, even after you copy it again. Thanks to @victorioustr.": "可从剪贴板历史条目的菜单添加说明。再次复制该条目后，仍可在剪贴板历史或命令栏按说明搜索。感谢 @victorioustr。",
        "Record Mac audio, microphone input or both without recording the screen. If you quit during recording or the save folder is unavailable, you can recover the recording in Screen Recorder settings. Thanks to @fakepooh.": "可单独录制 Mac 系统音频、麦克风输入或两者，无需录制屏幕。如果录制期间退出或无法访问保存文件夹，可在屏幕录制设置中恢复录音。感谢 @fakepooh。",
        "Window Layout shortcuts skip checking running apps when there are no saved placements. Saved placements stay tied to their original window even when macOS cannot report the process start time. Thanks to @iva-zhu.": "没有已保存的窗口位置时，窗口布局快捷键会跳过对运行中 App 的检查。即使 macOS 无法提供进程启动时间，保存的位置也仍与原窗口关联。感谢 @iva-zhu。",
        "Keep Awake stays off if macOS refuses to keep the Mac or its display awake. A failed request also releases any partial sleep protection. Thanks to @D4NH.": "如果 macOS 拒绝阻止 Mac 或显示器进入睡眠，「保持唤醒」会维持关闭。请求失败时也会解除已部分启用的睡眠保护。感谢 @D4NH。",
        "The menu bar stays responsive while Tina checks calendar access at launch or after returning from System Settings. Thanks to @shaswat28.": "Tina 在启动时或从「系统设置」返回后检查日历访问权限，菜单栏仍可正常响应。感谢 @shaswat28。",
        "Clicking a Dynamic Island notification brings its hidden system banner back on screen so macOS can open the conversation. If the banner has expired or changed, Tina opens the source app when available. Thanks to @IORosuOI for diagnosing the offscreen banner.": "点击灵动岛通知时，隐藏的系统横幅会重新显示，以便 macOS 打开对应会话。如果横幅已过期或已变更，Tina 会尝试打开来源 App。感谢 @IORosuOI 定位横幅移出屏幕的问题。",
        "When Open on hover is off, notification banners in Dynamic Island expire even if the pointer rests on them. With it on, hovering opens the full message. Thanks to @iva-zhu and @itzmail.": "关闭「悬停时打开」后，即使指针停在灵动岛通知横幅上，横幅也会按时消失。启用该选项时，悬停会展开完整消息。感谢 @iva-zhu 和 @itzmail。",
        "New Track previews stay centered around the camera when a title or artist name is long. Text that does not fit scrolls within the preview, or ends in an ellipsis when Reduce Motion is on. Thanks to @akshithambekar and @YuvanMichaelVivenzi.": "歌曲名或艺人名较长时，新歌曲预览仍会以摄像头为中心。放不下的文字会在预览中滚动，开启「减弱动态效果」后则以省略号结尾。感谢 @akshithambekar 和 @YuvanMichaelVivenzi。",
        "Clicking or dragging a Dynamic Island slider now applies the final value once, including for playback and volume. Thanks to @benjaminbourlet.": "点击或拖动灵动岛滑块时，最终值只会应用一次，播放进度和音量也一样。感谢 @benjaminbourlet。",
        "Agent activity picks up a known Codex conversation when it resumes after days of inactivity. Thanks to @pravindurgani.": "暂停数天后恢复已知的 Codex 会话时，智能体活动会重新跟踪它。感谢 @pravindurgani。",
        "Disk Image Installer prompts accept clicks and keyboard input while another app is in full screen. Thanks to @erdmee.": "其他 App 在全屏时，磁盘映像安装器的提示也能接收点击和键盘输入。感谢 @erdmee。",
        "Extra Brightness hides its overlay while the macOS screenshot picker is open so you can select the window underneath. The boost returns as soon as selection ends, including when screen recording starts. Thanks to @morhaf-ko.": "打开 macOS 截图选择器时，额外亮度会隐藏叠层，让你选中下方的窗口。选取结束后会立即恢复额外亮度，开始录屏时也是如此。感谢 @morhaf-ko。",
        "Dragging a playing app’s volume through 100% in the mixer keeps its audio playing. An explicit reset at 100% restores direct playback when the app uses the default output. Thanks to @Mahmutakin99.": "在混音器中把正在播放的 App 音量拖过 100% 时，声音会继续播放。若 App 使用默认输出，主动重置为 100% 会恢复直接播放。感谢 @Mahmutakin99。",
        "The window switcher skips the watermark overlay in Feishu and Lark while keeping their other windows available. Thanks to @iva-zhu.": "窗口切换器会跳过飞书和 Lark 的水印叠层，其他窗口仍可切换。感谢 @iva-zhu。",
        "Scroll while dragging to select text in Scratchpad, both in its floating window and in Dynamic Island. Thanks to @Bald-M.": "便笺支持边拖动选中文字边滚动，浮动窗口和灵动岛内都可使用。感谢 @Bald-M。",
        "Switching media tools clears incompatible files. Each workspace keeps its own selection and trim range, and Run Again uses the files shown there. Thanks to @xandev641.": "切换媒体工具时会清除不兼容的文件。各工作区独立保留选中项和裁剪范围，「重新运行」会使用当前显示的文件。感谢 @xandev641。",
        "A resting Dynamic Island lets menu bar items receive their clicks and drags, including on displays that show a copy of the island. Thanks to @qfmmx.": "灵动岛收起闲置时，菜单栏图标可正常接收点击和拖动。显示灵动岛副本的显示器同样适用。感谢 @qfmmx。",

        // 3.12.0
        "Open hidden icons from the Menu Bar Organizer in a floating bar below the menu bar.": "在菜单栏下方的浮层中打开「菜单栏图标整理」里的隐藏图标。",
        "Turn on Floating bar in Settings → General → Menu Bar and grant Accessibility and Screen Recording. Use the organizer’s arrow or shortcut to show hidden icons below the menu bar. Click an icon to open its original menu or action. Tina returns the icon to the hidden section after the menu closes.": "在「设置 → 通用 → 菜单栏」开启「隐藏图标浮层」，并授予辅助功能和屏幕录制权限。点击整理器的箭头或使用快捷键，在菜单栏下方显示隐藏图标。点击图标可打开原生菜单或触发原有操作。菜单关闭后，Tina 会将图标放回隐藏区。",
        "The Menu Bar Organizer positions the floating bar around a pinned Dynamic Island. If Tina lacks permission or cannot confirm the display or a safe position, it opens the hidden section in the system menu bar.": "菜单栏图标整理会让浮层避开已固定的灵动岛。如果缺少权限，或无法确认图标所在的显示器或安全位置，Tina 会改用系统菜单栏展开隐藏区。",
        "Closing Tina during a temporary menu bar item move gives the organizer time to restore the item and releases any drag still in progress before quitting.": "如果在菜单栏图标临时移位期间关闭 Tina，整理器会在退出前尝试将图标放回原位，并结束尚未完成的拖动。",

        // 3.11.0
        "Group status icons in the menu bar and choose a new look for the Apple menu logo.": "将菜单栏图标分组，并为 Apple 菜单标志选择新的样式。",
        "Install Menu Bar Organizer from Settings → Features, then turn it on in General → Menu Bar. Hold Command and drag icons into visible, hidden, or always-hidden sections. Use the chevron or a custom shortcut to toggle the hidden section. The organizer is available on macOS 14 through 26.": "在「设置 → 功能」安装「菜单栏图标整理」，再到「通用 → 菜单栏」启用。按住 Command 拖动图标，将它们放到可见、隐藏或始终隐藏区。点击箭头或使用自定义快捷键切换隐藏区。适用于 macOS 14 至 26。",
        "Choose an Apple menu logo style in Settings → General → Menu Bar. Pick classic rainbow, chrome, silver glass, blue glass, the frontmost app icon, a battery indicator, or a custom color, emoji, or image. GIFs use the first frame. Choosing System restores the standard logo.": "在「设置 → 通用 → 菜单栏」选择 Apple 菜单标志样式。可选经典彩虹、镀铬金属、银色玻璃、蓝色玻璃、当前 App 图标、电量指示器、自定义颜色、Emoji 或图像。GIF 使用首帧。选择「系统」即可恢复原来的标志。",
        "Reopening Tina when its menu bar icon is missing reveals collapsed organizer sections before trying to restore the icon.": "Tina 的菜单栏图标不可见时，重新打开 Tina 会先展开整理器的折叠区，再尝试恢复图标。",
        "The menu bar organizer expands its sections when divider placement can no longer be verified or Tina’s controls would become inaccessible.": "无法确认分隔线位置，或 Tina 的菜单栏控件可能无法操作时，整理器会展开各区。",

        // 3.10.0
        "Create documents in Finder, drag files out of the Command Bar, or open its emoji grid with a shortcut. The volume mixer can control apps such as the iOS Simulator. This update also improves the window switcher, menu bar readings, app removal and controls for displays and fans.": "在 Finder 中创建文件，从命令栏拖出文件，或用快捷键打开表情网格。音量混音器可控制 iOS 模拟器等 App。本次更新也改进了窗口切换器、菜单栏读数、App 卸载、显示器和风扇控制。",
        "Create files from Finder’s New File menu using text, Office and iWork templates or your own files. Enable the Finder extension in System Settings. Thanks to @hexwarrior6 and @buylife.": "在 Finder 的“新建文件”菜单中，可使用文本、Office、iWork 模板或自己的文件来创建文件。请在系统设置中启用 Finder 扩展。感谢 @hexwarrior6 和 @buylife。",
        "Drag a file from Command Bar search results into Finder to copy it with its original name, or into another app to attach it. Thanks to @Yeogibeom and @tevin-cole.": "将命令栏搜索结果中的文件拖入 Finder，可按原文件名复制。拖入其他 App 即可添加为附件。感谢 @Yeogibeom 和 @tevin-cole。",
        "Open the Command Bar emoji grid with its own shortcut, navigate with the arrow keys and choose from three tile sizes. Taking over the system picker’s shortcut requires confirmation. Thanks to @iva-zhu.": "用独立快捷键打开命令栏的表情网格，使用方向键浏览，并可选择三种格子大小。接管系统表情面板的快捷键前需要确认。感谢 @iva-zhu。",
        "Press Shift while dragging to open the Shelf beside the pointer. Turn this on in Shelf settings. Thanks to @cvrpierre.": "拖动时按 Shift，可在指针旁打开暂存架。请在暂存架设置中开启此功能。感谢 @cvrpierre。",
        "Give an external monitor a name in Energy → Displays and use it to identify the monitor in brightness controls. This option is available for monitors the Mac can uniquely identify. Thanks to @Anest2009 and @asdafasgaed.": "在「能源 → 显示器」中为外接显示器命名，亮度控制会显示这个名称。此选项适用于 Mac 能够唯一识别的显示器。感谢 @Anest2009 和 @asdafasgaed。",
        "Click between two points on a fan curve to add a point, then drag it to adjust the temperature and speed. Thanks to @emreertunc.": "点击风扇曲线上的两点之间可插入一个新点，再拖动以调整温度和转速。感谢 @emreertunc。",
        "Choose Install all during setup to select every feature your Mac supports. You can change individual selections before continuing. Thanks to @xandev641.": "在初次设置中选择“安装全部”，即可选中这台 Mac 支持的所有功能。继续前仍可调整各项选择。感谢 @xandev641。",
        "The volume mixer groups audio processes without a regular app owner under Other / System audio. You can mute them, change their volume or route them to another output. Thanks to @KushagraIndurkhya and @btopn.": "音量混音器会将不属于普通 App 的音频进程归入“其他／系统音频”。可将其静音、调节音量或切换输出。感谢 @KushagraIndurkhya 和 @btopn。",
        "Click a reading in a combined menu bar item to see its details. Click another reading to switch, or the same one again to close it. Thanks to @wiggly-sheets.": "点击合并菜单栏项中的某个读数可打开详情。点击另一项可切换详情，再次点击同一项可关闭。感谢 @wiggly-sheets。",
        "The Uninstaller app picker shows how much disk space each app uses. Hover over a row for the last-opened date, or sort by name, size or last use. Thanks to @anthonyonazure.": "卸载器的 App 选择列表会显示各 App 的磁盘占用。将指针悬停在一行上可查看上次打开日期，也可按名称、大小或上次使用时间排序。感谢 @anthonyonazure。",
        "Window previews reuse decoded thumbnails, limit retained memory and release images under memory pressure. Thanks to @iva-zhu.": "窗口预览会复用已解码的缩略图，限制缓存占用，并在内存紧张时释放图像。感谢 @iva-zhu。",
        "The window switcher keeps its search field inside the panel and readable on light backgrounds. In the icon-row layout, the field follows the selected preview. Thanks to @iva-zhu and @musaAmir.": "窗口切换器的搜索框保持在面板内，浅色背景下也清晰可读。使用图标行布局时，搜索框会随所选预览移动。感谢 @iva-zhu 和 @musaAmir。",
        "Brightness keys keep working on a monitor the system controls after the Mac wakes. If the system does not answer for the monitor right when the screen comes back, Tina now asks again a few times instead of settling for the monitor's own control, which some monitors lock, for example while showing HDR. Thanks to @Narangor.": "Mac 唤醒后，亮度键可继续调节由系统控制的显示器。若显示器刚恢复时系统未响应，Tina 会重试几次，避免直接改用某些显示器在 HDR 等状态下会锁定的自带控制。感谢 @Narangor。",
        "Copy remains available on screenshot previews. Copying again after Save and Copy reuses the saved file when it still matches the capture. Automatic copying skips duplicate work and respects a newer clipboard item. Thanks to @kieled.": "截图预览仍可使用“复制”。“保存并复制”后再次复制时，如已保存的文件仍与截图一致，就会复用该文件。自动复制会避免重复操作，并保留较新的剪贴板内容。感谢 @kieled。",
        "Shelf drag, sharing and file actions resolve slow or renamed files in the background. A delayed action follows the clicked item and expires when its panel closes. Thanks to @iva-zhu.": "暂存架在后台解析拖放、分享和文件操作中响应缓慢或已改名的文件。延迟执行的操作会针对原来点击的项目，并在面板关闭时失效。感谢 @iva-zhu。",
        "Mouse Navigation and Quit Protection can resume after macOS disables an input filter and the session becomes available again. Thanks to @iva-zhu.": "macOS 停用输入过滤器后，鼠标导航和退出保护可在会话恢复可用时重新运行。感谢 @iva-zhu。",
        "Uninstalling or clearing permissions on a fresh install no longer fails over a fan helper that was never registered. Removal still waits if automatic fan control needs to be confirmed. Thanks to @reivorien.": "初次安装后，卸载或清除权限不会再因风扇辅助程序从未注册而失败。若需要确认风扇已恢复自动控制，卸载仍会等待。感谢 @reivorien。",
        "Thanks to @Anest2009, @anthonyonazure, @asdafasgaed, @btopn, @buylife, @cvrpierre, @emreertunc, @hexwarrior6, @iva-zhu, @kieled, @KushagraIndurkhya, @musaAmir, @Narangor, @reivorien, @tevin-cole, @wiggly-sheets, @xandev641 and @Yeogibeom.": "感谢 @Anest2009、@anthonyonazure、@asdafasgaed、@btopn、@buylife、@cvrpierre、@emreertunc、@hexwarrior6、@iva-zhu、@kieled、@KushagraIndurkhya、@musaAmir、@Narangor、@reivorien、@tevin-cole、@wiggly-sheets、@xandev641 和 @Yeogibeom。",

        // 3.9.0
        "Save named window groups in Switcher settings and raise matching windows in the order you choose. Remove unavailable members from a group. Group data stays on this Mac.": "可在切换器设置中保存命名的窗口组，并按指定顺序将匹配的窗口置于前台。可以从窗口组中移除不可用的成员。窗口组数据仅保存在这台 Mac 上。",
        "Typing Sounds plays optional keyboard and click sounds. Choose a bundled or imported sound pack, select an output device, adjust volume, and exclude individual apps.": "打字音效可选择播放键盘声和鼠标点击声。可以使用内置音效包或导入自己的音效包、选择输出设备、调节音量，并排除指定 App。",
        "Live captions offer optional on-device translation on macOS 15 and later for supported language pairs. The caption bar shows the original text while translation is pending or unavailable. Saved sessions and exports still use the original transcript.": "在 macOS 15 及更高版本上，实时字幕可为受支持的语言组合启用设备端翻译。等待翻译或无法翻译时，字幕条会显示原文。保存的会话和导出文件仍使用原始转录文本。",
        "Prepare meeting notes from a saved caption session by exporting a local Markdown transcript. Tina shows a prompt with the file path and copies it when the clipboard is available. You decide whether to share the transcript.": "可以将已保存的字幕会话导出为本地 Markdown 转录文件，用来准备会议纪要。Tina 会显示包含文件路径的提示词，并在剪贴板可用时复制提示词。是否共享转录文件由你决定。",
        "Caption session exports use distinct locations for separate sessions, even when their display names match.": "各字幕会话会导出到独立的位置，即使显示名称相同也不会共用位置。",
        "When autosave is enabled, stopping Live Captions saves recognized lines in order, including final results that were still waiting to appear. Repeated phrases stay in the transcript.": "启用自动保存后，停止实时字幕时，已识别的内容会按顺序保存，包括尚未显示的最终结果。实际重复说出的内容也会保留在转录文本中。",
        "Caption history keeps files with invalid timing and skips them in the session list. You can retry failed saves, and exporting again preserves existing files and your edits.": "字幕历史会保留时间信息无效的文件，但不会在会话列表中显示它们。保存失败时可以重试，再次导出也会保留已有文件及其中的修改。",

        // 3.8.1-beta.1
        "Shortcut recording leaves keys that were already held with their original handlers, so mapped keys can release normally.": "录制快捷键时，已按住的按键仍由原来的处理逻辑接收，映射键因此可以正常释放。",
        "Launch Items can change future login behavior on macOS installations that provide stock system agents through Apple Cryptex links.": "即使 macOS 通过 Apple Cryptex 链接提供系统自带的启动代理，也可以在启动项中更改自己的代理在以后登录时的状态。",
        "The compact output picker now shows the same device-switch errors as the full mixer.": "精简输出选择器现在会显示与完整混音器相同的设备切换错误。",

        // 3.8.0
        "Cleaner now finds older Xcode archives for manual review, includes a read-only System Data breakdown, and shows what each cleanup moved, freed, or left behind.": "清理工具现在会找出较旧的 Xcode 归档供手动检查，提供只读的系统数据明细，并显示每次清理移动了哪些内容、释放了多少空间、留下了哪些项目。",
        "Quick toggles add Dock auto-hide and locking, menu bar auto-hide, and Stage Manager.": "快捷开关新增 Dock 自动隐藏、Dock 锁定、菜单栏自动隐藏和台前调度。",
        "The menu bar can show Wi-Fi status and output volume. Click the volume reading to open output controls even when the mixer section is hidden.": "菜单栏可显示 Wi-Fi 状态和输出音量。即使隐藏了混音器区，也可点击音量读数打开输出控制。",
        "Launch Items lists launch agents and lets you manage your own agents for the current session or future logins. System items stay read-only.": "启动项会列出启动代理，可管理自己的代理在本次会话或以后登录时的状态。系统项保持只读。",
        "macOS Settings Snapshot saves selected Dock, Finder, keyboard, and screenshot settings. Undo restores only the settings the last apply changed.": "macOS 设置快照可保存部分 Dock、访达、键盘和截图设置。撤销只恢复上次应用时实际改动的设置。",
        "Usage Statistics keeps daily screen time, app usage, and input counts on this Mac without storing what you type.": "使用统计会把每日亮屏时长、App 使用时长和输入次数保存在本机，不记录键入内容。",
        "Input Remapping maps one key or shortcut to another and supports single keys without modifiers.": "输入重映射可将按键或快捷键映射为另一个按键或快捷键，支持不带修饰键的单键。",
        "App Repair helps explain why an installed app will not open and offers a repair only after its signature and system security checks pass.": "App 修复可帮助了解已安装的 App 无法打开的原因，仅在签名和系统安全检查均通过后提供修复。",
        "Automation rules turn one supported feature on or off on a schedule, when power or displays connect or disconnect, or when an app launches.": "自动化规则可在指定时间，或在电源、显示器状态变化或 App 启动时，开启或关闭一项受支持的功能。",
        "Keyboard Shortcuts shows shortcuts that could not be registered and lets you retry them from one page.": "键盘快捷键页面会显示注册失败的快捷键，并可在同一页面重试。",

        // 3.7.4
        "The window switcher keeps the window you focused before the shortcut: it resolves a newly focused window before individual switching, honors focus outside its inventory, and keeps the focused source while switching app groups or while unrelated windows are discovered. Shortcuts stay live during an inventory refresh, and the all-window selection refreshes after a window is created.": "窗口切换器会保留按下快捷键前聚焦的窗口：在逐窗口切换前先解析新聚焦的窗口，接受不在清单内的焦点，并在切换 App 组或发现其他无关窗口时保留聚焦来源。清单刷新期间快捷键保持可用，创建窗口后全窗口选择会随之刷新。",
        "Microphone mute reports muted only after each adjustable input reads zero gain. Monitor speakers show mute only when the monitor confirms it, and mute controls are offered only on connections that can safely restore sound. The volume feedback sound stays on the output that was playing when the slider moved.": "麦克风静音只有在每个可调输入都读到零增益后才会报告已静音。显示器扬声器只有在显示器确认静音时才显示静音，并且只在能安全恢复声音的连接上提供静音控制。音量反馈音仍从滑块移动时正在播放的输出发出。",
        "Fan Control tracks hardware recovery that is still pending, shows why a safety stop happened, and keeps Apply disabled until system control is confirmed. A saved curve resumes only after a verified local stop, and the helper reserves its removal before unregistering so a new Apply cannot slip in.": "风扇控制会跟踪尚未完成的硬件恢复，说明安全停止的原因，并在确认系统控制之前保持「应用」不可用。只有在本地停止得到验证后才会恢复已保存的曲线，辅助程序在注销前先预留移除，因此新的「应用」请求无法插入。",
        "Command Bar unit conversions keep compact compound results, carry a rounded quantity into the larger unit, and accept the uppercase conversion connector.": "命令栏单位换算会保留紧凑的复合结果，把四舍五入后的数量带入更大单位，并接受大写的换算连接词。",
        "Screenshots keep Undo available while a caption is being edited, so a mistyped caption can be undone without closing the editor.": "编辑说明文字时截图仍可使用撤销，输错的说明可以直接撤销而不必关闭编辑器。",
        "Cleaner rechecks a login item before removal and leaves its plist in place when the executable cannot be confirmed gone or when moving it would require an administrator password.": "清理工具会在移除前再次检查登录项；如果无法确认可执行文件已不存在，或移动它需要管理员密码，就保留该 plist。",
        "Dynamic Island checks the space beside it again when a menu bar measurement is incomplete, instead of trusting a partial reading.": "菜单栏测量不完整时，Dynamic Island 会重新检查其旁边的可用空间，而不是采信部分读数。",
        "AI Agents includes GPT-6.2 usage in API cost estimates, prices specialized models correctly, and reads split Cursor responses from their response metadata so trend costs are qualified.": "AI Agents 在 API 费用估算中包含 GPT-6.2 的用量，正确计算专用模型的单价，并从响应元数据读取被拆分的 Cursor 响应，使趋势中的费用带有相应限定。",

        // 3.7.3
        "Microphone mute keeps its listeners across normal input changes, registers them again after the audio service restarts, and holds a requested mute on a device until that device comes back.": "静音麦克风会在正常的输入设备变化后保留监听，在音频服务重启后重新注册，并在设备重新出现前保持对该设备的静音请求。",
        "The window switcher waits until an interrupted session can be dismissed before it filters keys and clicks again after macOS pauses its input tap. Suspending the feature or installing a newer switcher supersedes a stale restart.": "窗口切换器在 macOS 暂停其输入监听后会等待被中断的会话可以关闭，然后再恢复过滤按键和点击。暂停该功能或安装更新的切换器会取代已经过时的重启。",
        "Volume keys on USB outputs without a compatible main volume control are handed to macOS when a reliable step or confirmation is not available, including fine repeats. Dynamic Island reports the level that same output confirmed.": "对于没有兼容主音量控制的 USB 输出，当无法获得可靠的步进或确认时（包括精细重复），音量键会交还给 macOS 处理。Dynamic Island 会报告同一输出确认的音量。",

        // 3.7.2
        "Built-in updates install again. Releases are self-signed, but the installer required an Apple-anchored Developer ID signature that no release could carry, so every attempt stopped at fail-dmg-verify. The disk image is now signed by the same certificate as the app, and the installer pins that certificate instead of a team ID. Releases up to 3.7.1 still need one manual install.": "内置更新恢复可用。发布包使用自签名，但安装器原本要求带 Apple 根信任的 Developer ID 签名，而任何发布包都无法具备，因此每次尝试都停在 fail-dmg-verify。现在磁盘映像与应用使用同一张证书签名，安装器固定该证书而不是团队 ID。3.7.1 及更早的版本仍需手动安装一次。",
        "The fan-control helper's XPC peer requirement pins the signing certificate of the running app instead of a Developer ID team, matching how releases are actually signed.": "风扇控制辅助程序的 XPC 对端要求改为固定正在运行的应用的签名证书，而不是 Developer ID 团队，与实际发布签名方式一致。",

        // 3.7.1
        "Dynamic Island AI Agents count Cursor token usage from a dated response with usage counts in a local transcript. Cursor plan credits are still not read from the network.": "Dynamic Island 的 AI Agents 会从本地记录中带日期和使用量统计的响应里统计 Cursor token 用量。Cursor 套餐额度仍不会从网络读取。",
        "Cleaner keeps preferences, support files and caches it can match to audio plugins installed in the standard plugin folders, and checks again before moving a selected item to the Trash.": "清理工具会保留能对应到标准插件目录中已安装音频插件的偏好设置、支持文件和缓存，并在将所选项目移到废纸篓前再次检查。",

        // 3.7.0 Added
        "Window pinning: keep any window visible above other apps as a live, resizable mirror. Pinned windows follow their source, pause while minimized, on another Space or fully covered, and hand control back to the real window on click or hover. The feature is installed from the Hub, uses Screen Recording and Accessibility, and its settings join Settings backup.": "窗口固定：将任意窗口作为可调整大小的实时镜像，始终保持在其他 App 之上。固定的窗口会跟随源窗口，在源窗口最小化、位于其他空间或被完全遮挡时暂停，并在点击或悬停时把控制权交还真实窗口。该功能从功能中心安装，需要屏幕录制和辅助功能权限，其设置会纳入设置备份。",
        "Live captions: turn the sound your Mac is playing into on-screen captions with on-device Speech recognition, a draggable click-through caption bar, a menu bar indicator and a global shortcut. Sessions are saved locally and can be exported as SRT, Markdown or plain text, copied, or removed, and captions stop cleanly when a screen recording starts because the two cannot share the system audio tap.": "实时字幕：用设备端语音识别把 Mac 正在播放的声音变成屏幕字幕，并提供可拖动、可点击穿透的字幕条、菜单栏指示器和全局快捷键。会话保存在本地，可导出为 SRT、Markdown 或纯文本，也可复制或删除；由于两者无法共用系统音频捕获，屏幕录制开始时字幕会干净地停止。",
        "Quick toggles can restart the Dock, the Finder, the menu bar or the third-party input method in use. Each row confirms first, explains what disappears for a moment, and reports whether the component came back. The input method row stays disabled with a reason when no third-party input method is running, and every action follows the Kill Process protection rules with no new permission or helper.": "快捷开关可以重启 Dock、访达、菜单栏或正在使用的第三方输入法。每一行都会先确认，说明会短暂消失的是什么，并报告该组件是否恢复。没有第三方输入法运行时，输入法一行会保持禁用并说明原因；所有操作都遵循强制退出进程的保护规则，且不需要新的权限或辅助程序。",
        "Dynamic Island AI Agents now follow Cursor's live turns, project names and completion notices by reading its local agent transcripts, with no network requests and no plan credits read.": "Dynamic Island 的 AI Agents 现在通过读取 Cursor 本地的 Agent 记录，跟随其实时会话轮次、项目名称和完成通知，不发起网络请求，也不读取套餐额度。",

        // 3.7.0 Changed
        "Tina no longer builds services for features that are turned off when it launches, so startup does less work without changing what is available. Display recovery for screens a previous run left off still runs before the rest of launch.": "Tina 启动时不再为已关闭的功能构建服务，因此启动工作量更少，而可用功能不变。针对上次运行未恢复的显示器的显示恢复仍会在启动的其余步骤之前执行。",
        "Window gestures and edge snapping share one pointer tap, so a drag that needs both keeps an in-progress gesture and cancels a pending snap correctly when the drag is handed to macOS.": "窗口手势与边缘吸附共用同一个指针监听，因此同时需要两者的拖动会保留进行中的手势，并在拖动交还给 macOS 时正确取消待处理的吸附。",
        "Microphone mute can follow an unmute made from a call app when the opt-in option in Settings → Quick panel is turned on. Mute enforcement stays the default.": "开启“设置 → 快捷面板”中的可选选项后，静音麦克风可以跟随通话 App 中执行的取消静音。默认仍是强制执行静音。",

        // 3.7.0 Fixed
        "Update checks ask the repository the app is built from, so they no longer fail against a renamed repository. A response GitHub rejects now reports its HTTP status instead of a placeholder.": "更新检查会询问应用构建时所用的仓库，因此在仓库改名后不再失败。GitHub 拒绝的响应现在会报告其 HTTP 状态，而不是占位内容。",
        "The post-update What's New window reads the changelog bundled with the app again, so it lists the changes made in every version between the previous install and the current one.": "更新后的“新功能”窗口重新读取随应用打包的更新日志，因此会列出上次安装版本与当前版本之间每个版本的改动。",
        "Screen recording keeps the camera bubble in the editor preview and in every video, GIF and shared export by drawing it after the automatic zoom instead of baking it into the recording.": "屏幕录制在自动缩放之后绘制摄像头气泡，而不是把它烘焙进录制内容，因此编辑器预览以及每个视频、GIF 和共享导出中都会保留摄像头气泡。",
        "The live key row stays inside the recorded window or area, the key switch asks for Input Monitoring when it is turned on, and a missing grant is reported when recording starts instead of silently omitting the keys.": "实时按键行会保持在录制的窗口或区域之内；按键开关开启时会请求输入监控权限；缺少授权时会在录制开始时报告，而不是静默省略按键。",
        "The screen-capture chooser offers full-screen recording, and a shortcut's recorder row is hidden while that shortcut is turned off.": "屏幕捕获选择器提供全屏录制；快捷键关闭期间，该快捷键的录制器一行会隐藏。",
        "Fan control keeps a verified curve through a GPU power-down, retries a refused fan write while every fan still holds its target, and returns all fans to system control when a safe configuration cannot be verified. The panel reports a curve it could not restore.": "风扇控制在 GPU 断电期间保持已验证的曲线；在所有风扇仍保持目标转速时重试被拒绝的风扇写入；无法验证安全配置时让所有风扇回到系统控制。面板会报告无法恢复的曲线。",
        "Clipboard history prefers the text in a copy that also carries rich text, so copied spreadsheet cells keep their text and separators instead of becoming a preview image. Image and file copies are unchanged.": "剪贴板历史在同时带有富文本的复制内容中优先取文本，因此复制的表格单元格会保留文字和分隔符，而不会变成预览图片。图片和文件复制不受影响。",
        "Low disk space alerts repeat at most once every six hours per volume, with one earlier alert when free space drops below half the limit.": "磁盘空间不足提醒在每个宗卷上最多每六小时重复一次；当可用空间降到阈值的一半以下时会提前提醒一次。",
        "Super Key waits for a keyboard after login or wake instead of treating the missing mapping as refused, and captures F18 only once the mapping is written and read back.": "Super Key 在登录或唤醒后会等待键盘，而不再把缺少映射当作被拒绝；只有映射写入并读回后才会捕获 F18。",
        "The window switcher hands ⌘Tab back to macOS while an exclusive full-screen game covers the display, and resumes suppression when the game leaves full screen.": "当独占全屏游戏覆盖显示器时，窗口切换器会把 ⌘Tab 交还给 macOS；游戏退出全屏后会恢复拦截。",

        // 3.6.0
        "Auto input source: assign an input method per app, with separate choices for the first activation after launch and later returns. Rules can be exported and imported as JSON, and a \"never switch\" list takes precedence over every rule.": "自动输入源：为每个 App 指定输入法，并可分别为启动后的首次激活和之后回到应用设置选择。规则可导出和导入为 JSON，“永不切换”列表优先于所有规则。",
        "Battery charge limit: Apple Silicon MacBooks can stop charging at a chosen level between 60% and 100%, resume 5 points below it and charge to full once on demand. Turning the feature off, quitting or a helper crash restores normal charging.": "电池充电上限：Apple 芯片 MacBook 可以在 60% 到 100% 之间选定的电量停止充电，低于该值 5 个百分点时恢复充电，并可按需充满一次。关闭该功能、退出应用或辅助程序崩溃都会恢复正常充电。",
        "Per-app scrolling: choose follow-global, off, or a custom step and speed for each app, invert scrolling for one app only, and return to the raw wheel while a chosen key is held.": "按 App 滚动：为每个 App 选择跟随全局、关闭，或自定义步进和速度；可只反转某一个 App 的滚动；按住指定按键时恢复原始滚轮。",
        "Verification codes: standard TOTP codes in the menu bar panel and Quick panel, copied with one click, masked until the pointer rests on them and stored in the Keychain only.": "验证码：在菜单栏面板和快捷面板中显示标准 TOTP 验证码，一键复制，指针停留前保持隐藏，并且只存储在钥匙串中。",
        "Window tiling: arrange every normal window on the current display as a balanced grid, by rows or by columns. Repeating the same action cycles to the next layout, and each row or column can hold 1–6 windows.": "窗口平铺：把当前显示器上的所有普通窗口按行或按列排列成均衡网格。重复同一操作会循环切换下一种布局，每行或每列可容纳 1–6 个窗口。",
        "Displays presets: save resolution, brightness, display volume and mute, and the main display, then restore them from the panel, a shortcut, or automatically when a display connects or disconnects, with a report of anything that could not be restored.": "显示器预设：保存分辨率、亮度、显示器音量和静音状态以及主显示器，然后可从面板、快捷键恢复，或在显示器连接、断开时自动恢复，并报告任何无法恢复的项目。",
        "Keystroke overlay for screen recording: show the keys being pressed in a corner or beside the pointer, with three sizes, a dwell time and light or dark appearance, included in the editor preview and in video and GIF exports.": "屏幕录制的按键显示：在角落或指针旁显示正在按下的按键，提供三种大小、停留时间和浅色或深色外观，并会出现在编辑器预览以及视频和 GIF 导出中。",
        "Camera bubble for screen recording: composite the camera into the recording as a round or rounded bubble with mirroring and a shadow, switch cameras during the recording, and skip a second app afterwards.": "屏幕录制的摄像头气泡：把摄像头以圆形或圆角气泡合成到录制内容中，可镜像并带阴影；录制期间可切换摄像头，之后无需再开第二个 App。",

        // 3.5.0
        "Hosts profiles: keep several hosts configurations in Utilities, enable only the combinations you need and apply them at once. Only Tina's marked block in /etc/hosts is replaced, each write is backed up and the last ten are kept, and lines are validated before an admin prompt applies them.": "Hosts 配置：在实用工具中保存多套 hosts 配置，只启用你需要的组合并一次应用。只会替换 Tina 在 /etc/hosts 中标记的区块，每次写入都会备份并保留最近十次，且在弹出管理员授权前会校验每一行。",

        // 3.4.5
        "Night warmth: overlay a schedule-driven colour temperature on every display, warmer at sunset and warmer still before bed, with pause by the hour or until sunrise, presets and warmer/cooler nudges. The original gamma tables are restored when the feature is turned off, when Tina quits or after a crash.": "夜间暖色：在所有显示器上叠加按时间表变化的色温，日落后更暖，睡前更暖；可按小时暂停或暂停到日出，提供预设以及更暖或更冷的微调。关闭该功能、退出 Tina 或崩溃后都会恢复原始伽马表。",
        "Tina is an independent project: the license is MIT throughout and no fork or upstream references remain.": "Tina 是一个独立项目：全部采用 MIT 许可证，不再保留任何分支或上游引用。",
        "Documentation now explains how night warmth works and its limits, and records the repository rules for coding agents.": "文档现在说明了夜间暖色的工作方式和限制，并记录了代码智能体需要遵守的仓库规则。",
    ]

    private static let zhHant: [String: String] = [
        // 3.26.13
        "The Finder trust-and-open action now shows a checking progress card immediately while it mounts and assesses the selected disk image or app, instead of appearing unresponsive until the confirmation dialog appears.": "Finder 中的「移除隔離並開啟」現在會在裝載並檢查所選磁碟映像檔或 App 時立即顯示檢查進度卡片，不再等到確認框出現前都看起來毫無反應。",
        "App updates now record download, verification and auto-quit milestones in Tina's log so a slow or interrupted update can be traced.": "Tina 的更新流程現在會將下載、驗證和自動結束等關鍵節點寫入日誌，便於排查更新緩慢或中斷的原因。",
        // 3.26.12
        "The Finder trust-and-open action no longer moves the selected disk image to Trash, refuses to install while the app is already running instead of silently leaving the old version open, and shows a confirmation before launching a newly installed app.": "Finder 中的「移除隔離並開啟」不再將選取的磁碟映像檔移到垃圾桶；偵測到 App 正在執行時會先提示結束而不做任何變更，並在開啟新安裝的 App 前顯示確認結果。",
        // 3.26.11
        "Disk Image Installer now adds Remove Quarantine and Open with Tina… to Finder's menu for a single disk image or app bundle, shows the code-signature assessment before asking for confirmation, and installs or replaces the app inside an image before opening it with the download quarantine removed.": "「磁碟映像檔安裝器」現會在 Finder 右鍵選單中為單一磁碟映像檔或 App 提供「用 Tina 移除隔離並開啟…」：確認框會顯示程式碼簽署檢查結果，確認後可安裝或取代磁碟映像檔中的 App，並在開啟前移除下載檔案的隔離屬性。",
        "AI Agents can now estimate costs for Claude Opus 5.6, Claude Sonnet 5.6, GPT-6.2 Cyber and GPT-6.3 Astra Law using the updated built-in price list.": "AI 代理程式現可使用更新後的內建價目表，估算 Claude Opus 5.6、Claude Sonnet 5.6、GPT-6.2 Cyber 和 GPT-6.3 Astra Law 的費用。",
        // 3.26.9
        "LocalSend now confirms incoming file and text requests in the Dynamic Island, with the same file selection, save folder, details, trust option and Accept / Reject / Accept and Copy actions as the floating prompt; when the island is unavailable or dismissed, the floating prompt takes over.": "LocalSend 收到檔案或文字請求時現會在 Dynamic Island 中展開確認卡，可直接選擇檔案、儲存資料夾、查看詳細資訊、信任並自動儲存，或拒絕、接受、接受並複製；Dynamic Island 不可用或被收起時自動回退至右上角浮動確認框。",
        // 3.26.8
        "The default shortcut for opening clipboard history is now Command-Shift-V (⇧⌘V) instead of Control-Option-Command-V; a customized shortcut stays unchanged.": "開啟剪貼簿歷史的預設快速鍵現為 ⌘⇧V（Command+Shift+V），不再是 ⌃⌥⌘V；已自訂的快速鍵保持不變。",
        "In the clipboard history cards shelf, typing now opens the search field immediately even while an input method is still composing, instead of appearing to do nothing until a candidate is committed.": "在剪貼簿歷史底部卡片條中打字時，即使輸入法仍在組合輸入，搜尋框也會立即展開，不再需要先提交候選詞才有反應。",
        // 3.26.7
        "When there are no matches, the Settings sidebar now offers Clear Search and the Kill Process panel offers Clear Filter.": "設定搜尋和「結束程序」篩選沒有相符結果時，按鈕分別顯示「清除搜尋」和「清除篩選」。",
        "macOS Settings Snapshot now shows only a Close button and explains when the saved settings already match this Mac.": "當 macOS 設定與快照一致時，Tina 會提示無需套用變更，並只顯示「關閉」按鈕。",
        "After sampling, the CPU load, GPU usage and memory usage views now show when no process data is available in the System panel and metric details.": "CPU、GPU 和記憶體取樣完成後若沒有程序資料，系統面板和指標詳細資訊會顯示「暫無程序資料」，避免誤報耗電狀態或持續顯示「測量中」。",
        // 3.26.6
        "Destructive confirmation dialogs across Launchpad, Command Bar, Dynamic Island, Recent Captures and Live Captions no longer bind Return to the destructive action, and irreversible bulk or remote deletions now ask for confirmation first.": "啟動台、命令列、Dynamic Island、近期擷取與即時字幕中的破壞性確認視窗不再將 Enter 鍵綁定至危險按鈕；不可逆的批次或遠端刪除現會先要求確認。",
        "Verification Code backup export now warns that the JSON file contains unencrypted secrets before saving and offers Show in Finder after export.": "驗證碼匯出備份前現會明確警示檔案含未加密明文金鑰，匯出成功後提供「在 Finder 中顯示」按鈕。",
        "macOS Settings Snapshot now displays localized setting names and previews changed values and Dock/Finder restarts before applying; Hosts Profiles now asks how to handle unsaved drafts before toggling a profile switch.": "macOS 設定快照現顯示在地化名稱，並在套用前預覽變更項目與將重新啟動的 Dock/Finder；hosts 設定在有未儲存草稿時切換開關會先詢問處理方式。",
        "Screenshot redaction review now explains why export is paused, uses labeled controls and supports arrow keys for nudging covers; Dynamic Island AI Agents no longer exposes raw Claude email addresses in the header.": "截圖遮擋檢查現明確說明匯出暫停原因、補齊圖示標籤並支援方向鍵微調遮擋；Dynamic Island AI 助手卡片標題不再預設顯示 Claude 帳號電子郵件。",
        "Improved keyboard navigation, VoiceOver labels, Reduce Motion support, font legibility and empty states across Settings, the menu bar panel, Dynamic Island, Switcher, Launchpad and HUDs.": "全面最佳化設定、選單列面板、Dynamic Island、視窗切換器、啟動台與 HUD 的 Esc/Enter 鍵盤導覽、旁白標籤、減少動態效果支援、小字體清晰度與空狀態引導。",
        "Fixed wrong or mismatched labels across Menu Bar Organizer, Typing Sounds, Usage Statistics, Radial Menu, Window Layout, Clipboard, Homebrew, Developer Storage, Night Warmth and Quick Toggles.": "修正選單列整理、打字音效、使用統計、徑向選單、視窗版面配置、剪貼簿、Homebrew、開發者空間、夜間暖色與快速切換中的多處文案錯配與重複圖示問題。",
        "Fixed panel utility reset omitting Verification Codes, Typing Sounds showing an accessibility warning while disabled, System CPU/memory breakdowns getting stuck on Measuring, duplicate macOS shortcut conflict messages, silent export/discovery actions and accidental single-click display power-off.": "修正工具列重設漏掉驗證碼、打字音效關閉時常駐權限警告、系統 CPU/記憶體分項卡在「測量中」、快速鍵衝突重複提示、匯出/尋找無回饋，以及單擊誤關顯示器的問題。",
        "Fixed Window Pinning settings layout, checkbox switches inside Settings cards, Window Layout settings buttons snapping the Settings window itself, nested Scratchpad tab close buttons and partial-permission guides dismissing too early.": "修正視窗釘選設定頁樣式缺失、設定卡片內開關誤顯示為核取方塊、視窗版面設定按鈕誤操作設定視窗本身、草稿本分頁關閉按鈕巢狀問題，以及部分授權引導過早自動消失的問題。",
        // 3.26.5
        "LocalSend now falls back to scanning your local /24 subnet when multicast discovery is blocked or finds no devices, and supports adding peers with short #123 codes while showing your Mac's own #code.": "群播受阻或未找到裝置時，LocalSend 會自動對本機所在 /24 網段並發掃描兜底；支援以 #123 短碼手動加入裝置，並於介面顯示本機 #碼。",
        "LocalSend now keeps up to 50 recent transfer records across sleep and restarts (metadata only; text content is never saved to disk), and sends richer notifications with file counts, sizes, missed-request alerts and Show in Finder / Copy actions.": "LocalSend 在 Mac 睡眠或重啟後會保留最近 50 筆傳輸紀錄（僅存中繼資料，不儲存文字內容）；通知現包含檔案數、大小、錯過請求提醒及「在 Finder 中顯示 / 複製」快捷按鈕。",
        "LocalSend now preserves file modification times, uploads up to three files concurrently, skips .DS_Store and AppleDouble files inside folders, and allows up to 10,000 files per transfer.": "LocalSend 現支援保留檔案修改時間、最多 3 檔並發上傳、傳送資料夾時自動略過 .DS_Store 與 ._* 系統檔案，並將單次傳輸檔案上限提升至 10,000 個。",
        "Sending no longer computes SHA-256 checksums before every transfer by default; an opt-in switch is available under Advanced settings, while receiving continues to verify checksums when provided.": "傳送端預設不再預先計算檔案 SHA-256 校驗和以加快大量準備速度（可於「進階」設定中按需開啟），接收端收到校驗和時仍照常驗證。",
        "Improved the LocalSend panel, receive prompt and settings: one-click send on device rows, preselection of the last or only online device, 5-minute acceptance timeout, partial-file retry, keyboard shortcuts (Return/Esc) and selective file acceptance in the receive prompt, a 3-step first-enable guide, grouped settings, and a menu-bar drag hint.": "全面最佳化 LocalSend 面板、接收彈窗與設定頁：裝置列支援一鍵傳送並預選上次或唯一在線裝置、等待對方接受延長至 5 分鐘、失敗重試僅重傳未完成檔案、接收彈窗支援 Enter/Esc 鍵盤操作與勾選部分檔案及切換儲存資料夾、首次啟用提供 3 步引導、設定依一般/安全性/進階分組，拖曳至選單列圖示時顯示在線裝置浮層提示。",
        "Empty searches now show a live diagnostic checklist (local network permission, current IP, VPN and multicast status) with inline manual adding; non-default ports, reachability hints and actionable error messages are surfaced clearly.": "找不到裝置時改為逐項自檢（區域網路權限、目前 IP、VPN、群播狀態）並支援面板內就地手動加入；非預設連接埠、雙向可達性與可執行錯誤操作均清楚提示。",
        "A single failed file in a multi-file receive batch no longer aborts the remaining files, and already received files stay accessible in Finder.": "批次接收時單一檔案失敗不再中斷整批傳輸，已接收的檔案始終可直接「在 Finder 中顯示」。",
        "Trusted devices now stay visible while offline with their last-seen time, and explicit transport tracking ensures HTTPS trust never authorizes unencrypted HTTP requests.": "受信任裝置離線後保留置灰項目與上次在線時間；信任紀錄現顯式區分傳輸協定，確保 HTTPS 信任不會對明文 HTTP 生效。",
        "Peers that omit client-certificate authentication now report that clearly instead of showing a fingerprint mismatch error.": "對方未要求驗證用戶端身分時，現明確提示已停止傳送，不再誤報裝置指紋變更。",
        // 3.26.4
        "LocalSend settings now show recent transfers. Filter by direction, reveal files in Finder or copy short messages. History stays in memory only.": "在 LocalSend 設定頁查看「傳輸記錄」，可按傳送或接收篩選、在 Finder 中顯示檔案，或複製短訊息。記錄僅保存在記憶體中。",
        "Click Send files or Send text next to a nearby device to prefill a draft with matching text, images, files or folders from the clipboard. You can edit or remove items before sending.": "按一下附近裝置旁的「傳送檔案」或「傳送文字」，Tina 會從剪貼簿預填相符的文字、圖片、檔案或資料夾。傳送前可修改文字或移除項目。",
        "The LocalSend file picker and drop area now make it clear that you can send entire folders.": "LocalSend 的檔案選擇按鈕和拖放區域現在會明確提示可以傳送整個資料夾。",
        "When you select both files and folders, LocalSend no longer shows the size of just the individual files as the total.": "修正了同時選擇檔案和資料夾時，LocalSend 將單獨選取的檔案大小誤顯示為總大小的問題。",
        // 3.26.3
        "In LocalSend, turn on Trust and auto-save for a device to save its files and accept its text automatically over HTTP or HTTPS. For HTTP, a change of IP address requires confirmation again.": "在 LocalSend 中為某台裝置開啟「信任並自動儲存」後，Tina 會自動儲存它傳來的檔案、接收文字，HTTP 和 HTTPS 均支援。使用 HTTP 時，裝置 IP 位址變更後需要重新確認。",
        "LocalSend now sends and retries without an extra confirmation for HTTP. You can still see which devices use an unencrypted connection in the device list.": "LocalSend 透過 HTTP 傳送或重試時不再顯示明文確認視窗。裝置列表仍會標示哪些裝置使用未加密連線。",
        "Fixed a LocalSend issue that could cause a phone or another Mac to report that Tina declined a transfer before you had a chance to accept it.": "修正了手機或另一台 Mac 透過 LocalSend 傳送檔案時，Tina 還沒顯示接收要求，對方就提示遭拒的問題。",
        // 3.26.2
        "In LocalSend, click the question mark next to Encrypt incoming transfers to learn why some HTTP devices may have trouble finding your Mac.": "LocalSend 新增了加密接收說明。點一下「加密接收」旁的問號，瞭解部分 HTTP 裝置為何可能找不到這台 Mac。",
        "LocalSend settings now put file and text actions on the same row as each nearby device. Switches let you control encryption and automatic acceptance. Your existing settings are preserved.": "LocalSend 設定頁中，每台附近裝置只佔一行，可直接傳送檔案或文字。二選一的設定改用開關，升級後保留原有選擇。",
        "LocalSend now names the recipient in each unencrypted send confirmation. You can set or change your receive PIN in a separate window.": "LocalSend 每次以明文傳送前都會在確認視窗標題中顯示接收裝置名稱。接收 PIN 可在獨立視窗中設定或更改。",
        "When you add a LocalSend device manually, connection errors now appear only in that window. Editing the address or port clears the message.": "手動加入 LocalSend 裝置時，連線錯誤只在加入視窗中顯示，修改位址或連接埠後提示會消失。",
        // 3.26.1
        "Opening LocalSend settings now searches for nearby devices. Search again, see why discovery failed, or send files and text directly from the device list.": "打開 LocalSend 設定頁會自動搜尋附近的裝置。你可以重新搜尋、查看搜尋失敗的原因，或直接從裝置列表傳送檔案和文字。",
        "LocalSend records discovery counts and failure reasons in the local log without recording peer names, addresses or message content.": "LocalSend 在本機記錄中保留找到的裝置數量與失敗原因，不記錄對方名稱、位址或訊息內容。",
        "LocalSend now finds HTTP and HTTPS devices together regardless of the receive setting. Each device shows its encryption status, and every unencrypted send or retry requires confirmation.": "無論本機使用哪種接收協定，LocalSend 現在都能同時找到 HTTP 和 HTTPS 裝置。列表會標示加密狀態，每次明文傳送或重試都需要確認。",
        // 3.26.0
        "LocalSend: transfer files, folders and text directly with nearby LocalSend devices over your local network using mutual-TLS HTTPS by default, with optional HTTP for trusted LANs, receive confirmation, PIN protection, trusted-device auto-accept and manual device probing.": "LocalSend：透過區域網路與附近的 LocalSend 裝置直接互傳檔案、資料夾與文字，預設採用雙向 TLS 的 HTTPS（可在受信任的區域網路手動切換 HTTP），支援接收確認、PIN 碼保護、受信任裝置自動接受與手動探測裝置。",
        "Quick send entries and transfer progress for LocalSend: drag files onto the Tina menu bar icon or send from Finder, the Shelf, screenshots and the Command Bar, and follow active transfer progress in the Dynamic Island.": "LocalSend 快速傳送與進度顯示：可將檔案拖放至 Tina 選單列圖示，或從 Finder、暫存架、截圖預覽與編輯器及命令列發起傳送草稿，並在動態島即時查看傳輸進度。",
        // 3.25.2
        "Verification code shortcut failures now appear on the Shortcuts settings page with the account name and a retry button, and the local log records registration, suspension, wake and paste outcomes so a shortcut that stops responding can be diagnosed.": "驗證碼快速鍵註冊失敗現在會顯示在「快速鍵」設定頁面，並列出帳戶名稱與重試按鈕；本機日誌會記錄註冊、暫停、喚醒與貼上結果，便於診斷快速鍵無回應的問題。",
        "Verification code paste shortcuts rebuild their global registrations after sleep, screen unlock and session changes, and whenever the verification code settings page opens, so a shortcut that stopped responding can recover without restarting Tina.": "驗證碼貼上快速鍵會在睡眠、解鎖螢幕與工作階段切換後，以及開啟驗證碼設定頁時重新註冊全域快速鍵，無回應的快速鍵無需重新啟動 Tina 即可恢復。",
        // 3.25.1
        "Main-thread diagnostics only attribute a hitch to a completed operation that lasted at least 40 ms and a quarter of the stall, reporting unknown instead of a misleading short operation name.": "主執行緒診斷僅在已完成操作的耗時至少達到 40 毫秒且不少於卡頓總時長的四分之一時才將其歸因，否則標記為 `unknown`，不再顯示具誤導性的短操作名稱。",
        "Update checks time out after 15 seconds instead of waiting up to a minute, so a slow network shows a failure you can retry.": "檢查更新的逾時時間縮短為 15 秒（原先最長等待一分鐘），網路緩慢時會直接提示失敗並允許重試。",
        "Usage Stats saves its aggregates on a background queue, so a slow disk or memory-pressure episode no longer blocks the main thread for several seconds.": "使用統計改為在背景佇列儲存彙總資料，磁碟緩慢或記憶體壓力升高時不再阻塞主執行緒數秒。",
        "System Monitor retries a failed disk metadata lookup after 30 seconds instead of reusing a blank disk identity for up to an hour, and keeps the mount-table BSD name and whole-disk I/O counters while metadata is missing.": "系統監視器在磁碟中繼資料查詢失敗後 30 秒重試，而不再重複使用空白磁碟識別長達一小時；中繼資料缺失期間仍保留掛載表中的 BSD 名稱與整盤 I/O 計數。",
        // 3.25.0
        "Pinned items in the Settings sidebar can be reordered with drag and drop or with Move Up and Move Down in the context menu.": "設定側邊欄中的釘選項目現可透過拖放或右鍵選單中的「上移」「下移」調整順序。",
        "Tina no longer spends launch time prewarming the app switcher panel, so startup stays responsive while the first ⌘Tab remains instant.": "啟動時不再為預熱應用程式切換器面板而阻塞，啟動更流暢，首次 ⌘Tab 仍可即時回應。",
        "Opening Settings skips redundant synchronous layout passes, and image caches for Launchpad, wallpaper thumbnails, and recent captures are bounded and released under memory pressure.": "開啟設定視窗時會略過多餘的同步版面配置，啟動台、桌布縮圖和最近擷取的圖片快取也設有上限，並會在記憶體壓力升高時釋放。",
        "Main-thread diagnostics attribute completed run-loop work and periodic timers to the active operation instead of unknown, and slow System Monitor samples report a per-stage timing breakdown.": "主執行緒診斷會將已完成的執行迴圈操作與週期性計時器歸因到目前執行中的操作，而不再標記為 `unknown`；系統監視器取樣過慢時會回報各階段的耗時明細。",
        "Opening Settings from menu panel tools, Snippet Library, Clipboard History, Radial Menu, Command Bar, the Uninstaller, and About links clears an active sidebar search and expands collapsed sections.": "從選單列面板工具、文字片段庫、剪貼簿歷史、轉盤選單、命令列、解除安裝器和「關於」連結開啟設定時，會清除目前的側邊欄搜尋並展開已收合的分組。",
        "Menu Bar Organizer retries a rejected status item drag with a longer hold and logs the failing geometry when placement still cannot be confirmed.": "選單列圖示整理在狀態項目拖放被拒絕後會以更長的按住時間重試，仍無法確認放置位置時會在日誌中記錄失敗的幾何資訊。",
        // 3.24.1
        "On macOS 27.3, Permissions shows when Accessibility or Full Disk Access applies only to selected apps or folders, and Cleaner, the Uninstaller and the permissions guide respect the limited grant.": "在 macOS 27.3 上，權限設定會在輔助使用或完整磁碟存取權限僅適用於所選 App 或檔案夾時予以顯示，清理器、解除安裝器和權限指南也會相應處理受限授權。",
        "Finder cut and paste leaves the original shortcut to Finder when Accessibility cannot read the focused control, such as with a scoped Accessibility grant.": "當輔助使用權限無法讀取目前焦點控制項時（例如僅授予所選 App 的輔助使用權限），Finder 剪下貼上會將原始快速鍵交還給 Finder。",
        "Main-thread diagnostics attribute nested operations and periodic timers to the active operation instead of unknown.": "主執行緒診斷會將巢狀操作與週期性計時器歸因到目前執行中的操作，而不再標記為 `unknown`。",
        "Window Layout reports when an app denies Accessibility access instead of moving another window.": "當某個 App 拒絕輔助使用存取時，視窗佈局會回報該情況，而不再移動其他視窗。",
        "Screen Recorder no longer stops recordings or blocks video and image imports when macOS reports zero important-use free space for a disk that still has space.": "當 macOS 將仍有空間的磁碟回報為可用重要空間為零時，螢幕錄製不再因此停止錄製，也不會阻止匯入影片和圖片。",
        "Volume Mixer keeps a pending volume change when Finder first starts playing audio.": "Finder 剛開始播放音訊時，音量混音器會保留待生效的音量調整。",
        "Window Pinning stops scanning windows while no windows are pinned and its picker is closed.": "沒有釘選任何視窗且選擇器已關閉時，視窗置頂會停止掃描視窗。",
        "Menu Bar Organizer waits for dividers to settle before restoring saved layouts, retries brief invalid divider readings, and unfolds only after the same rejected geometry persists across consecutive checks.": "選單列圖示整理會等待分隔線穩定後再還原已儲存的版面，短暫讀取到無效分隔線時會重試，只有在連續多次檢查中都得到相同的無效幾何後才會展開。",
        // 3.24.0
        "Settings now includes a Management Tools workspace that groups installed editors, lists, and system managers in one place, hidden automatically when none are installed.": "設定視窗新增「管理工具」工作台，將已安裝的編輯、清單與系統管理工具統一收攏，未安裝任何管理工具時自動隱藏。",
        "Pin up to 8 frequent tools, domain pages, or feature sections directly to the Settings sidebar from the toolbar or context menu. Pinned items travel in settings backups and skip uninstalled tools on restore.": "支援透過工具列或右鍵選單將最多 8 個常用工具、領域頁或子功能釘選至設定側邊欄；釘選項目會隨設定備份遷移，還原時自動略過未安裝項目。",
        "Monitor settings now offers quick section jump pills below the pinned live menu bar preview, and installing a feature in the Features hub offers an inline Open Settings action.": "監視設定在頂部固定即時預覽下方新增輕量分段跳轉標籤；在功能中心安裝新功能後，列內會直接提供「前往設定」快捷按鈕。",
        "The Settings sidebar now organizes preferences by domain (Energy & Display, Sound, Mouse & Trackpad, Keyboard & Input, Windows & Dock, Clipboard & Files, Screen Capture, and Quick Tools) with shared live status overview legends, reducing full-install sidebar rows from 88 to 17 while keeping search, deep links, and back/forward history intact.": "設定側邊欄現改按領域彙整偏好設定（能耗與顯示、聲音、滑鼠與觸控板、鍵盤與輸入、視窗與 Dock、剪貼簿與檔案、螢幕擷取、快捷工具）並配備即時狀態概覽圖例，將全量側邊欄從 88 列精簡至 17 列，同時完整保留搜尋、深層連結與上一頁/下一頁紀錄。",
        "Sidebar section collapse state now persists across launches locally without entering settings backups, and What's New and Support are reachable directly from About as well as search.": "側邊欄分組的收合狀態現會於本機跨啟動保留（不計入設定備份）；「新功能」與「支援」收納至「關於」頁內連結，同時繼續支援搜尋與原有入口直達。",
        // 3.23.3
        "Scratchpad restores each note’s selection and scroll position when you switch between long and short notes in Dynamic Island.": "在動態島的便箋中切換長短不同的筆記時，每則筆記都會還原各自的選取範圍和捲動位置。",
        // 3.23.2
        "Menu Bar Organizer keeps hiding working when another app's icon sits between its invisible spacer and toggle, restores saved layouts after startup settles, and places newly created spacers beside the toggle.": "當其他 App 的圖示排在選單列圖示整理的隱形佔位條與切換按鈕之間時，隱藏功能仍可正常運作；啟動版面穩定後會還原已儲存的版面，新建的佔位條也會放在切換按鈕旁邊。",
        // 3.23.1
        "Menu Bar Organizer keeps its toggle icon visible and clickable while the hidden section is collapsed, so hidden icons can be expanded again.": "選單列圖示整理在隱藏區收合後仍會保留切換按鈕圖示並可正常點擊，方便再次展開隱藏圖示。",
        // 3.23.0
        "Charge Limit now supports Apple Silicon MacBooks whose charging is managed by firmware, including models where the older charging keys are unavailable. Thanks to @fang2401.": "充電上限現在支援由韌體管理充電的 Apple Silicon MacBook，包括舊充電介面不可用的機型。感謝 @fang2401。",
        "Charge Limit falls back to the legacy charging keys on macOS 27 when the firmware keys are gated.": "在 macOS 27 上韌體介面受系統限制時，充電上限會退回舊的充電介面。",
        "Charge Limit shows its firmware notice in every supported language.": "充電上限的韌體提示現在支援所有介面語言。",
        "Charge Limit releases a firmware-managed limit after a reboot or an update that changes the key layout.": "重新啟動或更新導致充電介面變化後，充電上限會解除由韌體管理的限制。",
        // 3.22.0
        "Cleaner now shows disk usage by project and Git worktree. Choose which build files to move to the Trash, or copy or export the report without removing anything.": "清理器新增「開發者空間」，可按專案和 Git 工作樹查看磁碟用量。你可以手動選擇要移至垃圾桶的建置產物，也可以只複製或匯出分析報告。",
        "AI Agents can open Developer Storage from a project card when Tina knows the exact working folder.": "AI 智慧代理辨識出確切的工作目錄後，你可以從專案卡片開啟「開發者空間」。",
        "Menu Bar Organizer now uses its toggle to separate visible and hidden icons, freeing up the space taken by the divider.": "選單列圖示整理現在用切換按鈕分隔顯示與隱藏的圖示，省去了分隔線佔用的空間。",
        "In Monitor settings, you can now drag a metric by its name or the surrounding space to reorder it.": "在監控設定中，拖移指標名稱或周圍的空白區域即可調整順序。",
        // 3.21.5
        "App Switcher limits memory used by window previews and checks for changes less often while idle. Thanks to @fang2401.": "App 切換器限制了視窗預覽的記憶體用量，並在閒置時降低檢查視窗變化的頻率。感謝 @fang2401。",
        "Charge Limit and Fan Control check service status in the background to keep Tina responsive. Thanks to @fang2401.": "充電限制和風扇控制改為在背景檢查服務狀態，減少 Tina 介面停頓。感謝 @fang2401。",
        "Quick Toggles applies Dock auto-hide without restarting the Dock. Thanks to @fang2401.": "快速開關更改 Dock 自動隱藏設定時無需重新啟動 Dock。感謝 @fang2401。",
        "Super key retries unconfirmed changes on each keyboard so it can restore the original mappings when turned off.": "超級鍵會在各個鍵盤上重試尚未確認的變更，以便關閉時還原原本的按鍵對應。",
        "Cleaning Mode keeps the keyboard locked even when Tina is busy. Press Escape five times to unlock it.": "即使 Tina 忙碌，清潔模式也會保持鍵盤鎖定。連按五次 Escape 即可解鎖。",
        "If the Shelf cannot tell whether a file was saved again or replaced by another file, it asks before opening the replacement and checks it again after you confirm.": "如果暫存架無法判斷原檔案是重新儲存了，還是被其他檔案取代了，開啟前會先詢問你，並在確認後再次核對檔案。",
        "Screenshot cleanup now recognizes private copies from older versions of Tina and leaves unidentified files alone.": "清理截圖時，Tina 現在能辨識舊版儲存的私有副本，並保留無法辨識的檔案。",
        // 3.21.4
        "Window screenshot filenames now start with the app name unless the template already starts with %app. Thanks to @fang2401.": "視窗截圖檔名現在會以應用程式名稱開頭。如果範本已以 %app 開頭，就不會重複加入。感謝 @fang2401。",
        "App Switcher finds windows opened late in a long session on another desktop. Thanks to @JustinFB.": "應用程式切換器可以找到長時間使用後在其他桌面新開的視窗。感謝 @JustinFB。",
        "After wake, dimmed displays stay dim and Tina rechecks monitor brightness even when speaker controls are off. Thanks to @maheshsaiganesh.": "喚醒後，調暗的顯示器會維持原有亮度。即使關閉了揚聲器控制，Tina 也會重新檢查顯示器亮度。感謝 @maheshsaiganesh。",
        "Shelf files still open after an editor replaces them on save. Tina checks where the original went before accepting the replacement.": "編輯器在儲存時替換檔案後，仍可從暫存架開啟它。Tina 會先核實原檔案的去向。",
        "Command Bar picks up recent clipboard changes. Recent Captures refreshes its copy state each time you open it, and screenshots can still copy as images when the file cache is unavailable.": "命令列會讀取剪貼簿的最新變化。每次開啟最近擷取都會更新複製狀態，檔案快取無法使用時也能複製截圖影像。",
        "Cleaner runs on schedule with its page open and leaves results for review if you join a scan in progress.": "清理工具頁面開啟時仍會按排程掃描。如果你在掃描途中開啟頁面，結果會保留供你檢查。",
        "Mouse side buttons search large menus without blocking input and check the focused window again before navigating.": "滑鼠側鍵搜尋大型選單時不會阻塞輸入，導覽前會再次核對焦點視窗。",
        "Volume Mixer preserves per-app boosts edited in an older version. Auto Quit handles apps that return no window list.": "音量混合器會保留在舊版中調整的應用程式音量增益。自動結束可以處理不傳回視窗列表的應用程式。",
        "Agent Usage recognizes the default Claude profile when its settings file is a symbolic link.": "代理程式用量可以在預設 Claude 設定檔為符號連結時辨識該帳號。",
        // 3.21.3
        "Scratchpad reuses the preview of a long note until its text changes.": "便箋在內容未變時會重用長筆記的預覽。",
        "Dynamic Island uses shorter capture names in tight spaces and keeps long microphone and recording labels readable.": "動態島在空間不足時會縮短截圖工具名稱，並讓較長的麥克風和錄製標籤保持清晰。",
        "Clipboard History, Command Bar and Text Snippets cancel delayed pastes if the destination changes. A late snippet no longer erases its trigger.": "貼上目標變更時，剪貼簿記錄、命令列和文字片段會取消延遲貼上。逾時的文字片段也不會再刪除觸發詞。",
        "Finder skips late file moves and cancels delayed image pastes when the clipboard or destination changes. The Shelf menu keeps pointing to the original file.": "Finder 會略過逾時的檔案移動，剪貼簿或目標變更時會取消延遲的圖片貼上。暫存架選單始終指向原始檔案。",
        "Recent Captures shows elapsed time in the app language. Copied screenshots stay in a private cache that removes only files Tina can identify.": "最近擷取會以 App 語言顯示經過的時間。複製的截圖儲存在私有快取中，清理時只會移除 Tina 能識別的檔案。",
        "Tina waits for a stopped video to finish saving before quitting or importing settings. You can quit again after 20 seconds if saving stalls.": "停止錄影後，Tina 會等影片儲存完畢再允許結束或匯入設定。如果儲存停滯，可在 20 秒後再次結束。",
        "Super key restores only its own mappings on each keyboard. A delayed App Switcher shortcut no longer closes windows in two apps.": "超級鍵只會還原它在各個鍵盤上變更過的對應。App 切換器的快速鍵即使回應延遲，也不會一次關閉兩個 App 的視窗。",
        "App Updates keeps excluded apps in local package matching to avoid offering an update for the wrong app. Cleaner resumes scheduled scans after you turn it back on.": "App 更新在本機比對套件時會保留已排除的 App，避免向錯誤的 App 推薦更新。重新開啟清理工具後，定時掃描會恢復。",
        "The Features list keeps its scroll position when notices change in quick succession.": "提示連續變更時，功能列表會保留捲動位置。",
        // 3.21.2
        "Clipboard History cards shelf now stays responsive while typing to search and pastes immediately on Return or double-click, eliminating eager off-screen card rebuilds, per-keystroke spring animations, synchronous index folding, and blocking slide-out paste delays.": "剪貼簿歷史卡片面板在直接輸入搜尋與按下 Return／連按兩下貼上時不再卡頓，移除了離屏卡片全量重建、逐字彈簧動畫、主執行緒同步建索引與阻塞貼上的滑出等待。",
        // 3.21.1
        "Auto Input Source no longer stops switching for all apps when a background app holds macOS Secure Event Input. Only system password prompts suppress switching, Settings shows the Secure Input status banner, and switch events are logged for diagnostics.": "背景 App 持有 macOS 安全輸入時，自動切換輸入法不再攔截所有 App。現在僅在系統密碼提示框時暫停切換，設定頁會顯示安全輸入狀態提示，並記錄診斷日誌。",
        "Verification Codes displays stored and imported accounts with their issuer prefix again when an issuer is present, without duplicating an existing prefix.": "驗證碼清單會為既有與匯入的帳號正常顯示供應商前綴，且不會重複拼接既有的前綴。",
        // 3.21.0
        "Click the countdown to cancel a screenshot or recording before it starts.": "按一下倒數計時即可取消即將開始的截圖或錄製。",
        "Copy a screenshot directly from Recent Captures. Tina checks that the image and clipboard have not changed before copying.": "可以直接從最近擷取項目拷貝截圖。拷貝前，Tina 會檢查圖片和剪貼簿是否有變動。",
        "Choose which apps show Dock window previews with an inclusion or exclusion list.": "透過包含或排除清單，選擇哪些 App 在 Dock 顯示視窗預覽。",
        "Turn off the confirmation after copying text from the screen while keeping feedback for QR codes and empty results.": "可關閉拷貝螢幕文字後的提示，QR 碼和未辨識到文字時仍會提示。",
        "Scratchpad remembers the selection and scroll position of each note in Dynamic Island until you quit Tina.": "便箋會在結束 Tina 前記住動態島中每則筆記的選取範圍和捲動位置。",
        "App Switcher checks fewer background windows and menu bar metrics skip redundant updates.": "App 切換器減少了背景視窗檢查，選單列指標也會略過重複更新。",
        "Recording prompts explain audio sources and sharing. The video editor explains how export quality affects resolution and frame rate.": "錄製權限提示說明了音訊來源和分享方式。影片編輯器會說明輸出品質對解析度和影格率的影響。",
        "The recorder retries the last frame when the encoder is busy, so a still scene stays visible to the end.": "編碼器忙碌時，螢幕錄製會重試寫入最後一格，讓靜止畫面保持到結束。",
        "Scheduled Cleaner scans resume after you close the results window. The Shelf tracks original files across moves and restarts.": "關閉結果視窗後，清理工具會恢復排程掃描。暫存架在檔案移動或 App 重新啟動後仍能追蹤原始檔案。",
        "Command Bar restores the keyboard layout on close and waits for a fresh key press before confirming actions.": "命令列關閉時會回復鍵盤佈局，確認操作前需再次按鍵。",
        "The mixer keeps mute and volume changes when switching outputs. Dynamic Island returns after a menu bar drag and shows boosted volume correctly.": "切換輸出裝置時，混音器會保留靜音和音量調整。拖移選單列項目後動態島會恢復顯示，並正確顯示超過 100% 的音量。",
        "App Updates skips ambiguous packages and shows the last check in the selected language. Usage limits refresh when account access changes.": "App 更新會略過歸屬不明的套件，並使用所選語言顯示上次檢查時間。帳號存取權限變更後會重新整理用量上限。",
        // 3.20.1
        "Export Verification Codes to an unencrypted backup file and import them again. Import also reads a plaintext list of otpauth links, skips accounts that already exist, and drops a conflicting paste shortcut without losing the account.": "可將驗證碼匯出為未加密的備份檔案並再次匯入。匯入也支援純文字的 otpauth 連結清單，會略過已存在的帳號，並在貼上快速鍵衝突時只捨棄快速鍵而不捨棄帳號。",
        "Verification Codes stores secrets in an owner-only file inside Tina's application support folder instead of one Keychain item per account, so upgrades and restarts no longer ask for the login Keychain password. Accounts saved by earlier versions move over the first time they are read.": "驗證碼將密鑰儲存在 Tina 應用程式支援目錄下僅本人可讀的檔案中，而不再為每個帳號使用一個鑰匙圈項目，因此升級和重新啟動後不會再要求輸入登入鑰匙圈密碼。舊版本儲存的帳號會在首次讀取時自動移轉。",
        // 3.20.0
        "Paste a Clipboard History item as plain text without losing the previous clipboard contents.": "可將剪貼簿歷史項目貼為純文字，並保留原有的剪貼簿內容。",
        "Choose Dutch, Czech or Catalan in Settings. Some Tina-specific controls still use English.": "設定中可選擇荷蘭文、捷克文和加泰隆尼亞文。部分 Tina 專屬控制項仍顯示英文。",
        "The Fast video export preset saves 60 fps recordings at 30 fps. Recordings that end on a still screen keep their full duration.": "快速輸出預設會將每秒 60 格的錄影儲存為每秒 30 格。以靜止畫面結束的錄影現在會保留完整長度。",
        "Volume mixer offers more boost above 100%. Saved levels keep their loudness even if the slider moves down.": "混音器在 100% 以上提供更強的增益。即使滑桿下移，已儲存的音量也會保持原來的響度。",
        "Cleaner leaves device support files unchecked and skips automatic removal of DerivedData while Xcode is open.": "清理工具不再預設勾選裝置支援檔案，並在 Xcode 開啟時略過 DerivedData 的自動清理。",
        "Cut and paste follow the keyboard layout. Super Key respects existing mappings and reconnecting keyboards.": "剪下與貼上遵循目前的鍵盤配置。超級鍵會保留已有對應，並在鍵盤重新連接後生效。",
        "Double-clicking a Shelf file opens the original item. Clipboard History appears above floating windows.": "按兩下暫存架檔案會開啟原始檔案。剪貼簿歷史顯示在浮動視窗上方。",
        "Brightness remembers a reconnected monitor with a unique serial number during the same session.": "在同一工作階段重新連接具有唯一序號的顯示器時，亮度會恢復到先前的值。",
        "App Updates recognizes more Homebrew names and checks the installed build before offering an update.": "應用程式更新可辨識更多 Homebrew 名稱，並會在提示更新前檢查已安裝的組建編號。",
        "Dock previews stay open while you use a context menu. Mouse navigation buttons work in Open and Save dialogs.": "使用快捷選單時 Dock 預覽會保持開啟。滑鼠導覽鍵可用於開啟與儲存對話框。",
        // 3.19.0
        "Turn screenshots into a workspace: select precisely, replay and recapture history, pin and annotate content, draw on a whiteboard, and run output presets. Live captions can now hear both sides of a meeting and export a bilingual transcript.": "把截圖變成一個工作區：精確選取、回看與重拍歷史、貼圖與標註、白板繪製，以及可重複執行的動作預設。即時字幕現在可以同時聽到會議雙方，並匯出一份雙語轉寫。",
        "Screenshot adds an optional precision mode that keeps the selection open after dragging, so edges and position can be adjusted by pixel, the refreshed image reviewed, and the capture confirmed before any output runs.": "截圖新增可選的精調模式：拖曳後選取範圍保持開啟，可逐像素調整邊界和位置、複核重新整理後的畫面，並在任何輸出執行前確認。",
        "Capture a display, a region, the front window or an accessible control. Enter a region position and size relative to the display in pixels or points, and review refreshed content before reusing a mask.": "可擷取顯示器、區域、前景視窗或輔助使用控制項。依顯示器座標以像素或點輸入區域位置與大小，並在重複使用遮罩前複核重新整理後的內容。",
        "Replay recent screenshots, step through earlier regions and recapture the same area. Opening an older capture does not run its automatic outputs again.": "回看最近截圖、在歷史區域間翻閱，並在原範圍重新擷取。開啟舊截圖不會再次執行其自動輸出。",
        "Pin images, text, rich text or files straight from the clipboard, history, Shelf or a drag. Edit and organize pins, draw on a blank or transparent whiteboard, and use local inputs without Screen Recording access.": "直接從剪貼簿、歷史、暫存架或拖放貼出圖片、文字、富文字或檔案。編輯和整理貼圖，在空白或透明白板上繪製，本機輸入無需螢幕錄製權限。",
        "Finish a screenshot by saving, copying, printing, pinning or handing the image to another app. Each destination reports its own result, failed destinations can be retried alone, and unsaved edits survive when a pin cannot be displayed.": "截圖完成後可儲存、複製、列印、貼圖或交給其他應用程式。每個目標單獨回報結果，失敗項目可單獨重試；貼圖無法顯示時保留未儲存的編輯。",
        "Combine a capture source, delay, annotation confirmation and several outputs into a preset, then run it from a shortcut, a hot corner, the command bar or an authorized local command.": "把擷取來源、延遲、標註確認和多個輸出組合成預設，然後從快速鍵、觸發角、指令列或經授權的本機指令執行。",
        "Recognize text, QR codes and barcodes locally from a screenshot, a pin or an image file. Recognized links wait for confirmation before they open.": "在本機從截圖、貼圖或圖片檔案辨識文字、QR 碼和條碼。辨識出的連結在開啟前會先請求確認。",
        "Live captions can listen to system or app audio, a microphone, or both, so a headset user's replies can appear in the transcript. A resizable floating panel controls listening, translation and optional local recording.": "即時字幕可以收聽系統或應用程式音訊、麥克風，或同時收聽兩者，因此戴耳機的使用者發言也能進入轉寫。可調整大小的浮動面板負責收聽、翻譯和可選的本機錄製。",
        "Hide captions while sharing your screen, pause capture, review speaker labels and export a time-aligned bilingual transcript as SRT, Markdown or plain text.": "共享螢幕時隱藏字幕、暫停擷取、複核說話者標籤，並把對齊時間軸的雙語轉寫匯出為 SRT、Markdown 或純文字。",
        "Screenshot history, grouped sessions and output actions share the new workspace settings. External access, local commands and pin restoration stay off until you enable them.": "截圖歷史、分組工作階段和輸出動作共用新的工作區設定。外部存取、本機指令和貼圖還原預設關閉，需手動開啟。",
        "Drag-to-capture remains the screenshot default; existing shortcuts, default actions and capture tools keep working without the new precision or workspace features.": "截圖預設仍為拖曳後立即擷取；現有快速鍵、預設動作和擷取工具無需啟用新的精調或工作區功能即可繼續使用。",
        "External screenshot presets keep their authorization when a dated save subfolder such as %year/%month moves to the next day or month. Changing the save folder or subfolder pattern still requires confirming access again.": "當以日期命名的儲存子資料夾（如 %year/%month）跨日或跨月時，外部截圖預設不再遺失授權。變更儲存資料夾或子資料夾模式仍需重新確認存取。",
        "A clipboard-based screenshot preset uses the item it read even if the clipboard changes while the output editor is open.": "剪貼簿來源的截圖預設在輸出編輯器開啟期間即使剪貼簿變更，也會使用它已讀取的內容。",
        "Screenshot preset shortcuts use the same system-shortcut conflict check as other shortcuts, including the plist fallback and the function-key requirement.": "截圖預設快速鍵與其他快速鍵使用相同的系統快速鍵衝突檢查，包括 plist 後援和功能鍵要求。",
        "Screenshot copy and OCR destinations report success from Tina's own write, so copying something else during a slow save or recognition no longer marks the destination failed or drops recognized text.": "截圖複製與 OCR 目標以 Tina 自己的寫入結果判斷成功；儲存或辨識較慢時複製了別的內容，不再把目標標記為失敗或丟棄辨識文字。",
        "The screenshot element-capture exclusion list travels in settings backups again.": "截圖的元素擷取排除清單重新納入設定備份。",
        "Clearing screenshot history reports success once the index is committed, attempts every file cleanup and no longer reports a committed removal as failed.": "清除截圖歷史在索引提交後即回報成功，會嘗試清理每個檔案，不再把已提交的刪除回報為失敗。",
        "In the screenshot loupe, S toggles scrolling capture instead of nudging the pointer. S, A, D and W nudge only while a selection is being adjusted.": "在截圖放大鏡下，S 重新用於切換捲動截圖，而不再微調指標。僅在調整選取範圍時使用 S、A、D、W 微調。",
        "Screenshot presets that had external access before this update must confirm access once more, because the stored authorization now records the configured folder and subfolder pattern rather than a dated path. The external toggle stays off until it is turned on again.": "本次更新前已開啟外部存取的截圖預設需要重新確認一次存取，因為儲存的授權改為記錄設定的資料夾和子資料夾模式，而不是帶日期的路徑。重新開啟前，外部開關保持關閉。",

        // 3.18.1
        "Volume mixer uses less CPU while an app with an adjusted volume plays. Thanks to @yunusornek.": "調整過音量的應用程式播放聲音時，混音器使用的 CPU 資源更少。感謝 @yunusornek。",
        "Screen Recorder exports video faster when the encoder supports faster settings.": "螢幕錄製工具會在編碼器支援時使用更快的設定輸出影片。",
        "Tina no longer freezes when a background task saves a preference while the main thread is busy, including when quitting with Super Key enabled. Thanks to @the1pratik.": "主執行緒忙碌時，在背景儲存偏好設定不再導致 Tina 停止回應，包括啟用超級鍵後結束應用程式時。感謝 @the1pratik。",
        "On macOS 14 and 15, Quit on Close quits apps again when their last window closes, including apps that keep a hidden window after it closes. Thanks to @marcfusch, @wangsub0424-del, @yahav2305, @Renginiuveidrodis and @Xander-AJ.": "在 macOS 14 和 15 上，「關閉視窗時結束」能在最後一個視窗關閉後結束應用程式，即使程式還保留隱藏視窗。感謝 @marcfusch、@wangsub0424-del、@yahav2305、@Renginiuveidrodis、@Xander-AJ。",
        "With the Power automation on, a Keep Awake session set to stay on until you turn it off now ends when you unplug the Mac, including after the app restarts. Thanks to @yunusornek, @sjcorp, @Xander-AJ and @Nikhil-Nagendra.": "啟用電源自動化後，拔除電源會結束無限期的保持喚醒工作階段，重新啟動應用程式後也適用。感謝 @yunusornek、@sjcorp、@Xander-AJ、@Nikhil-Nagendra。",
        "Clicking an app in the Dock no longer moves all of its windows to the top of the App Switcher list, only the one that takes focus. Thanks to @iva-zhu and @Roconx.": "在 Dock 點按應用程式時，應用程式切換器只會將取得焦點的視窗移到列表頂端。感謝 @iva-zhu、@Roconx。",
        "New File now shows up in Finder on network shares and external disks, including ones connected after the app starts. Thanks to @nimakarimi97 and @tgo-dl.": "Finder 的「新增檔案」現可用於網路共享與外接磁碟，包括啟動後才連接的卷宗。感謝 @nimakarimi97、@tgo-dl。",
        "Cleaner opens a group with thousands of files right away instead of freezing the app. A group shows its 100 largest files first, with a row to show more, and its checkbox shows a dash when only part of the group is selected. Thanks to @SlimeNull.": "清理工具開啟含數千個檔案的群組時不再停頓。每組先顯示最大的 100 個檔案，可按需查看更多。部分選取時，群組註記框會顯示短橫線。感謝 @SlimeNull。",
        "When macOS refuses to turn a display back on, Tina keeps trying on the next wake or lid opening and no longer turns that display off again. Thanks to @araba-u and @Revita1ize.": "若 macOS 拒絕重新開啟顯示器，Tina 會在下次喚醒或開蓋時重試，且不會再次關閉該顯示器。感謝 @araba-u、@Revita1ize。",
        "With the Dynamic Island volume indicator on, volume keys pressed while the sound is muted continue from the level it had, as macOS does, instead of starting from zero. Thanks to @chanmuzi and @mirctn.": "開啟動態島音量指示器後，靜音時按音量鍵會從靜音前的音量開始調整，與 macOS 一致。感謝 @chanmuzi、@mirctn。",
        "The icons in the Finder New File menu are white in Dark Mode instead of black and hard to see. Thanks to @hexwarrior6 and @mrallanklein.": "深色模式下，Finder「新增檔案」選單的圖像改用白色，更容易看清。感謝 @hexwarrior6、@mrallanklein。",
        "App Switcher lists the Premiere Pro project window, and Window Layout shortcuts and the green button work on it. Thanks to @Flittis and @raulpop8.": "應用程式切換器能列出 Premiere Pro 專案視窗，視窗佈局快速鍵和綠色按鈕也能操作該視窗。感謝 @Flittis、@raulpop8。",
        "Dock Preview, App Switcher and Command Bar also skip the Feishu and Lark watermark overlay when the app's windows are on another desktop or in full screen. Thanks to @guoyida.": "即使飛書和 Lark 的視窗位於其他桌面或處於全螢幕模式，Dock 預覽、應用程式切換器和指令列也會略過浮水印覆蓋層。感謝 @guoyida。",
        "Screen Recorder saves 30 fps recordings at 30 fps and preserves 60 fps recordings even after long stretches with no motion.": "螢幕錄製工具會以每秒 30 格儲存按此影格率錄製的影片。即使畫面長時間靜止，每秒 60 格的錄影仍會保留原有影格率。",

        // 3.17.5
        "Closing Settings releases its content and menu bar preview caches, keeps the window's position, size and selected page, and stops permission and secure-input polling until it reopens. Thanks to @fang2401.": "關閉設定視窗時會釋出其內容與選單列預覽快取，保留視窗位置、尺寸與目前頁面，並停止權限與安全輸入輪詢，重新開啟後恢復。感謝 @fang2401。",
        "Menu Bar Organizer restores its saved layout at startup instead of treating the first screen notification as a display change, tolerates small status-item jitter, and logs why a restore was skipped when Accessibility permission is missing. Thanks to @fang2401.": "選單列整理器啟動時還原已儲存的版面，不再把首次螢幕通知當作顯示器變更；容忍狀態列圖示的輕微抖動，並在缺少輔助使用權限而略過還原時記錄原因。感謝 @fang2401。",
        "Self-updates replace the app from a private staging directory, so Finder no longer registers a temporary copy of the New File extension and shows duplicate submenus after updating.": "自動更新改為從私有暫存目錄替換應用程式，Finder 不再註冊暫存副本中的「新建檔案」延伸功能，更新後也不會出現重複的選單項目。",

        // 3.17.4
        "Menu Bar Organizer stays collapsed when other apps restart or resize the Dock without changing physical displays, tolerates minor upward status-item jitter, and automatically re-collapses after real display topology changes or system wake.": "修復其他應用程式重啟或 Dock 尺寸變化觸發螢幕參數通知以及狀態列圖示輕微上移抖動導致選單列整理器自動展開的問題，並在真實顯示器拓撲變更或系統喚醒後自動恢復收合。",
        "Hardened Menu Bar Organizer safety and layout reliability: guarded window ID conversions against integer overflow, serialized native drag gestures with guaranteed cleanup on lock/sleep/Space changes, prevented multi-item apps like Control Center from colliding or losing offline items, added post-apply placement verification and multi-display scoping, improved slow popover tracking, and stopped async update checks from lingering in main-thread watchdog breadcrumbs.": "全面強化選單列整理器安全性與版面可靠性：防止視窗編號整數溢位當機、統一序列執行原生拖曳並在鎖定螢幕/休眠/切換 Space 時自動清理、修復控制中心等多圖示應用程式串項與離線項目遺失、補齊套用後整體複核與雙螢幕歸屬隔離、最佳化慢速彈窗辨識與復位，並避免非同步更新檢查殘留主執行緒卡頓歸因。",

        // 3.17.3
        "Menu Bar Organizer stays collapsed when macOS hides the menu bar in full screen or auto-hide mode instead of misreading the off-top control window as broken placement and unfolding.": "修復全螢幕或自動隱藏選單列時，選單列整理器將上滑收起的圖示誤判為版面異常並自動展開的問題。",
        "Eliminated false-positive main-thread hang warnings during native menu, drag, and modal panel tracking, and removed redundant post-launch feature sync passes caused by asynchronous initial permission seeding.": "消除開啟原生選單、拖曳或模態視窗時的主執行緒卡頓誤報，並同步初始化啟動權限狀態以消除啟動後的重複全量功能同步。",

        // 3.17.2
        "Added local owner-only rolling diagnostic logs (~/Library/Logs/<bundle id>/) with gzip rotation, 7-day / 10 MB auto-pruning, unified performance tracing, zero-idle main-thread hitch monitoring, and Menu Bar Organizer expansion reason logging.": "新增僅目前使用者可讀的本機滾動診斷日誌（~/Library/Logs/<bundle id>/），支援分級限頻、gzip 自動壓縮輪轉、7 天 / 10 MB 自動清理、統一效能追蹤、零空轉主執行緒卡頓監控以及選單列整理器自動展開原因日誌。",

        // 3.17.1
        "Clicking a card in the clipboard history bottom bar now selects it, and double-clicking pastes it into the previous app; ⌘F expands the search field and focuses it while keeping the current query. Thanks to @fang2401.": "點按剪貼簿記錄底部列的卡片即可選取，雙擊會將其貼回原應用程式；按 ⌘F 會展開並聚焦搜尋框，同時保留目前查詢內容。感謝 @fang2401。",

        // 3.17.0
        "Organize clipboard history into custom collections with custom colors and SF Symbol icons; items in collections are preserved across history limits, retention cleanup, and duplicate copies, and can be filtered across the bottom bar, list mode, and menu bar panel.": "剪貼簿記錄新增自訂合集收藏，支援自選顏色與 SF Symbol 圖示；加入合集的項目不受記錄上限、過期清理與重複複製影響，並可在底部列、列表模式與選單列面板中依合集篩選。",
        "Upgraded the bottom clipboard bar with a PastePal-style collection strip, drag-to-collection archiving, content type filters, pin-to-stay-open mode, ⌘[/⌘] and ⌃Tab/⇧⌃Tab collection switching, and clearer selection highlights while searching.": "升級底部剪貼簿卡片列，新增 PastePal 風格合集標籤列、拖曳卡片至合集收藏、內容類型篩選、固定常駐開關、⌘[/⌘] 與 ⌃Tab/⇧⌃Tab 合集切換，並在搜尋時保持清晰選取突顯。",
        "Streamlined Clipboard settings by grouping core options, collection management, and storage controls while collapsing advanced and privacy options by default.": "精簡了剪貼簿設定頁結構，聚焦核心設定、合集管理與儲存清理，預設收合進階與隱私選項。",
        "Formatted newly imported TOTP verification accounts as Issuer - emailPrefix, removed redundant issuer and shortcut caption rows, and added hover tooltips for truncated account names.": "新匯入的 TOTP 驗證碼帳號預設依「供應商 - 信箱前綴」命名，移除多餘的供應商與快捷鍵提示列，並在名稱過長省略時支援滑鼠懸停檢視完整名稱。",
        "Reduced app bundle and DMG installer size by removing unused highlight media, optimizing release build size and stripping binaries, deduplicating icon assets, and using LZMA compression for DMG packaging.": "大幅最佳化安裝套件與應用程式體積：清理未使用的引導媒體資源、啟用體積最佳化與符號剝離、複用圖示素材並對 DMG 安裝套件改用 LZMA 壓縮。",

        // 3.16.0
        "Assign per-account global paste shortcuts in TOTP Authenticator to paste the current verification code directly, and import accounts offline from local QR code image files.": "TOTP 驗證器支援為單一帳號設定全域貼上快捷鍵直接貼上目前驗證碼，並支援從本機 QR 碼圖片檔案離線匯入帳號。",
        "Show a non-activating floating indicator HUD when switching input sources or activating apps in Auto Input Source, with caret-anchored or screen placement and configurable style, size, and duration.": "自動切換輸入法新增非搶焦浮動切換指示 HUD，支援跟隨輸入游標或螢幕/視窗位置顯示，並可自訂樣式、尺寸與停留時長。",
        "Upgraded the Menu Bar Organizer layout editor with Ice-style visual layout bars for Visible, Hidden, and Always Hidden sections, live cross-section drag reordering, native-aspect icon previews, menu bar backdrop sampling, and instant hover tooltips.": "選單列圖示整理版面編輯器升級為 Ice 風格視覺化版面列，支援常顯、隱藏與永遠隱藏區跨區即時拖曳重排、原生比例圖示預覽、選單列背景明暗取樣與即時懸停提示。",
        "Streamlined Auto Input Source settings into a simpler layout.": "精簡了自動切換輸入法設定頁版面，設定更清晰直覺。",
        "Hosts Profiles editor now aligns its document width to the visible viewport (excluding the line-number ruler and insets) and enables word wrap by default.": "hosts 設定編輯器現在會依扣除行號列與內距後的可見視口對齊文件寬度，並預設開啟自動換行。",

        // 3.15.0
        "View the live /etc/hosts file from a permanent read-only System Hosts item in Hosts Profiles, with copy, refresh, find (⌘F), and highlighted managed-block boundaries.": "hosts 設定左側頂部常駐唯讀的「系統 Hosts」項目，即時顯示目前已生效的 /etc/hosts 內容，支援複製、重新整理、尋找（⌘F）與託管區塊邊界突顯。",
        "Edit hosts profiles in a dedicated monospaced code editor with line numbers, syntax highlighting for IP addresses, host names, comments, and managed blocks, ⌘/ comment toggling, ⌥↑/⌥↓ line moving, optional word wrap, clickable validation errors, and a live status bar.": "新增專用 hosts 等寬程式碼編輯器，支援行號列、IP/主機名稱/註解/託管區塊語法突顯、⌘/ 切換註解、⌥↑/⌥↓ 移動行、自動換行切換、點擊錯誤行跳轉與底部狀態列。",
        "Redesigned Hosts Profiles in Settings and the menu bar panel with SwitchHosts-style toggle switches that update /etc/hosts immediately without extra Apply or Restore buttons; saving (⌘S) applies immediately when a profile is enabled and stays local when disabled.": "參考 SwitchHosts 重構設定頁與選單列面板的 hosts 設定互動：改用右側撥動開關，切換即生效，移除多餘的套用與還原按鈕；編輯時按 ⌘S 儲存，開關開啟時立刻生效，關閉時僅儲存至本機。",
        "After one administrator approval, Tina grants the current account a macOS ACL on /etc/hosts (keeping 0644 root:wheel) so subsequent switches and saves apply without repeated password prompts.": "首次管理者授權後透過 macOS ACL 為目前使用者授予 /etc/hosts 寫入權限（同時維持 0644 root:wheel），後續開關切換與儲存直接生效，不需重複輸入密碼。",

        // 3.14.0
        "Persist your Menu Bar Organizer layout across restarts and toggles with a drag-and-drop Visible, Hidden, and Always Hidden editor in Settings.": "選單列圖示整理支援在設定中透過拖曳視覺化編輯常顯、隱藏與永遠隱藏區，並持久保存版面設定，關閉再開啟或重新啟動後自動還原。",
        "Customize the Menu Bar Organizer toggle icon with arrow, ellipsis, dot, or any SF Symbol.": "選單列圖示整理的收合開關圖示支援自訂為箭頭、省略號、圓點或任一 SF Symbol。",
        "Brightened the Apple menu logo presets and switched its Settings row icon to the Apple logo.": "最佳化 Apple 選單標誌內建樣式的配色亮度，並將設定項目圖示改為 Apple 標誌。",
        "Clicking Show Tina’s icon no longer rebuilds an already-visible status item or breaks Menu Bar Organizer layout validation.": "按一下「顯示 Tina 圖示」不再無條件重建已可見的狀態列圖示，避免破壞選單列圖示整理的分隔線版面。",

        // 3.13.0
        "Search the Features page by name or description and open matching settings.": "在「功能」頁面依名稱或說明搜尋，並開啟相符的設定。",
        "Finder’s New File toolbar button opens a folder chooser so you can confirm where the document goes.": "點一下 Finder 工具列中的「新增檔案」會開啟資料夾選擇器，讓你確認文件的儲存位置。",
        "Restore a removed New File toolbar button from Finder settings, with guided steps when Finder needs you to finish the placement.": "在 Finder 功能設定中復原已移除的「新增檔案」工具列按鈕。如果需要在 Finder 中手動放置按鈕，Tina 會顯示操作步驟。",

        // 3.18.0
        "Clicking a reading in the combined menu bar item opens the panel again, so the panel stays within reach when the app icon is hidden. To open a reading's details instead, turn on “Click a metric to open its details” in Monitor settings. Thanks to @Memphizzz, @Valexander7 and @meng-zui.": "點按選單列組合項目中的讀數會再次開啟面板，即使隱藏了應用程式圖示也能使用面板。若要開啟對應詳情，請在監控設定中啟用「點按指標以開啟詳情」。感謝 @Memphizzz、@Valexander7、@meng-zui。",
        "With “Hide content in full screen” on, Dynamic Island no longer hides in the middle of a file drag, so the place to drop the file stays put. App Switcher also keeps Command-Tab while you drag. Thanks to @Valexander7 and @yusrmuttaqien.": "啟用「全螢幕時隱藏內容」後，拖移檔案時動態島會保持可見，放置位置也會保持穩定。拖移時仍可用 Command-Tab 切換應用程式。感謝 @Valexander7、@yusrmuttaqien。",
        "On macOS 27, Dynamic Island opens again by click, swipe or hover when a menu bar item sits at the edge of the notch or behind it. This also holds with “Show outline”, a wider “Notch fit” or “Hide gap below notch” turned on. Thanks to @signingoff-dubey and @Acfufu.": "在 macOS 27 上，即使選單列項目位於瀏海邊緣或後方，仍可點按、滑動或暫留來開啟動態島。啟用外框、加寬瀏海貼合範圍或隱藏瀏海下方間隙時也適用。感謝 @signingoff-dubey、@Acfufu。",
        "The menu bar panel closes when you click outside it while the Quick toggles tab is open. Thanks to @signingoff-dubey.": "開啟快速切換分頁時，點按選單列面板外部即可關閉面板。感謝 @signingoff-dubey。",
        "On macOS 27, Dynamic Island in the Notch shape closes with its animation again when it has no activity to show, instead of snapping shut. Thanks to @baniatoren, @Valexander7 and @suhrudsh.": "在 macOS 27 上，瀏海形動態島在沒有活動時會恢復關閉動畫。感謝 @baniatoren、@Valexander7、@suhrudsh。",
        "With Focus follows mouse on, a window you close while the pointer is over it stays closed. Thanks to @Okungurov.": "啟用焦點跟隨滑鼠時，即使游標還在視窗上，關閉的視窗也會保持關閉。感謝 @Okungurov。",
        "Opening the menu bar panel over a full-screen app no longer switches to a desktop. Settings opens on the Space you are looking at, including over a full-screen app, and its dropdowns open there too. Thanks to @jng011.": "在全螢幕應用程式上開啟選單列面板時會留在目前空間。設定視窗及其中的下拉式選單也會在目前空間開啟。感謝 @jng011。",
        "Pushing a dragged file against the top of the screen makes macOS open Mission Control, which hid Dynamic Island and its Shelf from under the file. The island now stays while you hold a file over it, and hides once the file is dropped or moved away.": "將拖移中的檔案推到螢幕頂端觸發指揮中心時，動態島及其暫存架會繼續顯示，直到放下或移開檔案。",
        "A resting Dynamic Island stays in view and keeps its sides when menu bar items sit under it. It steps aside only for the item under the pointer and opens on hover everywhere else. Thanks to @ABHutton and @dusts916.": "選單列項目位於靜止的動態島下方時，動態島會保持可見及兩側形狀，僅為游標下方的項目讓出空間，其他位置仍可暫留開啟。感謝 @ABHutton、@dusts916。",
        "The keyboard and mouse buttons keep working in every app while Tina is busy, such as right after the display wakes. Thanks to @GeezusChrotch and @nxbeeeel.": "Tina 忙碌時，例如顯示器剛喚醒後，所有應用程式中的鍵盤和滑鼠按鍵仍可正常運作。感謝 @GeezusChrotch、@nxbeeeel。",
        "Swipe sideways with two fingers across the top of the open Dynamic Island to change pages. The same gesture works on the page itself outside the music player, where swipes still change tracks. Thanks to @itsonlyjames and @ilim-cell.": "在展開的靈動島頂部用兩指橫向滑動即可切換頁面。頁面內也支援此手勢，音樂播放器內橫向滑動仍用於切歌。感謝 @itsonlyjames 和 @ilim-cell。",
        "With Click to open, turn on Close when the pointer leaves to close Dynamic Island after your chosen delay. Thanks to @daifuku700 and @suhrudsh.": "使用「點按開啟」時，可開啟「指標離開時關閉」，讓靈動島按所選延遲自動關閉。感謝 @daifuku700 和 @suhrudsh。",
        "Give the closed Dynamic Island a glass background and adjust its transparency and frost. The glass darkens on hover, and Reduce Transparency keeps the background solid. Thanks to @In-Vitr0.": "收合的靈動島可使用玻璃背景，並調整透明度和磨砂程度。指標懸停時玻璃會變暗，啟用「降低透明度」時背景保持不透明。感謝 @In-Vitr0。",
        "Turn on Show levels at the bottom to see volume, brightness and keyboard light readings below the open Dynamic Island page. The reading stays in the top row when there is too little room or you are choosing a file drop destination. Thanks to @elchuckobar.": "開啟「在底部顯示讀數」後，展開的靈動島會在頁面下方顯示音量、亮度和鍵盤背光讀數。空間不足或選擇檔案拖放目的地時，讀數仍顯示在頂列。感謝 @elchuckobar。",
        "Port Manager lists local UDP ports without a connected peer alongside listening TCP ports. Thanks to @bebricoOOOOOOf.": "連接埠管理器除了監聽中的 TCP 連接埠，也會列出未連線到對端的本機 UDP 連接埠。感謝 @bebricoOOOOOOf。",
        "Copy an image file in Finder, then open it in the Screenshot Editor from clipboard history. Thanks to @samanyudas.": "在 Finder 中複製影像檔案後，可從剪貼簿記錄用截圖編輯器開啟。感謝 @samanyudas。",
        "Join Zoom, Teams and Google Meet calls from the Dynamic Island calendar. An optional Join button stays available during the meeting. Thanks to @samueljim.": "可從靈動島行事曆加入 Zoom、Teams 和 Google Meet 會議。可選擇在會議進行期間保留「加入」按鈕。感謝 @samueljim。",
        "Copy text from screen now has separate shortcuts for copying text and reading QR codes. Select an area to copy its text or QR contents. If the QR code contains a web link, you can open it from the confirmation. Thanks to @vabhinavrao.": "螢幕取字和掃描 QR 碼現在各有獨立快捷鍵。選取螢幕區域即可複製文字或 QR 碼內容。若 QR 碼包含網頁連結，可從確認提示直接開啟。感謝 @vabhinavrao。",
        "Add a description to a clipboard history item from its menu. You can find the item by its description in clipboard history or the Command Bar, even after you copy it again. Thanks to @victorioustr.": "可從剪貼簿記錄項目的選單新增說明。再次複製該項目後，仍可在剪貼簿記錄或命令列按說明搜尋。感謝 @victorioustr。",
        "Record Mac audio, microphone input or both without recording the screen. If you quit during recording or the save folder is unavailable, you can recover the recording in Screen Recorder settings. Thanks to @fakepooh.": "可單獨錄製 Mac 系統音訊、麥克風輸入或兩者，無須錄製螢幕。如果錄製期間結束 App 或無法存取儲存資料夾，可在螢幕錄製設定中復原錄音。感謝 @fakepooh。",
        "Window Layout shortcuts skip checking running apps when there are no saved placements. Saved placements stay tied to their original window even when macOS cannot report the process start time. Thanks to @iva-zhu.": "沒有已儲存的視窗位置時，視窗佈局快捷鍵會略過對執行中 App 的檢查。即使 macOS 無法提供程序啟動時間，儲存的位置也仍與原視窗關聯。感謝 @iva-zhu。",
        "Keep Awake stays off if macOS refuses to keep the Mac or its display awake. A failed request also releases any partial sleep protection. Thanks to @D4NH.": "如果 macOS 拒絕阻止 Mac 或顯示器進入睡眠，「保持喚醒」會維持關閉。要求失敗時也會解除已部分啟用的睡眠保護。感謝 @D4NH。",
        "The menu bar stays responsive while Tina checks calendar access at launch or after returning from System Settings. Thanks to @shaswat28.": "Tina 在啟動時或從「系統設定」返回後檢查行事曆存取權限，選單列仍可正常回應。感謝 @shaswat28。",
        "Clicking a Dynamic Island notification brings its hidden system banner back on screen so macOS can open the conversation. If the banner has expired or changed, Tina opens the source app when available. Thanks to @IORosuOI for diagnosing the offscreen banner.": "點按靈動島通知時，隱藏的系統橫幅會重新顯示，讓 macOS 開啟對應的對話。如果橫幅已過期或已變更，Tina 會嘗試開啟來源 App。感謝 @IORosuOI 找出橫幅移出螢幕的問題。",
        "When Open on hover is off, notification banners in Dynamic Island expire even if the pointer rests on them. With it on, hovering opens the full message. Thanks to @iva-zhu and @itzmail.": "關閉「懸停時開啟」後，即使指標停在靈動島通知橫幅上，橫幅也會準時消失。啟用該選項時，懸停會展開完整訊息。感謝 @iva-zhu 和 @itzmail。",
        "New Track previews stay centered around the camera when a title or artist name is long. Text that does not fit scrolls within the preview, or ends in an ellipsis when Reduce Motion is on. Thanks to @akshithambekar and @YuvanMichaelVivenzi.": "歌曲名稱或藝人姓名較長時，新歌曲預覽仍會以相機為中心。放不下的文字會在預覽中捲動，開啟「減少動態效果」後則以刪節號結尾。感謝 @akshithambekar 和 @YuvanMichaelVivenzi。",
        "Clicking or dragging a Dynamic Island slider now applies the final value once, including for playback and volume. Thanks to @benjaminbourlet.": "點按或拖動靈動島滑桿時，最終值只會套用一次，播放進度和音量也一樣。感謝 @benjaminbourlet。",
        "Agent activity picks up a known Codex conversation when it resumes after days of inactivity. Thanks to @pravindurgani.": "暫停數天後恢復已知的 Codex 對話時，代理程式活動會重新追蹤它。感謝 @pravindurgani。",
        "Disk Image Installer prompts accept clicks and keyboard input while another app is in full screen. Thanks to @erdmee.": "其他 App 在全螢幕時，磁碟映像安裝程式的提示也能接收點按和鍵盤輸入。感謝 @erdmee。",
        "Extra Brightness hides its overlay while the macOS screenshot picker is open so you can select the window underneath. The boost returns as soon as selection ends, including when screen recording starts. Thanks to @morhaf-ko.": "開啟 macOS 截圖選擇器時，額外亮度會隱藏覆蓋層，讓你選取下方的視窗。選取結束後會立即恢復額外亮度，開始錄製螢幕時也是如此。感謝 @morhaf-ko。",
        "Dragging a playing app’s volume through 100% in the mixer keeps its audio playing. An explicit reset at 100% restores direct playback when the app uses the default output. Thanks to @Mahmutakin99.": "在混音器中把正在播放的 App 音量拖過 100% 時，聲音會繼續播放。若 App 使用預設輸出，主動重設為 100% 會恢復直接播放。感謝 @Mahmutakin99。",
        "The window switcher skips the watermark overlay in Feishu and Lark while keeping their other windows available. Thanks to @iva-zhu.": "視窗切換器會略過飛書和 Lark 的浮水印覆蓋層，其他視窗仍可切換。感謝 @iva-zhu。",
        "Scroll while dragging to select text in Scratchpad, both in its floating window and in Dynamic Island. Thanks to @Bald-M.": "便箋支援一邊拖動選取文字一邊捲動，浮動視窗和靈動島內都可使用。感謝 @Bald-M。",
        "Switching media tools clears incompatible files. Each workspace keeps its own selection and trim range, and Run Again uses the files shown there. Thanks to @xandev641.": "切換媒體工具時會清除不相容的檔案。各工作區獨立保留選取項目和裁剪範圍，「重新執行」會使用目前顯示的檔案。感謝 @xandev641。",
        "A resting Dynamic Island lets menu bar items receive their clicks and drags, including on displays that show a copy of the island. Thanks to @qfmmx.": "靈動島收合閒置時，選單列圖示可正常接收點按和拖動。顯示靈動島副本的顯示器同樣適用。感謝 @qfmmx。",

        // 3.12.0
        "Open hidden icons from the Menu Bar Organizer in a floating bar below the menu bar.": "在選單列下方的浮層中開啟「選單列圖示整理」中的隱藏圖示。",
        "Turn on Floating bar in Settings → General → Menu Bar and grant Accessibility and Screen Recording. Use the organizer’s arrow or shortcut to show hidden icons below the menu bar. Click an icon to open its original menu or action. Tina returns the icon to the hidden section after the menu closes.": "在「設定 → 一般 → 選單列」開啟「隱藏圖示浮層」，並授予輔助使用和螢幕錄製權限。按一下整理器的箭頭或使用快速鍵，即可在選單列下方顯示隱藏圖示。按一下圖示可開啟原生選單或觸發原有動作。選單關閉後，Tina 會將圖示放回隱藏區。",
        "The Menu Bar Organizer positions the floating bar around a pinned Dynamic Island. If Tina lacks permission or cannot confirm the display or a safe position, it opens the hidden section in the system menu bar.": "選單列圖示整理會讓浮層避開已固定的動態島。如果缺少權限，或無法確認圖示所在的顯示器或安全位置，Tina 會改用系統選單列展開隱藏區。",
        "Closing Tina during a temporary menu bar item move gives the organizer time to restore the item and releases any drag still in progress before quitting.": "如果在選單列圖示暫時移動期間關閉 Tina，整理器會在結束前嘗試將圖示放回原位，並結束尚未完成的拖移。",

        // 3.11.0
        "Group status icons in the menu bar and choose a new look for the Apple menu logo.": "將選單列圖示分組，並為 Apple 選單標誌選擇新的樣式。",
        "Install Menu Bar Organizer from Settings → Features, then turn it on in General → Menu Bar. Hold Command and drag icons into visible, hidden, or always-hidden sections. Use the chevron or a custom shortcut to toggle the hidden section. The organizer is available on macOS 14 through 26.": "在「設定 → 功能」安裝「選單列圖示整理」，再到「一般 → 選單列」啟用。按住 Command 拖曳圖示，將它們移到可見、隱藏或永遠隱藏區。點擊箭頭或使用自訂快速鍵切換隱藏區。適用於 macOS 14 至 26。",
        "Choose an Apple menu logo style in Settings → General → Menu Bar. Pick classic rainbow, chrome, silver glass, blue glass, the frontmost app icon, a battery indicator, or a custom color, emoji, or image. GIFs use the first frame. Choosing System restores the standard logo.": "在「設定 → 一般 → 選單列」選擇 Apple 選單標誌樣式。可選經典彩虹、鍍鉻金屬、銀色玻璃、藍色玻璃、目前 App 圖示、電量指示器、自訂顏色、Emoji 或影像。GIF 使用第一個影格。選擇「系統」即可恢復原本的標誌。",
        "Reopening Tina when its menu bar icon is missing reveals collapsed organizer sections before trying to restore the icon.": "Tina 的選單列圖示不見時，重新開啟 Tina 會先展開整理工具的收合區，再嘗試恢復圖示。",
        "The menu bar organizer expands its sections when divider placement can no longer be verified or Tina’s controls would become inaccessible.": "無法確認分隔線位置，或 Tina 的選單列控制項可能無法操作時，整理工具會展開各區。",

        // 3.10.0
        "Create documents in Finder, drag files out of the Command Bar, or open its emoji grid with a shortcut. The volume mixer can control apps such as the iOS Simulator. This update also improves the window switcher, menu bar readings, app removal and controls for displays and fans.": "在 Finder 中建立檔案，從命令列拖出檔案，或用快速鍵開啟表情符號格線。音量混音器可控制 iOS 模擬器等 App。本次更新也改善了視窗切換器、選單列讀數、App 解除安裝、顯示器及風扇控制。",
        "Create files from Finder’s New File menu using text, Office and iWork templates or your own files. Enable the Finder extension in System Settings. Thanks to @hexwarrior6 and @buylife.": "在 Finder 的「新增檔案」選單中，可使用文字、Office、iWork 範本或自己的檔案來建立檔案。請在系統設定中啟用 Finder 延伸功能。感謝 @hexwarrior6 和 @buylife。",
        "Drag a file from Command Bar search results into Finder to copy it with its original name, or into another app to attach it. Thanks to @Yeogibeom and @tevin-cole.": "將命令列搜尋結果中的檔案拖入 Finder，即可用原檔名複製。拖到其他 App 可加入附件。感謝 @Yeogibeom 和 @tevin-cole。",
        "Open the Command Bar emoji grid with its own shortcut, navigate with the arrow keys and choose from three tile sizes. Taking over the system picker’s shortcut requires confirmation. Thanks to @iva-zhu.": "用獨立快速鍵開啟命令列的表情符號格線，使用方向鍵瀏覽，並可選擇三種格子大小。接管系統表情符號面板的快速鍵前需要確認。感謝 @iva-zhu。",
        "Press Shift while dragging to open the Shelf beside the pointer. Turn this on in Shelf settings. Thanks to @cvrpierre.": "拖曳時按 Shift，可在指標旁開啟暫存架。請在暫存架設定中開啟此功能。感謝 @cvrpierre。",
        "Give an external monitor a name in Energy → Displays and use it to identify the monitor in brightness controls. This option is available for monitors the Mac can uniquely identify. Thanks to @Anest2009 and @asdafasgaed.": "在「能源 → 顯示器」中為外接顯示器命名，亮度控制會顯示這個名稱。此選項適用於 Mac 能唯一辨識的顯示器。感謝 @Anest2009 和 @asdafasgaed。",
        "Click between two points on a fan curve to add a point, then drag it to adjust the temperature and speed. Thanks to @emreertunc.": "按一下風扇曲線上的兩點之間可插入新點，再拖曳以調整溫度和轉速。感謝 @emreertunc。",
        "Choose Install all during setup to select every feature your Mac supports. You can change individual selections before continuing. Thanks to @xandev641.": "在初次設定中選擇「安裝全部」，即可選取這部 Mac 支援的所有功能。繼續前仍可調整各項選擇。感謝 @xandev641。",
        "The volume mixer groups audio processes without a regular app owner under Other / System audio. You can mute them, change their volume or route them to another output. Thanks to @KushagraIndurkhya and @btopn.": "音量混音器會將不屬於一般 App 的音訊程序歸入「其他／系統音訊」。可將其靜音、調整音量或切換輸出。感謝 @KushagraIndurkhya 和 @btopn。",
        "Click a reading in a combined menu bar item to see its details. Click another reading to switch, or the same one again to close it. Thanks to @wiggly-sheets.": "按一下合併選單列項目中的讀數可開啟詳細資料。按另一項可切換，再按同一項即可關閉。感謝 @wiggly-sheets。",
        "The Uninstaller app picker shows how much disk space each app uses. Hover over a row for the last-opened date, or sort by name, size or last use. Thanks to @anthonyonazure.": "解除安裝工具的 App 選擇清單會顯示各 App 的磁碟用量。將指標停在一列上可查看上次開啟日期，也可按名稱、大小或上次使用時間排序。感謝 @anthonyonazure。",
        "Window previews reuse decoded thumbnails, limit retained memory and release images under memory pressure. Thanks to @iva-zhu.": "視窗預覽會重複使用已解碼的縮圖，限制快取用量，並在記憶體不足時釋出影像。感謝 @iva-zhu。",
        "The window switcher keeps its search field inside the panel and readable on light backgrounds. In the icon-row layout, the field follows the selected preview. Thanks to @iva-zhu and @musaAmir.": "視窗切換器的搜尋欄會留在面板內，在淺色背景上也清楚可讀。使用圖示列版面時，搜尋欄會跟隨選取的預覽。感謝 @iva-zhu 和 @musaAmir。",
        "Brightness keys keep working on a monitor the system controls after the Mac wakes. If the system does not answer for the monitor right when the screen comes back, Tina now asks again a few times instead of settling for the monitor's own control, which some monitors lock, for example while showing HDR. Thanks to @Narangor.": "Mac 喚醒後，亮度鍵可繼續調整由系統控制的顯示器。若顯示器剛恢復時系統未回應，Tina 會重試幾次，避免直接改用某些顯示器在 HDR 等狀態下會鎖定的自帶控制。感謝 @Narangor。",
        "Copy remains available on screenshot previews. Copying again after Save and Copy reuses the saved file when it still matches the capture. Automatic copying skips duplicate work and respects a newer clipboard item. Thanks to @kieled.": "截圖預覽仍可使用「拷貝」。「儲存並拷貝」後再拷貝一次時，若已儲存的檔案仍與截圖相符，就會重複使用該檔案。自動拷貝會避免重複操作，並保留較新的剪貼板內容。感謝 @kieled。",
        "Shelf drag, sharing and file actions resolve slow or renamed files in the background. A delayed action follows the clicked item and expires when its panel closes. Thanks to @iva-zhu.": "暫存架會在背景解析拖曳、分享和檔案操作中回應緩慢或已重新命名的檔案。延遲執行的操作會針對原本點選的項目，並在面板關閉時失效。感謝 @iva-zhu。",
        "Mouse Navigation and Quit Protection can resume after macOS disables an input filter and the session becomes available again. Thanks to @iva-zhu.": "macOS 停用輸入過濾器後，滑鼠導覽和結束保護可在工作階段恢復可用時重新執行。感謝 @iva-zhu。",
        "Uninstalling or clearing permissions on a fresh install no longer fails over a fan helper that was never registered. Removal still waits if automatic fan control needs to be confirmed. Thanks to @reivorien.": "初次安裝後，解除安裝或清除權限不再因風扇輔助程式從未註冊而失敗。若需要確認風扇已回復自動控制，解除安裝仍會等待。感謝 @reivorien。",
        "Thanks to @Anest2009, @anthonyonazure, @asdafasgaed, @btopn, @buylife, @cvrpierre, @emreertunc, @hexwarrior6, @iva-zhu, @kieled, @KushagraIndurkhya, @musaAmir, @Narangor, @reivorien, @tevin-cole, @wiggly-sheets, @xandev641 and @Yeogibeom.": "感謝 @Anest2009、@anthonyonazure、@asdafasgaed、@btopn、@buylife、@cvrpierre、@emreertunc、@hexwarrior6、@iva-zhu、@kieled、@KushagraIndurkhya、@musaAmir、@Narangor、@reivorien、@tevin-cole、@wiggly-sheets、@xandev641 和 @Yeogibeom。",

        // 3.9.0
        "Save named window groups in Switcher settings and raise matching windows in the order you choose. Remove unavailable members from a group. Group data stays on this Mac.": "可在切換器設定中儲存命名的視窗群組，並依指定順序將符合的視窗帶到前景。可以從群組中移除無法使用的成員。群組資料僅儲存在這部 Mac 上。",
        "Typing Sounds plays optional keyboard and click sounds. Choose a bundled or imported sound pack, select an output device, adjust volume, and exclude individual apps.": "打字音效可選擇播放鍵盤聲和滑鼠點擊聲。你可以使用內建音效包或匯入自己的音效包、選擇輸出裝置、調整音量，並排除指定 App。",
        "Live captions offer optional on-device translation on macOS 15 and later for supported language pairs. The caption bar shows the original text while translation is pending or unavailable. Saved sessions and exports still use the original transcript.": "在 macOS 15 及更新版本上，即時字幕可為支援的語言組合啟用裝置端翻譯。等待翻譯或無法翻譯時，字幕列會顯示原文。儲存的工作階段和匯出檔案仍使用原始逐字稿。",
        "Prepare meeting notes from a saved caption session by exporting a local Markdown transcript. Tina shows a prompt with the file path and copies it when the clipboard is available. You decide whether to share the transcript.": "你可以將已儲存的字幕工作階段匯出成所用 Mac 上的 Markdown 逐字稿，藉此準備會議記錄。Tina 會顯示含檔案路徑的提示詞，並在剪貼板可用時加以複製。是否分享逐字稿由你決定。",
        "Caption session exports use distinct locations for separate sessions, even when their display names match.": "各字幕工作階段會匯出至各自的位置，即使顯示名稱相同也不會共用位置。",
        "When autosave is enabled, stopping Live Captions saves recognized lines in order, including final results that were still waiting to appear. Repeated phrases stay in the transcript.": "啟用自動儲存後，停止即時字幕時，已辨識的內容會依序儲存，包括尚未顯示的最終結果。實際重複說出的語句也會保留在逐字稿中。",
        "Caption history keeps files with invalid timing and skips them in the session list. You can retry failed saves, and exporting again preserves existing files and your edits.": "字幕記錄會保留時間資訊無效的檔案，但不會在工作階段清單中顯示。儲存失敗時可以重試，再次匯出也會保留現有檔案及其中的修改。",

        // 3.8.1-beta.1
        "Shortcut recording leaves keys that were already held with their original handlers, so mapped keys can release normally.": "錄製快速鍵時，已按住的按鍵仍由原本的處理邏輯接收，映射鍵因此可以正常放開。",
        "Launch Items can change future login behavior on macOS installations that provide stock system agents through Apple Cryptex links.": "即使 macOS 透過 Apple Cryptex 連結提供系統內建的啟動代理程式，也可以在啟動項目中變更自己的代理程式在之後登入時的狀態。",
        "The compact output picker now shows the same device-switch errors as the full mixer.": "精簡輸出選擇器現在會顯示與完整混音器相同的裝置切換錯誤。",

        // 3.8.0
        "Cleaner now finds older Xcode archives for manual review, includes a read-only System Data breakdown, and shows what each cleanup moved, freed, or left behind.": "清理工具現在會找出較舊的 Xcode 封存供手動檢查，提供唯讀的系統資料明細，並顯示每次清理搬移了哪些內容、釋放了多少空間、留下了哪些項目。",
        "Quick toggles add Dock auto-hide and locking, menu bar auto-hide, and Stage Manager.": "快速開關新增 Dock 自動隱藏、Dock 鎖定、選單列自動隱藏和幕前調度。",
        "The menu bar can show Wi-Fi status and output volume. Click the volume reading to open output controls even when the mixer section is hidden.": "選單列可顯示 Wi-Fi 狀態和輸出音量。即使隱藏了混音器區，也可點一下音量讀數開啟輸出控制。",
        "Launch Items lists launch agents and lets you manage your own agents for the current session or future logins. System items stay read-only.": "啟動項目會列出啟動代理程式，可管理自己的代理程式在本次工作階段或日後登入時的狀態。系統項目維持唯讀。",
        "macOS Settings Snapshot saves selected Dock, Finder, keyboard, and screenshot settings. Undo restores only the settings the last apply changed.": "macOS 設定快照可儲存部分 Dock、Finder、鍵盤和螢幕截圖設定。復原只恢復上次套用時實際變更的設定。",
        "Usage Statistics keeps daily screen time, app usage, and input counts on this Mac without storing what you type.": "使用統計會將每天的螢幕亮屏時間、App 使用時間和輸入次數儲存在這台 Mac，不記錄鍵入內容。",
        "Input Remapping maps one key or shortcut to another and supports single keys without modifiers.": "輸入重映射可將按鍵或快速鍵映射為另一個按鍵或快速鍵，支援不帶修飾鍵的單鍵。",
        "App Repair helps explain why an installed app will not open and offers a repair only after its signature and system security checks pass.": "App 修復可協助了解已安裝的 App 無法開啟的原因，僅在簽章和系統安全檢查均通過後提供修復。",
        "Automation rules turn one supported feature on or off on a schedule, when power or displays connect or disconnect, or when an app launches.": "自動化規則可在指定時間，或在電源、顯示器狀態變更或 App 啟動時，開啟或關閉一項受支援的功能。",
        "Keyboard Shortcuts shows shortcuts that could not be registered and lets you retry them from one page.": "鍵盤快速鍵頁面會顯示註冊失敗的快速鍵，並可在同一頁面重試。",

        // 3.7.4
        "The window switcher keeps the window you focused before the shortcut: it resolves a newly focused window before individual switching, honors focus outside its inventory, and keeps the focused source while switching app groups or while unrelated windows are discovered. Shortcuts stay live during an inventory refresh, and the all-window selection refreshes after a window is created.": "視窗切換器會保留按下快速鍵前聚焦的視窗：在逐視窗切換前先解析新聚焦的視窗，接受不在清單內的焦點，並在切換 App 群組或發現其他無關視窗時保留聚焦來源。清單重新整理期間快速鍵保持可用，建立視窗後全視窗選取會隨之重新整理。",
        "Microphone mute reports muted only after each adjustable input reads zero gain. Monitor speakers show mute only when the monitor confirms it, and mute controls are offered only on connections that can safely restore sound. The volume feedback sound stays on the output that was playing when the slider moved.": "麥克風靜音只有在每個可調輸入都讀到零增益後才會回報已靜音。顯示器揚聲器只有在顯示器確認靜音時才顯示靜音，並且只在能安全恢復聲音的連線上提供靜音控制。音量回饋音仍從滑桿移動時正在播放的輸出發出。",
        "Fan Control tracks hardware recovery that is still pending, shows why a safety stop happened, and keeps Apply disabled until system control is confirmed. A saved curve resumes only after a verified local stop, and the helper reserves its removal before unregistering so a new Apply cannot slip in.": "風扇控制會追蹤尚未完成的硬體恢復，說明安全停止的原因，並在確認系統控制之前保持「套用」不可用。只有在本機停止獲得驗證後才會恢復已儲存的曲線，輔助程式在登出前先保留移除，因此新的「套用」請求無法插入。",
        "Command Bar unit conversions keep compact compound results, carry a rounded quantity into the larger unit, and accept the uppercase conversion connector.": "命令列單位換算會保留精簡的複合結果，把四捨五入後的數量帶入較大單位，並接受大寫的換算連接詞。",
        "Screenshots keep Undo available while a caption is being edited, so a mistyped caption can be undone without closing the editor.": "編輯說明文字時截圖仍可使用還原，輸入錯誤的說明可以直接還原而不必關閉編輯器。",
        "Cleaner rechecks a login item before removal and leaves its plist in place when the executable cannot be confirmed gone or when moving it would require an administrator password.": "清理工具會在移除前再次檢查登入項目；如果無法確認執行檔已不存在，或移動它需要管理員密碼，就保留該 plist。",
        "Dynamic Island checks the space beside it again when a menu bar measurement is incomplete, instead of trusting a partial reading.": "選單列測量不完整時，Dynamic Island 會重新檢查其旁邊的可用空間，而不是採信部分讀數。",
        "AI Agents includes GPT-6.2 usage in API cost estimates, prices specialized models correctly, and reads split Cursor responses from their response metadata so trend costs are qualified.": "AI Agents 在 API 費用估算中包含 GPT-6.2 的用量，正確計算專用模型的單價，並從回應中繼資料讀取被拆分的 Cursor 回應，使趨勢中的費用帶有相應限定。",

        // 3.7.3
        "Microphone mute keeps its listeners across normal input changes, registers them again after the audio service restarts, and holds a requested mute on a device until that device comes back.": "靜音麥克風會在正常的輸入裝置變化後保留監聽，在音訊服務重新啟動後重新註冊，並在裝置重新出現前保持對該裝置的靜音請求。",
        "The window switcher waits until an interrupted session can be dismissed before it filters keys and clicks again after macOS pauses its input tap. Suspending the feature or installing a newer switcher supersedes a stale restart.": "視窗切換器在 macOS 暫停其輸入監聽後會等待被中斷的工作階段可以關閉，然後再恢復過濾按鍵和點擊。暫停該功能或安裝較新的切換器會取代已經過時的重啟。",
        "Volume keys on USB outputs without a compatible main volume control are handed to macOS when a reliable step or confirmation is not available, including fine repeats. Dynamic Island reports the level that same output confirmed.": "對於沒有相容主音量控制的 USB 輸出，當無法取得可靠的步進或確認時（包括精細重複），音量鍵會交還給 macOS 處理。Dynamic Island 會報告同一輸出確認的音量。",

        // 3.7.2
        "Built-in updates install again. Releases are self-signed, but the installer required an Apple-anchored Developer ID signature that no release could carry, so every attempt stopped at fail-dmg-verify. The disk image is now signed by the same certificate as the app, and the installer pins that certificate instead of a team ID. Releases up to 3.7.1 still need one manual install.": "內建更新恢復可用。發佈包使用自簽章，但安裝器原本要求帶 Apple 根信任的 Developer ID 簽章，而任何發佈包都無法具備，因此每次嘗試都停在 fail-dmg-verify。現在磁碟映像與應用程式使用同一張憑證簽署，安裝器固定該憑證而不是團隊 ID。3.7.1 及更早的版本仍需手動安裝一次。",
        "The fan-control helper's XPC peer requirement pins the signing certificate of the running app instead of a Developer ID team, matching how releases are actually signed.": "風扇控制輔助程式的 XPC 對端要求改為固定正在執行中的應用程式簽章憑證，而不是 Developer ID 團隊，與實際發佈簽章方式一致。",

        // 3.7.1
        "Dynamic Island AI Agents count Cursor token usage from a dated response with usage counts in a local transcript. Cursor plan credits are still not read from the network.": "Dynamic Island 的 AI Agents 會從本機記錄中帶日期和使用量統計的回應裡統計 Cursor token 用量。Cursor 方案額度仍不會從網路讀取。",
        "Cleaner keeps preferences, support files and caches it can match to audio plugins installed in the standard plugin folders, and checks again before moving a selected item to the Trash.": "清理工具會保留能對應到標準外掛程式資料夾中已安裝音訊外掛程式的偏好設定、支援檔案和快取，並在將所選項目移到垃圾桶前再次檢查。",

        // 3.7.0 Added
        "Window pinning: keep any window visible above other apps as a live, resizable mirror. Pinned windows follow their source, pause while minimized, on another Space or fully covered, and hand control back to the real window on click or hover. The feature is installed from the Hub, uses Screen Recording and Accessibility, and its settings join Settings backup.": "視窗固定：將任意視窗作為可調整大小的即時鏡像，始終保持在其他應用程式之上。固定的視窗會跟隨來源視窗，在來源視窗最小化、位於其他空間或被完全遮蓋時暫停，並在點擊或懸停時把控制權交還真實視窗。該功能從功能中心安裝，需要螢幕錄製和輔助使用權限，其設定會納入設定備份。",
        "Live captions: turn the sound your Mac is playing into on-screen captions with on-device Speech recognition, a draggable click-through caption bar, a menu bar indicator and a global shortcut. Sessions are saved locally and can be exported as SRT, Markdown or plain text, copied, or removed, and captions stop cleanly when a screen recording starts because the two cannot share the system audio tap.": "即時字幕：用裝置端語音辨識把 Mac 正在播放的聲音變成螢幕字幕，並提供可拖曳、可點擊穿透的字幕列、選單列指示器和全域快速鍵。工作階段會儲存在本機，可匯出為 SRT、Markdown 或純文字，也可拷貝或刪除；由於兩者無法共用系統音訊擷取，螢幕錄製開始時字幕會乾淨地停止。",
        "Quick toggles can restart the Dock, the Finder, the menu bar or the third-party input method in use. Each row confirms first, explains what disappears for a moment, and reports whether the component came back. The input method row stays disabled with a reason when no third-party input method is running, and every action follows the Kill Process protection rules with no new permission or helper.": "快速開關可以重新啟動 Dock、Finder、選單列或正在使用的第三方輸入法。每一列都會先確認，說明會短暫消失的是什麼，並回報該元件是否恢復。沒有第三方輸入法執行時，輸入法一列會保持停用並說明原因；所有操作都遵循強制結束程序的保護規則，且不需要新的權限或輔助程式。",
        "Dynamic Island AI Agents now follow Cursor's live turns, project names and completion notices by reading its local agent transcripts, with no network requests and no plan credits read.": "Dynamic Island 的 AI Agents 現在透過讀取 Cursor 本機的 Agent 記錄，跟隨其實際工作階段輪次、專案名稱和完成通知，不發起網路請求，也不讀取方案額度。",

        // 3.7.0 Changed
        "Tina no longer builds services for features that are turned off when it launches, so startup does less work without changing what is available. Display recovery for screens a previous run left off still runs before the rest of launch.": "Tina 啟動時不再為已關閉的功能建置服務，因此啟動工作量更少，而可用功能不變。針對上次執行未恢復的顯示器的顯示恢復仍會在啟動的其餘步驟之前執行。",
        "Window gestures and edge snapping share one pointer tap, so a drag that needs both keeps an in-progress gesture and cancels a pending snap correctly when the drag is handed to macOS.": "視窗手勢與邊緣貼齊共用同一個指標監聽，因此同時需要兩者的拖曳會保留進行中的手勢，並在拖曳交還給 macOS 時正確取消待處理的貼齊。",
        "Microphone mute can follow an unmute made from a call app when the opt-in option in Settings → Quick panel is turned on. Mute enforcement stays the default.": "開啟「設定 → 快速面板」中的選用選項後，靜音麥克風可以跟隨通話 App 中執行的取消靜音。預設仍是強制執行靜音。",

        // 3.7.0 Fixed
        "Update checks ask the repository the app is built from, so they no longer fail against a renamed repository. A response GitHub rejects now reports its HTTP status instead of a placeholder.": "更新檢查會詢問應用程式建置時所用的儲存庫，因此在儲存庫改名後不再失敗。GitHub 拒絕的回應現在會回報其 HTTP 狀態，而不是預留內容。",
        "The post-update What's New window reads the changelog bundled with the app again, so it lists the changes made in every version between the previous install and the current one.": "更新後的「新功能」視窗重新讀取隨應用程式封裝的更新日誌，因此會列出上次安裝版本與目前版本之間每個版本的改動。",
        "Screen recording keeps the camera bubble in the editor preview and in every video, GIF and shared export by drawing it after the automatic zoom instead of baking it into the recording.": "螢幕錄製在自動縮放之後繪製相機泡泡，而不是把它烘焙進錄製內容，因此編輯器預覽以及每個影片、GIF 和共享匯出中都會保留相機泡泡。",
        "The live key row stays inside the recorded window or area, the key switch asks for Input Monitoring when it is turned on, and a missing grant is reported when recording starts instead of silently omitting the keys.": "即時按鍵列會保持在錄製的視窗或區域之內；按鍵開關開啟時會要求輸入監控權限；缺少授權時會在錄製開始時回報，而不是靜默省略按鍵。",
        "The screen-capture chooser offers full-screen recording, and a shortcut's recorder row is hidden while that shortcut is turned off.": "螢幕擷取選擇器提供全螢幕錄製；快速鍵關閉期間，該快速鍵的錄製器一列會隱藏。",
        "Fan control keeps a verified curve through a GPU power-down, retries a refused fan write while every fan still holds its target, and returns all fans to system control when a safe configuration cannot be verified. The panel reports a curve it could not restore.": "風扇控制在 GPU 斷電期間保持已驗證的曲線；在所有風扇仍保持目標轉速時重試被拒絕的風扇寫入；無法驗證安全設定時讓所有風扇回到系統控制。面板會回報無法恢復的曲線。",
        "Clipboard history prefers the text in a copy that also carries rich text, so copied spreadsheet cells keep their text and separators instead of becoming a preview image. Image and file copies are unchanged.": "剪貼簿記錄在同時帶有富文字的拷貝內容中優先取文字，因此拷貝的試算表儲存格會保留文字和分隔符號，而不會變成預覽圖片。圖片和檔案拷貝不受影響。",
        "Low disk space alerts repeat at most once every six hours per volume, with one earlier alert when free space drops below half the limit.": "磁碟空間不足提醒在每個卷宗上最多每六小時重複一次；當可用空間降到門檻的一半以下時會提前提醒一次。",
        "Super Key waits for a keyboard after login or wake instead of treating the missing mapping as refused, and captures F18 only once the mapping is written and read back.": "Super Key 在登入或喚醒後會等待鍵盤，而不再把缺少對應視為被拒絕；只有在對應寫入並讀回後才會擷取 F18。",
        "The window switcher hands ⌘Tab back to macOS while an exclusive full-screen game covers the display, and resumes suppression when the game leaves full screen.": "當獨佔全螢幕遊戲覆蓋顯示器時，視窗切換器會把 ⌘Tab 交還給 macOS；遊戲離開全螢幕後會恢復攔截。",

        // 3.6.0
        "Auto input source: assign an input method per app, with separate choices for the first activation after launch and later returns. Rules can be exported and imported as JSON, and a \"never switch\" list takes precedence over every rule.": "自動輸入來源：為每個 App 指定輸入法，並可分別為啟動後的首次啟用和之後回到應用程式設定選擇。規則可匯出和匯入為 JSON，「永不切換」清單優先於所有規則。",
        "Battery charge limit: Apple Silicon MacBooks can stop charging at a chosen level between 60% and 100%, resume 5 points below it and charge to full once on demand. Turning the feature off, quitting or a helper crash restores normal charging.": "電池充電上限：Apple 晶片 MacBook 可以在 60% 到 100% 之間選定的電量停止充電，低於該值 5 個百分點時恢復充電，並可依需求充滿一次。關閉該功能、結束應用程式或輔助程式當機都會恢復正常充電。",
        "Per-app scrolling: choose follow-global, off, or a custom step and speed for each app, invert scrolling for one app only, and return to the raw wheel while a chosen key is held.": "依 App 捲動：為每個 App 選擇跟隨全域、關閉，或自訂步進和速度；可只反轉某一個 App 的捲動；按住指定按鍵時恢復原始滾輪。",
        "Verification codes: standard TOTP codes in the menu bar panel and Quick panel, copied with one click, masked until the pointer rests on them and stored in the Keychain only.": "驗證碼：在選單列面板和快速面板中顯示標準 TOTP 驗證碼，一鍵拷貝，指標停留前保持隱藏，並且只儲存在鑰匙圈中。",
        "Window tiling: arrange every normal window on the current display as a balanced grid, by rows or by columns. Repeating the same action cycles to the next layout, and each row or column can hold 1–6 windows.": "視窗並排：把目前顯示器上的所有一般視窗按列或按欄排列成均衡格線。重複同一操作會循環切換下一種版面，每列或每欄可容納 1–6 個視窗。",
        "Displays presets: save resolution, brightness, display volume and mute, and the main display, then restore them from the panel, a shortcut, or automatically when a display connects or disconnects, with a report of anything that could not be restored.": "顯示器預設：儲存解析度、亮度、顯示器音量和靜音狀態以及主顯示器，然後可從面板、快速鍵恢復，或在顯示器連接、中斷時自動恢復，並回報任何無法恢復的項目。",
        "Keystroke overlay for screen recording: show the keys being pressed in a corner or beside the pointer, with three sizes, a dwell time and light or dark appearance, included in the editor preview and in video and GIF exports.": "螢幕錄製的按鍵顯示：在角落或指標旁顯示正在按下的按鍵，提供三種大小、停留時間和淺色或深色外觀，並會出現在編輯器預覽以及影片和 GIF 匯出中。",
        "Camera bubble for screen recording: composite the camera into the recording as a round or rounded bubble with mirroring and a shadow, switch cameras during the recording, and skip a second app afterwards.": "螢幕錄製的相機泡泡：把相機以圓形或圓角泡泡合成到錄製內容中，可鏡像並帶陰影；錄製期間可切換相機，之後無需再開第二個 App。",

        // 3.5.0
        "Hosts profiles: keep several hosts configurations in Utilities, enable only the combinations you need and apply them at once. Only Tina's marked block in /etc/hosts is replaced, each write is backed up and the last ten are kept, and lines are validated before an admin prompt applies them.": "Hosts 設定：在公用程式中儲存多套 hosts 設定，只啟用你需要的組合並一次套用。只會替換 Tina 在 /etc/hosts 中標記的區塊，每次寫入都會備份並保留最近十次，且在顯示管理員授權前會驗證每一行。",

        // 3.4.5
        "Night warmth: overlay a schedule-driven colour temperature on every display, warmer at sunset and warmer still before bed, with pause by the hour or until sunrise, presets and warmer/cooler nudges. The original gamma tables are restored when the feature is turned off, when Tina quits or after a crash.": "夜間暖色：在所有顯示器上疊加依時間表變化的色溫，日落後更暖，睡前更暖；可依小時暫停或暫停到日出，提供預設以及更暖或更冷的微調。關閉該功能、結束 Tina 或當機後都會恢復原始伽馬表。",
        "Tina is an independent project: the license is MIT throughout and no fork or upstream references remain.": "Tina 是一個獨立專案：全部採用 MIT 授權條款，不再保留任何分支或上游引用。",
        "Documentation now explains how night warmth works and its limits, and records the repository rules for coding agents.": "文件現在說明了夜間暖色的運作方式和限制，並記錄了程式碼代理需要遵守的儲存庫規則。",
    ]

    private static let zhHansTitles: [String: String] = [
        "Added": "新增",
        "Changed": "变更",
        "Fixed": "修复",
        "Summary": "摘要",
        "Highlights": "亮点",
        "Highlight": "亮点",
        "Feature highlights": "功能亮点",
        "Dynamic Island": "Dynamic Island",
        "Performance": "性能",
        "Removed": "移除",
        "Migration": "迁移",
        "Hotfix": "紧急修复",
        "Safety and reliability": "安全与可靠性",
        "Contributors": "贡献者",
        "Docs": "文档",
        "Details": "详情",
    ]

    private static let zhHantTitles: [String: String] = [
        "Added": "新增",
        "Changed": "變更",
        "Fixed": "修正",
        "Summary": "摘要",
        "Highlights": "亮點",
        "Highlight": "亮點",
        "Feature highlights": "功能亮點",
        "Dynamic Island": "Dynamic Island",
        "Performance": "效能",
        "Removed": "移除",
        "Migration": "移轉",
        "Hotfix": "緊急修正",
        "Safety and reliability": "安全與可靠性",
        "Contributors": "貢獻者",
        "Docs": "文件",
        "Details": "詳情",
    ]
}
