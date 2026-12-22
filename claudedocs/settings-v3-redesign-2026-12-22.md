# Tina 设置与多入口体验优化方案 · #134（v3 归档版）

> **状态**：Implemented (P1–P2 已合入，P3 待办) · 2026-12-22 · 基线 `Tina 3.24.1` (`dev @ 6419850f8`)
> **落地记录**：PR [#163](https://github.com/zbl-jerry/tina/pull/163)（`Tina 3.24.0` 核心架构） · PR [#166](https://github.com/zbl-jerry/tina/pull/166)（固定项排序、外部入口路由一致化与官网模拟器 1:1 同步） · [原始讨论 #134](https://github.com/zbl-jerry/tina/issues/134) · [工程与功能契约](../docs/DEVELOPMENT.md#feature-contracts)
> **资产说明**：开发前用于方案评审的临时目录 `docs/assets/settings-134/`（旧版 `current.png` 与 `preview-v3.html`）已完成使命并移除；后续视觉与交互核对统一以原生 `Tina (Developer).app` 及官网交互模拟器（`website/src/macos/SettingsWindow.tsx`）为准。

---

## 一、核心结论

**不引入「全部设置」三层套娃目录，不强行重写现有高完成度长页面，也不引入任何非原生视觉元素。**

通过四项符合 macOS 与 Tina 原生基因的结构优化，将全量安装（98 项功能）时的侧栏从 **88 行 / 9 组** 自然收敛为 **17 行 / 4 组**（基础预设下 **9 行 / 3 组**，电池与安静预设下 **7 行 / 2 组**，零空页、零冗余跳转）：

1. **按领域收敛碎片开关**：停止把已有的共享聚合页（`toolOnlyPages`）强行打散成 45+ 个单开关侧栏行；将 Tina 现有的 `MouseSettings.legendCard` 推广为公共组件 **`SettingsLegendCard`**，让每个领域页自带「实时开关状态总览 + 一键定位/跳转」。
2. **明确「管理工具（工作台）」边界**：把全部 **16 个**以维护列表/规则/代码/系统对象为主的管理工具收归统一「工作台」（按开发与运维 / 内容与自动化 / 维护与诊断 3 组呈现，带实时状态与图钉）；未安装任何管理工具时自动隐藏，避免新手看到空页。
3. **开放高频「已固定」置顶区**：用户可将任意高频管理工具、领域页或具体子功能固定到侧栏「已固定」（0 项隐藏，上限 8 项，支持拖拽排序、右键上移/下移与设置备份），实现常用项 1 次点击直达。
4. **保留全部既有交互优势与视觉基因**：保留原地侧栏分组搜索与键盘导航、保留 `Monitor`/`Notch`/`Shortcuts`/`FeatureHub`/`MenuBar` 的成熟结构、100% 沿用 **SF Symbols + `SettingsCard` + `SettingsRow` + 原生 `NavigationSplitView`**。

---

## 二、对旧版草案（v2）问题的复盘与修正

| 维度 | 旧版草案（v2）的问题 | 最终落地（v3）方案 |
| :--- | :--- | :--- |
| **导航深度与冗余** | 用右侧「全部设置」9 宫格替代侧栏，把原本 1 次点击劣化为 3 次钻取；基础预设下出现仅装 1 项功能的空荡卡片，且与侧栏重复。 | **废除「全部设置」中转层**。按领域聚合直接置于侧栏（全量 17 行、基础 9 行），所有已安装领域 1 次点击即达。 |
| **分类体系分裂** | 同时存在 3 套互不对齐的分类：全部设置 vs 功能与权限（`FeatureGroup` 8 组）vs 工作台。 | **统一为以 `FeatureGroup` 为主干的心智分类**；侧栏领域页与功能中心分组名称对齐。 |
| **「工作台」边界武断** | 仅硬编码 8 项工具，遗漏卸载器、结束进程、验证码、媒体、App 修复、macOS 设置快照、输入重映射、使用统计；基础预设呈现空页。 | 收齐全部 **16 个管理/编辑型工具**；无已安装管理工具时隐藏「工作台」入口。 |
| **固定项过窄 & 页面硬缝** | 固定上限死锁 4 项；把「高级（备份/清权限/完全卸载）」缝进「关于与维护」分段标签。 | 固定项上限放宽至 **8 项**（支持拖拽与右键排序）；**保持「高级」独立**，「新功能」「支持」收纳于「关于」页内链（原路由与搜索仍直达）。 |
| **破坏性重做长页面** | 强行给长页面塞入宽分段器或双层 Segmented Control，破坏 `Monitor` 实时预览与 `MenuBar` 图标画廊。 | **零破坏复用既有成熟页面**：保留 `MonitorSettings` 顶部固定实时预览并补充轻量页内锚点跳转胶囊；保留 `FeatureHubSettings` 现有双 Tab、页内搜索与预设并在已安装行增加行内「前往设置」。 |
| **搜索与历史退化** | 搜索接管右侧整页并压入历史栈，打断当前编辑页。 | **保留侧栏原地分组搜索**（`SettingsSearchSupport` + `↑/↓/↵`），搜索不污染历史栈；外部入口统一经 `SettingsRouter.request` 清空搜索并展开目标分组。 |
| **视觉与图标违背审美** | 引入第三方 SVG 图标与 Web 卡片风格，偏离 macOS 原生美学。 | **100% 沿用原生 SF Symbols、`SettingsCard`、`SettingsRow` 与 `NavigationSplitView`**，完整适配浅色、深色、高对比度与 Liquid Glass。 |

---

## 三、已落地的信息架构（IA v3）

### 3.1 侧栏结构（全量 17 行 / 4 组，含按需显示的「已固定」）

所有未安装功能的对应行与空分组遵循 `FeatureVisibilitySupport` 自动隐藏；侧栏分组折叠状态存入本机 `DefaultsKey.settingsCollapsedSections`（不进设置备份），核心区始终保持展开。

| 侧栏分区 | 行项（全量安装时） | 覆盖范围与交互规则 |
| :--- | :--- | :--- |
| **核心** *(常驻展开)* | 1. **功能与权限** (`.features`)<br>2. **通用** (`.general`)<br>3. **菜单栏** (`.panelConfiguration`)<br>4. **Dynamic Island** (`.notch`)<br>5. **监视** (`.monitor`) | • **功能与权限**：延续 `功能 / 权限` 双 Tab + 页内搜索 + 套装预设 + 未使用批量清理 + 13 类权限，安装后行内提供「前往设置」。<br>• **菜单栏**：保留面板标签拖拽、SF Symbol 图标画廊、Apple 菜单标志与图标整理。<br>• **Dynamic Island**：保留原生 5 Tab（布局 / 内容 / 活动 / 行为 / 小伙伴）。<br>• **监视**：保留顶部固定实时预览 `MenuBarMetricsPreview`、可拖拽指标与风扇控制，顶部增加轻量页内锚点跳转胶囊。 |
| **已固定** *(0 项时隐藏)* | 用户手动固定（0–8 项） | • 支持固定任意管理工具、领域页或具体子功能锚点。<br>• 入口：右上角 Toolbar 图钉按钮 + 工作台/领域页行图钉 + 侧栏右键菜单；支持拖拽排序与右键上移/下移（18 种语言），保留隐藏未安装固定项的槽位。<br>• 首次启动与升级不预置虚假收藏。 |
| **工作台** *(无已安装工具时隐藏)* | 6. **管理工具** (`.workspace`) | • 收纳全部 **16 个管理/编辑型工具**（见 §3.2），按「开发与运维 / 内容与自动化 / 维护与诊断」3 组 `SettingsCard` 呈现，带图钉；点击进入原工具完整界面，后退键/鼠标侧键返回工作台。 |
| **偏好设置** *(默认展开，可折叠)* | 7. **能耗与显示** (6 项)<br>8. **声音** (7 项)<br>9. **鼠标与触控板** (12 项)<br>10. **键盘与输入** (5 项)<br>11. **窗口与程序坞** (9 项)<br>12. **剪贴板与文件** (7 项)<br>13. **屏幕捕捉** (4 项)<br>14. **快捷工具** (9 项) | • 与 `FeatureGroup` 强对齐，消除 `toolOnlyPages` 碎片行。<br>• 聚合页顶部使用 **`SettingsLegendCard`** 展示已安装子功能及实时开关圆点，点击直达对应卡片或子页。<br>• 多独立子页领域（键盘与输入 / 窗口与程序坞 / 剪贴板与文件）：仅安装 1 项时零跳转直达子页；安装多项时展示带实时状态点与图钉的子入口列表。 |
| **App** *(常驻底部)* | 15. **键盘快捷键** (`.shortcuts`)<br>16. **高级** (`.advanced`)<br>17. **关于** (`.about`) | • **键盘快捷键**与**高级**保持独立。<br>• **关于**页底部内链 **「新功能」** 与 **「支持」**（原 `.releaseNotes`、`.support` 路由与搜索保持直达）。 |

### 3.2 全部 98 项 `AppFeature` 归属校验

- **核心区（22 项）**：Dynamic Island 13 项（`notch` + 12 扩展含 `notchMascot`）、监视 8 项（`monitorCPU/GPU/Memory/Network/Disk/Power` + `connectedDevices` + `fanControl`）、`menuBarOrganizer`（归属菜单栏页）。
- **工作台 / 管理工具（16 项）**：
  - **开发与运维 (5)**：`hostsProfiles`、`homebrew`、`portManager`、`killProcess`、`launchItems`
  - **内容与自动化 (5)**：`textSnippets`、`automation`、`totpAuthenticator`、`mediaTools`、`inputRemapping`
  - **维护与诊断 (6)**：`cleaner`（含 `DeveloperStorageWindow`）、`uninstaller`、`appUpdates`、`appRepair`、`macSettings`、`usageStats`
- **偏好设置领域页（59 项 + 1 项纯功能中心管理 = 60 项）**：
  - **能耗与显示 (6)**：`keepAwake`、`brightness`、`extraBrightness`、`nightWarmth`、`bluetoothSleep`、`chargeLimit`（含 Apple Silicon 固件级限充）
  - **声音 (7)**：`mixer`、`soundOutputSwitcher`、`audioPriority`、`micMute`、`musicBlock`、`captions`、`typingSounds`
  - **鼠标与触控板 (12)**：`scrollInverter`、`scrollHorizontal`、`scrollZoom`、`focusFollowsMouse`、`smoothScroll`、`linearScroll`、`scrollSpeed`、`mouseAcceleration`、`mouseNavigation`、`mouseButtonShortcuts`、`middleClick`、`mouseClickDebounce`
  - **键盘与输入 (5)**：`superKey`、`keyboardDebounce`、`layoutFix`、`autoInputSource`、`quitWindowProtection`
  - **窗口与程序坞 (9)**：`switcher`、`dockPreview`、`dockClick`、`spacesOrder`、`windowLayout`、`windowMaximizer`、`windowPinning`、`launchpad`、`autoQuit`
  - **剪贴板与文件 (7)**：`clipboardHistory`、`pastePlain`、`finderCutPaste`、`finderRename`、`finderNewFile`、`shelf`、`urlCleaner`（另 `diskImageInstaller` 仅在「功能与权限」管理）
  - **屏幕捕捉 (4)**：`screenshot`（含滚动截图锚点）、`screenRecorder`、`screenOCR`（含二维码识别锚点）、`colorPicker`
  - **快捷工具 (9)**：`commandBar`、`radialMenu`、`quickLauncher`、`quickToggles`、`quitApps`、`cameraPreview`、`wallpaper`、`scratchpad`、`cleaningMode`

*(22 + 16 + 6 + 7 + 12 + 5 + 9 + 8[含 `diskImageInstaller`] + 4 + 9 = **98 项 `AppFeature` 全覆盖**，已由 `Tests/SettingsFeatureTests.swift` 锁死校验。)*

### 3.3 不同安装规模下的实测侧栏规模

| 场景 | 已安装功能 | 重构前（3.23.3） | **现状（V3）** |
| :--- | ---: | :--- | :--- |
| 全新安装「基础」预设 | 8 | 11 行 / 4 组 | **9 行 / 3 组**（隐藏空工作台） |
| 「窗口」预设 | 5 | 13 行 / 3 组 | **7 行 / 3 组** |
| 「电池与安静」预设（3 项监视指标） | 3 | 9 行 / 2 组 | **7 行 / 2 组**（隐藏空工作台与空偏好设置） |
| 全量压力场景 | 98 | **88 行 / 9 组** | **17 行 / 4 组** + 0–8 固定 |

---

## 四、四大入口职责边界

| 表面（Surface） | 定位原则 | 默认原地操作 | 进入设置窗口动作 |
| :--- | :--- | :--- | :--- |
| **菜单栏面板** (`MenuPanelView`) | 瞬时状态 & 原地快切 | 实时读数、保持唤醒、混音器、嵌入式快切工具（Hosts、端口、验证码、进程、更新、自动输入源） | 统一经 `SettingsRouter.shared.request(...)` 打开对应设置页，自动清空搜索并展开分组 |
| **Dynamic Island** (`NotchService`) | 环境感知 & 实时活动 | 音乐/歌词、倒计时、日历、AI 智能体进度、暂存架拖放、系统反馈 | 直达对应 `NotchSettingsLocation` 或功能锚点，不抢占焦点 |
| **命令栏** (`CommandBar`) | 键盘优先的动作与路由中枢 | 立即执行开关/动作 + 全局搜索 98 项功能设置 | 统一经 `SettingsRouter.shared.request(...)` 进入目标配置页 |
| **设置窗口** (`SettingsWindow`) | 深度配置 + 工具工作台 + 功能/权限治理 | 原地侧栏搜索、固定高频项与排序、领域总览卡一键跳卡 | 单一 `SettingsRouter` + 浏览器式前进/后退 + 鼠标侧键导航；既有深链接 100% 兼容 |

---

## 五、视觉规范（严格对齐 Tina 原生设计）

- **唯一图标源**：原生 **SF Symbols**（侧栏图标无底色块 `frame(width: 18)`；卡片与行图标统一 `26×26pt`、`Color.accentColor.opacity(0.12)` 浅底 + `12pt semibold` 强调色符号），严禁第三方图标库或多色渐变底块。
- **窗口与画布**：`NavigationSplitView(style: .balanced)`，侧栏 `198–240pt`（ideal `210pt`），最小窗口 `772×528pt`，保留 `NSHostingController.sizingOptions = []` 与 `GeometryReader` 防撑爆保护；详情页 `maxWidth: 760` + `padding(22)`。
- **容器与多语言**：统一复用 `SettingsCard` 与 `ViewThatFits` 分段/菜单回退，完整覆盖全部 **18 种 `AppLanguage`**，兼容浅色/深色/高对比度/Liquid Glass。
- **无障碍与键盘**：保留 `⌘⌃S` 切侧栏、前进/后退快捷键与鼠标侧键、侧栏搜索 `↑/↓/↵/Esc`；固定操作同时提供常驻 Toolbar 按钮、行内按钮、拖拽排序与右键上移/下移菜单。

---

## 六、实现代码地图与分期进度

### 6.1 已落地的核心文件

- **目录、固定项与可达性规则**：[`SettingsNavigationSupport.swift`](../Sources/Tina/UI/Settings/SettingsNavigationSupport.swift)（`SettingsWorkspaceCatalog`、`SettingsDomainCatalog`、`SettingsPinSupport`、`SettingsNavigationSupport.v3SidebarSections` / `isDestinationReachable` / `sidebarSelection`）
- **工作台与领域聚合视图**：[`SettingsDomainViews.swift`](../Sources/Tina/UI/Settings/SettingsDomainViews.swift)（`SettingsPinStore`、`WorkspaceSettings`、`SoundDomainSettings`、`KeyboardDomainSettings`、`WindowsDockDomainSettings`、`FilesDomainSettings`）
- **公共卡片与总览组件**：[`SettingsCard.swift`](../Sources/Tina/UI/Settings/SettingsCard.swift)（`SettingsLegendCard`、`SettingsDomainLinkRow`）
- **主窗口、路由与外部入口**：[`SettingsView.swift`](../Sources/Tina/UI/Settings/SettingsView.swift)、[`FeatureVisibilitySupport.swift`](../Sources/Tina/UI/Settings/FeatureVisibilitySupport.swift)（`SettingsRouter.request(_:)`）
- **偏好与备份边界**：[`Defaults.swift`](../Sources/Tina/Core/Defaults.swift) & [`SettingsBackupSupport.swift`](../Sources/Tina/Core/SettingsBackupSupport.swift)（`settingsPinnedItems` 纳入备份且导入时校验去重截断不隐式安装；`settingsCollapsedSections` 列入 `machineStateKeys` 不入备份）
- **18 语言文案**：[`SettingsNavigationStrings.swift`](../Sources/Tina/Core/SettingsNavigationStrings.swift)
- **测试覆盖**：[`SettingsFeatureTests.swift`](../Tests/SettingsFeatureTests.swift)、[`FeatureCatalogTests.swift`](../Tests/FeatureCatalogTests.swift)、[`PreferencesFeatureTests.swift`](../Tests/PreferencesFeatureTests.swift)
- **官网 1:1 模拟器**：[`website/src/macos/SettingsWindow.tsx`](../website/src/macos/SettingsWindow.tsx)、[`website/tests/desktop.spec.ts`](../website/tests/desktop.spec.ts)

### 6.2 分期落地状态

| 阶段 | 交付内容 | 状态 |
| :--- | :--- | :--- |
| **P1 · 领域聚合与固定项** | 抽离 `SettingsLegendCard`；侧栏停止打散 `toolOnlyPages`；新增领域聚合容器；上线「已固定」区（0–8 项、Toolbar 按钮、右键菜单、拖拽与上下排序、备份支持）与侧栏折叠持久化；修复 `ensureVisiblePage()` 改查完整可达目录。 | ✅ **已完成**（PR #163 + #166） |
| **P2 · 工作台、监视跳转与官网同步** | 上线「管理工具」工作台（16 项 / 3 组，空时隐藏）；「关于」页内链「新功能 / 支持」达成 17 行目标；「监视」页顶部补快速锚点胶囊；功能中心已安装行补「前往设置」；20 处外部入口统一经 `SettingsRouter.request`；官网模拟器同步 V3 架构与 `v3.24.1` 快照。 | ✅ **已完成**（PR #163 + #166） |
| **P3 · 跨入口文案对齐与旧表单迁移** | 1. 统一菜单栏工具快切面板的「动词 + 对象」设置入口文案，进一步区分命令栏里的“快切”与“管理”动作。<br>2. 分批将剩余旧 `.formStyle(.grouped)` 页面平滑迁移至 `SettingsCard` 视觉语言；视需要为低频聚合卡片增加关闭态精简单行折叠。 | ⏳ **待后续迭代** |

---

## 七、已确认的设计决策

- [x] **「工作台」在侧栏的形态**：固定为侧栏 1 个「管理工具」总览入口 + 用户手动固定高频项至「已固定」（不按数量阈值自动切换形态，避免导航突变）。
- [x] **已固定上限与排序**：上限设为 **8 项**，同时支持侧栏拖拽排序与右键「上移 / 下移」，卸载对应功能时隐藏但不丢失备份槽位。
- [x] **废弃草图资产清理**：已移除未跟踪目录 `docs/assets/settings-134/`（`current.png`、`preview-v3.html`），本文档归档至 `claudedocs/settings-v3-redesign-2026-12-22.md`。
