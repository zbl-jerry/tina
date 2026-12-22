import { useMemo, useState } from 'react'
import {
  Settings,
  PanelTop,
  LayoutGrid,
  Laptop,
  Activity,
  Fan,
  Command,
  Sliders,
  Keyboard,
  BarChart3,
  Wrench,
  Zap,
  KeyRound,
  Volume2,
  Captions,
  Moon,
  Globe,
  MessageSquare,
  ChevronDown,
  ChevronRight,
  ChevronLeft,
  PanelLeft,
  Download,
  Upload,
  Copy,
  Check,
  Clock,
  Wifi,
  HardDrive,
  BatteryCharging,
  Sparkles,
  Star,
  Heart,
  Flame,
  Leaf,
  ShieldCheck,
  Maximize2,
  Minimize2,
  MoveHorizontal,
  Plus,
  Music,
  Timer as TimerIcon,
  ExternalLink,
  Camera,
  Image as ImageIcon,
  FileText,
  Scissors,
  Pipette,
  Compass,
  MicOff,
  Sun,
  Bluetooth,
  Monitor,
  Pin,
  Mouse,
  Clipboard,
  FolderPlus,
  Inbox,
  Link2,
  Trash2,
  Network,
  Info,
  Power,
  Package,
  AppWindow,
  ScanText,
  Video,
  ShieldAlert,
  FileCode,
  RefreshCw,
  Layers,
  ChevronUp,
  X,
} from 'lucide-react'
import type { MacCopy } from './i18n'
import type { MixerChannel } from './DynamicIsland'
import type { TOTPItem } from './MenuBarPopover'
import FeatureDetailPane from './FeatureDetailPane'

export type TinaAppearance = 'system' | 'light' | 'dark'
export type MonitorStyle = 'numeric' | 'bars'
export type IslandSize = 'compact' | 'spacious' | 'custom'

export type SettingsDomainId =
  | 'energy'
  | 'sound'
  | 'mouse'
  | 'keyboard'
  | 'windowsDock'
  | 'files'
  | 'capture'
  | 'quickTools'

export type SettingsPageId =
  | 'general'
  | 'menubar'
  | 'features'
  | 'workspace'
  | 'island'
  | 'monitor'
  | 'fan'
  | 'totp'
  | 'mixer'
  | 'captions'
  | 'organizer'
  | 'awake'
  | 'shortcuts'
  | 'advanced'
  | 'about'
  | 'support'
  | 'guide'
  | 'changelog'
  | `domain:${SettingsDomainId}`
  | `feature:${string}`

export interface CatalogFeature {
  id: string
  title: string
  group: string
  groupId: string
  description: string
  beta: boolean
  permissions: string[]
}

export interface GuideArticle {
  id: string
  title: string
  steps: { id: string; text: string }[]
  scene?: string
}

export interface ChangelogVersion {
  version: string
  date: string
  sections: { title: string; items: string[] }[]
}

export interface MonitorMetricsState {
  cpu: boolean
  memory: boolean
  network: boolean
  disk: boolean
  gpu: boolean
  battery: boolean
}

interface Props {
  l: MacCopy
  locale: string
  base: string
  icon: string
  downloadURL: string
  version: string
  localeLinks: { code: string; label: string; href: string }[]
  page: SettingsPageId
  setPage: (p: SettingsPageId) => void
  tinaAppearance: TinaAppearance
  setTinaAppearance: (a: TinaAppearance) => void
  launchAtLogin: boolean
  setLaunchAtLogin: (v: boolean) => void
  keepAwakeHotkeyOn: boolean
  setKeepAwakeHotkeyOn: (v: boolean) => void
  monitorMetrics: MonitorMetricsState
  setMonitorMetrics: (m: MonitorMetricsState) => void
  monitorStyle: MonitorStyle
  setMonitorStyle: (s: MonitorStyle) => void
  panelTabsEnabled: Record<string, boolean>
  setPanelTabsEnabled: (t: Record<string, boolean>) => void
  menuBarIconChoice: string
  setMenuBarIconChoice: (c: string) => void
  islandEnabled: boolean
  setIslandEnabled: (v: boolean) => void
  islandSize: IslandSize
  setIslandSize: (s: IslandSize) => void
  islandGlass: boolean
  setIslandGlass: (v: boolean) => void
  features: CatalogFeature[]
  presets: Record<string, string[]>
  installed: string[]
  setInstalled: (ids: string[]) => void
  articles: GuideArticle[]
  changelog: ChangelogVersion[]
  totpItems: TOTPItem[]
  totpRemaining: number
  onCopyTOTP: (item: TOTPItem) => void
  onImportSampleTOTP: () => void
  onExportTOTP: () => void
  channels: MixerChannel[]
  onChannelChange: (id: string, patch: Partial<MixerChannel>) => void
  menuIconsVisible: boolean
  setMenuIconsVisible: (v: boolean) => void
  captionsOn: boolean
  setCaptionsOn: (v: boolean) => void
  brightness: number
  setBrightness: (v: number) => void
  warmth: number
  setWarmth: (v: number) => void
  onOpenIsland: () => void
  onShowHud: (msg: string) => void
  onClose: () => void
  isMax: boolean
  onToggleMax: () => void
  onStartDrag: (e: React.PointerEvent<HTMLDivElement>) => void
  onDragMove: (e: React.PointerEvent<HTMLDivElement>) => void
  onDragEnd: () => void
}

const ICON_CHOICES = ['tina', 'bolt', 'star', 'heart', 'flame', 'sparkles', 'leaf', 'cpu', 'fan', 'command']
const MAX_PINS = 8

const WORKSPACE_GROUPS: {
  id: 'devOps' | 'contentAutomation' | 'maintenance'
  zh: string
  en: string
  features: string[]
}[] = [
  {
    id: 'devOps',
    zh: '开发与运维',
    en: 'Dev & System',
    features: ['hostsProfiles', 'homebrew', 'portManager', 'killProcess', 'launchItems'],
  },
  {
    id: 'contentAutomation',
    zh: '内容与自动化',
    en: 'Content & Automation',
    features: ['textSnippets', 'automation', 'totpAuthenticator', 'mediaTools', 'inputRemapping'],
  },
  {
    id: 'maintenance',
    zh: '维护与诊断',
    en: 'Maintenance & Diagnostics',
    features: ['cleaner', 'uninstaller', 'appUpdates', 'appRepair', 'macSettings', 'usageStats'],
  },
]

const WORKSPACE_FEATURE_SET = new Set(WORKSPACE_GROUPS.flatMap((g) => g.features))

const DOMAIN_DEFS: {
  id: SettingsDomainId
  zh: string
  en: string
  descZh: string
  descEn: string
  icon: typeof Settings
  features: string[]
}[] = [
  {
    id: 'energy',
    zh: '能耗与显示',
    en: 'Energy & Display',
    descZh: '保持唤醒、显示器亮度与预设、夜间暖色、蓝牙休眠与充电上限。',
    descEn: 'Keep Awake, display brightness and presets, Night Warmth, Bluetooth sleep, and Charge Limit.',
    icon: Zap,
    features: ['keepAwake', 'brightness', 'extraBrightness', 'nightWarmth', 'bluetoothSleep', 'chargeLimit'],
  },
  {
    id: 'sound',
    zh: '声音',
    en: 'Sound',
    descZh: '各 App 音量混音、音频设备切换、实时字幕与音效控制。',
    descEn: 'Per-app volume, output switching, captions, and audio controls.',
    icon: Volume2,
    features: ['mixer', 'soundOutputSwitcher', 'audioPriority', 'micMute', 'musicBlock', 'captions', 'typingSounds'],
  },
  {
    id: 'mouse',
    zh: '鼠标与触控板',
    en: 'Mouse & Trackpad',
    descZh: '平滑滚动、滚动方向、指针加速、鼠标按键快捷键与防抖过滤。',
    descEn: 'Smooth scrolling, scroll direction, acceleration, button shortcuts, and click filtering.',
    icon: Mouse,
    features: [
      'scrollInverter',
      'scrollHorizontal',
      'scrollZoom',
      'focusFollowsMouse',
      'smoothScroll',
      'linearScroll',
      'scrollSpeed',
      'mouseAcceleration',
      'mouseNavigation',
      'mouseButtonShortcuts',
      'mouseClickDebounce',
      'middleClick',
    ],
  },
  {
    id: 'keyboard',
    zh: '键盘与输入',
    en: 'Keyboard & Input',
    descZh: '按键行为、自动切换输入法与防误触保护。',
    descEn: 'Key behavior, input source switching, and quit protection.',
    icon: Keyboard,
    features: ['superKey', 'keyboardDebounce', 'layoutFix', 'autoInputSource', 'quitWindowProtection'],
  },
  {
    id: 'windowsDock',
    zh: '窗口与程序坞',
    en: 'Windows & Dock',
    descZh: '窗口切换、分屏布局、程序坞预览与窗口置顶。',
    descEn: 'Window switching, tiling layouts, Dock previews, and pinning.',
    icon: AppWindow,
    features: [
      'switcher',
      'dockPreview',
      'dockClick',
      'spacesOrder',
      'windowLayout',
      'windowMaximizer',
      'windowPinning',
      'launchpad',
      'autoQuit',
    ],
  },
  {
    id: 'files',
    zh: '剪贴板与文件',
    en: 'Clipboard & Files',
    descZh: '剪贴板历史、访达增强、暂存架与链接清理。',
    descEn: 'Clipboard history, Finder actions, Shelf, and URL cleanup.',
    icon: Clipboard,
    features: ['clipboardHistory', 'pastePlain', 'finderCutPaste', 'finderRename', 'finderNewFile', 'shelf', 'urlCleaner'],
  },
  {
    id: 'capture',
    zh: '屏幕捕捉',
    en: 'Screen Capture',
    descZh: '截图、滚动截图、录屏、屏幕文字识别与取色器。',
    descEn: 'Screenshots, scrolling capture, screen recording, OCR, and color picker.',
    icon: Camera,
    features: ['screenshot', 'screenRecorder', 'screenOCR', 'colorPicker'],
  },
  {
    id: 'quickTools',
    zh: '快捷工具',
    en: 'Quick Tools',
    descZh: '命令栏、环形菜单、快捷面板、开关、壁纸、便签与清洁模式。',
    descEn: 'Command Bar, Radial Menu, Quick Panel, toggles, wallpaper, Scratchpad, and Cleaning Mode.',
    icon: Sparkles,
    features: [
      'commandBar',
      'radialMenu',
      'quickLauncher',
      'quickToggles',
      'quitApps',
      'cameraPreview',
      'wallpaper',
      'scratchpad',
      'cleaningMode',
    ],
  },
]

const NON_PINNABLE_PAGES = new Set<SettingsPageId>([
  'features',
  'general',
  'workspace',
  'shortcuts',
  'advanced',
  'about',
  'changelog',
  'support',
  'guide',
])

export default function SettingsWindow(props: Props) {
  const {
    l,
    locale,
    base,
    icon,
    downloadURL,
    version,
    localeLinks,
    page,
    setPage,
    tinaAppearance,
    setTinaAppearance,
    launchAtLogin,
    setLaunchAtLogin,
    keepAwakeHotkeyOn,
    setKeepAwakeHotkeyOn,
    monitorMetrics,
    setMonitorMetrics,
    monitorStyle,
    setMonitorStyle,
    panelTabsEnabled,
    setPanelTabsEnabled,
    menuBarIconChoice,
    setMenuBarIconChoice,
    islandEnabled,
    setIslandEnabled,
    islandSize,
    setIslandSize,
    islandGlass,
    setIslandGlass,
    features,
    presets,
    installed,
    setInstalled,
    articles,
    changelog,
    totpItems,
    totpRemaining,
    onCopyTOTP,
    onImportSampleTOTP,
    onExportTOTP,
    channels,
    onChannelChange,
    menuIconsVisible,
    setMenuIconsVisible,
    captionsOn,
    setCaptionsOn,
    brightness,
    setBrightness,
    warmth,
    setWarmth,
    onOpenIsland,
    onShowHud,
    onClose,
    onToggleMax,
    onStartDrag,
    onDragMove,
    onDragEnd,
  } = props

  const isZh = locale.startsWith('zh')
  const [sidebarOpen, setSidebarOpen] = useState(true)
  const [sidebarSearch, setSidebarSearch] = useState('')
  const [featureSearch, setFeatureSearch] = useState('')
  const [featureTab, setFeatureTab] = useState<'features' | 'permissions'>('features')
  const [islandSubTab, setIslandSubTab] = useState<'layout' | 'content' | 'activity' | 'behavior' | 'mascot'>('layout')
  const [islandLiquidGlass, setIslandLiquidGlass] = useState(false)
  const [islandHoverOpen, setIslandHoverOpen] = useState(true)
  const [islandHideFullscreen, setIslandHideFullscreen] = useState(true)
  const [islandMascotStyle, setIslandMascotStyle] = useState<'minimal' | 'cat' | 'ghost'>('minimal')
  const [islandContentFlags, setIslandContentFlags] = useState<Record<string, boolean>>({
    music: true,
    agents: true,
    timer: true,
    calendar: true,
    downloads: true,
    lyrics: true,
  })
  const [fanFocusRing, setFanFocusRing] = useState(false)
  const [collapsedGroups, setCollapsedGroups] = useState<Record<string, boolean>>({})
  const [pinnedPages, setPinnedPages] = useState<SettingsPageId[]>([])
  const [pinLimitShown, setPinLimitShown] = useState(false)
  const [draggingPin, setDraggingPin] = useState<SettingsPageId | null>(null)
  const [dragOverPin, setDragOverPin] = useState<SettingsPageId | null>(null)
  const [history, setHistory] = useState<SettingsPageId[]>([page])
  const [histIdx, setHistIdx] = useState(0)
  const [hoveredCode, setHoveredCode] = useState<string | null>(null)
  const [selectedArticleId, setSelectedArticleId] = useState(articles[0]?.id ?? '')
  const [disabledFeatures, setDisabledFeatures] = useState<Set<string>>(() => new Set())
  const [monitorExtraToggles, setMonitorExtraToggles] = useState<Record<string, boolean>>({})
  const [showChartCap, setShowChartCap] = useState(true)
  const [fanBetaOn, setFanBetaOn] = useState(true)
  const [refreshSec, setRefreshSec] = useState('2')
  const [tempUnit, setTempUnit] = useState('C')
  const [netUnit, setNetUnit] = useState('MB/s')
  const [memMode, setMemMode] = useState('used')
  const [alertsOn, setAlertsOn] = useState<Record<string, boolean>>({})
  const [alertCooldown, setAlertCooldown] = useState('15')
  const [awakeDefaultDur, setAwakeDefaultDur] = useState('0')
  const [awakeAuto, setAwakeAuto] = useState<Record<string, boolean>>({
    display: false,
    power: false,
    apps: false,
  })
  const [awakeOpts, setAwakeOpts] = useState<Record<string, boolean>>({
    pauseLocked: false,
    autoStart: false,
    rightClick: false,
    countdown: false,
    allowDisplaySleep: false,
    jiggle: false,
    clamshell: false,
  })
  const [awakeIconChoice, setAwakeIconChoice] = useState('tina')
  const [aboutAutoUpdate, setAboutAutoUpdate] = useState(true)
  const [aboutBetaUpdate, setAboutBetaUpdate] = useState(false)
  const [aboutWhatsNewBefore, setAboutWhatsNewBefore] = useState(true)
  const [aboutWhatsNewAfter, setAboutWhatsNewAfter] = useState(true)

  const navigate = (next: SettingsPageId) => {
    setSidebarSearch('')
    if (next === page) return
    const sliced = history.slice(0, histIdx + 1)
    sliced.push(next)
    setHistory(sliced)
    setHistIdx(sliced.length - 1)
    setPage(next)
  }

  const goBack = () => {
    if (histIdx <= 0) return
    const nextIdx = histIdx - 1
    setHistIdx(nextIdx)
    setPage(history[nextIdx])
  }

  const goForward = () => {
    if (histIdx >= history.length - 1) return
    const nextIdx = histIdx + 1
    setHistIdx(nextIdx)
    setPage(history[nextIdx])
  }

  const dedicatedPageForFeature = (id: string): SettingsPageId => {
    switch (id) {
      case 'totpAuthenticator':
        return 'totp'
      case 'menuBarOrganizer':
        return 'menubar'
      case 'mixer':
        return 'mixer'
      case 'captions':
        return 'captions'
      case 'keepAwake':
        return 'awake'
      case 'notch':
      case 'notchCalendar':
      case 'notchNotifications':
      case 'notchGestures':
      case 'notchTimer':
      case 'notchAccessories':
      case 'notchLyrics':
      case 'notchQueue':
      case 'notchLiveEqualizer':
      case 'notchDownloads':
      case 'notchAgents':
      case 'notchWatch':
      case 'notchMascot':
        return 'island'
      case 'monitorCPU':
      case 'monitorGPU':
      case 'monitorMemory':
      case 'monitorNetwork':
      case 'monitorDisk':
      case 'monitorPower':
      case 'connectedDevices':
        return 'monitor'
      case 'fanControl':
        return 'fan'
      case 'diskImageInstaller':
        return 'features'
      default:
        return `feature:${id}`
    }
  }

  const iconForSidebarId = (id: string): typeof Settings => {
    const map: Record<string, typeof Settings> = {
      commandBar: Command,
      macSettings: Sliders,
      launchItems: Power,
      inputRemapping: Keyboard,
      usageStats: BarChart3,
      appRepair: Wrench,
      automation: Zap,
      totpAuthenticator: KeyRound,
      quickLauncher: Sparkles,
      quickToggles: Power,
      quitApps: ShieldAlert,
      cameraPreview: Camera,
      wallpaper: ImageIcon,
      scratchpad: FileText,
      cleaningMode: Sparkles,
      screenshot: Camera,
      screenshotScrolling: Camera,
      screenRecorder: Video,
      screenOCR: ScanText,
      colorPicker: Pipette,
      radialMenu: Compass,
      musicBlock: Music,
      mixer: Volume2,
      soundOutputSwitcher: Volume2,
      audioPriority: Sliders,
      captions: Captions,
      typingSounds: Keyboard,
      micMute: MicOff,
      keepAwake: Moon,
      brightness: Monitor,
      extraBrightness: Sun,
      nightWarmth: Sun,
      bluetoothSleep: Bluetooth,
      chargeLimit: BatteryCharging,
      switcher: AppWindow,
      dockPreview: PanelTop,
      dockClick: Mouse,
      spacesOrder: LayoutGrid,
      launchpad: LayoutGrid,
      windowLayout: LayoutGrid,
      windowMaximizer: Maximize2,
      windowPinning: Pin,
      autoQuit: Power,
      scrollInverter: Mouse,
      scrollHorizontal: MoveHorizontal,
      scrollZoom: Maximize2,
      middleClick: Mouse,
      focusFollowsMouse: Mouse,
      smoothScroll: Mouse,
      linearScroll: Mouse,
      scrollSpeed: Mouse,
      mouseAcceleration: Mouse,
      mouseNavigation: Mouse,
      mouseButtonShortcuts: Mouse,
      mouseClickDebounce: Mouse,
      quitWindowProtection: ShieldCheck,
      keyboardDebounce: Keyboard,
      superKey: Keyboard,
      layoutFix: Keyboard,
      autoInputSource: Globe,
      textSnippets: FileCode,
      clipboardHistory: Clipboard,
      pastePlain: FileText,
      finderCutPaste: Scissors,
      finderRename: FileText,
      finderNewFile: FolderPlus,
      shelf: Inbox,
      mediaTools: ImageIcon,
      urlCleaner: Link2,
      appUpdates: RefreshCw,
      cleaner: Sparkles,
      homebrew: Package,
      uninstaller: Trash2,
      killProcess: ShieldAlert,
      portManager: Network,
      hostsProfiles: Network,
    }
    return map[id] ?? Wrench
  }

  const installedSet = useMemo(() => new Set(installed), [installed])
  const featureById = useMemo(() => new Map(features.map((f) => [f.id, f])), [features])

  const isPinnablePage = (target: SettingsPageId): boolean => !NON_PINNABLE_PAGES.has(target)

  const isPageAvailable = (target: SettingsPageId): boolean => {
    if (
      target === 'features' ||
      target === 'general' ||
      target === 'menubar' ||
      target === 'shortcuts' ||
      target === 'advanced' ||
      target === 'about' ||
      target === 'changelog' ||
      target === 'support' ||
      target === 'guide'
    ) {
      return true
    }
    if (target === 'workspace') {
      return WORKSPACE_GROUPS.some((g) => g.features.some((id) => installedSet.has(id)))
    }
    if (target === 'island') {
      return [
        'notch', 'notchCalendar', 'notchNotifications', 'notchGestures', 'notchTimer',
        'notchAccessories', 'notchLyrics', 'notchQueue', 'notchLiveEqualizer',
        'notchDownloads', 'notchAgents', 'notchWatch', 'notchMascot',
      ].some((id) => installedSet.has(id))
    }
    if (target === 'monitor') {
      return [
        'monitorCPU', 'monitorGPU', 'monitorMemory', 'monitorNetwork',
        'monitorDisk', 'monitorPower', 'connectedDevices', 'fanControl',
      ].some((id) => installedSet.has(id))
    }
    if (target === 'fan') return installedSet.has('fanControl')
    if (target === 'totp') return installedSet.has('totpAuthenticator')
    if (target === 'mixer') return installedSet.has('mixer')
    if (target === 'captions') return installedSet.has('captions')
    if (target === 'awake') return installedSet.has('keepAwake')
    if (target === 'organizer') return installedSet.has('menuBarOrganizer')
    if (target.startsWith('domain:')) {
      const domId = target.slice('domain:'.length) as SettingsDomainId
      const def = DOMAIN_DEFS.find((d) => d.id === domId)
      return Boolean(def?.features.some((id) => installedSet.has(id)))
    }
    if (target.startsWith('feature:')) {
      const fid = target.slice('feature:'.length)
      if (fid === 'screenshotScrolling') return installedSet.has('screenshot')
      return installedSet.has(fid)
    }
    return false
  }

  const pagePresentation = (
    target: SettingsPageId,
  ): { label: string; icon: typeof Settings } => {
    switch (target) {
      case 'features':
        return { label: isZh ? '功能与权限' : 'Features & Permissions', icon: LayoutGrid }
      case 'general':
        return { label: isZh ? '通用' : 'General', icon: Settings }
      case 'menubar':
        return { label: isZh ? '菜单栏' : 'Menu Bar', icon: PanelTop }
      case 'workspace':
        return { label: isZh ? '管理工具' : 'Management Tools', icon: Layers }
      case 'island':
        return { label: 'Dynamic Island', icon: Laptop }
      case 'monitor':
        return { label: isZh ? '监视' : 'Monitor', icon: Activity }
      case 'fan':
        return { label: isZh ? '风扇控制' : 'Fan Control', icon: Fan }
      case 'totp':
        return { label: featureById.get('totpAuthenticator')?.title ?? (isZh ? '验证码' : 'Verification Codes'), icon: KeyRound }
      case 'mixer':
        return { label: featureById.get('mixer')?.title ?? (isZh ? '音量混音器' : 'Volume Mixer'), icon: Volume2 }
      case 'captions':
        return { label: featureById.get('captions')?.title ?? (isZh ? '实时字幕' : 'Live Captions'), icon: Captions }
      case 'awake':
        return { label: featureById.get('keepAwake')?.title ?? (isZh ? '保持唤醒' : 'Keep Awake'), icon: Moon }
      case 'organizer':
        return { label: featureById.get('menuBarOrganizer')?.title ?? l.organizer, icon: PanelTop }
      case 'shortcuts':
        return { label: isZh ? '键盘快捷键' : 'Keyboard Shortcuts', icon: Command }
      case 'advanced':
        return { label: isZh ? '高级' : 'Advanced', icon: Wrench }
      case 'about':
        return { label: isZh ? '关于' : 'About', icon: Info }
      case 'changelog':
        return { label: isZh ? '新功能' : "What's New", icon: Sparkles }
      case 'support':
        return { label: isZh ? '支持' : 'Support', icon: Heart }
      case 'guide':
        return { label: l.guide, icon: FileText }
      default:
        break
    }
    if (target.startsWith('domain:')) {
      const domId = target.slice('domain:'.length) as SettingsDomainId
      const def = DOMAIN_DEFS.find((d) => d.id === domId)
      if (def) return { label: isZh ? def.zh : def.en, icon: def.icon }
    }
    if (target.startsWith('feature:')) {
      const fid = target.slice('feature:'.length)
      const feat = featureById.get(fid)
      return { label: feat?.title ?? fid, icon: iconForSidebarId(fid) }
    }
    return { label: String(target), icon: Wrench }
  }

  const visiblePinnedPages = useMemo(
    () => pinnedPages.filter((p) => isPinnablePage(p) && isPageAvailable(p)),
    [pinnedPages, installedSet],
  )

  const togglePin = (target: SettingsPageId) => {
    if (!isPinnablePage(target)) return
    setPinnedPages((prev) => {
      if (prev.includes(target)) {
        setPinLimitShown(false)
        onShowHud(isZh ? '已从侧栏取消固定' : 'Unpinned from sidebar')
        return prev.filter((p) => p !== target)
      }
      if (prev.length >= MAX_PINS) {
        setPinLimitShown(true)
        onShowHud(isZh ? '最多可固定 8 项，请先取消一项后再添加。' : 'Up to 8 pinned items. Unpin one to add another.')
        return prev
      }
      setPinLimitShown(false)
      onShowHud(isZh ? '已固定到侧栏' : 'Pinned to sidebar')
      return [...prev, target]
    })
  }

  const moveVisiblePin = (source: SettingsPageId, targetIndexInVisible: number) => {
    setPinnedPages((prev) => {
      const visibleSet = new Set(visiblePinnedPages)
      const existingVisible = prev.filter((p) => visibleSet.has(p))
      const fromIdx = existingVisible.indexOf(source)
      if (fromIdx < 0) return prev
      const clampedTo = Math.max(0, Math.min(existingVisible.length - 1, targetIndexInVisible))
      if (fromIdx === clampedTo) return prev
      const reordered = [...existingVisible]
      const [item] = reordered.splice(fromIdx, 1)
      reordered.splice(clampedTo, 0, item)
      let cursor = 0
      return prev.map((token) => (visibleSet.has(token) ? reordered[cursor++] : token))
    })
  }

  // Exact V3 Settings Sidebar (4 sections / 17 rows at full 98-feature install;
  // 3 sections / 7 rows on Battery & Quiet preset; empty Workspace hidden).
  const sidebarGroups: {
    id: 'core' | 'pinned' | 'workspace' | 'preferences' | 'app'
    title: string
    collapsible: boolean
    items: { id: SettingsPageId; label: string; icon: typeof Settings; isPinnedRow?: boolean }[]
  }[] = useMemo(() => {
    const coreItems: { id: SettingsPageId; label: string; icon: typeof Settings }[] = [
      { id: 'features', label: isZh ? '功能与权限' : 'Features & Permissions', icon: LayoutGrid },
      { id: 'general', label: isZh ? '通用' : 'General', icon: Settings },
      { id: 'menubar', label: isZh ? '菜单栏' : 'Menu Bar', icon: PanelTop },
    ]
    if (isPageAvailable('island')) {
      coreItems.push({ id: 'island', label: 'Dynamic Island', icon: Laptop })
    }
    if (isPageAvailable('monitor')) {
      coreItems.push({ id: 'monitor', label: isZh ? '监视' : 'Monitor', icon: Activity })
    }

    const pinnedItems = visiblePinnedPages.map((pinPage) => {
      const pres = pagePresentation(pinPage)
      return { id: pinPage, label: pres.label, icon: pres.icon, isPinnedRow: true }
    })

    const workspaceItems: { id: SettingsPageId; label: string; icon: typeof Settings }[] =
      isPageAvailable('workspace')
        ? [{ id: 'workspace', label: isZh ? '管理工具' : 'Management Tools', icon: Layers }]
        : []

    const prefItems: { id: SettingsPageId; label: string; icon: typeof Settings }[] = DOMAIN_DEFS.filter((def) =>
      def.features.some((id) => installedSet.has(id)),
    ).map((def) => ({
      id: `domain:${def.id}` as SettingsPageId,
      label: isZh ? def.zh : def.en,
      icon: def.icon,
    }))

    const appItems: { id: SettingsPageId; label: string; icon: typeof Settings }[] = [
      { id: 'shortcuts', label: isZh ? '键盘快捷键' : 'Keyboard Shortcuts', icon: Command },
      { id: 'advanced', label: isZh ? '高级' : 'Advanced', icon: Wrench },
      { id: 'about', label: isZh ? '关于' : 'About', icon: Info },
    ]

    const result: {
      id: 'core' | 'pinned' | 'workspace' | 'preferences' | 'app'
      title: string
      collapsible: boolean
      items: { id: SettingsPageId; label: string; icon: typeof Settings; isPinnedRow?: boolean }[]
    }[] = [{ id: 'core', title: isZh ? '核心' : 'Core', collapsible: false, items: coreItems }]

    if (pinnedItems.length > 0) {
      result.push({
        id: 'pinned',
        title: isZh ? '已固定' : 'Pinned',
        collapsible: true,
        items: pinnedItems,
      })
    }
    if (workspaceItems.length > 0) {
      result.push({
        id: 'workspace',
        title: isZh ? '工作台' : 'Workspace',
        collapsible: true,
        items: workspaceItems,
      })
    }
    if (prefItems.length > 0) {
      result.push({
        id: 'preferences',
        title: isZh ? '偏好设置' : 'Preferences',
        collapsible: true,
        items: prefItems,
      })
    }
    result.push({ id: 'app', title: 'App', collapsible: true, items: appItems })
    return result
  }, [isZh, installedSet, visiblePinnedPages, featureById])

  const canonicalSidebarSelection = useMemo((): { section: 'pinned' | 'normal'; id: SettingsPageId } => {
    if (visiblePinnedPages.includes(page)) {
      return { section: 'pinned', id: page }
    }
    if (page === 'changelog' || page === 'support') return { section: 'normal', id: 'about' }
    if (page === 'fan') return { section: 'normal', id: 'monitor' }
    if (page === 'organizer') return { section: 'normal', id: 'menubar' }
    if (page === 'totp') return { section: 'normal', id: 'workspace' }
    if (page === 'mixer' || page === 'captions') return { section: 'normal', id: 'domain:sound' }
    if (page === 'awake') return { section: 'normal', id: 'domain:energy' }
    if (page.startsWith('feature:')) {
      const fid = page.slice('feature:'.length)
      if (WORKSPACE_FEATURE_SET.has(fid)) return { section: 'normal', id: 'workspace' }
      const ownerDomain = DOMAIN_DEFS.find((d) => d.features.includes(fid))
      if (ownerDomain) return { section: 'normal', id: `domain:${ownerDomain.id}` }
      if (fid === 'screenshotScrolling') return { section: 'normal', id: 'domain:capture' }
    }
    return { section: 'normal', id: page }
  }, [page, visiblePinnedPages])

  const sidebarSearchMatches = useMemo(() => {
    const q = sidebarSearch.trim().toLowerCase()
    if (!q) return []
    const hits: {
      key: string
      label: string
      sub?: string
      icon: typeof Settings
      installed: boolean
      onSelect: () => void
    }[] = []
    const seen = new Set<string>()
    const addPageHit = (target: SettingsPageId, extraKeywords = '') => {
      if (seen.has(target)) return
      const pres = pagePresentation(target)
      const haystack = `${pres.label} ${extraKeywords}`.toLowerCase()
      if (!haystack.includes(q)) return
      seen.add(target)
      hits.push({
        key: `page:${target}`,
        label: pres.label,
        icon: pres.icon,
        installed: true,
        onSelect: () => navigate(target),
      })
    }
    for (const grp of sidebarGroups) {
      if (grp.id === 'pinned') continue
      for (const item of grp.items) addPageHit(item.id, grp.title)
    }
    addPageHit('changelog', 'release notes changelog 更新日志 新功能')
    addPageHit('support', 'github star help 支持')
    for (const f of features) {
      const target = dedicatedPageForFeature(f.id)
      const hay = `${f.title} ${f.description} ${f.group} ${f.id}`.toLowerCase()
      if (!hay.includes(q)) continue
      if (seen.has(`feat:${f.id}`)) continue
      seen.add(`feat:${f.id}`)
      const isInst = installedSet.has(f.id)
      hits.push({
        key: `feat:${f.id}`,
        label: f.title,
        sub: isInst ? f.group : isZh ? '未安装' : 'Not installed',
        icon: iconForSidebarId(f.id),
        installed: isInst,
        onSelect: () => {
          if (isInst) {
            navigate(target)
          } else {
            setFeatureTab('features')
            setFeatureSearch(f.title)
            navigate('features')
          }
        },
      })
    }
    return hits.slice(0, 24)
  }, [sidebarSearch, sidebarGroups, features, installedSet, isZh])

  const groupedFeatures = useMemo(() => {
    const q = featureSearch.trim().toLowerCase()
    const map = new Map<string, CatalogFeature[]>()
    for (const f of features) {
      if (q && !`${f.title} ${f.description} ${f.group}`.toLowerCase().includes(q)) continue
      const list = map.get(f.group) ?? []
      list.push(f)
      map.set(f.group, list)
    }
    return Array.from(map.entries())
  }, [features, featureSearch])

  const panelTabMeta = [
    { id: 'awake', title: isZh ? '保持唤醒' : 'Keep Awake', desc: isZh ? '让 Mac 在你需要的时间内保持唤醒。' : 'Keep your Mac awake on demand.', icon: Moon },
    { id: 'captions', title: isZh ? '实时字幕' : 'Live Captions', desc: isZh ? '把 Mac 正在播放的声音变成屏幕字幕。' : 'On-device live audio captions.', icon: Captions },
    { id: 'mixer', title: isZh ? '音量混音器' : 'Volume Mixer', desc: isZh ? '每个 App 的音量，各有一个滑块。' : 'Per-app volume sliders and boost.', icon: Volume2 },
    { id: 'monitor', title: isZh ? '系统' : 'System', desc: isZh ? '处理器、图形和内存一目了然。' : 'CPU, GPU, and Memory at a glance.', icon: Activity },
    { id: 'totp', title: isZh ? '验证码' : 'Verification Codes', desc: isZh ? '菜单栏两步验证码，本机私有存储。' : '2FA TOTP codes in local private storage.', icon: KeyRound },
    { id: 'organizer', title: isZh ? '菜单栏整理' : 'Menu Bar Organizer', desc: isZh ? '折叠或隐藏多余的菜单栏图标。' : 'Hide extra status bar icons cleanly.', icon: PanelTop },
    { id: 'tools', title: isZh ? '实用工具' : 'Utilities', desc: isZh ? '截屏、清理、窗口组和其他工具。' : 'Quick utilities and toggles.', icon: Wrench },
  ]

  const monitorChoices: { key: keyof MonitorMetricsState; label: string; icon: typeof Activity }[] = [
    { key: 'cpu', label: 'CPU', icon: Activity },
    { key: 'memory', label: isZh ? '内存' : 'Memory', icon: Sliders },
    { key: 'network', label: isZh ? '网络' : 'Network', icon: Globe },
    { key: 'disk', label: isZh ? '磁盘使用' : 'Disk', icon: HardDrive },
    { key: 'gpu', label: 'GPU', icon: Sparkles },
    { key: 'battery', label: isZh ? '电池' : 'Battery', icon: BatteryCharging },
  ]

  const selectedArticle = articles.find((a) => a.id === selectedArticleId) ?? articles[0]
  const installedPct = Math.round((installed.length / Math.max(1, features.length)) * 100)

  return (
    <div className="tina-settings-root">
      {/* Authentic macOS Settings Unified Toolbar */}
      <div
        className="tina-settings-toolbar"
        onPointerDown={onStartDrag}
        onPointerMove={onDragMove}
        onLostPointerCapture={onDragEnd}
      >
        <div className="mac-traffic">
          <button className="t-close" aria-label={l.close} onClick={onClose}>
            ×
          </button>
          <button className="t-min" aria-label={l.minimize} onClick={onClose}>
            −
          </button>
          <button className="t-max" aria-label={l.zoom} onClick={onToggleMax}>
            +
          </button>
        </div>

        <button
          className="tina-tb-btn"
          aria-label="Toggle sidebar"
          onClick={() => setSidebarOpen((v) => !v)}
        >
          <PanelLeft size={15} />
        </button>

        <div className="tina-tb-nav">
          <button
            className="tina-tb-btn"
            disabled={histIdx <= 0}
            aria-label={l.back}
            onClick={goBack}
          >
            <ChevronLeft size={15} />
          </button>
          <button
            className="tina-tb-btn"
            disabled={histIdx >= history.length - 1}
            aria-label={l.next}
            onClick={goForward}
          >
            <ChevronRight size={15} />
          </button>
        </div>

        <span className="tina-tb-title">{l.tinaSettings}</span>
        <div style={{ marginLeft: 'auto', display: 'flex', alignItems: 'center', gap: 6 }}>
          {isPinnablePage(page) && (
            <button
              className="tina-tb-btn tina-tb-pin-btn"
              aria-pressed={pinnedPages.includes(page)}
              aria-label={
                pinnedPages.includes(page)
                  ? isZh
                    ? '取消固定'
                    : 'Unpin from Sidebar'
                  : isZh
                    ? '固定到侧栏'
                    : 'Pin to Sidebar'
              }
              title={
                pinnedPages.includes(page)
                  ? isZh
                    ? '取消固定'
                    : 'Unpin from Sidebar'
                  : isZh
                    ? '固定到侧栏'
                    : 'Pin to Sidebar'
              }
              onClick={() => togglePin(page)}
            >
              <Pin size={14} />
            </button>
          )}
          <a className="tina-tb-dl" href={downloadURL}>
            <Download size={12} /> {l.download} {version}
          </a>
        </div>
      </div>

      {/* Split View: Authentic Tina V3 Sidebar + Detail Scroll */}
      <div className="tina-settings-split" data-sidebar={sidebarOpen}>
        {sidebarOpen && (
          <aside className="tina-sidebar">
            <input
              type="search"
              className="tina-search-field"
              placeholder={isZh ? '搜索设置' : 'Search Settings'}
              aria-label={l.search}
              value={sidebarSearch}
              onChange={(e) => setSidebarSearch(e.target.value)}
            />
            <div className="tina-sidebar-scroll">
              {sidebarSearch.trim() ? (
                <div className="tina-sb-group">
                  {sidebarSearchMatches.length === 0 ? (
                    <div className="tina-row-sub" style={{ padding: '10px 8px' }}>
                      {isZh ? '没有匹配的设置项' : 'No matching settings'}
                    </div>
                  ) : (
                    sidebarSearchMatches.map((hit) => {
                      const Icon = hit.icon
                      return (
                        <button
                          key={hit.key}
                          className="tina-sb-row"
                          onClick={hit.onSelect}
                        >
                          <Icon size={15} className="tina-sb-icon" />
                          <span>{hit.label}</span>
                          {!hit.installed && (
                            <span className="tina-sb-search-badge">{hit.sub}</span>
                          )}
                        </button>
                      )
                    })
                  )}
                </div>
              ) : (
                sidebarGroups.map((grp) => {
                  const collapsed = grp.collapsible && Boolean(collapsedGroups[grp.id])
                  return (
                    <div key={grp.id} className="tina-sb-group" data-section={grp.id}>
                      {grp.collapsible ? (
                        <button
                          className="tina-sb-group-head"
                          onClick={() =>
                            setCollapsedGroups((prev) => ({ ...prev, [grp.id]: !prev[grp.id] }))
                          }
                        >
                          {collapsed ? <ChevronRight size={11} /> : <ChevronDown size={11} />}
                          <span>{grp.title}</span>
                        </button>
                      ) : (
                        <div className="tina-sb-group-label">{grp.title}</div>
                      )}
                      {!collapsed &&
                        grp.items.map((item, idx) => {
                          const Icon = item.icon
                          const active = item.isPinnedRow
                            ? canonicalSidebarSelection.section === 'pinned' &&
                              canonicalSidebarSelection.id === item.id
                            : canonicalSidebarSelection.section === 'normal' &&
                              canonicalSidebarSelection.id === item.id

                          const handleRowClick = () => {
                            if (item.id.startsWith('domain:')) {
                              const domId = item.id.slice('domain:'.length) as SettingsDomainId
                              const def = DOMAIN_DEFS.find((d) => d.id === domId)
                              const avail = def?.features.filter((fid) => installedSet.has(fid)) ?? []
                              if (avail.length === 1) {
                                navigate(dedicatedPageForFeature(avail[0]))
                                return
                              }
                            }
                            navigate(item.id)
                          }

                          if (item.isPinnedRow) {
                            return (
                              <div
                                key={`pinned:${item.id}`}
                                className="tina-sb-pin-wrap"
                                data-active={active}
                                data-dragging={draggingPin === item.id}
                                data-drop-target={dragOverPin === item.id && draggingPin !== item.id}
                                draggable
                                onDragStart={() => setDraggingPin(item.id)}
                                onDragOver={(e) => {
                                  e.preventDefault()
                                  setDragOverPin(item.id)
                                }}
                                onDrop={(e) => {
                                  e.preventDefault()
                                  if (draggingPin) moveVisiblePin(draggingPin, idx)
                                  setDraggingPin(null)
                                  setDragOverPin(null)
                                }}
                                onDragEnd={() => {
                                  setDraggingPin(null)
                                  setDragOverPin(null)
                                }}
                              >
                                <button
                                  className="tina-sb-row"
                                  aria-current={active ? 'page' : undefined}
                                  onClick={handleRowClick}
                                >
                                  <Icon size={15} className="tina-sb-icon" />
                                  <span>{item.label}</span>
                                </button>
                                <div className="tina-sb-pin-actions">
                                  {grp.items.length > 1 && (
                                    <>
                                      <button
                                        className="tina-sb-pin-act"
                                        disabled={idx === 0}
                                        aria-label={isZh ? '上移' : 'Move Up'}
                                        title={isZh ? '上移' : 'Move Up'}
                                        onClick={() => moveVisiblePin(item.id, idx - 1)}
                                      >
                                        <ChevronUp size={11} />
                                      </button>
                                      <button
                                        className="tina-sb-pin-act"
                                        disabled={idx === grp.items.length - 1}
                                        aria-label={isZh ? '下移' : 'Move Down'}
                                        title={isZh ? '下移' : 'Move Down'}
                                        onClick={() => moveVisiblePin(item.id, idx + 1)}
                                      >
                                        <ChevronDown size={11} />
                                      </button>
                                    </>
                                  )}
                                  <button
                                    className="tina-sb-pin-act"
                                    aria-label={isZh ? '取消固定' : 'Unpin'}
                                    title={isZh ? '取消固定' : 'Unpin'}
                                    onClick={() => togglePin(item.id)}
                                  >
                                    <X size={11} />
                                  </button>
                                </div>
                              </div>
                            )
                          }

                          return (
                            <button
                              key={item.id}
                              className="tina-sb-row"
                              aria-current={active ? 'page' : undefined}
                              onClick={handleRowClick}
                            >
                              <Icon size={15} className="tina-sb-icon" />
                              <span>{item.label}</span>
                            </button>
                          )
                        })}
                    </div>
                  )
                })
              )}
            </div>
          </aside>
        )}

        <main className="tina-detail">
          {/* 1. GENERAL (1:1 with real Tina General Settings) */}
          {page === 'general' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '通用' : 'General'}</h2>

              <div className="tina-card">
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Laptop size={15} />
                    </span>
                    <div>
                      <div className="tina-row-title">{isZh ? '登录时启动' : 'Launch at Login'}</div>
                      <div className="tina-row-sub">
                        {isZh ? '每次开机时自动打开。' : 'Automatically open Tina when you log in.'}
                      </div>
                    </div>
                  </div>
                  <button
                    role="switch"
                    aria-checked={launchAtLogin}
                    className="tina-toggle"
                    onClick={() => setLaunchAtLogin(!launchAtLogin)}
                  />
                </div>

                <div className="tina-divider" />

                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Globe size={15} />
                    </span>
                    <div className="tina-row-title">{l.language}</div>
                  </div>
                  <select
                    className="tina-select"
                    aria-label={l.language}
                    value={locale}
                    onChange={(e) => {
                      const target = localeLinks.find((x) => x.code === e.target.value)
                      if (target) location.href = target.href
                    }}
                  >
                    {localeLinks.map((x) => (
                      <option key={x.code} value={x.code}>
                        {x.label}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              {/* Appearance 3-Card Visual Picker (System / Light / Dark) */}
              <div className="tina-card">
                <div className="tina-card-heading">{isZh ? '外观' : 'Appearance'}</div>
                <div className="tina-appearance-grid">
                  {(['system', 'light', 'dark'] as TinaAppearance[]).map((mode) => (
                    <button
                      key={mode}
                      className="tina-appearance-card"
                      data-selected={tinaAppearance === mode}
                      onClick={() => setTinaAppearance(mode)}
                    >
                      <span className={`tina-mini-win ${mode}`}>
                        <span className="dots">
                          <i />
                          <i />
                          <i />
                        </span>
                      </span>
                      <span>
                        {mode === 'system'
                          ? isZh
                            ? '跟随系统'
                            : 'System'
                          : mode === 'light'
                            ? isZh
                              ? '浅色'
                              : 'Light'
                            : isZh
                              ? '深色'
                              : 'Dark'}
                      </span>
                    </button>
                  ))}
                </div>
                <div className="tina-row-sub" style={{ marginTop: 10 }}>
                  {isZh
                    ? '仅影响 Tina 自己的窗口和面板，不影响整台 Mac。'
                    : 'Only affects Tina’s own windows and panel, not your whole Mac.'}
                </div>
              </div>

              {/* Global Shortcut */}
              <div className="tina-card">
                <div className="tina-card-heading">{isZh ? '全局快捷键' : 'Global Shortcuts'}</div>
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Keyboard size={15} />
                    </span>
                    <div>
                      <div className="tina-row-title">
                        {isZh ? '启用“保持唤醒”快捷键' : 'Enable “Keep Awake” Shortcut'}
                      </div>
                      <div className="tina-row-sub">
                        {isZh ? '在任何 App 中都有效，无需额外权限。' : 'Works in any app without extra permissions.'}
                      </div>
                    </div>
                  </div>
                  <button
                    role="switch"
                    aria-checked={keepAwakeHotkeyOn}
                    className="tina-toggle"
                    onClick={() => setKeepAwakeHotkeyOn(!keepAwakeHotkeyOn)}
                  />
                </div>
                <div className="tina-row" style={{ marginTop: 10 }}>
                  <div className="tina-row-title" style={{ paddingLeft: 38 }}>
                    {isZh ? '快捷键' : 'Shortcut'}
                  </div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                    <span className="tina-shortcut-pill">⌃⌥⌘K</span>
                    <button
                      className="tina-native-btn"
                      onClick={() => onShowHud(isZh ? '快捷键已重置为 ⌃⌥⌘K' : 'Shortcut reset to ⌃⌥⌘K')}
                    >
                      {l.reset}
                    </button>
                  </div>
                </div>
              </div>

              {/* Feedback */}
              <div className="tina-card">
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <MessageSquare size={15} />
                    </span>
                    <div>
                      <div className="tina-row-title">{isZh ? '反馈' : 'Feedback'}</div>
                      <div className="tina-row-sub">
                        {isZh
                          ? '将错误报告或功能建议直接发送给 Tina 的维护者。'
                          : 'Send bug reports or feature ideas directly to Tina.'}
                      </div>
                    </div>
                  </div>
                  <a
                    className="tina-native-btn"
                    href="https://github.com/zbl-jerry/tina/issues/new/choose"
                    target="_blank"
                    rel="noreferrer"
                  >
                    {isZh ? '发送反馈' : 'Send Feedback'}
                  </a>
                </div>
              </div>
            </div>
          )}

          {/* 2. MENU BAR (1:1 with real Tina Menu Bar Settings) */}
          {page === 'menubar' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '菜单栏' : 'Menu Bar'}</h2>
              <p className="tina-pane-sub">
                {isZh
                  ? '点按菜单栏中的 Tina 图标即可打开面板。标签页按此顺序显示。'
                  : 'Click Tina’s menu bar icon to open the panel. Tabs appear in this order.'}
              </p>

              <div className="tina-menubar-config">
                {/* Left Mini Preview */}
                <div className="tina-mb-preview-col">
                  <div className="tina-mb-preview-strip">
                    <Wifi size={12} />
                    <BatteryCharging size={13} />
                    <img src={icon} alt="" style={{ width: 15, height: 15, borderRadius: 4 }} />
                  </div>
                  <div className="tina-mb-preview-card">
                    <img src={icon} alt="" style={{ width: 22, height: 22, borderRadius: 6 }} />
                    <div className="tina-mb-preview-pills">
                      {panelTabMeta
                        .filter((t) => panelTabsEnabled[t.id] !== false)
                        .map((t) => {
                          const Icon = t.icon
                          return <Icon key={t.id} size={11} />
                        })}
                    </div>
                    <div className="tina-mb-preview-skeleton">
                      <span style={{ width: '58%' }} />
                      <span style={{ width: '88%' }} />
                      <span style={{ width: '74%' }} />
                    </div>
                  </div>
                </div>

                {/* Right Toggle List */}
                <div className="tina-card" style={{ marginTop: 0 }}>
                  {panelTabMeta.map((tab, i) => {
                    const Icon = tab.icon
                    const enabled = panelTabsEnabled[tab.id] !== false
                    return (
                      <div key={tab.id}>
                        {i > 0 && <div className="tina-divider" />}
                        <div className="tina-row">
                          <div className="tina-row-left">
                            <span className="tina-badge-icon">
                              <Icon size={14} />
                            </span>
                            <div>
                              <div className="tina-row-title">{tab.title}</div>
                              <div className="tina-row-sub">{tab.desc}</div>
                            </div>
                          </div>
                          <button
                            role="switch"
                            aria-checked={enabled}
                            className="tina-toggle"
                            onClick={() =>
                              setPanelTabsEnabled({ ...panelTabsEnabled, [tab.id]: !enabled })
                            }
                          />
                        </div>
                      </div>
                    )
                  })}
                </div>
              </div>

              {/* Menu Bar Icon Picker */}
              <div className="tina-card">
                <div className="tina-row-title">{isZh ? '菜单栏图标' : 'Menu Bar Icon'}</div>
                <div className="tina-row-sub" style={{ marginBottom: 10 }}>
                  {isZh ? '选择 Tina 在菜单栏中显示的图标。' : 'Choose the icon Tina shows in your menu bar.'}
                </div>
                <div className="tina-icon-grid">
                  {ICON_CHOICES.map((choice) => (
                    <button
                      key={choice}
                      className="tina-icon-cell"
                      data-selected={menuBarIconChoice === choice}
                      onClick={() => setMenuBarIconChoice(choice)}
                    >
                      {choice === 'tina' ? (
                        <img src={icon} alt="Tina" style={{ width: 18, height: 18, borderRadius: 4 }} />
                      ) : choice === 'bolt' ? (
                        <Zap size={16} />
                      ) : choice === 'star' ? (
                        <Star size={16} />
                      ) : choice === 'heart' ? (
                        <Heart size={16} />
                      ) : choice === 'flame' ? (
                        <Flame size={16} />
                      ) : choice === 'sparkles' ? (
                        <Sparkles size={16} />
                      ) : choice === 'leaf' ? (
                        <Leaf size={16} />
                      ) : choice === 'cpu' ? (
                        <Activity size={16} />
                      ) : choice === 'fan' ? (
                        <Fan size={16} />
                      ) : (
                        <Command size={16} />
                      )}
                    </button>
                  ))}
                </div>
              </div>
            </div>
          )}

          {/* 3. FEATURES HUB (1:1 with real Tina V3 Features & Permissions Page) */}
          {page === 'features' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '功能与权限' : 'Features & Permissions'}</h2>
              <p className="tina-pane-sub">
                {isZh
                  ? '只安装你会用到的功能。卸载的功能会从整个 App 中消失，不再加载。'
                  : 'Install only what you use. Uninstalled features disappear from the app and stop loading.'}
              </p>

              {/* Segmented Control: Features | Permissions */}
              <div className="tina-segmented">
                <button
                  aria-pressed={featureTab === 'features'}
                  onClick={() => setFeatureTab('features')}
                >
                  {isZh ? '功能' : 'Features'}
                </button>
                <button
                  aria-pressed={featureTab === 'permissions'}
                  onClick={() => setFeatureTab('permissions')}
                >
                  {isZh ? '权限' : 'Permissions'}
                </button>
              </div>

              {featureTab === 'features' ? (
                <>
                  <input
                    type="search"
                    className="tina-search-field"
                    style={{ marginTop: 10 }}
                    placeholder={isZh ? '搜索功能' : 'Search features'}
                    aria-label={isZh ? '搜索功能' : 'Search features'}
                    value={featureSearch}
                    onChange={(e) => setFeatureSearch(e.target.value)}
                  />

                  {/* Installed Summary Card with Progress Bar */}
                  <div className="tina-card">
                    <div className="tina-row">
                      <div className="tina-row-title">
                        {isZh
                          ? `已安装 ${installed.length} 项，共 ${features.length} 项`
                          : `${installed.length} of ${features.length} installed`}
                      </div>
                      <div style={{ display: 'flex', gap: 6 }}>
                        <button
                          className="tina-native-btn"
                          onClick={() => setInstalled(features.map((f) => f.id))}
                        >
                          {isZh ? '全部安装' : 'Install All'}
                        </button>
                        <button
                          className="tina-native-btn"
                          onClick={() => setInstalled(presets.battery ?? [])}
                        >
                          {l.battery} ({presets.battery?.length ?? 3})
                        </button>
                      </div>
                    </div>
                    <div className="tina-progress-bar">
                      <div style={{ width: `${installedPct}%` }} />
                    </div>
                  </div>

                  {/* Grouped Feature Cards */}
                  {groupedFeatures.map(([groupTitle, list]) => {
                    const groupInstalled = list.filter((f) => installed.includes(f.id)).length
                    return (
                      <div key={groupTitle} className="tina-card">
                        <div className="tina-row" style={{ marginBottom: 10 }}>
                          <div className="tina-row-left">
                            <span className="tina-badge-icon">
                              <LayoutGrid size={14} />
                            </span>
                            <strong>{groupTitle}</strong>
                          </div>
                          <span className="tina-row-sub">
                            {groupInstalled}/{list.length}
                          </span>
                        </div>
                        {list.map((f, idx) => {
                          const isInstalled = installed.includes(f.id)
                          return (
                            <div key={f.id}>
                              {idx > 0 && <div className="tina-divider" />}
                              <div className="tina-row">
                                <div style={{ minWidth: 0, paddingRight: 10 }}>
                                  <div className="tina-row-title">{f.title}</div>
                                  <div className="tina-row-sub">{f.description}</div>
                                </div>
                                <div style={{ display: 'flex', alignItems: 'center', gap: 6, flex: 'none' }}>
                                  {isInstalled && f.id !== 'diskImageInstaller' && (
                                    <button
                                      className="tina-native-btn"
                                      onClick={() => navigate(dedicatedPageForFeature(f.id))}
                                    >
                                      {isZh ? '前往设置' : 'Open Settings'}
                                    </button>
                                  )}
                                  <button
                                    className={isInstalled ? 'tina-native-btn' : 'tina-native-btn primary'}
                                    onClick={() =>
                                      setInstalled(
                                        isInstalled
                                          ? installed.filter((id) => id !== f.id)
                                          : [...installed, f.id],
                                      )
                                    }
                                  >
                                    {isInstalled ? l.remove : l.install}
                                  </button>
                                </div>
                              </div>
                            </div>
                          )
                        })}
                      </div>
                    )
                  })}
                </>
              ) : (
                <div className="tina-card" style={{ marginTop: 12 }}>
                  {[
                    { name: isZh ? '辅助功能' : 'Accessibility', desc: isZh ? '用于窗口管理、全局粘贴快捷键与输入增强。' : 'Used for window layout, paste shortcuts, and input tools.', granted: true },
                    { name: isZh ? '屏幕录制' : 'Screen Recording', desc: isZh ? '用于截屏、取色器、屏幕 OCR 与窗口预览。' : 'Used for screenshots, color picker, OCR, and previews.', granted: true },
                    { name: isZh ? '完全磁盘访问' : 'Full Disk Access', desc: isZh ? '可选，仅在深度清理缓存时按需请求。' : 'Optional, requested only for deep cleaner scans.', granted: false },
                  ].map((p, i) => (
                    <div key={p.name}>
                      {i > 0 && <div className="tina-divider" />}
                      <div className="tina-row">
                        <div className="tina-row-left">
                          <span className="tina-badge-icon">
                            <ShieldCheck size={14} />
                          </span>
                          <div>
                            <div className="tina-row-title">{p.name}</div>
                            <div className="tina-row-sub">{p.desc}</div>
                          </div>
                        </div>
                        <span className="tina-perm-pill" data-on={p.granted}>
                          {p.granted ? (isZh ? '已授权' : 'Granted') : isZh ? '按需' : 'Optional'}
                        </span>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}

          {/* 4. DYNAMIC ISLAND (1:1 with real Tina Dynamic Island Settings) */}
          {page === 'island' && (
            <div className="tina-pane">
              <div className="tina-row">
                <div>
                  <h2 className="tina-pane-title">Dynamic Island</h2>
                  <p className="tina-pane-sub">
                    {isZh
                      ? '音乐、控制和日常工具，汇聚在屏幕顶部。可选功能。'
                      : 'Music, AI Agents, timer, and controls right at the top notch.'}
                  </p>
                </div>
                <button
                  role="switch"
                  aria-checked={islandEnabled}
                  className="tina-toggle"
                  onClick={() => setIslandEnabled(!islandEnabled)}
                />
              </div>

              <div className="tina-segmented" style={{ marginTop: 10 }}>
                {(
                  [
                    ['layout', isZh ? '布局' : 'Layout'],
                    ['content', isZh ? '内容' : 'Content'],
                    ['activity', isZh ? '活动' : 'Activity'],
                    ['behavior', isZh ? '行为' : 'Behavior'],
                    ['mascot', isZh ? '小伙伴' : 'Companion'],
                  ] as const
                ).map(([id, label]) => (
                  <button
                    key={id}
                    aria-pressed={islandSubTab === id}
                    onClick={() => setIslandSubTab(id)}
                  >
                    {label}
                  </button>
                ))}
              </div>

              {islandSubTab === 'layout' && (
                <>
                  {/* Interactive Island Layout Canvas */}
                  <div className="tina-island-canvas">
                    <div className="tina-canvas-sat col">
                      <span className="tina-canvas-dot">
                        <LayoutGrid size={13} />
                      </span>
                      <span className="tina-canvas-dot">
                        <TimerIcon size={13} />
                      </span>
                      <span className="tina-canvas-plus">
                        <Plus size={12} />
                      </span>
                    </div>

                    <button
                      className="tina-canvas-island"
                      data-size={islandSize}
                      onClick={onOpenIsland}
                      title={l.tryIt}
                    >
                      <div className="tina-canvas-island-head">
                        <span>✦ AI Agents · Claude 63%</span>
                        <span>Codex 78%</span>
                      </div>
                      <div className="tina-canvas-island-tiles">
                        <span>
                          <Volume2 size={13} /> {isZh ? '混音器' : 'Mixer'}
                        </span>
                        <span>
                          <Moon size={13} /> {isZh ? '唤醒' : 'Awake'}
                        </span>
                        <span>
                          <TimerIcon size={13} /> {isZh ? '计时' : 'Timer'}
                        </span>
                        <span>
                          <Music size={13} /> {isZh ? '音乐' : 'Music'}
                        </span>
                      </div>
                    </button>

                    <div className="tina-canvas-sat col">
                      <span className="tina-canvas-dot">
                        <Settings size={13} />
                      </span>
                      <span className="tina-canvas-dot">
                        <Volume2 size={13} />
                      </span>
                      <span className="tina-canvas-plus">
                        <Plus size={12} />
                      </span>
                    </div>
                  </div>

                  {/* Size Picker Cards */}
                  <div className="tina-card">
                    <div className="tina-card-heading">{isZh ? '大小' : 'Size'}</div>
                    <div className="tina-size-grid">
                      {(
                        [
                          ['compact', isZh ? '紧凑' : 'Compact', Minimize2],
                          ['spacious', isZh ? '宽敞' : 'Spacious', MoveHorizontal],
                          ['custom', isZh ? '自定义' : 'Custom', Maximize2],
                        ] as const
                      ).map(([id, label, Icon]) => (
                        <button
                          key={id}
                          className="tina-size-card"
                          data-selected={islandSize === id}
                          onClick={() => setIslandSize(id)}
                        >
                          <Icon size={17} />
                          <span>{label}</span>
                        </button>
                      ))}
                    </div>
                    <div className="tina-divider" style={{ margin: '12px 0' }} />
                    <div className="tina-row">
                      <div>
                        <div className="tina-row-title">{isZh ? '半透明背景' : 'Translucent Background'}</div>
                        <div className="tina-row-sub">
                          {isZh
                            ? '展开的 Dynamic Island 会用系统材质模糊其背后的内容。'
                            : 'Uses macOS translucent blur behind the expanded island.'}
                        </div>
                      </div>
                      <button
                        role="switch"
                        aria-checked={islandGlass}
                        className="tina-toggle"
                        onClick={() => setIslandGlass(!islandGlass)}
                      />
                    </div>
                    <div className="tina-divider" style={{ margin: '12px 0' }} />
                    <div className="tina-row">
                      <div>
                        <div className="tina-row-title">{isZh ? '以玻璃代替黑色' : 'Glass Instead of Black'}</div>
                        <div className="tina-row-sub">
                          {isZh
                            ? '收起时，Dynamic Island 显示其后方的屏幕，而不是纯黑色。'
                            : 'Shows translucent glass when collapsed instead of solid black.'}
                        </div>
                      </div>
                      <button
                        role="switch"
                        aria-checked={islandLiquidGlass}
                        className="tina-toggle"
                        onClick={() => setIslandLiquidGlass(!islandLiquidGlass)}
                      />
                    </div>
                  </div>
                </>
              )}

              {islandSubTab === 'content' && (
                <div className="tina-card">
                  {[
                    { id: 'music', zh: '正在播放与歌词', en: 'Now Playing & Lyrics' },
                    { id: 'agents', zh: 'AI 智能体（Claude / Codex）', en: 'AI Agents (Claude / Codex)' },
                    { id: 'timer', zh: '计时器与秒表', en: 'Timer & Stopwatch' },
                    { id: 'calendar', zh: '日历日程', en: 'Calendar Events' },
                    { id: 'downloads', zh: '下载进度与拖出', en: 'Downloads Progress' },
                  ].map((item, i) => {
                    const on = islandContentFlags[item.id] !== false
                    return (
                      <div key={item.id}>
                        {i > 0 && <div className="tina-divider" />}
                        <div className="tina-row">
                          <span className="tina-row-title">{isZh ? item.zh : item.en}</span>
                          <button
                            role="switch"
                            aria-checked={on}
                            className="tina-toggle"
                            onClick={() =>
                              setIslandContentFlags((prev) => ({ ...prev, [item.id]: !on }))
                            }
                          />
                        </div>
                      </div>
                    )
                  })}
                </div>
              )}

              {islandSubTab === 'activity' && (
                <div className="tina-card">
                  <div className="tina-row">
                    <div>
                      <div className="tina-row-title">{isZh ? '实时活动胶囊' : 'Live Activity Capsule'}</div>
                      <div className="tina-row-sub">
                        {isZh
                          ? '在刘海两侧实时显示 AI Agent 计时、音乐频谱与电量提醒。'
                          : 'Shows live AI Agent timer, audio equalizer, and accessory battery beside the notch.'}
                      </div>
                    </div>
                    <button className="tina-native-btn primary" onClick={onOpenIsland}>
                      {l.tryIt}
                    </button>
                  </div>
                </div>
              )}

              {islandSubTab === 'behavior' && (
                <div className="tina-card">
                  <div className="tina-row">
                    <div>
                      <div className="tina-row-title">{isZh ? '悬停自动展开' : 'Expand on Hover'}</div>
                      <div className="tina-row-sub">
                        {isZh ? '指针移至刘海区域自动展开灵动岛。' : 'Automatically expand when the pointer enters the notch.'}
                      </div>
                    </div>
                    <button
                      role="switch"
                      aria-checked={islandHoverOpen}
                      className="tina-toggle"
                      onClick={() => setIslandHoverOpen(!islandHoverOpen)}
                    />
                  </div>
                  <div className="tina-divider" />
                  <div className="tina-row">
                    <div>
                      <div className="tina-row-title">{isZh ? '全屏应用时隐藏' : 'Hide in Full Screen'}</div>
                      <div className="tina-row-sub">
                        {isZh ? '观看全屏视频或演示文稿时自动隐藏。' : 'Automatically hide during fullscreen video or presentations.'}
                      </div>
                    </div>
                    <button
                      role="switch"
                      aria-checked={islandHideFullscreen}
                      className="tina-toggle"
                      onClick={() => setIslandHideFullscreen(!islandHideFullscreen)}
                    />
                  </div>
                </div>
              )}

              {islandSubTab === 'mascot' && (
                <div className="tina-card">
                  <div className="tina-card-heading">{isZh ? '小伙伴外观' : 'Companion Style'}</div>
                  <div className="tina-segmented" style={{ marginTop: 0 }}>
                    {(
                      [
                        ['minimal', isZh ? '极简' : 'Minimal'],
                        ['cat', isZh ? '小猫' : 'Cat'],
                        ['ghost', isZh ? '幽灵' : 'Ghost'],
                      ] as const
                    ).map(([id, label]) => (
                      <button
                        key={id}
                        aria-pressed={islandMascotStyle === id}
                        onClick={() => setIslandMascotStyle(id)}
                      >
                        {label}
                      </button>
                    ))}
                  </div>
                </div>
              )}
            </div>
          )}

          {/* 5. MONITOR (1:1 with real Tina Monitor Settings screenshot) */}
          {page === 'monitor' && (
            <div className="tina-pane">
              <div className="tina-monitor-sticky">
                <div className="tina-row-sub" style={{ marginBottom: 6 }}>
                  {isZh ? '菜单栏预览' : 'Menu Bar Preview'}
                </div>
                <div className="tina-monitor-preview">
                  <Wifi size={13} />
                  <BatteryCharging size={14} />
                  <img src={icon} alt="" style={{ width: 15, height: 15, borderRadius: 4 }} />
                  {monitorStyle === 'bars' ? (
                    <span className="tina-live-bars">
                      {monitorMetrics.cpu && (
                        <span className="tina-bar-gauge">
                          <em>CPU</em>
                          <i>
                            <b style={{ height: '38%', background: '#38bdf8' }} />
                          </i>
                        </span>
                      )}
                      {monitorMetrics.memory && (
                        <span className="tina-bar-gauge">
                          <em>RAM</em>
                          <i>
                            <b style={{ height: '64%', background: '#fbbf24' }} />
                          </i>
                        </span>
                      )}
                      {monitorMetrics.network && <span className="tina-net-readout">↓46K ↑54K</span>}
                      {monitorMetrics.disk && (
                        <span className="tina-bar-gauge">
                          <em>DSK</em>
                          <i>
                            <b style={{ height: '78%', background: '#ef4444' }} />
                          </i>
                        </span>
                      )}
                    </span>
                  ) : (
                    <span className="tina-net-readout">
                      {monitorMetrics.cpu ? 'CPU 42%  ' : ''}
                      {monitorMetrics.memory ? 'RAM 61%  ' : ''}
                      {monitorMetrics.network ? '↓46K ↑54K  ' : ''}
                      {monitorMetrics.disk ? 'DSK 78%' : ''}
                    </span>
                  )}
                </div>
                <div className="tina-monitor-jumps">
                  {[
                    { id: 'mon-sec-menubar', zh: '菜单栏', en: 'Menu Bar' },
                    { id: 'mon-sec-panel', zh: '面板与样式', en: 'Panel & Style' },
                    { id: 'mon-sec-readings', zh: '读数与提醒', en: 'Readings & Alerts' },
                    ...(installedSet.has('fanControl')
                      ? [{ id: 'mon-sec-fan', zh: '风扇控制', en: 'Fan Control' }]
                      : []),
                  ].map((chip) => (
                    <button
                      key={chip.id}
                      className="tina-jump-pill"
                      onClick={() => {
                        document.getElementById(chip.id)?.scrollIntoView({ behavior: 'smooth', block: 'start' })
                        if (chip.id === 'mon-sec-fan') setFanFocusRing(true)
                      }}
                    >
                      {isZh ? chip.zh : chip.en}
                    </button>
                  ))}
                </div>
              </div>

              <h2 className="tina-pane-title" style={{ marginTop: 14 }}>
                {isZh ? '监视' : 'Monitor'}
              </h2>
              <p className="tina-pane-sub">
                {isZh
                  ? '菜单栏和面板显示 Mac 的哪些信息，以及何时提醒你。'
                  : 'Choose which live stats appear in your menu bar and panel.'}
              </p>

              {/* In Menu Bar — full 14-metric selectable grid */}
              <div id="mon-sec-menubar" className="tina-card">
                <div className="tina-card-heading">{isZh ? '在菜单栏中' : 'In Menu Bar'}</div>
                <div className="tina-metric-grid">
                  {monitorChoices.map((m) => {
                    const Icon = m.icon
                    const on = monitorMetrics[m.key]
                    return (
                      <button
                        key={m.key}
                        className="tina-metric-pill"
                        data-on={on}
                        onClick={() =>
                          setMonitorMetrics({ ...monitorMetrics, [m.key]: !on })
                        }
                      >
                        <span className="tina-check-circle" data-on={on}>
                          {on && <Check size={10} />}
                        </span>
                        <Icon size={13} />
                        <span>{m.label}</span>
                      </button>
                    )
                  })}
                  {[
                    { id: 'cpuTemp', zh: 'CPU 温度', en: 'CPU Temp' },
                    { id: 'gpuTemp', zh: 'GPU 温度', en: 'GPU Temp' },
                    { id: 'batTime', zh: '电池剩余时间', en: 'Battery Time' },
                    { id: 'batTemp', zh: '电池温度', en: 'Battery Temp' },
                    { id: 'wifi', zh: 'Wi-Fi', en: 'Wi-Fi' },
                    { id: 'connected', zh: '已连接设备', en: 'Devices' },
                    { id: 'power', zh: '电源', en: 'Power' },
                    { id: 'fanRpm', zh: '风扇转速', en: 'Fan RPM' },
                  ].map((extra) => {
                    const on = Boolean(monitorExtraToggles[extra.id])
                    return (
                      <button
                        key={extra.id}
                        className="tina-metric-pill"
                        data-on={on}
                        onClick={() =>
                          setMonitorExtraToggles((prev) => ({ ...prev, [extra.id]: !on }))
                        }
                      >
                        <span className="tina-check-circle" data-on={on}>
                          {on && <Check size={10} />}
                        </span>
                        <span>{isZh ? extra.zh : extra.en}</span>
                      </button>
                    )
                  })}
                </div>
              </div>

              {/* Usage Style + Bar Colors */}
              <div id="mon-sec-panel" className="tina-card">
                <div className="tina-card-heading">{isZh ? '使用率显示' : 'Usage Style'}</div>
                <div className="tina-style-grid">
                  <button
                    className="tina-size-card"
                    data-selected={monitorStyle === 'numeric'}
                    onClick={() => setMonitorStyle('numeric')}
                  >
                    <div className="tina-style-sample">CPU 42% · RAM 61%</div>
                    <span>{isZh ? '数值' : 'Numeric'}</span>
                  </button>
                  <button
                    className="tina-size-card"
                    data-selected={monitorStyle === 'bars'}
                    onClick={() => setMonitorStyle('bars')}
                  >
                    <div className="tina-style-sample">
                      <span className="tina-bar-gauge">
                        <em>CPU</em>
                        <i>
                          <b style={{ height: '42%', background: '#38bdf8' }} />
                        </i>
                      </span>
                      <span className="tina-bar-gauge">
                        <em>RAM</em>
                        <i>
                          <b style={{ height: '64%', background: '#fbbf24' }} />
                        </i>
                      </span>
                    </div>
                    <span>{isZh ? '条形' : 'Bars'}</span>
                  </button>
                </div>
                <div className="tina-divider" />
                <div className="tina-row-sub" style={{ marginBottom: 8 }}>
                  {isZh ? '条形颜色和阈值' : 'Bar Colors & Thresholds'}
                </div>
                <div style={{ display: 'flex', gap: 18, flexWrap: 'wrap', fontSize: 12 }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                    {isZh ? '正常颜色' : 'Normal'}
                    <span className="tina-color-swatch" style={{ background: '#38bdf8' }} />
                  </span>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                    {isZh ? '中等颜色' : 'Medium'}
                    <span className="tina-color-swatch" style={{ background: '#fbbf24' }} />
                  </span>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                    {isZh ? '偏高颜色' : 'High'}
                    <span className="tina-color-swatch" style={{ background: '#ef4444' }} />
                  </span>
                </div>
              </div>

              {/* Chart Cap & Fan Control BETA */}
              <div
                id="mon-sec-fan"
                className="tina-card"
                style={
                  fanFocusRing
                    ? { borderColor: 'var(--ts-accent)', boxShadow: '0 0 0 2px var(--ts-accent-soft)' }
                    : undefined
                }
              >
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <BarChart3 size={14} />
                    </span>
                    <span className="tina-row-title">
                      {isZh ? '显示图表上限' : 'Show Chart Ceiling'}
                    </span>
                  </div>
                  <button
                    role="switch"
                    aria-checked={showChartCap}
                    className="tina-toggle"
                    onClick={() => setShowChartCap(!showChartCap)}
                  />
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Fan size={14} />
                    </span>
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                        <span className="tina-row-title">{isZh ? '风扇控制' : 'Fan Control'}</span>
                        <span className="tina-beta-tag">BETA</span>
                      </div>
                      <div className="tina-row-sub">
                        {isZh
                          ? '在菜单栏面板中添加手动转速和温度曲线。'
                          : 'Adds manual fan speed and thermal curve controls in the panel.'}
                      </div>
                    </div>
                  </div>
                  <button
                    role="switch"
                    aria-checked={fanBetaOn}
                    className="tina-toggle"
                    onClick={() => setFanBetaOn(!fanBetaOn)}
                  />
                </div>
              </div>

              {/* Readings & Alerts (1:1 with real Tina screenshot) */}
              <div id="mon-sec-readings" className="tina-card">
                <div className="tina-card-heading">{isZh ? '读数与提醒' : 'Readings & Alerts'}</div>
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Clock size={14} />
                    </span>
                    <span className="tina-row-title">{isZh ? '更新间隔' : 'Update Interval'}</span>
                  </div>
                  <div className="tina-pill-choice">
                    {['1', '2', '5'].map((sec) => (
                      <button
                        key={sec}
                        aria-pressed={refreshSec === sec}
                        onClick={() => setRefreshSec(sec)}
                      >
                        {sec} {isZh ? '秒' : 's'}
                      </button>
                    ))}
                  </div>
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Activity size={14} />
                    </span>
                    <span className="tina-row-title">{isZh ? '温度' : 'Temperature'}</span>
                  </div>
                  <div className="tina-pill-choice">
                    {['C', 'F'].map((u) => (
                      <button
                        key={u}
                        aria-pressed={tempUnit === u}
                        onClick={() => setTempUnit(u)}
                      >
                        °{u}
                      </button>
                    ))}
                  </div>
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Globe size={14} />
                    </span>
                    <span className="tina-row-title">{isZh ? '网络速度单位' : 'Network Unit'}</span>
                  </div>
                  <div className="tina-pill-choice">
                    {['MB/s', 'Mbps'].map((u) => (
                      <button
                        key={u}
                        aria-pressed={netUnit === u}
                        onClick={() => setNetUnit(u)}
                      >
                        {u}
                      </button>
                    ))}
                  </div>
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Sliders size={14} />
                    </span>
                    <span className="tina-row-title">{isZh ? '内存计量方式' : 'Memory Accounting'}</span>
                  </div>
                  <div className="tina-pill-choice">
                    {[
                      ['used', isZh ? '已用内存' : 'Used'],
                      ['app', isZh ? 'App 内存' : 'App Memory'],
                    ].map(([k, lbl]) => (
                      <button
                        key={k}
                        aria-pressed={memMode === k}
                        onClick={() => setMemMode(k)}
                      >
                        {lbl}
                      </button>
                    ))}
                  </div>
                </div>
              </div>

              {/* Alerts Grid */}
              <div className="tina-card">
                <div className="tina-card-heading">{isZh ? '提醒' : 'Alerts'}</div>
                <div className="tina-metric-grid">
                  {[
                    { id: 'cpuHigh', zh: 'CPU 过高 · 90%', en: 'CPU High · 90%' },
                    { id: 'cpuHot', zh: 'CPU 温度过高 · 90°C', en: 'CPU Temp · 90°C' },
                    { id: 'memPress', zh: '内存压力严重', en: 'Memory Pressure' },
                    { id: 'diskLow', zh: '磁盘空间不足 · 10%', en: 'Disk Low · 10%' },
                    { id: 'batHot', zh: '电池温度过高 · 40°C', en: 'Battery Temp · 40°C' },
                    { id: 'batLow', zh: '电池电量低 · 15%', en: 'Battery Low · 15%' },
                  ].map((a) => {
                    const on = Boolean(alertsOn[a.id])
                    return (
                      <button
                        key={a.id}
                        className="tina-metric-pill"
                        data-on={on}
                        onClick={() => setAlertsOn((prev) => ({ ...prev, [a.id]: !on }))}
                      >
                        <span className="tina-check-circle" data-on={on}>
                          {on && <Check size={10} />}
                        </span>
                        <span style={{ fontSize: 11.5 }}>{isZh ? a.zh : a.en}</span>
                      </button>
                    )
                  })}
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <span className="tina-row-title">
                    {isZh ? '再次发送同一提醒的间隔' : 'Repeat alert cooldown'}
                  </span>
                  <select
                    className="tina-select"
                    style={{ minWidth: 110 }}
                    value={alertCooldown}
                    onChange={(e) => setAlertCooldown(e.target.value)}
                  >
                    <option value="5">{isZh ? '5 分钟' : '5 min'}</option>
                    <option value="15">{isZh ? '15 分钟' : '15 min'}</option>
                    <option value="30">{isZh ? '30 分钟' : '30 min'}</option>
                    <option value="60">{isZh ? '1 小时' : '1 hour'}</option>
                  </select>
                </div>
                <div className="tina-row-sub" style={{ marginTop: 8 }}>
                  {isZh
                    ? '达到所选阈值时会发出提醒。CPU 使用率和温度提醒会忽略短于约 12 秒的短暂峰值。'
                    : 'Notifies when selected thresholds are reached; ignores brief spikes under 12 seconds.'}
                </div>
              </div>
            </div>
          )}

          {/* 6. TOTP VERIFICATION CODES */}
          {page === 'totp' && (
            <div className="tina-pane">
              <div className="tina-row">
                <div>
                  <h2 className="tina-pane-title">{l.totp}</h2>
                  <p className="tina-pane-sub">
                    {isZh
                      ? `本机 0600 私有存储 · 零钥匙串弹窗 · 剩余 ${totpRemaining} 秒`
                      : `Local 0600 storage · 0 Keychain prompts · ${totpRemaining}s`}
                  </p>
                </div>
                <div style={{ display: 'flex', gap: 6 }}>
                  <button className="tina-native-btn" onClick={onImportSampleTOTP}>
                    <Upload size={13} /> {l.importJson}
                  </button>
                  <button className="tina-native-btn primary" onClick={onExportTOTP}>
                    <Download size={13} /> {l.exportJson}
                  </button>
                </div>
              </div>

              <div className="tina-card">
                {totpItems.map((item, idx) => {
                  const revealed = hoveredCode === item.id
                  const pct = (totpRemaining / 30) * 100
                  return (
                    <div key={item.id}>
                      {idx > 0 && <div className="tina-divider" />}
                      <div
                        className="mac-totp-row"
                        style={{ marginBottom: 0, background: 'transparent', border: 0 }}
                        onMouseEnter={() => setHoveredCode(item.id)}
                        onMouseLeave={() => setHoveredCode(null)}
                        onClick={() => onCopyTOTP(item)}
                      >
                        <div>
                          <div className="tina-row-title">{item.name}</div>
                          <div className="tina-row-sub">
                            {item.issuer} {item.shortcut ? `· ${item.shortcut}` : ''}
                          </div>
                        </div>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          <span className="mac-totp-code">
                            {revealed ? `${item.code.slice(0, 3)} ${item.code.slice(3)}` : '••• •••'}
                          </span>
                          <span
                            style={{
                              width: 18,
                              height: 18,
                              borderRadius: '50%',
                              background: `conic-gradient(var(--ts-accent) ${pct}%, var(--ts-chip) 0)`,
                              display: 'inline-block',
                            }}
                            title={`${totpRemaining}s`}
                          />
                          <span className="tina-row-sub" style={{ minWidth: 28, fontFamily: 'var(--mac-mono)' }}>
                            {totpRemaining}s
                          </span>
                          <Copy size={14} opacity={0.65} />
                        </div>
                      </div>
                    </div>
                  )
                })}
              </div>
              <div className="tina-row-sub" style={{ marginTop: 10, display: 'flex', alignItems: 'center', gap: 6 }}>
                <KeyRound size={12} />
                <span>
                  {isZh
                    ? '密钥保存在本机私有文件中，不会同步到 iCloud，也不会反复请求钥匙串密码；支持导出和导入未加密备份。'
                    : 'Secrets are stored locally in owner-only app storage with 0 Keychain prompts; supports unencrypted JSON backup & import.'}
                </span>
              </div>
            </div>
          )}

          {/* 7. OTHER TOOL PAGES */}
          {page === 'fan' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '风扇控制' : 'Fan Control'}</h2>
              <div className="tina-card">
                <div className="tina-row">
                  <div>
                    <div className="tina-row-title">{isZh ? '系统自动温控' : 'Automatic Thermal Curve'}</div>
                    <div className="tina-row-sub">CPU 46°C · Left Fan 1,240 RPM · Right Fan 1,210 RPM</div>
                  </div>
                  <button
                    className="tina-native-btn"
                    onClick={() => {
                      setFanFocusRing(true)
                      navigate('monitor')
                    }}
                  >
                    {isZh ? '在监视页查看' : 'View in Monitor'}
                  </button>
                </div>
              </div>
            </div>
          )}

          {page === 'organizer' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{l.organizer}</h2>
              <div className="tina-card">
                <div className="tina-row">
                  <div>
                    <div className="tina-row-title">
                      {menuIconsVisible ? l.visible : l.hidden}
                    </div>
                    <div className="tina-row-sub">
                      {isZh
                        ? '切换顶部菜单栏中隐藏区域的图标显示状态。'
                        : 'Toggle hidden status icons directly in the top menu bar.'}
                    </div>
                  </div>
                  <button
                    role="switch"
                    aria-checked={menuIconsVisible}
                    className="tina-toggle"
                    onClick={() => setMenuIconsVisible(!menuIconsVisible)}
                  />
                </div>
              </div>
            </div>
          )}

          {page === 'mixer' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{l.volumeMixer}</h2>
              <div className="tina-card">
                {channels.map((ch) => (
                  <div
                    key={ch.id}
                    style={{
                      display: 'grid',
                      gridTemplateColumns: '96px 1fr 48px',
                      alignItems: 'center',
                      gap: 10,
                      marginBottom: 10,
                    }}
                  >
                    <span className="tina-row-title">{ch.name}</span>
                    <input
                      type="range"
                      min={0}
                      max={200}
                      value={ch.muted ? 0 : ch.level}
                      onChange={(e) =>
                        onChannelChange(ch.id, { level: Number(e.target.value), muted: false })
                      }
                      style={{ width: '100%', accentColor: '#2563eb' }}
                    />
                    <span style={{ fontFamily: 'var(--mac-mono)', fontSize: 12, textAlign: 'right' }}>
                      {ch.muted ? '0%' : `${ch.level}%`}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          )}

          {page === 'captions' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{l.liveCaptions}</h2>
              <div className="tina-card">
                <div className="tina-row">
                  <div>
                    <div className="tina-row-title">{l.captionsOverlay}</div>
                    <div className="tina-row-sub">
                      {isZh ? '在桌面上方悬浮显示实时双语字幕。' : 'Show translucent live captions overlay on the desktop.'}
                    </div>
                  </div>
                  <button
                    role="switch"
                    aria-checked={captionsOn}
                    className="tina-toggle"
                    onClick={() => setCaptionsOn(!captionsOn)}
                  />
                </div>
              </div>
            </div>
          )}

          {page === 'awake' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '保持唤醒' : 'Keep Awake'}</h2>
              <p className="tina-pane-sub">
                {isZh ? '需要时让 Mac 保持唤醒' : 'Keep your Mac awake when you need it'}
              </p>

              {/* Card 1: Duration + Automation + Pause when locked */}
              <div className="tina-card">
                <div className="tina-row">
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Moon size={14} />
                    </span>
                    <div>
                      <div className="tina-row-title">{isZh ? '保持唤醒' : 'Keep awake'}</div>
                      <div className="tina-row-sub">
                        {isZh ? 'Mac 遵循正常的能源规则' : 'Mac follows normal energy rules'}
                      </div>
                    </div>
                  </div>
                  <button
                    className="tina-native-btn"
                    onClick={() => onShowHud(isZh ? '已开启保持唤醒' : 'Keep Awake enabled')}
                  >
                    {isZh ? '立即开启' : 'Start Now'}
                  </button>
                </div>

                <div className="tina-divider" />
                <div className="tina-row-title" style={{ marginBottom: 8 }}>
                  {isZh ? '默认时长' : 'Default duration'}
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                  {[
                    ['15', isZh ? '15 分钟' : '15 min'],
                    ['30', isZh ? '30 分钟' : '30 min'],
                    ['60', isZh ? '1 小时' : '1 hr'],
                    ['120', isZh ? '2 小时' : '2 hr'],
                    ['240', isZh ? '4 小时' : '4 hr'],
                    ['480', isZh ? '8 小时' : '8 hr'],
                    ['0', isZh ? '不限时' : 'Indefinite'],
                  ].map(([val, label]) => (
                    <button
                      key={val}
                      className={awakeDefaultDur === val ? 'tina-native-btn primary' : 'tina-native-btn'}
                      onClick={() => setAwakeDefaultDur(val)}
                    >
                      {label}
                    </button>
                  ))}
                </div>

                <div className="tina-divider" />
                <div className="tina-row-title">{isZh ? '自动化' : 'Automation'}</div>
                <div className="tina-row-sub" style={{ marginBottom: 8 }}>
                  {isZh ? '任一所选条件满足时自动启动。' : 'Start automatically when any selected condition is met.'}
                </div>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 8 }}>
                  {[
                    ['display', isZh ? '外接显示器' : 'External display', Monitor],
                    ['power', isZh ? '电源' : 'Power', BatteryCharging],
                    ['apps', 'App', AppWindow],
                  ].map(([key, label, Icon]) => {
                    const k = key as string
                    const Ico = Icon as typeof Monitor
                    const active = !!awakeAuto[k]
                    return (
                      <button
                        key={k}
                        className={active ? 'tina-native-btn primary' : 'tina-native-btn'}
                        style={{
                          display: 'flex',
                          flexDirection: 'column',
                          alignItems: 'flex-start',
                          gap: 6,
                          padding: '12px 14px',
                          height: 'auto',
                        }}
                        onClick={() => setAwakeAuto((prev) => ({ ...prev, [k]: !prev[k] }))}
                      >
                        <Ico size={16} />
                        <span>{label as string}</span>
                      </button>
                    )
                  })}
                </div>

                <div className="tina-divider" />
                <div className="tina-row">
                  <div>
                    <div className="tina-row-title">{isZh ? 'Mac 锁定时暂停' : 'Pause while the Mac is locked'}</div>
                    <div className="tina-row-sub">
                      {isZh
                        ? '锁定期间遵循正常的睡眠设置，解锁后继续剩余时段。'
                        : 'Follow normal sleep rules while locked and resume on unlock.'}
                    </div>
                  </div>
                  <button
                    role="switch"
                    aria-checked={awakeOpts.pauseLocked}
                    className="tina-toggle"
                    onClick={() => setAwakeOpts((p) => ({ ...p, pauseLocked: !p.pauseLocked }))}
                  />
                </div>
              </div>

              {/* Card 2: Options */}
              <div className="tina-section-heading" style={{ paddingLeft: 4 }}>
                {isZh ? '选项' : 'Options'}
              </div>
              <div className="tina-card">
                {[
                  ['autoStart', isZh ? '打开 Tina 时保持唤醒' : 'Keep Awake when Tina opens', isZh ? '使用默认时长启动会话。' : 'Start a session using the default duration.'],
                  ['rightClick', isZh ? '右键点按菜单栏图标以切换“保持唤醒”' : 'Right-click menu bar icon to toggle Keep Awake', isZh ? '将取代右键点按菜单。' : 'Replaces the right-click context menu.'],
                  ['countdown', isZh ? '在图标旁显示剩余时间' : 'Show remaining time next to the icon', ''],
                  ['allowDisplaySleep', isZh ? '允许显示器休眠' : 'Allow the display to sleep', isZh ? 'Mac 保持唤醒，显示器仍按正常时间关闭。' : 'Mac stays awake while the screen sleeps normally.'],
                  ['jiggle', isZh ? '轻微移动指针' : 'Move pointer slightly', isZh ? '会话期间按所选间隔轻微移动指针。' : 'Nudge pointer periodically during active sessions.'],
                  ['clamshell', isZh ? '合盖后继续运行' : 'Keep going with the lid closed', isZh ? '合上笔记本电脑屏幕后继续保持唤醒。' : 'Stay awake even when the MacBook lid is closed.'],
                ].map(([key, title, sub], idx) => (
                  <div key={key}>
                    {idx > 0 && <div className="tina-divider" />}
                    <div className="tina-row">
                      <div style={{ paddingRight: 12 }}>
                        <div className="tina-row-title">{title}</div>
                        {sub && <div className="tina-row-sub">{sub}</div>}
                      </div>
                      <button
                        role="switch"
                        aria-checked={awakeOpts[key]}
                        className="tina-toggle"
                        onClick={() => setAwakeOpts((p) => ({ ...p, [key]: !p[key] }))}
                      />
                    </div>
                  </div>
                ))}

                <div className="tina-divider" />
                <div className="tina-row-title" style={{ marginBottom: 8 }}>
                  {isZh ? '活跃图标' : 'Active icon'}
                </div>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(5, 1fr)', gap: 8 }}>
                  {[
                    ['tina', 'Tina'],
                    ['coffee', isZh ? '咖啡' : 'Coffee'],
                    ['eye', isZh ? '眼睛' : 'Eye'],
                    ['moon', isZh ? '月亮' : 'Moon'],
                    ['light', isZh ? '灯泡' : 'Light'],
                  ].map(([k, lbl]) => (
                    <button
                      key={k}
                      className={awakeIconChoice === k ? 'tina-native-btn primary' : 'tina-native-btn'}
                      onClick={() => setAwakeIconChoice(k)}
                    >
                      {lbl}
                    </button>
                  ))}
                </div>
              </div>
            </div>
          )}

          {page === 'shortcuts' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '键盘快捷键' : 'Keyboard Shortcuts'}</h2>
              <p className="tina-pane-sub">
                {isZh
                  ? '在这里编辑此 Mac 已安装功能的所有全局快捷键。未启用的快捷键仍会保存，但不会执行。'
                  : 'Edit all global shortcuts for installed features on this Mac.'}
              </p>
              {[
                {
                  group: isZh ? '窗口与程序坞' : 'Windows and Dock',
                  rows: [
                    [isZh ? '窗口切换器 (App)' : 'Window Switcher (Apps)', '⌘Tab'],
                    [isZh ? '窗口切换器 (窗口)' : 'Window Switcher (Windows)', '⌘`'],
                    [isZh ? '启动台' : 'Launchpad', '⌃⌥⌘A'],
                    [isZh ? '左半屏 / 右半屏' : 'Left / Right Half', '⌃⌥← / →'],
                  ],
                },
                {
                  group: isZh ? '鼠标与键盘' : 'Mouse and Keyboard',
                  rows: [
                    [isZh ? '片段快捷菜单' : 'Snippet Menu', '⌃⌥⌘L'],
                  ],
                },
                {
                  group: isZh ? '剪贴板与文件' : 'Clipboard and Files',
                  rows: [
                    [isZh ? '剪贴板历史' : 'Clipboard History', '⇧⌘V'],
                    [isZh ? '粘贴为纯文本' : 'Paste as Plain Text', '⌥⇧⌘V'],
                    [isZh ? '暂存架' : 'Shelf', '⌃⌥⌘D'],
                  ],
                },
                {
                  group: isZh ? '实用工具' : 'Utilities',
                  rows: [
                    [isZh ? '命令栏' : 'Command Bar', '⌥Space'],
                    [isZh ? '快捷面板' : 'Quick Panel', '⌃⌘V'],
                    [isZh ? '截屏 (整个屏幕)' : 'Screenshot (Full Screen)', '⌃⌥⌘3'],
                    [isZh ? '静音麦克风' : 'Mute Microphone', '⌃⌥⌘M'],
                  ],
                },
              ].map((sec) => (
                <div key={sec.group} style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
                  <div className="tina-section-heading" style={{ paddingLeft: 4 }}>
                    {sec.group}
                  </div>
                  <div className="tina-card">
                    {sec.rows.map(([lbl, key], i) => (
                      <div key={lbl}>
                        {i > 0 && <div className="tina-divider" />}
                        <div className="tina-row">
                          <span className="tina-row-title">{lbl}</span>
                          <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                            <span className="tina-shortcut-pill">{key}</span>
                            <button
                              className="tina-native-btn"
                              style={{ fontSize: 11, padding: '2px 8px' }}
                              onClick={() => onShowHud(isZh ? `已重置 ${lbl}` : `Reset ${lbl}`)}
                            >
                              {isZh ? '重置' : 'Reset'}
                            </button>
                          </div>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          )}

          {page === 'advanced' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '高级' : 'Advanced'}</h2>
              <div className="tina-section-heading" style={{ paddingLeft: 4 }}>
                {isZh ? '备份' : 'Backup'}
              </div>
              <div className="tina-card">
                <p className="tina-row-sub" style={{ marginBottom: 12 }}>
                  {isZh
                    ? '把你的配置带到另一台 Mac：将所有偏好设置导出为文件并在那里导入。草稿板里的笔记文本、剪贴板历史、暂存架项目和系统权限永远不会离开这台 Mac。'
                    : 'Carry your configuration to another Mac by exporting and importing preferences.'}
                </p>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 8 }}>
                  <button className="tina-native-btn" onClick={() => onShowHud(isZh ? '已导出 Tina 设置备份' : 'Exported Tina settings backup')}>
                    {isZh ? '导出设置…' : 'Export settings…'}
                  </button>
                  <button className="tina-native-btn" onClick={() => onShowHud(isZh ? '请选择要导入的设置文件' : 'Choose a settings file to import')}>
                    {isZh ? '导入设置…' : 'Import settings…'}
                  </button>
                  <button className="tina-native-btn" onClick={() => onShowHud(isZh ? '已存储到 XDG 设置文件' : 'Saved to settings file')}>
                    {isZh ? '存储到设置文件…' : 'Save to settings file…'}
                  </button>
                </div>
              </div>

              <div className="tina-section-heading" style={{ paddingLeft: 4 }}>
                {isZh ? '权限' : 'Permissions'}
              </div>
              <div className="tina-card">
                <p className="tina-row-sub" style={{ marginBottom: 12 }}>
                  {isZh
                    ? '移除你授予 Tina 的所有权限（辅助功能、屏幕录制、完全磁盘访问权限等）、登录项以及合盖规则。适合重新开始或卸载前使用。App 仍保持安装状态。'
                    : 'Remove all granted macOS permissions, login items, and lid rules.'}
                </p>
                <button
                  className="tina-native-btn"
                  style={{ color: '#ff453a' }}
                  onClick={() => onShowHud(isZh ? '演示模式：已模拟清除权限' : 'Demo: simulated clearing permissions')}
                >
                  {isZh ? '清除所有权限' : 'Clear all permissions'}
                </button>
              </div>

              <div className="tina-section-heading" style={{ paddingLeft: 4 }}>
                {isZh ? '卸载' : 'Uninstall'}
              </div>
              <div className="tina-card">
                <p className="tina-row-sub" style={{ marginBottom: 12 }}>
                  {isZh
                    ? '执行以上全部操作，然后移除偏好设置并将 Tina 移到废纸篓，不留任何痕迹。完成后 App 会退出。你可以随时重新安装。'
                    : 'Clear permissions, remove preferences, and move Tina to the Trash cleanly.'}
                </p>
                <button
                  className="tina-native-btn"
                  style={{ color: '#ff453a' }}
                  onClick={() => onShowHud(isZh ? '演示模式：不执行实际卸载' : 'Demo mode: uninstall skipped')}
                >
                  {isZh ? '完全卸载 Tina' : 'Uninstall Tina completely'}
                </button>
              </div>
            </div>
          )}

          {page === 'about' && (
            <div className="tina-pane">
              <div className="tina-card" style={{ textAlign: 'center', padding: '24px 18px' }}>
                <img src={icon} alt="Tina" width={56} height={56} style={{ borderRadius: 14, marginBottom: 10 }} />
                <h2 className="tina-pane-title" style={{ margin: 0 }}>Tina</h2>
                <div className="tina-row-sub" style={{ marginTop: 4 }}>
                  {isZh ? `版本 ${version}` : `Version ${version}`}
                </div>
                <p className="tina-row-sub" style={{ marginTop: 8 }}>
                  {isZh ? '你的 Mac 实用工具中心。' : 'Your Mac utility hub.'}
                </p>
                <div style={{ display: 'flex', justifyContent: 'center', gap: 8, marginTop: 14, flexWrap: 'wrap' }}>
                  <button className="tina-native-btn" onClick={() => navigate('guide')}>
                    {isZh ? '重看介绍' : 'Review introduction'}
                  </button>
                  <button className="tina-native-btn" onClick={() => navigate('changelog')}>
                    {isZh ? '重看新功能导览' : 'Review highlights'}
                  </button>
                  <a className="tina-native-btn" href="https://github.com/zbl-jerry/tina" target="_blank" rel="noreferrer">
                    {isZh ? '在 GitHub 上查看' : 'View on GitHub'} <ExternalLink size={12} />
                  </a>
                </div>
                <div className="tina-row-sub" style={{ marginTop: 14 }}>© 2026 Tina</div>
              </div>

              <div className="tina-section-heading" style={{ paddingLeft: 4 }}>
                {isZh ? '更新' : 'Updates'}
              </div>
              <div className="tina-card">
                <div className="tina-row">
                  <span className="tina-row-title">{isZh ? '自动检查更新' : 'Check for updates automatically'}</span>
                  <button role="switch" aria-checked={aboutAutoUpdate} className="tina-toggle" onClick={() => setAboutAutoUpdate(!aboutAutoUpdate)} />
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <div>
                    <div className="tina-row-title">{isZh ? '接收 Beta 测试版更新' : 'Receive beta updates'}</div>
                    <div className="tina-row-sub">
                      {isZh ? 'Beta 版本包含开发中的新功能，可能存在不稳定或未完善的情况。' : 'Beta releases include early features and may be less stable.'}
                    </div>
                  </div>
                  <button role="switch" aria-checked={aboutBetaUpdate} className="tina-toggle" onClick={() => setAboutBetaUpdate(!aboutBetaUpdate)} />
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <span className="tina-row-title">{isZh ? '更新前显示新功能' : "Show what's new before updating"}</span>
                  <button role="switch" aria-checked={aboutWhatsNewBefore} className="tina-toggle" onClick={() => setAboutWhatsNewBefore(!aboutWhatsNewBefore)} />
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <span className="tina-row-title">{isZh ? '更新后显示新功能' : "Show what's new after updating"}</span>
                  <button role="switch" aria-checked={aboutWhatsNewAfter} className="tina-toggle" onClick={() => setAboutWhatsNewAfter(!aboutWhatsNewAfter)} />
                </div>
                <div className="tina-divider" />
                <div className="tina-row">
                  <span className="tina-row-sub">{isZh ? `当前已是最新版本 v${version}` : `Up to date (v${version})`}</span>
                  <button className="tina-native-btn" onClick={() => onShowHud(isZh ? `已是最新版本 v${version}` : `Tina v${version} is up to date`)}>
                    {isZh ? '立即检查' : 'Check now'}
                  </button>
                </div>
              </div>

              <div className="tina-card">
                <button className="tina-about-link-btn" onClick={() => navigate('changelog')}>
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Sparkles size={14} />
                    </span>
                    <span className="tina-row-title">{isZh ? '新功能' : "What's New"}</span>
                  </div>
                  <ChevronRight size={14} opacity={0.5} />
                </button>
                <div className="tina-divider" />
                <button className="tina-about-link-btn" onClick={() => navigate('support')}>
                  <div className="tina-row-left">
                    <span className="tina-badge-icon">
                      <Heart size={14} />
                    </span>
                    <span className="tina-row-title">{isZh ? '支持' : 'Support'}</span>
                  </div>
                  <ChevronRight size={14} opacity={0.5} />
                </button>
              </div>
            </div>
          )}

          {page === 'support' && (
            <div className="tina-pane">
              <div className="tina-card" style={{ textAlign: 'center', padding: '28px 20px' }}>
                <Heart size={36} color="#ff375f" style={{ marginBottom: 10 }} />
                <h2 className="tina-pane-title" style={{ margin: 0 }}>
                  {isZh ? '帮助 Tina 继续成长' : 'Help Tina keep growing'}
                </h2>
                <p className="tina-row-sub" style={{ maxWidth: 460, margin: '10px auto 0', lineHeight: 1.6 }}>
                  {isZh
                    ? 'Tina 依然免费，在本地运行，没有广告，也不追踪使用情况。我们从不期待经济支持。在 GitHub 点一颗星能让更多人发现 Tina，也会切实帮助它继续发展。'
                    : 'Tina stays free, local-only, ad-free, and private. Starring Tina on GitHub helps more Mac users discover it.'}
                </p>
                <div style={{ marginTop: 16 }}>
                  <a
                    className="tina-native-btn primary"
                    href="https://github.com/zbl-jerry/tina"
                    target="_blank"
                    rel="noreferrer"
                  >
                    <Star size={13} /> {isZh ? '在 GitHub 为 Tina 点星' : 'Star Tina on GitHub'}
                  </a>
                </div>
                <div className="tina-row-sub" style={{ marginTop: 18 }}>
                  {isZh ? '谢谢你的到来。🖤' : 'Thank you for being here. 🖤'}
                </div>
              </div>
            </div>
          )}

          {page === 'guide' && (
            <div className="tina-pane">
              <div className="tina-row">
                <h2 className="tina-pane-title">{l.guide}</h2>
                <a className="tina-native-btn" href={`${base}guide/`}>
                  {l.openFullDocs} <ExternalLink size={12} />
                </a>
              </div>
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6, marginTop: 10 }}>
                {articles.slice(0, 8).map((a) => (
                  <button
                    key={a.id}
                    className={selectedArticle?.id === a.id ? 'tina-native-btn primary' : 'tina-native-btn'}
                    onClick={() => setSelectedArticleId(a.id)}
                  >
                    {a.title}
                  </button>
                ))}
              </div>
              {selectedArticle && (
                <div className="tina-card">
                  <div className="tina-card-heading">{selectedArticle.title}</div>
                  {selectedArticle.steps.map((s, idx) => (
                    <div key={s.id} style={{ padding: '6px 0', fontSize: 12.5 }}>
                      <strong>{idx + 1}. </strong>
                      {s.text}
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}

          {page === 'changelog' && (
            <div className="tina-pane">
              <div className="tina-row">
                <h2 className="tina-pane-title">{l.changelog}</h2>
                <a className="tina-native-btn" href={`${base}changelog/`}>
                  {l.openFullDocs} <ExternalLink size={12} />
                </a>
              </div>
              {changelog.slice(0, 4).map((rel) => (
                <div key={rel.version} className="tina-card">
                  <div className="tina-row" style={{ marginBottom: 6 }}>
                    <strong>v{rel.version}</strong>
                    <span className="tina-row-sub">{rel.date}</span>
                  </div>
                  {rel.sections.map((sec, i) => (
                    <div key={i} style={{ marginTop: 6 }}>
                      <div style={{ fontSize: 12, fontWeight: 600 }}>{sec.title}</div>
                      <ul style={{ margin: '4px 0 0 16px', padding: 0, fontSize: 12 }}>
                        {sec.items.slice(0, 5).map((item, j) => (
                          <li key={j} style={{ marginBottom: 3 }}>
                            {item}
                          </li>
                        ))}
                      </ul>
                    </div>
                  ))}
                </div>
              ))}
            </div>
          )}

          {/* V3 WORKSPACE HUB (16 Management Tools in 3 Groups) */}
          {page === 'workspace' && (
            <div className="tina-pane">
              <h2 className="tina-pane-title">{isZh ? '管理工具' : 'Management Tools'}</h2>
              <p className="tina-pane-sub">
                {isZh
                  ? '集中打开已安装的编辑、列表与系统管理工具，点按图钉可将常用项固定到侧栏。'
                  : 'Open installed editors, lists and system managers. Pin frequent tools to the sidebar.'}
              </p>

              {pinLimitShown && (
                <div className="tina-limit-banner">
                  <Pin size={14} color="var(--ts-accent)" />
                  <span>
                    {isZh
                      ? '最多可固定 8 项，请先取消一项后再添加。'
                      : 'Up to 8 pinned items. Unpin one to add another.'}
                  </span>
                </div>
              )}

              {WORKSPACE_GROUPS.map((group) => {
                const members = group.features
                  .filter((id) => installedSet.has(id))
                  .map((id) => featureById.get(id))
                  .filter((f): f is CatalogFeature => Boolean(f))
                if (members.length === 0) return null
                return (
                  <div key={group.id} className="tina-card">
                    <div className="tina-card-heading">{isZh ? group.zh : group.en}</div>
                    {members.map((feat, idx) => {
                      const target = dedicatedPageForFeature(feat.id)
                      const Icon = iconForSidebarId(feat.id)
                      const pinned = pinnedPages.includes(target)
                      return (
                        <div key={feat.id}>
                          {idx > 0 && <div className="tina-divider" />}
                          <div className="tina-domain-row">
                            <button
                              className="tina-domain-main"
                              onClick={() => navigate(target)}
                            >
                              <span className="tina-badge-icon">
                                <Icon size={14} />
                              </span>
                              <div style={{ minWidth: 0, flex: 1 }}>
                                <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                                  <span className="tina-row-title">{feat.title}</span>
                                  {feat.beta && <span className="tina-beta-tag">BETA</span>}
                                </div>
                                <div className="tina-row-sub">{feat.description}</div>
                              </div>
                            </button>
                            <button
                              className="tina-pin-btn"
                              aria-pressed={pinned}
                              aria-label={
                                pinned
                                  ? `${isZh ? '取消固定' : 'Unpin'} ${feat.title}`
                                  : `${isZh ? '固定' : 'Pin'} ${feat.title}`
                              }
                              title={pinned ? (isZh ? '取消固定' : 'Unpin from Sidebar') : isZh ? '固定到侧栏' : 'Pin to Sidebar'}
                              onClick={() => togglePin(target)}
                            >
                              <Pin size={13} />
                            </button>
                            <ChevronRight size={14} opacity={0.45} />
                          </div>
                        </div>
                      )
                    })}
                  </div>
                )
              })}
            </div>
          )}

          {/* V3 DOMAIN HUB PAGES (8 Preference Domains with SettingsLegendCard) */}
          {page.startsWith('domain:') &&
            (() => {
              const domId = page.slice('domain:'.length) as SettingsDomainId
              const def = DOMAIN_DEFS.find((d) => d.id === domId)
              if (!def) return null
              const members = def.features
                .filter((id) => installedSet.has(id))
                .map((id) => featureById.get(id))
                .filter((f): f is CatalogFeature => Boolean(f))
              return (
                <div className="tina-pane">
                  <h2 className="tina-pane-title">{isZh ? def.zh : def.en}</h2>
                  <p className="tina-pane-sub">{isZh ? def.descZh : def.descEn}</p>

                  {pinLimitShown && (
                    <div className="tina-limit-banner">
                      <Pin size={14} color="var(--ts-accent)" />
                      <span>
                        {isZh
                          ? '最多可固定 8 项，请先取消一项后再添加。'
                          : 'Up to 8 pinned items. Unpin one to add another.'}
                      </span>
                    </div>
                  )}

                  {members.length >= 2 && (
                    <div className="tina-card">
                      <div className="tina-card-heading">
                        {isZh ? '本领域概览' : 'Overview'}
                      </div>
                      <div className="tina-legend-grid">
                        {members.map((feat) => {
                          const on = !disabledFeatures.has(feat.id)
                          const target = dedicatedPageForFeature(feat.id)
                          return (
                            <button
                              key={feat.id}
                              className="tina-legend-item"
                              onClick={() => navigate(target)}
                            >
                              <span className="tina-status-dot" data-on={on} />
                              <span>{feat.title}</span>
                              <ChevronRight size={11} opacity={0.45} />
                            </button>
                          )
                        })}
                      </div>
                    </div>
                  )}

                  <div className="tina-card">
                    {members.map((feat, idx) => {
                      const target = dedicatedPageForFeature(feat.id)
                      const Icon = iconForSidebarId(feat.id)
                      const on = !disabledFeatures.has(feat.id)
                      const pinned = pinnedPages.includes(target)
                      return (
                        <div key={feat.id}>
                          {idx > 0 && <div className="tina-divider" />}
                          <div className="tina-domain-row">
                            <button
                              className="tina-domain-main"
                              onClick={() => navigate(target)}
                            >
                              <span className="tina-badge-icon">
                                <Icon size={14} />
                              </span>
                              <div style={{ minWidth: 0, flex: 1 }}>
                                <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                                  <span className="tina-row-title">{feat.title}</span>
                                  {feat.beta && <span className="tina-beta-tag">BETA</span>}
                                </div>
                                <div className="tina-row-sub">{feat.description}</div>
                              </div>
                            </button>
                            <span className="tina-domain-status">
                              <span className="tina-status-dot" data-on={on} />
                              {on ? (isZh ? '已开启' : 'On') : isZh ? '未开启' : 'Off'}
                            </span>
                            {isPinnablePage(target) && (
                              <button
                                className="tina-pin-btn"
                                aria-pressed={pinned}
                                aria-label={
                                  pinned
                                    ? `${isZh ? '取消固定' : 'Unpin'} ${feat.title}`
                                    : `${isZh ? '固定' : 'Pin'} ${feat.title}`
                                }
                                title={pinned ? (isZh ? '取消固定' : 'Unpin from Sidebar') : isZh ? '固定到侧栏' : 'Pin to Sidebar'}
                                onClick={() => togglePin(target)}
                              >
                                <Pin size={13} />
                              </button>
                            )}
                            <ChevronRight size={14} opacity={0.45} />
                          </div>
                        </div>
                      )
                    })}
                  </div>
                </div>
              )
            })()}

          {/* 8. DYNAMIC FEATURE DETAIL & LIVE DEMO FOR ALL 98 CATALOG FEATURES */}
          {page.startsWith('feature:') &&
            (() => {
              const fid = page.slice('feature:'.length)
              const feat =
                features.find((f) => f.id === fid) ??
                (fid === 'screenshotScrolling'
                  ? {
                      id: 'screenshotScrolling',
                      title: isZh ? '滚动截图' : 'Scrolling Capture',
                      group: isZh ? '实用工具' : 'Utilities',
                      groupId: 'tools',
                      description: isZh
                        ? '选择区域后使用鼠标或触控板滚动，再按下回车键或“完成”进行拼接。'
                        : 'Select a region and scroll to stitch a long screenshot.',
                      beta: false,
                      permissions: [isZh ? '屏幕录制' : 'Screen Recording', isZh ? '辅助功能' : 'Accessibility'],
                    }
                  : undefined)
              if (!feat) return null
              const isEnabled = !disabledFeatures.has(feat.id)
              return (
                <FeatureDetailPane
                  key={feat.id}
                  feature={feat}
                  l={l}
                  locale={locale}
                  base={base}
                  enabled={isEnabled}
                  onToggleEnabled={() =>
                    setDisabledFeatures((prev) => {
                      const next = new Set(prev)
                      if (next.has(feat.id)) next.delete(feat.id)
                      else next.add(feat.id)
                      return next
                    })
                  }
                  onUninstall={() => {
                    setInstalled(installed.filter((id) => id !== feat.id))
                    navigate('features')
                  }}
                  onShowHud={onShowHud}
                  onOpenIsland={onOpenIsland}
                  onOpenMonitor={() => navigate('monitor')}
                  brightness={brightness}
                  setBrightness={setBrightness}
                  warmth={warmth}
                  setWarmth={setWarmth}
                />
              )
            })()}
        </main>
      </div>
    </div>
  )
}
