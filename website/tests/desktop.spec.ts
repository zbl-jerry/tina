import { expect, test } from '@playwright/test'

test('dynamic island expands from notch and switches between AI Agents, Timer, Music, and Mixer', async ({
  page,
}) => {
  await page.goto('./')
  await expect(page.locator('.mac-screen')).toBeVisible()

  // Expand from notch
  await page.locator('.mac-notch-pill').click()
  const island = page.locator('.mac-island-body')
  await expect(island).toBeVisible()
  await expect(island).toContainText('Claude')
  await expect(island).toContainText('Codex')

  // Switch to Timer via satellite button and start countdown
  await page.locator('.mac-sat-btn[aria-label="计时器"]').click()
  await expect(island).toContainText('5:00')
  await island.getByRole('button', { name: '1m' }).click()
  await expect(island).toContainText('1:00')

  // Switch to Volume Mixer via satellite button
  await page.locator('.mac-sat-btn[aria-label="音量混音器"]').click()
  const musicSlider = island.locator('input[type="range"]').first()
  await musicSlider.fill('120')
  await expect(island).toContainText('120%')

  // Switch to Now Playing via bottom satellite button
  await page.locator('.mac-sat-btn[aria-label="正在播放"]').click()
  await expect(island).toContainText('Midnight Sequoia')

  // Collapse island back to notch
  await page.locator('.mac-island-close').click()
  await expect(page.locator('.mac-notch-pill')).toBeVisible()
})

test('menu bar popover controls Keep Awake, TOTP copy HUD, and Live Captions overlay', async ({
  page,
}) => {
  await page.goto('./')
  await page.locator('.mac-mb-tina').click()
  const popover = page.locator('.mac-popover')
  await expect(popover).toBeVisible()

  // Activate Keep Awake chip
  await popover.getByRole('button', { name: '1小时' }).click()
  await expect(page.locator('.mac-mb-dot')).toBeVisible()

  // Switch to TOTP tab, hover to reveal, and click to copy
  await popover.locator('.tina-pop-tab[aria-label="验证码"]').click()
  const firstCodeRow = popover.locator('.mac-totp-row').first()
  await expect(firstCodeRow).toContainText('••• •••')
  await firstCodeRow.hover()
  await expect(firstCodeRow).toContainText(/\d{3} \d{3}/)
  await firstCodeRow.click()
  await expect(page.locator('.mac-hud')).toContainText('已复制验证码')

  // Switch to Utilities tab and toggle Live Captions floating overlay
  await popover.locator('.tina-pop-tab[aria-label="实用工具"]').click()
  await popover.locator('.tina-toggle').click()
  await expect(page.locator('.mac-captions-float')).toBeVisible()
})

test('settings window mirrors real Tina: General appearance, Monitor live gauges, Features, and TOTP', async ({
  page,
}) => {
  await page.goto('./')
  await page.locator('.mac-dock-item[aria-label="Tina 设置"]').click()
  const win = page.locator('.mac-window')
  await expect(win).toBeVisible()

  // General page opens by default with Appearance picker (System / Light / Dark)
  await expect(win).toContainText('登录时启动')
  await win.getByRole('button', { name: '浅色' }).click()
  await expect(win).toHaveAttribute('data-tina-theme', 'light')

  // Monitor page switches live menu bar gauges between Bars and Numeric & shows V3 jump pills
  await win.locator('.tina-sb-row', { hasText: '监视' }).click()
  await expect(win.locator('.tina-monitor-jumps .tina-jump-pill')).toHaveCount(4)
  await win.getByRole('button', { name: /数值/ }).click()
  await expect(page.locator('.mac-mb-tina')).toContainText('CPU 42%')
  await win.getByRole('button', { name: /条形/ }).click()
  await expect(page.locator('.mac-mb-tina .tina-bar-gauge').first()).toBeVisible()

  // Features page: Install All populates exact V3 4 sections & 17 rows matching real Tina 3.24+
  await win.locator('.tina-sb-row', { hasText: '功能与权限' }).click()
  await win.getByRole('button', { name: '全部安装' }).click()
  await expect(win).toContainText('已安装 98 项')
  await expect(win.locator('.tina-sb-group')).toHaveCount(4)
  await expect(win.locator('.tina-sb-row')).toHaveCount(17)

  // Open Management Tools workspace, pin Port Manager to sidebar, and verify its live demo
  await win.locator('.tina-sb-row', { hasText: '管理工具' }).click()
  await expect(win).toContainText('开发与运维')
  await win.locator('.tina-pin-btn[aria-label="固定 端口管理器"]').click()
  await expect(win.locator('.tina-sb-group')).toHaveCount(5)
  await expect(win.locator('.tina-sb-row')).toHaveCount(18)
  await win.locator('.tina-sb-group[data-section="pinned"] .tina-sb-row', { hasText: '端口管理器' }).click()
  await expect(win).toContainText(':3000')

  // Domain hub overview legend card (Sound domain)
  await win.locator('.tina-sb-row', { hasText: '声音' }).click()
  await expect(win).toContainText('本领域概览')

  // Battery preset (monitorCPU/Memory/Power) hides empty Pinned, Workspace, and Preferences sections (2 groups, 7 rows)
  await win.locator('.tina-sb-row', { hasText: '功能与权限' }).click()
  await win.getByRole('button', { name: /电池与安静/ }).click()
  await expect(win).toContainText('已安装 3 项')
  await expect(win.locator('.tina-sb-group')).toHaveCount(2)
  await expect(win.locator('.tina-sb-row')).toHaveCount(7)

  // Re-install All restores the pinned Port Manager entry automatically; open TOTP via Management Tools workspace
  await win.getByRole('button', { name: '全部安装' }).click()
  await expect(win.locator('.tina-sb-group')).toHaveCount(5)
  await expect(win.locator('.tina-sb-row')).toHaveCount(18)
  await win.locator('.tina-sb-row', { hasText: '管理工具' }).click()
  await win.locator('.tina-domain-main', { hasText: '验证码' }).click()
  await expect(win.locator('.mac-totp-row')).toHaveCount(3)
  await win.getByRole('button', { name: '导入备份' }).click()
  await expect(win.locator('.mac-totp-row')).toHaveCount(4)
  await expect(page.locator('.mac-hud')).toContainText('已导入示例验证码')

  // About page links to What's New and Support inline
  await win.locator('.tina-sb-row', { hasText: '关于' }).click()
  await win.locator('.tina-about-link-btn', { hasText: '新功能' }).click()
  await expect(win).toContainText('v3.24.1')

  // Close window with red traffic light
  await win.locator('.mac-traffic .t-close').click()
  await expect(win).toHaveCount(0)
})

test('control center toggles dark and light Sequoia theme and display brightness', async ({
  page,
}) => {
  await page.goto('./')
  const screen = page.locator('.mac-screen')
  await expect(screen).toHaveAttribute('data-theme', 'dark')

  await page.locator('.mac-menubar-right button[aria-label="控制中心"]').click()
  const cc = page.locator('.mac-cc')
  await expect(cc).toBeVisible()

  await cc.getByRole('button', { name: /深色模式/ }).click()
  await expect(screen).toHaveAttribute('data-theme', 'light')

  await cc.getByRole('button', { name: /浅色模式/ }).click()
  await expect(screen).toHaveAttribute('data-theme', 'dark')
})

test('playground hash routes open corresponding Tina demos directly', async ({ page }) => {
  await page.goto('playground/#island')
  await expect(page.locator('.mac-island-body')).toBeVisible()

  await page.goto('playground/#captions')
  await expect(page.locator('.mac-captions-float')).toBeVisible()
})
