# MacTools 调研：可借鉴的产品设计与 Bug 教训（2026-11-27 初版，2026-12-12 复核）

调研对象：<https://github.com/mactools-app/MacTools>，GPL-3.0，原生 Swift，macOS 14+，菜单栏工具集合。
快照：`main`/nightly `3801575`（2026-11-25）；初版稳定版为 **v2.2.0**（2026-11-02，14.5 MB）。2026-12-12 复核时稳定版为 **v2.2.5**（2026-12-07，`MacTools.dmg` **14.94 MB**），nightly `123.1` 基于 `d0376c8`（2026-12-12）。
对照基线：Tina `dev` @ `c14d1ee`，82 个 `AppFeature`，最低 macOS 14，Apple Silicon。当前状态见文末「2026-12-12 状态更新」（3.17.5，98 个 `AppFeature`）。

只借鉴产品行为与工程约束；不复制代码、界面或文案。

## 1. 两个产品是什么关系

MacTools 与 Tina 覆盖同一批「一站式 Mac 工具」需求：窗口、输入、剪贴板、声音、能耗、显示器、动态岛、系统监控、清理、卸载。差异不在功能清单，而在**组织方式**：

| 维度 | MacTools | Tina |
|---|---|---|
| 扩展模型 | 第三方插件市场（PluginKit 7，签名 catalog、ABI 分线、200 MiB 包上限） | 内置 82 个功能的 Features hub（现为 98），安装/卸载内置功能，无第三方插件 |
| 动作模型 | 一个 ActionRegistry 同时供给搜索、快捷键、工作流、Run Link、Action Grid、手势 | Command Bar 目录已覆盖功能开关、设置页、系统面板、脚本；各入口各自调用服务 |
| 自动化 | 触发器（时间/日历/app/电源/显示器/网络）+ 条件 + 工作流，带预览、运行历史、递归上限 | 仅 Keep Awake 内部：3 个条件 × 启用/停用 |
| 外观 | 内置调色板 + iTerm2/Base16/Base24 导入，亮/暗分开，玻璃/实心面板，自定义菜单栏图标 | 跟随系统外观，品牌色固定 |
| 体积 | 14.5 MB / 72 个插件目录 | 约 28 MB DMG / 82 个内置功能（现为 98） |

用户信号：MacTools #527 的评论者说这个插件让他「ditch Verssaint」（Tina 的上游）；#544 的实现说明直接写明 adapted from Vorssaint。两者用户群确实重叠，但方向相反——MacTools 靠插件生态做加法，Tina 靠内置功能与权限透明做减法。

## 2. 能力覆盖对照（只列判断结论）

| 能力 | MacTools | Tina | 结论 |
|---|---|---|---|
| 系统监控 / 菜单栏指标 | System Status、Duo Status（合并图标） | monitor 8 类指标 + 菜单栏 tokens | 平手，Tina 监控更深 |
| 窗口切换 / 贴靠 | 三模式切换器 + command-first 布局 | switcher、windowLayout、tiling、pinning | Tina 更强 |
| 剪贴板 | 加密历史、30 MB/条、512 MB 容量、按「最近使用」过期 | 历史、粘贴栈、文件预览、按天数过期 | Tina 缺容量上限与「最近使用」语义 |
| 清理 / 卸载 | Disk/Xcode Cleanup、Storage Explorer；无 app 卸载器 | Cleaner（归属规则、Trash-first）、Uninstaller | Tina 更强 |
| 动态岛 | 刘海悬停面板 | 13 个 Island 扩展 | Tina 明显更强 |
| 显示器 | 亮度回退链、True Tone、Sidecar | 亮度、预设、Night Warmth、Extra Brightness | 互有胜负 |
| 自动化 | 完整规则引擎 | 仅 Keep Awake 条件 | **MacTools 领先** |
| 外部控制 | URL API + CLI（signed broker） | `tina://launchpad`；上游 #514/#2476/#2557 仍开放 | MacTools 领先 |
| 主题 | 导入 iTerm2/Base16，亮暗分开 | 无 | MacTools 领先 |
| 第三方插件 | 有 | 无 | 明确不做（新子系统） |

## 3. 可借鉴的设计（逐条给结论）

1. **统一动作目录 + 自动化规则（MVP 采纳）**  
   MacTools 的 `docs/actions-automation.md` 规定：动作只声明一次，所有入口走同一个 executor；规则 = 1 触发 + 可选条件 + 1 工作流；默认「运行前预览」；跳过原因与运行历史可查；按规则串行、限制递归。  
   Tina 已有动作原料（Command Bar 目录、Quick Toggles、功能开关）和条件原料（`KeepAwakeAutomationSupport` 的电源/显示器/app），缺的是把它们接起来。见 issue #1。

2. **快捷键失败可见、集中反馈（MVP 采纳）**  
   MacTools #120 用户直接要求「检查当前快捷键冲突」。Tina 有 15+ 处 `RegisterEventHotKey`，失败标志分散在各功能页，中央快捷键页看不到。见 issue #2。

3. **破坏性操作的运行级历史（MVP 采纳）**  
   MacTools #347 把「规则可解释、扫描覆盖、运行级清理历史」列为清理工具取得信任的前提；#496 发现两个「清理」入口行为不一致（一个走复核、一个直接执行）。Tina Cleaner 只有 `cleanerLastAuto*` 三个数，没有逐条记录；上游 vorssaint/vorssaint-utils#4180（同一代码库，Ableton 插件 license 被清）说明后果。见 issue #3。

4. **权限中心由宿主统一持有（已具备，保持）**  
   MacTools 九类权限集中声明、插件只声明需求、失败即关闭。Tina 的 Permissions 页已做「哪些功能用哪个权限 + 未使用权限提醒」，不需要改动。

5. **卸载数据策略默认保留（已具备）**  
   MacTools 插件卸载默认 `preserve`，删除私有数据需要显式选择并二次警告。Tina Uninstaller 已有归属判定、共享数据保护、Trash-only、`TrashAppWatcher` 恢复，边界比 MacTools #350 更完整。

6. **通道隔离（已具备）**  
   MacTools stable/nightly 在 bundle ID、URL scheme、Application Support、appcast、helper、Keychain 上完全隔离；Tina 的官方/Developer 构建已是同样思路。

7. **插件市场 + 签名 catalog（拒绝）**  
   需要新的 ABI、签名、审核、沙箱与长期维护，属于新子系统；Tina 的「内置功能 + 安装/卸载」已经覆盖 90% 的按需加载收益。触发条件：出现明确的第三方扩展需求与维护者承诺。

8. **主题导入（暂缓）**  
   iTerm2/Base16 解析本身是 S（几百行 + 文件选择器），但 Tina 的面板以系统材质为主，主题化的收益没有证据；上游 issue 里只有 #1803（Island 跟随主题）一条相关诉求。触发条件：出现成批的主题相关 issue。

9. **合并菜单栏指标图标（暂缓）**  
   Duo Status 把电池/Wi-Fi/音量合成一个 24 pt 图标。Tina 的菜单栏 tokens 已支持多指标并排，是否合并是视觉取舍，不是能力缺口。

10. **CLI / URL 自动化（已有 issue，不重复提）**  
    MacTools 的 CLI 只暴露 safe/background/automatic/无参数动作，URL 4 KiB、无秘密参数。Tina 的 #514（Deeplinks）、#2476/#2557（Shortcuts/AppleScript）、#3912（CLI 控制 Keep Awake）已覆盖需求入口；等 #1 的动作目录稳定后再做，收益更大。

## 4. Bug 教训（36 个 open issue）

| 上游 issue | 教训 | 对 Tina 的适用性 |
|---|---|---|
| #506 Intel 黑苹果无 CPU 功耗 | 传感器能力缺失要有明确「不支持」状态，不能留空 | Tina 仅 Apple Silicon；上游 #3503（M5 Ultra 无功耗读数）已修复，同类风险仍在风扇/充电限制。暂不提 issue。 |
| #456 磨砂/白色壁纸下藏刘海不完整 | 覆盖式遮罩必须采样或显式降级，不能静默只盖一半 | Tina 不做藏刘海。不适用。 |
| #154 菜单栏图标无法拖拽（macOS 27 beta） | 依赖私有/AX 路径的拖拽要按 OS 版本门控 | Tina 的菜单栏重组（上游 #481/#360）已因平台 API 变更关闭，情况相同，不再提。 |
| #496 「Clean」两个入口行为不一致 | 破坏性动词要按效果命名，所有入口走同一复核路径 | 已转化为 issue #3 的一部分（运行历史 + 入口一致）。 |
| #350 卸载器被机器级完整性检查卡死 | 完整性/权限门控要按目标作用域，不能因一条不可读记录禁用全部 | Tina Uninstaller 逐 app 扫描；上游 #4452（风扇 daemon 阻塞卸载）是同类症状，已有 issue。 |
| #470 农历需求被关闭但只实现一半 | 关闭需求时要写明做了什么、没做什么 | 流程教训，不是代码问题。Tina 没有农历支持，暂不单提。 |
| #160 zsh 编辑器不跟随 source | 配置文件要当 include 图处理 | Tina 无 zsh 编辑器。不适用。 |
| #420 清洁模式没禁用键盘 | 锁定输入必须覆盖所有输入通道 | Tina CleaningMode 已在 HID 层吞掉键盘（含亮度/媒体键），保留指针解锁，设计更完整。不适用。 |
| #120 快捷键冲突检查 | 冲突要在用户能看到的地方汇总 | 采纳为 issue #2。 |
| #471 已装插件的运行状态与可执行设置 | 安装 ≠ 能用；界面要说明缺什么 | 候选，暂缓：Tina Features hub 已显示权限与能耗，追加健康态需要明确的支持工单证据。 |
| #347/#348 清理可解释性与 Trash-first | 破坏性操作要能解释「为什么安全」并留下记录 | 采纳为 issue #3。 |

## 5. 本次提交的 issue（zbl-jerry/tina）

第一轮：

1. #26 自动化规则（触发 → 现有动作，MVP，含预览与运行历史）
2. #27 中央快捷键页汇总注册失败与冲突（MVP）
3. #28 Cleaner 逐次运行历史与条目去向（MVP）

第二轮（按用户要求：S 级开关合并一条，部分具备项各提一条）：

4. #29 Quick Toggles 增加 6 个系统开关（MVP；`displayOff`/`hiddenFiles` 已存在，故不含这两项）
5. #30 动作网格（defer；Radial Menu/Quick panel/Command Bar 已覆盖）
6. #31 菜单栏指标增加 Wi-Fi 与输出音量（MVP）
7. #32 输入重映射：单键 → 单键/快捷键（MVP，严格边界）
8. #33 启动项管理器（MVP，用户域可写、系统域只读）
9. #34 Finder 右键菜单扩展（defer，需要新 extension target）
10. #35 Cleaner 系统数据汇总视图（MVP，只读）
11. #36 触控板多指手势（defer，上游用 MultitouchSupport 私有框架）
12. #37 Cleaner 补 Xcode Archives 与 SwiftPM 缓存（MVP；DerivedData/DeviceSupport 已覆盖）

第三轮：

13. #38 App 修复：检查并修复被隔离/签名异常的已安装 App（MVP）
14. #39 macOS 设置快照：保存/对比/恢复用户级系统偏好（MVP，白名单 + 回滚）
15. #40 使用统计：应用使用时长与键鼠计数，仅本地（MVP，只计数不记内容）

已有 issue 的补充评论（不新开 issue）：

- vorssaint/vorssaint-utils#1074（Disk Space Magnifier）：Storage Explorer 的扫描/不完整可见/Trash 前复核边界，并指向 #35。
- vorssaint/vorssaint-utils#3501（轻量翻译）：provider 可配置、不做内置预设、最小交互面。
- vorssaint/vorssaint-utils#2476（Shortcuts actions）：统一动作注册表、无参数动作优先、稳定 ID、URL 4 KiB/无秘密。
- zbl-jerry/tina#12（菜单栏图标 defer）：MacTools 的两层实现（基础隐藏 vs 私有接口拖拽）与 macOS 27 失效记录，建议拆分评估。

未提交：插件市场（reject）、主题导入（defer）、农历（defer）、CLI/URL（已在上游 issue 评论中补充）。

## 6. 约束核对（三个 issue 共用）

| 约束 | 结论 | 依据 |
|---|---|---|
| macOS 15 | pass | 只用 NSWorkspace/NSScreen/IOPM/Timer 等本地 API，14 可用 |
| 原生实现 | pass | Swift 重写，无新依赖 |
| 上游 Release 体积 | pass | MacTools v2.2.0 DMG 14.5 MB |
| 复杂度 | conditional | 不新增 helper/权限/系统扩展；规则引擎需自限（无分支/循环/插件） |
| 重复性 | enhancement | 分别扩展现有 Keep Awake 自动化、快捷键页、Cleaner |
| Tina 增量体积 | 估计 <1 MB | 无新资源与依赖，主要是设置页与 15 种语言字符串 |

## 附录：72 个插件逐项对照（源码清单，2026-11-27）

> 数据来源：`Plugins/*/plugin.json` 全量抽取。状态：covered = Tina 有等价功能；partial = 有相近功能但范围更窄；none = 无对应。

| 插件 | 类别 | Tina 对应 | 状态 |
|---|---|---|---|
| action-grid | system | Radial Menu / Quick panel / Command Bar | partial |
| activity-bar | monitoring | —（SessionActivity 只处理快速用户切换，不做使用统计） | none |
| ai-assistant | productivity | —（AI Agents 只监控，不处理选中文本） | none |
| ai-usage | monitoring | AgentUsage / notchAgents | covered |
| app-hotkey | productivity | Command Bar app shortcuts | covered |
| app-volume | audio | Volume mixer | covered |
| appearance | display | Quick toggles 外观切换 | covered |
| apple-music-lyrics | audio | notchLyrics | covered |
| apple-shortcuts | productivity | —（上游 #2476/#2557 开放） | none |
| auto-hide-dock | display | — | none |
| auto-hide-menu-bar | display | — | none |
| auto-input | productivity | Auto input source | covered |
| battery-charge-limit | system | Charge limit | covered |
| calendar | productivity | notchCalendar | covered |
| clipboard | productivity | Clipboard history | covered |
| clipboard-clear | storage | Auto clear clipboard | covered |
| cloudflare-r2 | productivity | — | none |
| storage-explorer | storage | —（上游 #1074 开放） | none |
| container-indicator | monitoring | — | none |
| device-battery | monitoring | PeripheralBattery（键鼠/触控板/耳机电量） | covered |
| disk-clean | storage | Cleaner | covered |
| display-brightness | display | Brightness / Extra brightness | covered |
| display-resolution | display | Display presets | covered |
| display-sleep | display | Quick toggles 的 `displayOff` | covered |
| display-true-color | display | —（只有 Night warmth） | none |
| display-volume | display | 显示器扬声器音量 | covered |
| dock-click-minimize | productivity | Dock clicks | covered |
| dock-lock | display | — | none |
| duo-status | monitoring | 菜单栏指标（单条目多指标） | partial |
| eject-disk | storage | Quick toggles | covered |
| empty-trash | storage | Quick toggles | covered |
| fan-control | system | Fan Control | covered |
| fix-damaged-app | productivity | —（无隔离属性修复） | none |
| hide-notch | display | —（Tina 做 Island，不藏刘海） | none |
| homebrew | system | Homebrew manager | covered |
| input-remapping | productivity | Super Key / Mouse buttons（非完整重映射） | partial |
| ip-overview | monitoring | 监控网络 + 本地 IP | covered |
| keep-awake | system | Keep awake | covered |
| key-stats | monitoring | —（无按键统计） | none |
| launch-control | productivity | Cleaner 登录项（部分） | partial |
| launchpad | system | Launchpad | covered |
| lock-screen | system | Quick toggles | covered |
| mac-settings | system | —（无设置 profile 保存/对比/回滚） | none |
| menu-bar-hidden | productivity | —（fork #12 defer，上游 #481 关闭） | none |
| microphone-mute | audio | Mic Mute | covered |
| middle-click | productivity | Middle click | covered |
| mouse-enhancer | productivity | Smooth/linear scroll、加速度、侧键 | covered |
| night-shift | display | Night warmth | covered |
| notch-hover-panel | display | Dynamic Island | covered |
| physical-clean-mode | display | Cleaning Mode | covered |
| power-status | monitoring | 监控 power / battery | covered |
| quit-apps | productivity | Quit apps | covered |
| quit-protection | productivity | Quit and close protection | covered |
| right-click | productivity | Finder shortcuts（无右键菜单扩展） | partial |
| saved-scripts | productivity | Command Bar 脚本 | covered |
| screenshot | productivity | Screenshot + OCR + pin | covered |
| sidecar | display | — | none |
| siri | productivity | — | none |
| stage-manager | display | — | none |
| system-data | storage | Cleaner（无系统数据分类视图） | partial |
| system-mute | audio | Mixer / Mic Mute | covered |
| system-power | system | Quick toggles（锁定/睡眠/关机） | covered |
| system-soft-restart | system | 系统组件重启 | covered |
| system-status | monitoring | System monitor | covered |
| trackpad-gestures | productivity | —（只有鼠标按键拖拽与刘海手势；上游 #967 开放） | none |
| trackpad-scale | system | —（实验性） | none |
| translator | productivity | —（上游 #3501 开放） | none |
| voice-control | productivity | — | none |
| window-layouts | productivity | Window layout + tiling + zones | covered |
| window-switcher | productivity | App switcher | covered |
| xcode-clean | storage | Cleaner 已扫 DerivedData/DocumentationCache/CoreSimulator/DeviceSupport；缺 Archives 与 SwiftPM 缓存 | partial |
| zsh-config | productivity | — | none |

统计：covered 42，partial 7，none 23。23 个无对应项里，只有 `apple-shortcuts`、`storage-explorer`、`translator` 在上游已有 issue；`fix-damaged-app`、`mac-settings`、`ai-assistant` 属于可评估但当前无需求证据的候选，其余为平台特定或价值较低的利基功能。

## 附录：源码级验证记录

文档结论在源码中的对应实现（本次抽查，不是全量阅读）：

- 动作系统：`Sources/Core/Actions/ActionRegistry.swift`（436 行）、`ActionExecutor.swift`（829 行）、`ActionRunLinkService.swift`；所有入口共用注册/执行层。
- 自动化：`Sources/Core/Automation/` 共 10 个文件、约 4,700 行；`AutomationRuleModels.swift` 定义 schedule/calendar/application/power/display/network 六类触发；`WorkflowRunner.swift` 有 `WorkflowExecutionLimits.maximumDepth`；`AutomationRuntime.swift` 有 `maximumConcurrentRuns` 与去重窗口。
- 快捷键：`GlobalShortcutManager.swift` 维护集中式 `registrationStatuses`；`ShortcutAssignmentService.swift` 返回 `.conflict(ownerDescription:)` / `.registrationFailed(code:)`。
- 清理：`Plugins/DiskClean/Sources/DiskCleanSafetyPolicy.swift`（路径形状/符号链接/敏感根目录）、`DiskCleanExecutor.swift`（preflight + 逐条 revalidation，结果粒度含 `.trashed(stagedName:)`、`.changedSinceScan`、`.partiallyDeleted`、`.rollbackBlocked`）。

未读范围：其余约 45 万行 Swift、119 个测试文件、约 70 篇文档（`docs/user-stories`、`site/`、`scripts/`、`homebrew/`）。因此「功能与设计」结论有文档 + 清单 + 关键源码三层证据；「实现细节」结论仅限上述文件。

## 2026-12-12 状态更新

本文的对照基线是 `dev` @ `c14d1ee`、82 个 `AppFeature`。当前 `dev` 为 3.17.5，`FeatureCatalog.swift` 中 **98** 个 `AppFeature`，测试断言同步为 98。

13 条 issue 的落地情况（均在 3.8.0 及之后）：

| Issue | 主题 | 状态 |
|---|---|---|
| #26 | 自动化规则 | ✅ 3.8.0：按计划、电源/显示器连接、App 启动，开启或关闭一个受支持功能 |
| #27 | 中央快捷键页汇总注册失败 | ✅ 3.8.0：列出无法注册的快捷键并可在同一页重试 |
| #28 | Cleaner 逐次运行历史 | ✅ 3.8.0：显示每次清理移动、释放或留下的内容 |
| #29 | Quick Toggles 增加系统开关 | ◐ 3.8.0：新增 Dock 自动隐藏、Dock 锁定、菜单栏自动隐藏、Stage Manager 四项 |
| #30 | 动作网格 | ❌ 维持 defer；已有 Radial Menu 与 Command Bar |
| #31 | 菜单栏 Wi-Fi 与输出音量 | ✅ 3.8.0：点击音量读数可直接打开输出控制 |
| #32 | 输入重映射 | ✅ 3.8.0：单键或快捷键映射到另一个，支持无修饰单键；全局规则，无按 App 生效 |
| #33 | 启动项管理器 | ✅ 3.8.0：用户域可管理，系统项只读；3.8.1-beta.1 修复 Apple Cryptex 场景 |
| #34 | Finder 右键菜单扩展 | ❌ 维持 defer；现有 Finder 扩展只负责 New File |
| #35 | Cleaner 系统数据汇总 | ✅ 3.8.0：只读 System Data 分解 |
| #36 | 触控板多指手势 | ◐ 仅三指/四指物理点击→中键（`MiddleClickService`，MultitouchSupport）；完整手势→动作未做 |
| #37 | Cleaner 补 Xcode Archives / SwiftPM 缓存 | ◐ 3.8.0：旧 Xcode Archives 可被扫描；SwiftPM 缓存未见单独记录 |
| #38 | App 修复 | ✅ 3.8.0：解释无法打开的原因，签名与安全检查通过后才提供修复 |
| #39 | macOS 设置快照 | ✅ 3.8.0：Dock/Finder/键盘/截图设置，撤销只回滚上次应用的项 |
| #40 | 使用统计 | ✅ 3.8.0：每日屏幕时间、App 使用与输入计数，仅本地、不记录输入内容 |

仍未做的方向与本文结论一致：第三方插件市场（reject）、主题导入（defer）、合并菜单栏指标（defer）、完整 CLI/URL 自动化（依赖动作目录稳定）。

### 上游复核（2026-12-12）

- 稳定版 v2.2.5（2026-12-07，14.94 MB）：自动化可按计划保存并设置内置屏精确亮度；支持系统提醒事项；插件通知可直接在 Finder 显示文件；引入 Voice Assistant 内置动作与浮动面板审批；Island 面板可从 Dynamic Island 变形；插件侧新增 Apple Music 歌词、Quit Protection、剪贴板预览折叠等。
- 仓库 1,466 stars、47 个 open issue、最近推送 2026-12-12（nightly `123.1`）。
- 结论不变：插件市场仍 reject；自动化、中央快捷键页、清理运行历史等方向已在 Tina 3.8.0 落地。
