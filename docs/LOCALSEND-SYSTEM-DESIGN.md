# Tina LocalSend 兼容互传系统设计

| 项目 | 内容 |
| --- | --- |
| 状态 | 2026-12-31，修复 3.26.2 的发现与收发兼容性问题，按设备管理自动保存 |
| 需求 | [zbl-jerry/tina#179](https://github.com/zbl-jerry/tina/issues/179)（调研结论：MVP） |
| 输入 | 2026-12-30 分析草案 `tina-localsend-设计文档.md`。此前的设置页优化基于 3.26.1（`36a8c1665`） |
| 协议基准 | [LocalSend Protocol v2.2](https://github.com/localsend/protocol)；行为对照上游 [localsend/localsend v1.19.1](https://github.com/localsend/localsend/releases/tag/v1.19.1)（2026-12-12） |
| 范围 | 一期 MVP：LocalSend v2.2 Upload API 双向收发、UDP 组播发现、设备面板、接收确认与 PIN、可信设备、设置页、权限与完整生命周期 |

## 1. 目标与非目标

### 1.1 目标

- 只装 Tina 的 Mac，能与同一局域网内安装官方 LocalSend 的 Android、iOS、Windows、Linux、macOS 设备互相发送文件和文本。
- 沿用 LocalSend v2 的发现与传输接口。设备之间通过局域网点对点传输，无需账号或云端中转。
- 遵守 Tina 的功能契约：未安装不运行、可关闭、可卸载；优先复用现有功能目录、生命周期、面板、设置、权限、备份、通知、日志与本地化体系。
- 默认通过 HTTPS 接收。两种接收模式都能发现 HTTP 和 HTTPS 设备并按设备开启自动保存。设备行标明加密状态，HTTP 发送和重试均不弹出明文确认或风险提示。两种模式均校验文件名与路径边界，保留已有同名文件。

### 1.2 非目标（首版明确不做）

- 剪贴板自动同步（协议不支持，也不自研扩展）。
- Download API（`prepare-download` / `download`）、协议 v3、v1 传输。v1 仅兼容 `GET /api/localsend/v1/info` 发现请求。
- 跨互联网传输、中继、账号体系、云存储。
- 系统级 AirDrop 替代，或向 Finder 系统分享菜单注入入口。
- 子网扫描兜底、传输历史持久化、离线待发队列、二维码配对、Shelf / Command Bar / 截图页发送入口、Dynamic Island 展示（均留到二期及以后）。

## 2. 设计决策摘要

| 主题 | 决定 | 理由与对草案的校正 |
| --- | --- | --- |
| 功能接入 | 新增 `AppFeature.localSend`，`.clipboardFiles` 分组，`installedByDefault = false`，`enabledKeys = [DefaultsKey.localSendEnabled]` | 与现有功能中心一致；默认不安装符合 `FeatureCatalog` 对新功能的要求。安装后首个开关自动打开，用户也可在已安装状态下单独关闭监听。 |
| 服务实现 | 纯 Swift：`Network`、`Security`、`CryptoKit` 与 `Darwin` 套接字，不引入第三方库 | Tina 以 `build.sh` 直接 `swiftc` 编译 `Sources/Tina/**/*.swift`，没有第三方 Swift 包机制；协议规格足够小，可按现有服务模式实现。 |
| 服务端 | `NWListener` 和有界 HTTP/1.1 解析器 | HTTPS 启用双向 TLS。HTTP 使用普通 TCP。两种模式共用流式请求解析、限额、超时、断连清理和落盘逻辑。 |
| 客户端 | `NWConnection`，每次请求独立连接 | HTTPS 在发出任何请求字节前完成证书指纹校验与客户端证书挑战。HTTP 发送和重试前核对所选地址与设备 ID。两种模式均不跟随重定向。 |
| HTTPS 设备身份 | 首次启用 HTTPS 时用系统 `/usr/bin/openssl`（macOS 为 LibreSSL 3.3.6）生成 RSA-2048、带 v3 扩展的自签证书与私钥，有效期 10 年（`-days 3650`）；运行时加载为 `SecIdentity` | 与上游 `packages/core/src/crypto/cert.rs` 的身份模型一致（RSA-2048，`CN=LocalSend User`，无 SAN，证书 DER 的 SHA-256 大写十六进制为指纹）。**macOS 平台约束**：`SecPKCS12Import` 在 macOS 上默认会写入登录钥匙串；Spike B 必须验证能否零钥匙串构造 `SecIdentity`，否则改为将设备身份显式存入本机数据保护钥匙串（`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`，不可同步）并同步更新 `docs/PRIVACY.md`（与 TOTP 并列说明），不再在每次启动时调用 `openssl pkcs12`。 |
| 接收 PIN | 只保存 `PBKDF2-HMAC-SHA256`（随机盐、≥ 100,000 次迭代）摘要到应用私有文件；不存明文、不进备份 | 4–6 位数字 PIN 熵值低，单次加盐 SHA-256 易被离线穷举；使用系统 `CommonCrypto` 的 PBKDF2 显著提升离线破解门槛。 |
| 可信设备 | 设备记录与自动保存授权仅存本机 `trusted-devices.json`，不进设置备份 | HTTPS 校验证书指纹。HTTP 匹配设备 ID 和来源 IP，存在冒用风险。 |
| 默认保存位置 | `~/Downloads`，可在设置中用 `NSOpenPanel` 选择其他目录 | 符合用户预期；写入下载目录或用户所选受保护目录会触发 macOS「文件与文件夹」授权，复用并更新 `Info.plist` 中对应目录的用途说明。 |
| 接收策略 | 默认逐次确认。HTTP 和 HTTPS 均可为单台设备开启「信任并自动保存」 | 文件自动存入已选目录，重名时追加序号。文字自动接收，复制由独立设置控制。 |
| 文本消息 | 单个 `text/plain` 项的 `preview` 与声明大小一致且不超过 16 KiB 时，接受后返回 `204 No Content`。超限按 `.txt` 上传 | 沿用官方 `message_preview.dart` 的大小限制。内联文字仅保留在会话内存中，默认不自动复制。 |
| 文件夹传输 | 遵循 LocalSend 原生协议：发送端递归枚举文件并在 `fileName` 携带相对路径（如 `Folder/sub/a.jpg`）；接收端逐段校验相对路径并重建目录树 | 与官方客户端完全互通，且避免临时打 zip 带来的双倍磁盘占用与卡顿（Foundation 本身也无 `FileManager.zipItem` API）。 |
| v2.2 身份判定 | 按实际连接校验证书和 PIN。HTTPS `prepare-upload` 声明的指纹与客户端证书不符时返回 `403` | 对方自报的 `protocol` 描述其接收端口，可能与本次连接使用的协议不同。 |
| 监听端口 | 默认 53317，被占用时依次尝试 53318–53327，并在组播公告中广播实际端口；全部失败降级为「仅可发送」 | 与草案一致；官方 LocalSend 同时运行时仍可通过不同端口共存（发现依赖公告端口，注册与发送使用对方公告端口）。 |
| 一期范围 | 只实现 v2.2 Upload API 的双向角色：组播发现、`register`、`info`、`prepare-upload`、`upload`、`cancel` | 与 issue #179 的 MVP 边界一致；Download API、v3 与二期入口不进首版。 |

## 3. 系统架构

### 3.1 模块划分

新增服务目录 `Sources/Tina/Services/LocalSend/`：

| 文件 | 职责 |
| --- | --- |
| `LocalSendModels.swift` | 协议 DTO（`LocalSendDeviceInfo`、`LocalSendFileDto`、`LocalSendPrepareUploadRequest/Response`、`LocalSendRegisterResponse` 等）与设备、会话、错误领域模型；全部 `Codable`、`Equatable`、`Sendable`。 |
| `LocalSendSupport.swift` | 纯逻辑：相对路径与文件名逐段清洗及 NFC 归一化、重名后缀、路径边界校验、大小/数量限制、PBKDF2 PIN 摘要与恒定时间比较、设备名/策略/端口/地址校验、URL 敏感参数脱敏、文本预览判定、状态迁移检查。可独立单测。 |
| `LocalSendIdentity.swift` | 证书与私钥生成（openssl 子进程 + 临时配置文件，口令经 stdin/fd 传递）、加载、指纹计算、`SecIdentity` 构造（按 Spike B 结论落盘或钥匙串存储）、重置身份；支持注入存储根目录（兼容 `--selftest`/单测中 `containerURL == nil`）。 |
| `LocalSendDiscovery.swift` | POSIX UDP 组播套接字（`SO_REUSEADDR`/`SO_REUSEPORT`、`IP_MULTICAST_LOOP=1`、按活动 IPv4 组播接口分别加入 224.0.0.167 与发送公告）、公告监听（含 `announce: false` 兜底发现）、设备表维护、过期与离线判定、手动设备探活。 |
| `LocalSendHTTPServer.swift` | 主端口按接收设置启动，另一协议的回调端口拒绝上传。处理 `register`、`info`、`prepare-upload`、`upload` 和 `cancel`，支持流式上传、`100 Continue`、等待确认与断连回收。 |
| `LocalSendHTTPClient.swift` | 使用 `NWConnection` 连接局域网地址，按目标设备的协议使用双向 TLS 或普通 TCP。处理请求超时、文件流和响应解析。 |
| `LocalSendClipboard.swift` | 从系统剪贴板读取本次发送可用的内容，区分发文字、发文件和命令栏显式发送剪贴板的入口。 |
| `LocalSendService.swift` | 单例编排：`syncWithPreferences()`、服务启停、发现与设备表发布、发送/接收会话状态机、待确认请求队列、UI 动作（接受/拒绝/取消/重试/标记可信/手动添加设备/重置身份）。 |

其它文件：

| 路径 | 内容 |
| --- | --- |
| `Sources/Tina/Core/LocalSendStrings.swift` | 按 `HostsProfilesStrings` 模式提供 18 种 `AppLanguage` 文案（功能标题、设置页、面板、确认卡、错误与通知）。 |
| `Sources/Tina/UI/MenuPanel/PanelLocalSendView.swift` | 面板内的设备列表、发送区、传输进度与接收确认卡。 |
| `Sources/Tina/UI/Settings/LocalSendSettings.swift` | 设置页标题、附近设备与发送入口、传输历史、接收和显示设置。 |
| `Sources/Tina/UI/Settings/LocalSendSettingsTools.swift` | 本机信息、重置身份、设置 PIN、管理可信设备和手动添加设备。 |
| `Sources/Tina/App/...`、`Core/...` | 按 §4 修改功能目录、运行时绑定、偏好、备份、权限、面板与设置注册；不新增独立进程或扩展。 |
| `Tests/LocalSendTests.swift`（及可选 `Tests/LocalSendLoopbackTests.swift`） | 单元与回环测试，登记到 `Tests/MetricsTests.swift` 并在 `build.sh` 的 `TEST_SOURCES` 中声明（见 `Tests/AGENTS.md`）。 |

不新增资源包：图标使用 SF Symbols（候选 `arrow.left.arrow.right.circle`），证书与密钥运行时生成。

### 3.2 组件关系

```mermaid
flowchart LR
    subgraph UI["UI"]
        Panel["PanelLocalSendView\n(Utilities 磁贴托管)"]
        Settings["LocalSendSettings"]
        Prompt["LocalSendReceivePrompt\n(OverlayPanel)"]
    end
    subgraph Service["LocalSendService"]
        State["@Published 状态\n设备表 / 发送会话 / 待确认请求"]
        Policy["接收策略与 PIN 校验\n可信设备 / 手动设备"]
    end
    subgraph Net["网络层（后台队列）"]
        Discovery["LocalSendDiscovery\nUDP 224.0.0.167:53317"]
        Server["LocalSendHTTPServer\nNWListener + HTTP/1.1"]
        Client["LocalSendHTTPClient\nNWConnection + HTTP/1.1"]
    end
    Identity["LocalSendIdentity\n证书/指纹/SecIdentity"]
    Store["PrivateFileStore\nApplication Support/LocalSend"]
    Sys["系统集成\nNotifier / AppLog /\nFeatureRuntime / SettingsBackup"]

    Panel --> State
    Settings --> State
    Prompt --> State
    State --> Discovery
    State --> Server
    State --> Client
    Discovery --> State
    Server --> Policy
    Client --> State
    Policy --> Store
    Identity --> Server
    Identity --> Client
    Identity --> Store
    State --> Sys
```

### 3.3 线程模型与生命周期

- UI 状态（设备表、发送/接收会话、待确认请求、端口与权限状态）只在主线程变更并 `@Published`；网络 I/O 在专用串行队列 `LocalSend.network`，证书生成与 SHA-256 计算在后台队列；进度回调节流到约 10 次/秒再回到主线程。
- `LocalSendService.shared.syncWithPreferences()` 是所有生命周期变化的唯一入口，由 `FeatureRuntime.bindings[.localSend]`、设置开关的 `onChange` 以及权限变化回调调用。它按「`AppFeature.localSend.isAvailable` && `UserDefaults.localSendEnabled`」决定启动或停止：
  - 启动：加载/生成身份 → 按当前模式启动服务端（绑定端口，失败回退）→ 启动 UDP 发现 → 按需公告；任一步失败只影响本功能，并把具体原因发布到设置页状态。
  - 停止：关闭监听与所有连接、离开组播组并关闭 UDP、取消所有进行中会话与网络请求、删除未完成的 `.partial` 临时文件、撤下待确认请求并发拒绝对端（尽力发送 cancel）。服务对象保留但完全惰性，下次启用可重新启动。
- 卸载（`FeatureRuntime.setAvailable([.localSend], false)`）触发同一停止路径；重启后因 `availabilityKey` 为 false，绑定不会执行，进程不监听任何端口。
- 应用退出：`FeatureRuntime` 仅管安装/卸载与启动同步，不负责进程退出停服；需在 `AppDelegate.applicationWillTerminate(_:)` 中显式接入 `if AppFeature.localSend.isAvailable { LocalSendService.shared.stopForTermination() }`，中止监听、尽力发送 `cancel` 并清理 `.partial` 临时文件（按 `isAvailable` 门控以保持未安装时零实例化）。
- 所有入口（面板磁贴、设置页、接收提示、通知点击、二期 Shelf/Command Bar 动作、`FeatureRuntime.sync`）都必须同时检查 `isAvailable` 与 `localSendEnabled`，与 `DEVELOPMENT.md` 的功能契约一致。

## 4. 与 Tina 现有体系的接入

### 4.1 FeatureCatalog 与 FeatureRuntime

- `Sources/Tina/Core/FeatureCatalog.swift`
  - `AppFeature` 新增 `case localSend`（raw value 加入后不可改名）。
  - `group` → `.clipboardFiles`；`symbolName` → 候选 `arrow.left.arrow.right.circle`。
  - `installedByDefault` → `false`（新功能默认不安装；更新不自动扩大面板）。
  - `enabledKeys` → `[DefaultsKey.localSendEnabled]`；首次安装自动打开该开关（沿用 `enableOnFirstInstall` 默认逻辑）。
  - `permissions` → `[.localNetwork, .filesAndFolders, .notifications]`；`onboardingPermissions` 不包含本功能（权限在功能设置页按需引导）。
  - `monitorsPermissionChanges` → `false`（本地网络没有可廉价轮询的公开状态，不新增后台唤醒）。
  - `energyProfile`（`Sources/Tina/Core/FeaturePresets.swift`）→ `.periodic`：启用期间保持监听套接字并按事件公告，不声称 `idle`。
  - 补全 `AppFeature` 所有穷举 `switch`：`FeatureCatalog` 的 `group` / `symbolName` / `enabledKeys` / `permissions` / `installedByDefault`，`FeaturePresets` 的 `energyProfile`，`Sources/Tina/UI/Settings/FeatureVisibilitySupport.swift` 的 `settingsDestination`（指向新页面 `.localSend`），以及功能中心的标题/说明文案（`FeatureStrings` / `FeatureHubStrings`，18 种语言）。
- `Sources/Tina/App/FeatureRuntime.swift`
  - `bindings[.localSend] = { LocalSendService.shared.syncWithPreferences() }`。
  - 不需要在 `finishAvailabilityChange` 中特殊处理；面板与设置通过 `FeatureRuntime.shared.revision` 和 `isAvailable` 自然隐藏/显示。

### 4.2 偏好与设置备份

在 `Sources/Tina/Core/Defaults.swift` 的 `DefaultsKey` 新增下列键，并在 `Defaults.registeredDefaults` 注册基线：

| 键 | 类型 / 默认值 | 可携带到备份 | 说明 |
| --- | --- | --- | --- |
| `localSendEnabled` | Bool / `false` | 是 | 功能总开关；关闭后停止监听、组播与会话。 |
| `localSendUseHTTP` | Bool / `false` | **否** | 与「加密接收」开关取值相反。`false` 表示通过 HTTPS 接收和手动探测，`true` 表示通过 HTTP。 |
| `localSendHTTPDeviceID` | String / 空 | **否** | 双协议发现首次使用 HTTP 时生成的独立本机 ID。 |
| `localSendHTTPManualDevices` | Data(JSON) / 空 | **否** | 仅供 HTTP 模式使用的手动地址和设备 ID。 |
| `localSendDeviceName` | String / 空串（空时使用 `Host.current().localizedName` 或「Mac」） | 是 | 组播与 register 中展示的别名。 |
| `localSendReceivePolicy` | String / `"confirm"` | 是 | 仅对首次迁移的旧版 HTTPS 信任记录生效。`trustedAutoAccept` 对应开启，其他值对应关闭。 |
| `localSendTextAutoCopy` | Bool / `false` | 是 | 接收文本后是否自动写入剪贴板；默认关闭。 |
| `localSendSaveFolderPath` | String / 空（默认下载目录） | **否** | 机器本地路径；加入 `SettingsBackupSupport.machineStateKeys`。 |
| `localSendPINEnabled` | Bool / `false` | **否** | PIN 与摘要均机器本地；恢复备份后需重新设置。 |
| `localSendManualDevices` | Data(JSON) / 空 | **否** | 手动添加的 IP + 端口 + 已知指纹；加入 `machineStateKeys`。 |
| `localSendLastPort` | Int / 0 | **否** | 上次实际监听端口（运行状态）；加入 `machineStateKeys`。 |
| `panelUtilityLocalSend` | Bool / `true` | 是 | 面板 Utilities 磁贴显隐；与现有 `panelUtility*`（如 `panelUtilityHostsProfiles`、`panelUtilityTOTP`）一致，仅注册于 `Defaults.registeredDefaults`，不放进 `machineStateKeys` 或 `unregisteredPreferenceKeys`（满足 `PreferencesFeatureTests` 互斥断言）。 |

不进入 `UserDefaults` 的机器本地状态（因此天然不进设置备份）：

- `~/Library/Application Support/<bundle id>/LocalSend/identity/cert.pem`、`key.pem`（若按 Spike B 改为钥匙串存储，则为本机不可同步钥匙串项；文件存储走 `PrivateFileStore`，`0700`/`0600`）。
- `LocalSend/trusted-devices.json` 保存设备别名、添加时间、证书指纹或设备 ID、自动保存授权和用于匹配 HTTP 请求的来源 IP。
- `LocalSend/pin.json`：PIN 的 PBKDF2-HMAC-SHA256 摘要（`algorithm`、`iterations`、`salt`、`hash`）与创建时间。
- `LocalSendHistory` 仅保存在本次会话的内存中，不写入磁盘或设置备份。

`SettingsBackupSupport` 通过 `machineStateKeys` 排除本机状态。导入时去掉设备名中的换行和首尾空白，最多保留 64 个字符。旧接收策略的未知值回退到 `"confirm"`。

首次加载缺少 `autoSave` 的旧记录时，Tina 按旧开关为每台设备写入 `true` 或 `false`，保存到本机 `trusted-devices.json`。迁移只延续 HTTPS 接收策略，不授予 HTTP 自动保存权限。此后恢复设置备份，即使备份中的旧开关取值不同，也不会改变单台设备的授权。

### 4.3 权限

| 权限 | 接入点 | 行为与降级 |
| --- | --- | --- |
| 本地网络（macOS 15+） | `Resources/Info.plist` 新增 `NSLocalNetworkUsageDescription`（说明 Tina 只在局域网内发现和收发文件，不连接互联网）；`AppPermission` 新增 `.localNetwork`（含 `symbolName` 及所有穷举 switch）；`Permissions` 新增 `openLocalNetworkSettings()`（走 `PrivacySettings` 封装并带总览页回退）；`FeatureCatalog.activeFeatures(using:)` 增加 `.localNetwork` 分支（`localSend` 可用且 `localSendEnabled` 为真时活跃）；`docs/PERMISSIONS.md` 与 `docs/PRIVACY.md` 更新。 | macOS 15 首次组播/连接本地设备时由系统弹窗授权；macOS 14 无此系统权限（透明页与设置页在 macOS 14 隐藏该权限项或标明无需额外授权，不提供无效的系统设置跳转）。系统**没有**查询本地网络授权状态的公开 API：`LocalSendService` 维护启发式状态 `unknown / available / likelyDenied`，在启用、打开面板、发送失败时根据套接字与连接错误更新；`FeatureHubSettings` 透明页读取该状态前**必须**先检查 `AppFeature.localSend.isAvailable`（参考 `.audioCapture` 对 `AppFeature.mixer.isAvailable` 的写法），避免打开权限页提前实例化未安装的服务。`likelyDenied` 时设备发现可能为空，用户仍可通过手动添加 IP 尝试；若系统完全阻止则提示原因，不反复弹窗、不崩溃。 |
| 文件与文件夹（下载目录 / 用户目录） | 复用现有 TCC 模型；更新 `NSDownloadsFolderUsageDescription`（以及用户经 `NSOpenPanel` 可选的 `NSDesktopFolderUsageDescription` / `NSDocumentsFolderUsageDescription` / `NSRemovableVolumesUsageDescription` / `NSNetworkVolumesUsageDescription`）文案覆盖「保存 LocalSend 接收的文件」；功能权限列表包含 `.filesAndFolders`。 | 首次写入受保护目录时系统弹窗；被拒或目录不可写时在确认卡与设置页提示，引导用 `NSOpenPanel` 选择其他目录。 |
| 通知 | 复用 `Notifier` 与 `Permissions.notifications`；权限列表包含 `.notifications`。 | 未授权时不发通知，状态与确认仍在面板/悬浮确认卡中可见。 |

`AppPermission` 新增 `.localNetwork` 后需同步更新 `symbolName`、`PermissionPollingSupport` 相关逻辑（不参与轮询）、`FeatureHubSettings` 权限透明页的状态展示与跳转（受 `isAvailable` 门控与 macOS 15+ 适配）、以及 `permissions` 套件断言。信息说明文案写入 `LocalSendStrings`，入 `Info.plist` 的英文字符串使用固定英文（与现有 `NS*UsageDescription` 风格一致）。同时在 `docs/PERMISSIONS.md` 补充 macOS 应用防火墙对入站监听端口（53317）的弹窗说明。

### 4.4 文件与存储

- 私有目录：`PrivateFileStore.containerURL` 下 `LocalSend/`（目录 `0700`，文件 `0600`）；所有写入走 `PrivateFileStore.createDirectory` / `write`，不直接用 `Data.write` 到未收紧权限的路径。**注意**：无 bundle 的裸二进制（如 CI 的 `./build/Tina --selftest` 与 `build/metrics-tests`）下 `PrivateFileStore.containerURL` 为 `nil`；`LocalSendIdentity` 与所有存储类必须支持注入根目录 URL，并在 `nil` 时安全降级不崩溃。
- 证书生成临时文件：仅通过 `Process` 的管道（stdin/fd）传入配置与口令（严禁在命令行 `-passout pass:...` 暴露口令），落盘私钥立即收紧 `0600` 并原子替换；私钥与口令永不进入日志。
- 接收临时文件与无覆盖原子落盘：
  - 临时文件保存在目标保存目录下的 `.tina-localsend-<uuid>.partial`（与目标同卷），以 `open(path, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC, 0o600)` 创建，避免跟随符号链接或误覆已有文件。
  - 校验完成后调整为常规用户文件权限（按进程 umask，如 `0o644`），用 macOS 原生 `renamex_np(src, dst, RENAME_EXCL)` 原子改名为最终路径（**不得**使用会覆盖已有文件的 `FileManager.replaceItemAt`）；若返回 `EEXIST`，按 `LocalSendSupport.uniqueDestinationURL` 递增 ` (1)`、` (2)` 后缀重试，彻底消除检查与重命名之间的 TOCTOU 竞态。取消、失败或超时删除 `.partial`。
- 文件夹传输：不生成临时 zip。发送端递归遍历所选文件夹（跳过符号链接防循环/越界，按上限校验总文件数），为每个普通文件生成规范化相对路径作为 `fileName`（如 `MyFolder/sub/photo.jpg`）；接收端逐段校验相对路径后在保存目录内创建对应子目录并落盘。

### 4.5 菜单栏面板与设置入口

- `Sources/Tina/UI/MenuPanel/MenuPanelView.swift`
  - `UtilityPanelItem` 新增 `case localSend`（追加在末尾，保持既有默认顺序与已保存顺序由 `PanelLayout.itemOrder` 自动补齐）。
  - `feature` → `.localSend`；`UtilitiesSection` 接入 `@AppStorage(DefaultsKey.panelUtilityLocalSend)`、托管视图开关与 `hostedSettingsPage`（`.localSend`）、`isHostingUtility`、`isVisible`、`itemView`（`UtilityActionButton`，标题与说明取自 `LocalSendStrings`，图标 `AppFeature.localSend.symbolName`）。
  - **外部直达面板路由**：托管视图打开状态不能只靠 `UtilitiesSection` 局部 `@State`，需通过 `MenuPanelFocus`（新增目标或工具路由）驱动，使通知点击（如接收文本/发送失败）及二期入口都能直接弹出菜单栏面板并切到 `PanelLocalSendView`。
  - 托管面板打开时通过 `PanelInteractionState.shared.viewKeepsPopoverOpen` 保持面板不因外部点击关闭；设置按钮打开设置页并路由到 `.localSend`。
- `Sources/Tina/UI/MenuPanel/PanelLayout.swift`：`PanelSectionID.utilities.featureGate` 加入 `.localSend`；`DefaultsKey` 与面板布局编辑器自动识别新 case（与现有托管工具一致）。
- 设置页注册：
  - `Sources/Tina/UI/Settings/FeatureVisibilitySupport.swift`：`SettingsPage` 增加 `case localSend`，`stableIdentifier` 与 `init?(stableIdentifier:)` 增加 `"localSend"`；`AppFeature.settingsDestination` 返回 `.localSend`；`FeatureVisibilitySupport.features(for:)` 增加 `case .localSend: return [.localSend]`。
  - `Sources/Tina/UI/Settings/SettingsNavigationSupport.swift`：`SettingsDomainCatalog.filesFeatures` 加入 `.localSend`、`filesPages` 加入 `.localSend`；确认 `SettingsPinSupport` 支持置顶。
  - `Sources/Tina/UI/Settings/SettingsDirectory.swift` 与 `Sources/Tina/Core/SettingsPageStrings.swift`：补充页面标题、图标、侧边栏/搜索关键词（LocalSend、局域网、互传、附近设备、PIN、可信设备）。
  - `Sources/Tina/UI/Settings/SettingsView.swift`（页面分发）：`.localSend` → `LocalSendSettings()`。
  - 设置页提供「在菜单栏面板中显示」开关（绑定 `DefaultsKey.panelUtilityLocalSend`，与 `ClipboardSettings` / `AppUpdatesSettings` 风格一致）；总开关切换时调用 `LocalSendService.shared.syncWithPreferences()`；`SettingsRouter.shared.request(.localSend)` 可从面板设置按钮跳转。

### 4.6 通知与后续入口

- `Sources/Tina/Services/Notifier.swift` 与 `Sources/Tina/App/AppDelegate.swift` 的 `UNUserNotificationCenterDelegate`：
  - 通知标识包含会话 ID 与动作（如 `localsend.receive`、`localsend.sent`、`localsend.failed`），点击由 `AppDelegate` 分发前**必须校验** `AppFeature.localSend.isAvailable`（待确认/重发类动作还需校验 `localSendEnabled`）：接收完成在 Finder 显示文件（校验路径合法且存在），文本消息/失败通知通过 `MenuPanelFocus` 打开面板并定位到 LocalSend 视图，待确认请求唤起 `LocalSendReceivePrompt`。
  - **通知分类注册**：当前 `Notifier.swift` 中 `center.setNotificationCategories([...])` 为全量覆盖写入；若首版或后续为 LocalSend 增加 `UNNotificationCategory`（如「接受/拒绝」按钮），必须改为集中合并注册，避免覆盖 WhatsApp Organizer 已注册的撤销分类。
- Dynamic Island（已实现）：进度沿用紧凑活动条；收到请求时由 `NotchService.presentLocalSendOffer(_:)` 在打开的灵动岛中展示与浮动确认框相同的 `LocalSendOfferCard`，不可用或被收起时回退到 `LocalSendReceivePrompt` 浮动确认框。
- Shelf / Command Bar / 截图完成页（二期）：调用 `LocalSendService.shared.beginSend(urls:)` / `beginSend(text:)` 并通过 `MenuPanelFocus` 打开面板；服务 API 从一期起预留，入口本身不在一期接线。

### 4.7 日志与文档

- `Sources/Tina/Core/Diagnostics/AppLog.swift`：`AppLogCategory` 新增 `case localSend = "local-send"`。记录生命周期、监听端口与回退、发现数量、会话状态迁移与结果码；**不记录文件内容、文本消息正文、PIN、私钥或证书内容**；所有 HTTP 日志与 `URLError`（含 `NSURLErrorFailingURLStringErrorKey`）在记录前**必须剥离 URL 查询参数**（防止 `?pin=...` 或 `?token=...` 泄露）；文件名与保存路径按 `AppLog.redactedPath` 规则脱敏或只记录数量/大小/耗时；错误按现有 `rateLimitKey` 限流。
- 文档：`docs/PRIVACY.md` 新增 LocalSend 段落（监听 UDP 53317/组播 224.0.0.167 与所选模式的 TCP 端口、仅局域网、无外网连接；证书与私钥存储方式——若 Spike B 确认采用钥匙串则同步修订「TOTP 是唯一钥匙串存储」措辞；PIN 摘要、可信设备存储位置；文本不自动进剪贴板；设置备份排除项），并在「Network connections」列表增加一条说明；`docs/PERMISSIONS.md` 增加「本地网络」行与章节、防火墙入站连接提示，并更新「文件与文件夹」「通知」的用途列表。

## 5. 协议实现规格（LocalSend Protocol v2.2）

### 5.1 端点与报文

| 端点 | 方向 | 说明 |
| --- | --- | --- |
| UDP `224.0.0.167:53317` | 双向 | 组播公告包含 `alias`、`version`、`deviceModel`、`deviceType`、`fingerprint`、实际监听 `port`、`protocol`、`download` 和 `announce`。`protocol` 为 `https` 或 `http`，对应的 `fingerprint` 为证书指纹或独立的随机设备 ID。 |
| `POST /api/localsend/v2/register` | 双向 | Tina 只注册本机主接收地址。对方声明的接收协议与当前连接不同时，另行探测其接收地址。 |
| `GET /api/localsend/v2/info` | 双向 | 设备信息探活/调试，返回与 register 响应同形的 JSON。手动添加设备与发送前探活使用。 |
| `GET /api/localsend/v1/info` | 入站 | 兼容官方客户端的发现探测，返回与 v2 `info` 相同的设备信息。传输仅接受 v2 请求。 |
| `POST /api/localsend/v2/prepare-upload[?pin=]` | 发送 → 接收 | 请求 `{ info: DeviceInfo, files: { fileId: { id, fileName, size, fileType, sha256?, preview?, metadata? } } }`；响应 `{ sessionId, files: { fileId: token } }`，仅包含被接受的文件。仅 HTTPS 使用 `pin` 查询参数（v2.1+）。 |
| `POST /api/localsend/v2/upload?sessionId=&fileId=&token=` | 发送 → 接收 | 请求体为文件原始二进制流（优先 `Content-Length`，同时支持有界 `Transfer-Encoding: chunked` 与 `Expect: 100-continue`，上限由 `prepare-upload` 声明的 `size` 约束）；无响应体。sha256 不匹配返回 `422`（v2.2 新增）。 |
| `POST /api/localsend/v2/cancel?sessionId=` | 双向 | 取消会话，无响应体（允许省略 `Content-Length`）；接收端清理临时文件并释放会话槽位。 |

状态码语义（与协议一致）：`204` 无需传输文件，`400` 请求体无效/缺失参数，`401` 需要或错误 PIN，`403` 被拒绝 / token 或来源 IP 无效 / 指纹与证书不符，`409` 已有其他会话，`422` SHA-256 校验失败，`429` 请求过于频繁，`500` 未知错误。成功响应统一 `application/json`（upload 无响应体）。

### 5.2 传输模式与设备身份

「设置 → LocalSend → 加密接收」决定本机接收和手动探测使用的协议。开启时使用 HTTPS，关闭时使用 HTTP。两种模式下，Tina 都会同时搜索 HTTP 和 HTTPS 设备，按目标设备声明并经核对的协议发送。HTTPS 握手失败后不会自动改用 HTTP。

有待确认请求或正在传输时不能切换接收协议。切换时停止旧监听、搜索与连接，清空旧设备快照、待发送内容和重试状态。重新开启加密接收后，原有的 HTTPS 身份和单台设备授权继续生效。

| 行为 | HTTPS（默认） | HTTP（仅可信局域网） |
| --- | --- | --- |
| 连接 | 双向 TLS，验证对端证书 | 明文 TCP，局域网内的其他人可能读取或修改传输内容 |
| 设备 ID | 证书 DER 的 SHA-256 指纹 | 独立随机 ID，按原值比较公告、手动记录与 `info`，无法证明对方身份 |
| 自动保存 | 校验客户端证书并匹配已授权的指纹 | 仅当设备 ID 和连接来源 IP 均与明确授权的记录一致时生效。IP 变化须重新确认 |
| PIN | 可设置接收 PIN，发送时按需重试 | 启用前需关闭接收 PIN。遇到已有 PIN 保护时拒收，发送时不提交 PIN |
| 会话限制 | 校验来源 IP、证书、会话 ID、文件 ID 与令牌 | 保留来源 IP、会话 ID、文件 ID 与令牌检查。令牌本身以明文传输 |

HTTP 设备 ID 和来源 IP 可能被冒用，只建议在可信局域网开启明文自动保存。旧版可信记录的迁移规则见 §4.2。

HTTP 和 HTTPS 使用独立的手动设备列表。若当前列表损坏，用户可单独清空该列表并重试。选择 HTTP 接收时仍加载独立的 HTTPS 身份以发现加密设备。证书不可用时提示原因，保留 HTTP 能力。两种模式共用端口回退、文件大小及摘要校验、路径检查、临时文件和取消流程。HTTP 设备在设置页标为「未加密」，在面板标为 `HTTP`。明文接收卡片保留风险说明。下列证书校验流程仅适用于 HTTPS。

- 身份生成（`LocalSendIdentity`）：
  - 使用系统 `/usr/bin/openssl`（macOS 自带 LibreSSL 3.3.6），生成 RSA-2048 密钥与自签名 X.509 **v3** 证书（必须带 `basicConstraints`、`keyUsage`、`extendedKeyUsage`；LibreSSL 下用临时配置文件的 `x509_extensions` 而不是依赖 `-addext`），`CN=LocalSend User`，有效期设为 10 年（`-days 3650`，避免极大天数在 LibreSSL 下触发日期边界问题，临期前自动提示或轮换），无 SAN。
  - 指纹 = 证书 DER 的 SHA-256，按字节格式化为大写十六进制（64 字符），与 `localsend` 的 `fingerprint_from_cert_der` 一致。
  - `SecIdentity` 加载路径由 **Spike B** 决定：
    - 先验证 `openssl pkcs12 -export`（口令通过 stdin/fd 传递，禁止命令行传参）+ `SecPKCS12Import` 在 macOS 14/15 是否会写入登录钥匙串；
    - 若确认 `SecPKCS12Import` 会写入钥匙串，则改为将身份一次性导入本机数据保护钥匙串（`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`，不可同步、带应用专属标签）并在 `docs/PRIVACY.md` 如实声明（不再在每次启动时重复导入）；仅当验证出真正零钥匙串的原生加载路径时，才保留 PEM 文件存储方案。
  - 「重置设备身份」删除旧身份凭据、清空可信设备与手动设备的已存指纹，重新生成并重启服务；界面提示对方需要重新信任。
- 服务端 TLS（`LocalSendHTTPServer`）：
  - `NWListener` 使用 `NWProtocolTLS`，设置本地 `SecIdentity`，通过 `sec_protocol_options_set_peer_authentication_required(options, true)` 要求客户端证书，并在 `sec_protocol_options_set_verify_block` 中从 `sec_trust_t` 读取叶子证书 DER 计算指纹（空证书链直接 `complete(false)` 拒绝）。
  - TLS 最低版本 1.2，优先 1.3；禁用压缩/重协商；单连接最大并发请求数 1（`Connection: close`）。
  - **超时分离与断连感知**：TLS 握手超时 10 秒；常规请求读写空闲超时 30 秒；进入 `prepare-upload` 等待用户确认态后，**暂停 30 秒空闲超时**并改由 60 秒确认计时器主导；同时持续监听该 `NWConnection` 的读端 EOF/断开事件，发送端中止连接时立即关闭待确认卡并释放单会话槽位。
  - **Spike A 验证点**：确认 Network.framework 服务端发送 `CertificateRequest` 后能与官方 LocalSend v1.19.1（Rust `rustls` / Dart BoringSSL）正常完成 mTLS 握手、提取叶子证书 DER 并拒绝无证书连接；明确是否仅支持 v2.2 mTLS 客户端。
- 客户端 TLS（`LocalSendHTTPClient`）：
  - 每次请求使用独立的 `NWConnection`，不跟随重定向，禁用 TLS 会话复用。`preferNoProxies` 设为 `true`。
  - `sec_protocol_options_set_verify_block` 取得服务器叶证书并校验 SHA-256 指纹。
    - 对已保存指纹的设备（含所有可信设备与手动设备）要求指纹完全一致，不一致直接取消挑战并映射为「对方身份不匹配」；
    - 仅对**未信任的全新发现设备**首次 `register` 允许 TOFU 读取握手证书指纹，且设备表严格以握手证书指纹建键——**若公告声明的指纹对应某个已信设备但握手指纹不符，必须拒绝并告警，严禁静默覆盖**。
  - 在 `sec_protocol_options_set_challenge_block` 中提供本机身份。只有校验和证书挑战均完成才发送请求。

### 5.3 发现（`LocalSendDiscovery`）

- 发现套接字优先绑定 `0.0.0.0:53317`。若其他客户端已占用该端口，改为绑定组播地址接收，并从临时 UDP 端口发送公告。公告仍携带实际 TCP 端口。
- 多网卡组播管理：通过 `getifaddrs` 枚举所有活动、支持组播、非回环、非点对点（排除 VPN `utun` 等）的 IPv4 接口，**逐接口**调用 `IP_ADD_MEMBERSHIP` 加入 `224.0.0.167` 并以 `IP_MULTICAST_IF` 逐接口发送公告；当 `NWPathMonitor` 报告网络路径变化或系统从睡眠唤醒（`NSWorkspace.didWakeNotification`）时重建组播成员关系。接收线程限制单包 ≤ 16 KiB，非法 JSON 丢弃。
- 功能启用、系统唤醒、网络路径变化和搜索时，组播公告与设备注册都只发布主接收协议和实际端口。打开设置页、打开面板或点击「搜索设备」会同时搜索 HTTP 和 HTTPS 设备，重新探测已知设备。
- 主端口从 53317 到 53327 依次尝试。另一协议在剩余端口中建立受限回调，只接受 `cancel`，供对方取消由 Tina 发起的跨协议传输。该端口拒绝 `info`、`register`、`prepare-upload` 和 `upload`。
- 收到任一协议的普通 v2 组播包时，排除本机的两个身份。
  - 若 `announce == true`，用对方公告的协议连接其来源 IP 和端口。以 `register` 注册本机主接收地址，注册失败时可用 `announce: false` 回告。Tina 使用 HTTP 接收且对方使用 HTTPS 时，另发合并限频的 `announce: false`，供只认可客户端证书指纹的对方主动探测 HTTP 主端口。HTTPS 校验证书指纹，HTTP 比对设备 ID。
  - 若 `announce == false`，先记录离线候选，再通过 `info` 探测。不再次回应组播。
- HTTPS 以证书指纹为键，允许合并同一身份的多个地址。HTTP 用来源 IP、公告端口和设备 ID 共同标识目标。同 ID 的不同地址分行显示，用户必须重新选择才能改发其他地址。
- 离线判定：超过 60 秒无公告且 `info` 探测失败则 `isOnline = false`；非可信设备保留一小段时间后移出列表，可信设备保留并显示离线。
- 手动添加时，按本机接收协议向指定地址和端口发送 `info` 请求。支持私有、链路本地及回环 IPv4 地址、`localhost` 和 `.local` 主机名，解析后再次校验地址。核对别名和设备 ID 后保存。每次发送前重新核对身份，发生变化时拒绝发送。不扫描子网。

### 5.4 会话与错误处理

- 接收端同时只允许一个活动会话：有待确认请求或进行中的接收会话时，新 `prepare-upload` 返回 `409`。PIN 错误按来源 IP 计数与限流（例如 10 分钟内 5 次后返回 `429`）；`prepare-upload` 对每个来源 IP 限流。
- 成功 prepare 返回的 `sessionId` 为 UUID 字符串；每个文件的 `token` 为随机高熵字符串（如 32 字节随机数的十六进制）。`upload` 校验 `sessionId`、`fileId`、`token`、来源 IP 与文件声明大小；任一不符按协议返回 `400/403/409/422`。
- 取消时清理会话及临时文件。已有会话 ID 时，按对方在本次会话中提供的监听协议和端口发送 `cancel`。等待对方接受时可直接断开连接，接收端将撤下确认卡。
- `prepare-upload` 返回 `401` 时，仅 HTTPS 可输入 PIN 重试，HTTP 不发送 PIN。`403` 表示对方拒绝，`409` 表示对方忙，`429` 表示需稍后重试，`204` 表示传输完成。遇到 `5xx` 或网络错误可重试。

### 5.5 文本消息

- 发送文本时构造单个文件项：`id = UUID`，`fileName = "<UUID>.txt"`（对齐官方 `selected_sending_files_provider.dart`），`fileType = "text/plain"`，`size = UTF-8 字节数`，`sha256 = 文本 UTF-8 的 SHA-256`；当 UTF-8 字节数 ≤ 16 KiB 时填写 `preview = 原文`。对方接受后若返回 `204 No Content` 直接结束；若对方返回 `200` 与 token 则按常规上传 UTF-8 字节完成。超过 16 KiB 的文本不填完整 `preview`，按普通 `.txt` 文件发送。
- 接收时：若 `files` 只有一项、`fileType` 为文本类型且 `preview != nil`、声明 `size == preview.utf8.count` 且 ≤ 16 KiB，视为文本消息请求。确认卡直接显示文本；用户接受（或可信设备自动接受）后直接返回 **`204 No Content`**，不触发 `/upload`、不落盘、不进入下载目录，并以文本卡片展示且提供「复制」按钮（仅用户点击复制，除非开启 `localSendTextAutoCopy`）。若 `preview` 缺失或与声明大小不符或超 16 KiB，则按普通 `.txt` 文件走 `upload` 流程接收保存。

## 6. 服务设计

### 6.1 状态模型与状态机

```swift
enum LocalSendTransferState: Equatable {
    // 发送
    case preparing(hashProgress: Double)
    case waitingAcceptance
    case uploading(fileIndex: Int, sentBytes: Int64, totalBytes: Int64)
    case finished
    case failed(LocalSendFailure)
    case cancelled
    // 接收
    case pendingConfirmation
    case receiving(fileIndex: Int, receivedBytes: Int64, totalBytes: Int64)
    case rejected
    case timedOut
}
```

- 发送会话：`preparing → waitingAcceptance → uploading(fileIndex) → finished / failed / cancelled`；`waitingAcceptance` 可转 `failed(.pinRequired/.rejected/.busy/.timedOut)` 并允许重试。
- 接收会话：`pendingConfirmation → receiving(fileIndex) → finished / failed / cancelled / rejected / timedOut`；超时（默认 60 秒，可配置常量）自动按拒绝处理并向发送端返回 `403`。
- 会话状态只由 `LocalSendService` 在后台队列与主线程之间串行转移，UI 仅读发布的快照；状态迁移用纯函数（`LocalSendSupport.nextState`）在单元测试中覆盖。同一会话的取消、超时、连接断开只允许一次终态迁移（幂等 finish）。

### 6.2 发送流程

1. 入口收集 `[URL]` 或文本；若含文件夹则按协议递归枚举普通文件（跳过符号链接，受单会话 1000 文件上限约束），生成相对路径 `fileName`（如 `Folder/sub/a.jpg`），解析为 `LocalSendOutgoingFile`（URL、相对路径名、大小、MIME/UTI、可选 `sha256`）。因 `prepare-upload` 中 `sha256` 为可选字段，对小文件（如 ≤ 64 MiB）或文本可后台流式计算 `sha256`，超大文件省略预哈希以避免在对方弹出确认卡前长时间阻塞；用户随时可取消。
2. 用户点击发送或重试后，Tina 按目标协议请求 `info`。HTTP 只探测所选 IP 和端口，核对设备 ID。地址不可达或 ID 不符时停止发送，不自动改投同 ID 的其他地址。HTTPS 校验证书指纹，失败后不降级到 HTTP。
3. 预检成功后直接发送 `prepare-upload`，不弹出明文确认或提示。等待对方接受最长 70 秒。收到 `401` 时仅 HTTPS 可输入 PIN 重试。HTTP 提示切换到 HTTPS。
4. 接收响应 `sessionId` 与获准文件 token（若为 `204` 则直接完成）；若只有部分文件被接受，按响应上传被接受的文件，其余标记「对方未接受」。
5. 用 `NWConnection` 顺序上传已获准的文件。每次写入完成后再读取下一块，显示文件与总进度及速度。任意上传失败时停止后续文件。
6. 清理会话和连接，通知传输结果。失败时可从头重试整批内容。

### 6.3 接收流程与落盘

1. 收到 `prepare-upload` 后校验文件数量、大小、可用磁盘空间和相对路径。逐段清洗路径并做 NFC 归一化，拒绝绝对路径、空段、`.`、`..`、`:`、NUL 与控制字符。单段 UTF-8 不超过 255 字节，深度不超过 32 层，最终路径须位于保存目录内。
2. `info.protocol` 表示发送方自己的接收协议，可以与实际连接不同。按实际连接执行证书和 PIN 校验。HTTPS 客户端证书指纹与 `info.fingerprint` 不一致时返回 `403`。启用接收 PIN 后，可信设备也须通过校验。HTTP 拒绝带 PIN 或要求 PIN 的请求。
3. 按 §5.2 匹配自动保存授权。匹配时直接接受，其余请求进入 `pendingConfirmation`。用户拒绝或 60 秒未处理时返回 `403`。等待期间若发送端断开连接，立即撤下提示并释放槽位。
4. 接受后分支：
   - **纯文本消息**（满足 §5.5 条件）：直接返回 `204 No Content`，将文本保留在最近会话内存中并通知/展示，会话完成并释放槽位。
   - **普通文件/文件夹**：为每个接受的文件分配随机 token，返回 `200` + `{sessionId, files}`；界面显示接收进度。
5. `upload` 请求：校验参数后，以 `O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC`（`0o600`）创建 `.tina-localsend-<uuid>.partial`，流式写入 body（兼容 `Content-Length` 与有界 chunked），同步用 `CryptoKit.SHA256` 增量计算摘要；写入字节数必须等于声明 `size`（不符则 `400` 并删除临时文件）；若 `sha256` 提供且不匹配返回 `422` 并删除；成功后 `fsync`、按需创建已校验的相对子目录（确保沿途非符号链接）、调整文件权限并以 `renamex_np(src, dst, RENAME_EXCL)` 原子改名到唯一最终名（重名遇 `EEXIST` 追加序号重试、永不覆盖），完成会话并通知。
6. 会话结束（所有已接受文件完成）后清理状态；失败或取消删除所有未完成临时文件。应用退出时由 `AppDelegate.applicationWillTerminate` 调用 `LocalSendService.shared.stopForTermination()` 清理 `.partial` 文件。

### 6.4 发现与设备表实现要点

- 设备表保存在 `LocalSendService`（主线程发布快照），发现层通过回调批量投递变化，避免每个公告都触发 SwiftUI 重绘。
- 注册时从连接取得来源 IP，从设备信息读取对方的接收协议和端口。同协议 HTTPS 注册须匹配客户端证书指纹。跨协议注册时，按对方声明的协议探测 `info`，核对通过后才将设备列为在线。
- 在设置页和面板共用一次约 5.5 秒的搜索，期间合并重复操作。搜索结束后继续监听组播。界面区分无设备、无 IPv4 接口、组播失败、监听受限、证书错误及探测失败。未确认连通性时不推断权限已被拒绝。
- 发布版在 `local-send` 分类记录 `discovery start`、`discovery finish`、回调端口、连通性变化和限频后的失败原因。汇总包含接收协议、接口数、公告、注册、探测次数及两种协议的在线设备数。发现日志不记录别名、IP、指纹、查询参数或传输内容。

### 6.5 并发、超时与资源限制

- 上限：单会话文件数 1000；单会话总大小取一个可配置常量（如 100 GB 或可用磁盘空间的 90% 中较小者，并在确认卡显示）；JSON body 256 KiB；HTTP 请求头 32 KiB；单次 UDP 数据报 16 KiB；同时连接数上限（如 32）与总连接数上限；`prepare-upload`/PIN 失败限流。
- 超时：TLS 握手 10 秒；`register`/`info` 5 秒；`prepare-upload` 接收端确认倒计时 60 秒（此阶段不受 30 秒空闲超时影响）、发送端等待确认超时 70 秒；`upload` 读写空闲超时 30 秒；`cancel` 3 秒尽力发送。系统进入睡眠（`NSWorkspace.willSleepNotification`）时中止进行中传输并清理临时文件，唤醒后（`didWakeNotification`）重建组播并重新公告。
- 内存：任何文件/上传/下载不得整文件读入内存；JSON 与文本消息仅在限制内解码；证书与私钥一次性加载为 `SecIdentity`。
- 磁盘：接收前检查剩余空间与声明的总大小；写入失败及时清理 `.partial` 并返回 `500`。

### 6.6 取消与失败恢复

- 发送端取消：取消当前 `NWConnection` 请求 → 若已有 `sessionId` 则异步发送 `cancel`（尽力，不阻塞 UI），否则直接断连 → 状态 `cancelled` → 清理状态。
- 接收端取消（从确认卡或面板取消正在接收）：中止连接、删除 `.partial`、尝试 `cancel`、释放会话槽位。
- 服务停止/功能关闭/卸载/应用退出（`AppDelegate.applicationWillTerminate`）：终止全部会话并清理；对端若继续 upload 将因连接关闭失败。
- 进程崩溃遗留：服务启动时扫描目标保存目录中匹配 `.tina-localsend-*.partial` 的本功能临时文件并清理（仅限本目录前缀且由本应用创建；失败忽略并记日志）。

## 7. UI 设计

### 7.1 面板（`PanelLocalSendView`）

- 头部：标题、监听/权限状态点与设置按钮（跳转 `SettingsRouter.shared.request(.localSend)`）、关闭按钮（复用 `PanelHostsProfilesView` 的头部模式）。
- 状态区：运行状态（监听端口、发现中、仅发送模式、权限受限、证书不可用等）与「搜索设备」按钮。
- 附近设备列表显示设备类型、别名、地址、加密状态、自动保存标记和在线状态。仅 HTTPS 合并同一证书的多个地址。点击设备可选为发送目标。列表为空时提示检查 Wi-Fi、AP 隔离、VPN 和本地网络权限，或手动添加 IP。
- 发送区：拖接受文件区（`.onDrop` 文件 URL，与 Shelf 拖拽模式一致）、选择文件按钮（`NSOpenPanel`）、文本输入框与「发文字」；展示待发文件/文本、计算摘要进度与取消。
- 进行中传输：每文件进度、总进度、速度、取消；完成后显示结果与「在 Finder 中显示」。
- 待确认请求：当面板可见时以内嵌确认卡显示（与悬浮确认卡共用视图组件）。

### 7.2 接收确认（`LocalSendReceivePrompt`）

- 接收卡片上的「信任并自动保存」默认关闭。开启后点「接受」，授权该设备后续自动保存。拒绝或超时不会授予信任。
- 独立悬浮窗口（基于 `OverlayPanel`，非激活式），出现在前台但不抢占当前 App 输入；窗口显示发送方别名。HTTPS 显示指纹前 8–16 位，HTTP 显示来源 IP 和明文风险提示、文件清单（名称、大小、类型）或文本预览（文本消息）、目标保存目录、接受 / 拒绝按钮。
- 60 秒倒计时并在超时后自动拒绝并关闭；应用有多个显示器时显示在主屏右上角，可拖动记忆位置（首版可固定居中/右上）。
- 设置页/面板中可配置「打开面板时暂停自动接受」不在一期范围。
- 同一时刻只有一个待确认请求（协议单会话）；第二个 `prepare-upload` 得到 `409`。

### 7.3 设置页（`LocalSendSettings`）

「设置 → LocalSend」标题行显示状态、「⋯」和总开关。正常接收时显示「可接收」或「明文接收」，其他状态显示「正在启动…」「仅可发送」「已关闭」或具体错误。关闭后只保留标题行。点击标题旁的「⋯」可查看本机地址、端口、设备指纹和网络状态，管理访达扩展或重置设备身份。重置需再次确认，对方需重新信任这台 Mac。

**附近设备**

- 打开页面自动搜索。「附近设备」右侧显示在线数量、「手动添加…」和「搜索设备」。搜索期间按钮显示「搜索中…」，结束后可再次搜索。
- 每台设备占一行，显示名称、「已加密」或「未加密」。点「发文件」或「发文字」向该设备发送。点在线设备旁的「⋯」，在详情中核对设备并开启「信任并自动保存」。其他设备仍默认逐次确认。
- 点「手动添加…」查看已添加的设备。填写「IP 地址或主机名」和「端口」，点「测试连接」，成功后核对设备再点「添加」。连接失败时，原因只显示在手动添加窗口。手动探测只用本机接收协议，HTTP 和 HTTPS 分别保存列表。

**发送草稿**

- 在「附近设备」点「发文字」或「发文件」时，发送窗口通过 `GeneralPasteboardAccess` 异步读取一次剪贴板，匹配的内容标为「来自剪贴板」。仅打开设置页、刷新设备和切换窗口内的标签都不会触发预填。最终点击发送按钮后才传输。
- 「发文字」保留文字和链接的原始内容，支持直接编辑或清空。不会填入访达复制的文件名、图片附带的网址、空白文字或识别出的敏感文字。「发文件」接受复制的本机文件、文件夹或 PNG、TIFF 图片，图片以 PNG 预览和传输。普通路径字符串不会自动转换成待发文件。
- 已有文件草稿优先，文件可逐项移除、清空、拖入，或点「选择文件或文件夹…」继续添加。发送文件夹时保留其中普通文件的相对路径，跳过符号链接，不单独传输空目录。每批最多 1,000 个文件。
- 自动预填跳过标有保密、临时或自动生成的内容。类型不匹配或读取超时则保留原输入。已编辑、切换类型或关闭窗口后，迟到的读取结果作废。剪贴板预填不新增偏好或持久化数据。

**传输历史**

- 「附近设备」下方按结束时间倒序显示最近两条记录，可切换「全部」「接收」「发送」，点「显示全部」展开当前筛选结果。每行显示方向、文件名或文字摘要、设备名、时间和结果。可复制成功收发的短文字，也可在访达中定位本机文件。
- 同一次传输只记一条。成功接收、成功发送各保留最近 10 条，拒绝、取消、超时和其他失败合计保留最近 10 条。未成功收发的文字不在历史中保留正文。菜单栏面板只从历史中提取成功接收的记录，点击通知不会改变设置页的排序。
- 点垃圾桶并确认可清空所有方向的历史和面板中的最近结果，已保存的文件和进行中的传输不受影响。停用 LocalSend、切换接收协议、重置身份、Mac 睡眠或退出 Tina 时清空历史。

**接收和显示设置**

「传输历史」下方直接列出各项设置。点击「加密接收」「可信设备」或 PIN 旁的问号，分别查看协议兼容性、确认规则或 PIN 要求。

| 设置 | 默认值与操作 |
| --- | --- |
| 设备名称 | 直接编辑，留空使用本机名。 |
| 保存到 | 默认保存到下载目录。只显示文件夹名，悬停查看完整路径。点「更改…」选择文件夹或点「恢复默认」改回下载目录。 |
| 加密接收 | 默认开启，通过 HTTPS 接收。部分 HTTP 设备可能[找不到这台 Mac](#手机找不到这台-mac)。关闭后通过 HTTP 明文接收，隐藏 PIN 设置。 |
| 可信设备 | 两种接收模式下均可点「管理…」查看授权，点「取消信任」撤销，包括离线设备。 |
| 接收时要求 PIN | 默认关闭。开启时弹出「设置接收 PIN」，输入 4–6 位数字并保存成功后才启用。点「更改…」可修改。所有发送方都要输入 PIN，包括可信设备。启用 PIN 时尝试关闭加密会提示「请先关闭接收 PIN」。 |
| 自动复制收到的文字 | 默认关闭。 |
| 在菜单栏面板中显示 | 默认开启。 |

### 7.4 通知

- 接收请求（面板/提示未在前台时）：标题「附近设备请求发送文件」，正文发送方别名与文件数/文本摘要，点击打开确认卡；不含文件名或文本全文（隐私）。
- 接收完成：标题「已接收 N 个文件 / 文本」，点击在 Finder 显示文件（文本消息点击经 `MenuPanelFocus` 打开面板并切到 LocalSend 视图供复制）。
- 发送完成/失败：标题对应状态，附设备别名；失败附原因，点击打开面板重试。
- 复用 `Notifier.post` 与通知权限状态；如新增通知分类则与现有 WhatsApp Organizer 分类合并注册（禁止覆盖）；点击经 `AppDelegate` 门控路由。

## 8. 安全与隐私

- 默认使用 HTTPS 接收并强制双向 TLS。禁止自动降级。单台设备的自动保存授权仅影响接收，发送和重试始终执行目标预检。两种模式的信任边界见 §5.2。
- HTTPS 私钥与证书仅存本机私有目录，不写日志、不进备份。重置身份时同时轮换 HTTP 设备 ID，移除已信任设备及两套手动记录。
- 接收默认逐次确认。PIN 采用 PBKDF2-HMAC-SHA256 摘要与恒定时间比较，按来源 IP 限制失败次数。HTTP 日志与错误摘要剥离 URL 查询参数，防止泄露 PIN 和令牌。限制并发会话、请求体大小和文件数量，将上传令牌绑定到来源 IP。
- 文件系统：相对路径逐段清洗 + 目标目录边界校验（标准化后必须位于保存目录内）+ `O_NOFOLLOW` 创建 `.partial` + `renamex_np(RENAME_EXCL)` 原子无覆盖落盘 + 临时文件清理；拒绝沿途及目标位置的符号链接。
- 网络边界：只绑定本机接口协议端口（局域网可达），不主动连接公网；不解析对方提供的 URL 作为请求目标（只用发现的 IP/手动 IP）；HTTP 服务只识别固定路由。
- 隐私文档同步：`docs/PRIVACY.md` 增加监听端口/组播、证书与私钥存储位置（若采用钥匙串同步更新钥匙串唯一性措辞）、PIN 摘要与可信设备存储位置、设置备份排除项、文本不自动复制、不使用云服务。

## 9. 错误处理与降级

| 场景 | 行为 |
| --- | --- |
| 搜索结束后没有结果 | 显示「未发现设备，请确认双方连接了同一 Wi-Fi。」检查双方是否开启 LocalSend、路由器是否隔离设备、VPN 是否影响局域网连接，再点「搜索设备」。有明确错误时只显示对应原因和操作。 |
| 本地网络访问可能受限 | macOS 15 及以上点「打开系统设置」，在「隐私与安全性 → 本地网络」检查 Tina 的权限。若仅组播受限，可用「手动添加…」测试同协议设备。系统阻止直接连接时，手动添加也可能失败。 |
| 53317 被占用 | 依次尝试 53318–53327。点标题旁的「⋯」查看实际端口。全部不可用时显示「仅可发送」。检查端口占用和防火墙入站权限。 |
| 证书生成或加载失败 | 按提示检查存储权限或磁盘空间后重试。HTTPS 不可用时不自动切换为 HTTP。 |
| 对方拒绝 / PIN 错误 / 超时 / 对方忙 | 明确文案；PIN 错误允许重新输入；拒绝/超时可重试。 |
| 传输中断 / 校验失败（422） | 删除临时文件并标记失败；可重试整会话（无断点续传）；接收端在会话失败后释放槽位。 |
| HTTPS 连接中声明指纹与客户端证书不符 | 同协议 `register` 忽略该设备并返回本机信息。`prepare-upload` 返回 `403`，与发送方自报的接收协议无关。 |
| 保存目录不可写 / 磁盘不足 | prepare 阶段预检；确认卡与设置页提示原因；不创建部分文件；返回 `500`。 |
| 面板关闭/应用退出时有进行中会话 | 面板关闭不影响后台传输；应用退出时尽力发送 cancel 并清理临时文件。 |

### 手机找不到这台 Mac

开启「加密接收」后，Tina 通过 HTTPS 接收文件和文字。部分使用 HTTP 的 LocalSend 客户端可能找不到这台 Mac，或能看到它却无法发送。即使 Mac 能搜到手机，手机也可能搜不到 Mac。

- **从手机发到 Mac 时**，优先在两端都开启加密，再从手机重新搜索。如果手机只能使用 HTTP，先确认双方连接的是可信局域网。如已启用「接收时要求 PIN」，先关闭它，再关闭「加密接收」。此时内容以明文传输，默认逐次确认。开启自动保存前请留意设备 ID 和来源 IP 可能被冒用。
- **从 Mac 发到手机时**，无需关闭「加密接收」。请先核对设备行的名称和加密状态。标为 `HTTP` 或「未加密」的设备通过明文接收，同一网络中的其他人可能看到发送内容。发送和重试时均无额外提醒。

## 10. 测试计划与验收

### 10.1 自动化测试

- HTTP 回环测试覆盖 v2.1 设备信息、手动探测、注册、中文文本、PNG、普通文件、用户拒绝、PIN 阻断及 HTTPS 不降级。隔离的回环组播测试覆盖 UDP 通配地址被占用、两种设备先上线而搜索端后加入、重复搜索合并、受限回调拒绝上传和停止服务后释放端口。

- 单元（`Tests/LocalSendTests.swift`，登记到 `Tests/MetricsTests.swift` 与 `build.sh` 的 `TEST_SOURCES`）：
  - DTO 编解码与官方样例报文对拍（含可选字段缺省、版本校验、未知字段忽略）。
  - 相对路径逐段清洗（含正常子目录保留与 `../`、前导 `/`、`:`、超长段拦截）/归一化/重名后缀/路径边界；`renamex_np(RENAME_EXCL)` 无覆盖落盘；文本消息判定（16 KiB 与 `size == preview.utf8.count` 边界）；PBKDF2 PIN 摘要与恒定时间比较；URL `?pin=`/`?token=` 日志脱敏；`containerURL == nil` 安全降级；端口与地址校验；状态机迁移与幂等终止；错误码映射。
- 回环测试（`LocalSendLoopbackTests`，可在同一测试目标内启动本机服务端实例）：
  - 自生成身份 → register → prepare-upload → upload（含 `Content-Length`、有界 `Transfer-Encoding: chunked`、`Expect: 100-continue`、多级文件夹相对路径）→ 校验落盘；拒绝、PIN 错误、PIN 正确、409 Busy、部分接受、取消、等待确认期发送端断连自动取消、422 校验失败、超时拒绝、文本消息直接 `204` 不落盘；mTLS 要求客户端证书、指纹不一致拒绝与 TOFU 不覆盖已信设备；HTTP 请求边界（超大头/体、非法方法、路径穿越文件名）。
- 仓库套件：`features`（目录、可用性、启动门控）、`preferences`（默认值、备份包含/排除含 `panelUtilityLocalSend` 与导入清洗）、`localization`（18 语言覆盖）、`permissions`（新权限枚举与用法说明）、`diagnostics`（日志脱敏/限流）以及 `./build.sh --dev` 后 staged app `--selftest`。

### 10.2 手动互通矩阵（必须记录到验证记录）

官方 LocalSend 客户端：Android、iOS、Windows、Linux、macOS（v1.19.1）。每个平台覆盖：

- 双向发送单个文件、多文件、中文/emoji/超长文件名、带空格与特殊字符文件名；多级文件夹（原生相对路径结构保持）；≥ 1 GB 大文件（内存峰值不随文件大小增长）。
- 文本消息双向（≤ 16 KiB 走 `204` 内联显示与复制；> 16 KiB 按 `.txt` 文件）。
- 分别在 HTTP 和 HTTPS 下检查双协议搜索、主端口公告、按目标协议注册、v1 `info` 兼容探测和按对方监听协议取消。检查 HTTP 设备标记、发送和重试无明文弹窗、目标地址与 ID 预检、HTTPS 不降级。记录双方接收协议和实际连接协议。
- 按[复测清单](LOCALSEND-VERIFICATION.md#兼容性与自动保存复测清单)检查单台设备授权与撤销、旧记录升级、HTTP 换 IP、HTTPS 证书与 PIN 校验。检查陌生设备确认与拒绝、60 秒超时、等待确认期发送端取消和并发冲突。
- 取消（发送端/接收端）、中途断开 Wi-Fi、睡眠/唤醒后恢复发现、校验失败场景、重名不覆盖。
- 双方同时运行官方 LocalSend 与 Tina 时的端口共存与同机发现；VPN 开启时的多网卡组播发现；本地网络权限拒绝后的降级与手动 IP；macOS 14 与 macOS 15 各一轮；Tina 卸载/关闭/退出后确认无监听端口、无组播与无 `.partial` 遗留（`lsof -i` 验证）。

### 10.3 性能

- 空闲（启用但无传输）CPU/内存占用记录，确认无轮询唤醒膨胀；大文件传输吞吐与内存峰值；面板打开到设备出现延迟（正常局域网 ≤ 2 秒目标，作为观测项而非硬性承诺）。

## 11. 实施顺序与待验证 Spike

1. **Spike A（mTLS 服务端与兼容基线）**：用 `NWListener` + `NWProtocolTLS` 搭建最小服务端，配置 `sec_protocol_options_set_peer_authentication_required` 与 `verify_block`；同时用 `openssl s_client -cert/-key`、本机 `URLSession` 客户端与官方 LocalSend v1.19.1 验证握手、叶子证书 DER 指纹读取、拒绝无证书连接，并确认等待 `prepare-upload` 期间断开连接时的服务端感知。失败则评估替代原生 TLS 方案，不继续 UI。
2. **Spike B（证书/钥匙串行为与官方抓包对拍）**：
   - 验证系统 LibreSSL 3.3.6 `/usr/bin/openssl` 生成 v3 RSA-2048 自签证书（`-days 3650`）；
   - **关键核验**：在 macOS 14/15 实测 `SecPKCS12Import` 前后登录钥匙串（`security find-certificate -c "LocalSend User"`）是否被写入，据此敲定「纯文件 vs 本机不可同步钥匙串」的身份存储方案并同步 `PRIVACY.md`；
   - 与官方 LocalSend macOS/移动端完成 `register` + `prepare-upload` + `upload` 最小互通，抓包核对单文件、文件夹（相对路径）、文本消息（`204`）的实际请求头（是否带 `Transfer-Encoding: chunked` / `Expect: 100-continue`）与响应码。
3. 服务核心：模型/支持逻辑 + 身份 + 发现 + 服务端 + 客户端 + 服务编排，配套单元/回环测试。
4. Tina 接入：FeatureCatalog/Runtime、Defaults/备份、权限、AppDelegate 退出清理与通知路由、面板磁贴与 `MenuPanelFocus`、设置页注册、本地化、隐私/权限文档。
5. UI：面板、确认卡、通知；打包 `--dev` 与 `--selftest`，再进入多平台互通矩阵。

## 12. 开放问题

- 接收文本消息是否需要在「最近会话」中持久化以便重启后仍可复制？首版默认仅内存；若需要，应保存到 `LocalSend/` 私有文件并明确隐私说明。
- 默认保存目录是否应改为应用管理的独立目录以避免「文件与文件夹」授权？当前设计选择 `~/Downloads`（符合用户预期、复用现有权限文案）；上线前可结合用户反馈调整。
- 是否需要在确认卡支持逐文件部分接受？协议与响应模型支持，首版 UI 先做全部接受/拒绝，服务层保留部分接受能力。
- 官方协议 v3 何时进入稳定版及其对 v2 客户端默认行为的影响，需要在上线前复查 `localsend/protocol` 与官方 release notes。

## 13. 参考

- 需求：[zbl-jerry/tina#179](https://github.com/zbl-jerry/tina/issues/179)
- 协议：[localsend/protocol](https://github.com/localsend/protocol)（Protocol v2.2；`CHANGELOG.md`：v2.2 增加 422、v2.1 增加 PIN 与 401/429、v2.0 重构 prepare-upload/upload/sessionId）
- 上游实现：[localsend/localsend v1.19.1](https://github.com/localsend/localsend/releases/tag/v1.19.1)
  - `packages/core/src/http/server/mod.rs`、`v2.rs`：v2 路由、强制客户端证书（Web 分享关闭时）、指纹一致性校验
  - `packages/core/src/crypto/cert.rs`：RSA-2048 自签证书与指纹算法
  - `packages/core/src/http/client/server_cert_verifier.rs`：客户端证书固定逻辑
  - `app/lib/util/message_preview.dart`：文本消息预览判定（16 KiB）
- Tina 内部：`docs/DEVELOPMENT.md`（功能契约）、`docs/PERMISSIONS.md`、`docs/PRIVACY.md`、`Sources/Tina/Core/FeatureCatalog.swift`、`Sources/Tina/App/FeatureRuntime.swift`、`Sources/Tina/Core/SettingsBackupSupport.swift`、`Sources/Tina/UI/MenuPanel/MenuPanelView.swift`、`Sources/Tina/UI/Settings/SettingsDirectory.swift`
