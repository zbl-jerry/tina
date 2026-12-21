<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="docs/assets/readme/tina-banner.png" width="900" alt="Tina — macOS menu bar app">
</p>

<h1 align="center">Tina</h1>

<p align="center">
  One menu bar icon doing the job of a dozen paid Mac apps.<br>
  Install only what you use.
</p>

<p align="center">
  <a href="#build-from-source">Build</a> ·
  <a href="#everything-it-does">Features</a> ·
  <a href="#private-by-default">Privacy</a> ·
  <a href="docs/TROUBLESHOOTING.md">Troubleshooting</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

<p align="center">
  <a href="https://github.com/zbl-jerry/tina/actions/workflows/ci.yml"><img src="https://github.com/zbl-jerry/tina/actions/workflows/ci.yml/badge.svg?branch=dev&event=push" alt="CI status"></a>
  <a href="#what-you-need"><img src="https://img.shields.io/badge/macOS-14%2B%20Apple%20Silicon-black" alt="macOS 14 and newer, Apple Silicon"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License MIT"></a>
</p>

<p align="center">
  <img src="docs/assets/readme/panel-mixer.png" width="196" alt="Volume mixer with per app sliders">
  <img src="docs/assets/readme/panel-system.png" width="196" alt="System tab with temperatures, usage graphs and memory pressure">
  <img src="docs/assets/readme/panel-controls.png" width="196" alt="Window controls with the app switcher and Dock features">
  <img src="docs/assets/readme/panel-utilities.png" width="196" alt="Utilities with cleaner, Homebrew, media tools and clipboard">
</p>

Per app volume, a real system monitor, a better app switcher, window snapping, Dock previews, clipboard history, text snippets, a file shelf, an uninstaller. The utilities Mac users usually buy one by one, together behind a single menu bar icon, with no account, no telemetry and no subscription.

## Build from source

Prebuilt releases are on the [releases page](https://github.com/zbl-jerry/tina/releases). To build locally with the Xcode Command Line Tools:

```sh
git clone https://github.com/zbl-jerry/tina.git
cd tina
./build.sh --dev            # build the separate Developer variant
./build.sh --dev --install  # install it
open '/Applications/Tina (Developer).app'
```

A plain `./build.sh` builds the optimized variant. See the [contributing guide](CONTRIBUTING.md) for workflow and conventions, and the [development guide](docs/DEVELOPMENT.md) for the code map and tests.

## How Tina is built

Tina is developed primarily through **AI-assisted vibe-coding**: features, fixes and tests are often proposed and implemented by coding agents working alongside the maintainer. Coding agents are welcome to contribute issues, patches and pull requests.

Agent contributions follow the same bar as any other change: keep the scope focused, run the relevant build and tests, state what was actually verified, and leave a human review pass for permissions, privacy, destructive file operations and private APIs. Unreviewed agent output is not merged.

Start with the [agent guide](AGENTS.md) for code navigation, project skills, and verification commands.

## Install only what you use

Choose individual features or start with a preset. Uninstalled features stop loading and disappear from the interface; reinstalling restores their settings. Setup asks only for the permissions your choices need.

<p align="center">
  <img src="docs/assets/readme/features-hub.png" width="720" alt="The Features hub in Settings, installing and uninstalling whole features">
</p>

Reorder or hide panel sections, choose a compact layout, organize Settings by domain with a dedicated **Management Tools** workspace and up to 8 reorderable **pinned shortcuts**, and export settings to another Mac or [keep them in your dotfiles](docs/TROUBLESHOOTING.md#keeping-settings-in-your-dotfiles). The app supports more than a dozen languages.

## Everything it does

### Sound

- **Volume mixer.** Set volume per app, boost quiet audio past 100%, control background and system audio under Other / System audio, and pin or reorder favorites. No audio driver required.
- **Per app output.** Play music through speakers while a call uses your headset.
- **Audio device priority.** Automatically switch system output and input to your highest-priority connected audio device.
- **Output switcher.** Switch audio outputs with a shortcut and lower the volume when headphones disconnect.
- **Microphone tools.** Choose a preferred input, adjust its level on supported devices, and apply available microphone mute or input-volume controls with one shortcut. Siri and some apps may still hear you; Mic Mute is not a privacy lock. Its indicator shows that the feature is on, not that every app receives silence.
- **Typing sounds.** Play optional mechanical keyboard and mouse click sounds from bundled or imported sound packs, with per-channel volume, output device selection, app exclusions and automatic pauses during secure input or media playback.
- **Music app blocker.** Prevent unwanted Music launches after detected playback-button presses. Requires Accessibility.

### Know what your Mac is doing

- **Live captions.** Transcribe a selected app, the Mac's audio, a microphone or both audio sources on this Mac. Resize the floating bar, pause, record audio on request and export local sessions as SRT, Markdown or plain text. macOS 15 and later supports on-device translation and bilingual exports. See [live captions](docs/LIVE-CAPTIONS.md).
- **System monitor.** CPU, GPU, memory, temperatures, battery health, connected USB devices and power use, with history graphs and a view of energy-hungry apps.
- **Fan Control (beta).** Set manual fan speeds or temperature curves (clicking between points adds a control point) and monitor live RPM.
- **Menu bar organizer.** Install it from Settings → Features, then enable it in Settings → General → Menu Bar. Arrange status icons across visible, hidden and always-hidden sections with Ice-style visual layout bars, cross-section drag reordering, instant hover tooltips, persistent layouts across restarts and a customizable toggle icon (presets or any SF Symbol) that also separates visible and hidden icons without taking extra bar space. The toggle icon or an optional global shortcut expands the hidden section, or enable **Floating menu bar** to open hidden icons in a bar below the menu bar (requires Accessibility and Screen Recording, with native expansion as fallback). Available on macOS 14 through 26. See [menu bar organizer](docs/MENU-BAR-ORGANIZER.md).
- **Apple menu logo.** Replace the system Apple menu icon from Settings → General → Menu Bar with classic rainbow, chrome, glass presets, the frontmost app icon, a live battery indicator, or a custom color, emoji or image, with one-click restore to System.
- **Menu bar readouts.** Put your chosen readings, usage bars, battery time, fan speed, Wi-Fi status, connected devices or output volume directly in the menu bar; click combined readings to inspect details or click volume for quick output controls.
- **Usage statistics.** Opt-in, local-only daily screen time, per-app usage and aggregate keystroke and click counts, with 7/30/90-day retention and one-click clear. Never records key codes, typed text, window titles or file paths.
- **Network.** See live traffic, session totals and your local IP address, or run a speed test.
- **Alerts.** Get notified about sustained CPU load, high temperatures, memory pressure, low disk space or low battery.

### Windows and the Dock

- **App switcher.** Switch between apps and windows with live previews, search, display filters and saved **Window groups** that raise a named set of windows in order. A simpler mode works without screen capture.
- **Launchpad.** A full-screen app grid with folders, search, pages and drag reordering, opened from a shortcut, the Dynamic Island or an optional Dock icon.
- **Window layout.** Snap windows into layouts, move them between displays and restore earlier positions using shortcuts, screen edges or modifier-drag gestures. Custom tiles (opt-in) show when holding Option; drag a window into a tile and release to resize it, with separate editable zones for each connected display in Window Layout settings.
- **Window pinning.** Keep any window visible above other apps as a live, resizable mirror. Pinned windows follow their source, pause while hidden or covered, and hand control back to the real window on click. See [window pinning](docs/WINDOW-PINNING.md).
- **Tile windows.** Arrange every window on a display into a grid, rows or columns with one shortcut, and press again to cycle distinct layouts. Gaps, the menu bar and Dock reservations, and ignored apps are respected. See [multi-window tiling](docs/TILE-WINDOWS.md).
- **Dock Preview.** Hover over Dock icons to preview windows across desktops. Switch, close, move or snap them from the preview.
- **Dock clicks.** Click an active app's Dock icon to minimize, hide or cycle through its windows.
- **Maximize windows.** Use the green button to fill the screen without creating another Space.
- **Fixed Space order.** Keep Spaces in the order you set instead of rearranging them by recent use. Turning it off restores your previous setting.
- **Quit on close.** Quit selected apps when their last window closes.
- **Quit and close protection.** Prevent accidental ⌘Q or ⌘W with a hold, double press or extra modifier, per app.

<p align="center">
  <img src="docs/assets/readme/quit-protection-hold.png" width="300" alt="The hold-to-confirm prompt showing progress below the Command-Q quit shortcut hint">
</p>

<p align="center">
  <img src="docs/assets/readme/window-switcher.gif" width="540" alt="The window switcher showing live thumbnails of open windows">
</p>

### Keyboard and mouse

- **Text snippets.** Expand short triggers into text with clipboard, date and time variables, or insert snippets from a searchable menu.
- **Smooth scrolling.** Give your mouse wheel a fluid glide with adjustable speed and response. Per-app overrides and a held key let precision apps keep the raw wheel without changing the global setting. See [per-app scrolling](docs/PER-APP-SCROLL.md).
- **Pointer acceleration.** Disable mouse acceleration and restore your previous setting when turned off.
- **Linear scrolling.** Make every mouse wheel notch scroll the same number of lines, however fast the wheel spins.
- **Scroll speed and zoom.** Hold a modifier key to multiply mouse wheel scroll distance or zoom with the wheel without changing trackpad behavior.
- **Focus follows mouse.** Bring the window under the pointer forward after an adjustable pause.
- **Scroll direction.** Invert vertical and horizontal mouse scrolling independently of the trackpad.
- **Scroll sideways while holding a key.** Turn vertical wheel movement into horizontal scrolling while holding a chosen key.
- **Side buttons.** Use mouse Back and Forward buttons in Finder, browsers and compatible apps.
- **Mouse button shortcuts.** Assign keys to extra buttons and side wheels, or use button-drag gestures for Spaces and Mission Control.
- **Middle click.** Turn a three-finger trackpad press into a middle click.
- **Apps to leave alone.** Exclude chosen apps from mouse enhancements.
- **Extra click filter.** Ignore accidental rapid clicks from worn mouse buttons without delaying normal clicks.
- **Key debounce.** Filter repeated letters caused by a worn keyboard.
- **Input remapping.** Remap single keys or shortcuts to another key or shortcut with per-app exclusions, active during your session without altering system files.
- **Super key.** Use Caps Lock or a right-side modifier as a shortcut combination, with a separate tap action and app exclusions.
- **Layout Fix.** Tap the right Option key after typing in the wrong keyboard layout to retype the last word in another enabled layout.
- **Automatic input source.** Give each app an input source for its first activation after launch and for every return, with a global default, a never-switch list, a JSON rules file for dotfiles, and an optional floating switch indicator HUD (caret-anchored when Accessibility is granted, or anchored to the screen or pointer). Switching happens after the app becomes active, never while typing, and needs no permission. See [automatic input source](docs/AUTO-INPUT-SOURCE.md).
- **Keyboard shortcuts.** Manage feature shortcuts in one place, inspect any shortcuts that failed to register and retry them, and optionally take over supported macOS shortcuts while a feature is active.

### Clipboard, files and links

- **Clipboard history.** Search local text, image and file history, organize entries into custom PastePal-style collections (with colors and SF Symbols, preserved across history limits, retention cleanup and duplicate copies), pin favorites, add item descriptions, preview copied files, edit copied Finder images in the Screenshot Editor, drag entries into collections or other apps, filter by content type or pin the bottom bar open, queue a paste stack, and transform text case. See [clipboard history](docs/CLIPBOARD-HISTORY.md).
- **Auto clear clipboard.** Clear the system clipboard after a delay, sleep or lock, while keeping saved history.
- **Paste as plain text.** Paste without formatting while preserving the original clipboard content.
- **Shelf.** Park files, text and links near your cursor while dragging (or press Shift while dragging to open it beside the pointer), then drop or share them later.
- **New File in Finder.** Create documents from built-in or custom templates through the Finder context menu or toolbar button, with guided toolbar recovery in Settings. Enable the optional Finder extension in System Settings. See [Finder New File](docs/FINDER-NEW-FILE.md).
- **Finder shortcuts.** Move files with ⌘X and ⌘V, rename with F2, or paste copied images as PNG files.
- **Clean URL.** Remove tracking parameters from links, manually or automatically.
- **Disk image installer.** Install an app from a mounted disk image and eject it, with optional download cleanup. Place an empty `.tina-no-install` file in a build folder to skip prompts for images in that folder and its subfolders. Removing the file restores prompts. Hidden mounts and images in system temporary folders are always skipped. Other visible mounts can prompt, including scripted mounts in unmarked folders. For an untagged image outside Downloads, moving it to Trash requires selecting that option for the current install.

### Everyday tools

- **Dynamic Island.** Keep music, notifications, calendars (with one-click Zoom, Teams and Google Meet join), timers, downloads, accessory batteries, Screen Watch and everyday controls around the camera cutout, or a simulated one on other Macs. Customize sections, resting glass style, sideways swipe page switching, an optional companion mascot and shortcuts, with optional lyrics, a live equalizer, camera preview and file tools.
- **AI agents.** Follow Claude, Codex, OpenCode, GitHub Copilot and Cursor in the Dynamic Island: plan limits and when they reset where available, tokens, API value, models, projects and live work, with a notice when a long task finishes. Codex's banked resets can be used from there too, and each extra Codex account (`CODEX_HOME`) can have a limits card of its own. Copilot uses local CLI/app session logs; its token totals update when shutdown metrics arrive, and aggregate API-value estimates use base rates. Cursor follows local agent transcripts under `~/.cursor/projects/*/agent-transcripts/` for live work and finish notices. Replies that include token counts, a message ID and a timestamp also contribute to usage history. Cursor plan credits are not read from the network.
- **Command Bar.** Search apps, windows, files (and drag results straight into Finder or other apps), clipboard history, snippets and app menu commands from one field. Calculate, convert units, open an emoji grid with its own shortcut, or run saved scripts.
- **Quick panel.** Open a floating palette of favorite tools with ⌃⌘V.
- **Quick toggles.** Switch appearance, hide desktop icons, toggle Dock auto-hide and locking, menu bar auto-hide and Stage Manager, eject disks, empty the Trash, lock the screen, and restart the Dock, the Finder, the menu bar or the input method in use when one of them gets stuck. See [system component restarts](docs/COMPONENT-RESTARTS.md).
- **Automation rules.** Automatically turn supported Tina features on or off on a weekly schedule, when power or external displays connect or disconnect, or when an app launches.
- **Quit apps.** See every open app in one list and quit them one by one, all at once or all but the one in front.
- **Radial menu.** Open a customizable wheel of apps, files, shortcuts and tools around the pointer, with profiles and submenus.
- **Scratchpad.** Keep autosaved notes in tabs, with Markdown preview and export, in a floating window or Dynamic Island.
- **Cleaning Mode.** Lock keyboard input while cleaning, with a black screen or a small visible indicator.
- **Verification codes.** Generate standard TOTP codes from the menu bar without an account or a sync service. Codes stay masked until hovered, secrets live only in this Mac's Keychain, per-account global shortcuts paste codes directly via concealed paste, and accounts can be added from an otpauth setup link, a Base32 key, a QR code on screen or a local QR image file offline. See [verification codes](docs/TOTP-AUTHENTICATOR.md).

### Capture and create

- **Screen capture.** Switch between screenshots, recording, text recognition, QR scanning and color picking in one selector with a pixel magnifier.
- **Screenshot.** Capture an area, window, screen or scrolling page. Annotate, crop, redact, add backgrounds and watermarks, pin captures or send them through the Share menu.
- **Screen recording.** Record screen and audio, or record Mac audio, microphone input or both without recording the screen. Optionally show a draggable camera bubble and live key overlay, trim, cut, add automatic zooms, blur private details and export video or GIFs. See [camera overlay](docs/CAMERA-OVERLAY.md) and [key overlay](docs/KEYSTROKE-OVERLAY.md).
- **Camera preview.** Check your camera in a floating mirror or Dynamic Island before a call.
- **Copy text from screen.** Recognize text offline from any screen area. A separate shortcut copies the contents of a QR code. If the code contains a web link, you can open it from the confirmation.
- **Color picker.** Copy a screen color as HEX, RGB, HSL or SwiftUI code.
- **Media tools.** Compress and edit videos, batch-convert images, add watermarks, make GIFs and extract text, all locally.

### App management

- **App updates.** Check store apps, package-managed apps and supported developer feeds in one list. Install managed updates together or open an app's own updater.
- **Cleaner.** Remove caches, logs and app leftovers manually or on a schedule, review older Xcode archives, inspect **Developer Storage** by project and Git worktree (trashing selected build files or exporting a report, also reachable from AI Agents project cards), inspect a read-only System Data breakdown, and review cleanup run history.
- **Messaging downloads.** Review, organize or move messaging downloads to the Trash using retention rules.
- **Uninstaller.** Remove apps, inspect their disk space and last-opened date, and review related caches, preferences and helpers before moving them to the Trash.
- **App repair.** Diagnose why an installed app will not open and offer to clear its quarantine attribute only after its code signature and Gatekeeper security checks pass.
- **Homebrew manager.** Search, install and remove formulae and casks without opening a terminal.
- **Kill process (beta).** Inspect running processes by CPU, memory, name or PID, view grouped helper processes, and quit, force-quit or restart them with system-process safeguards.
- **Port manager.** Find processes listening on TCP and local UDP network ports and stop them with Kill Process when installed.
- **Launch items.** Inspect user and system launch agents and daemons, and start, stop, enable or disable your own user agents for the current session or future logins while keeping system items read-only.
- **macOS settings snapshot.** Capture, compare, apply and undo curated Dock, Finder, keyboard and screenshot preferences.
- **Hosts profiles.** Manage named hosts configurations in a SwitchHosts-style sidebar and code editor with line numbers, syntax highlighting, validation and a read-only live `/etc/hosts` view. Toggle switches apply changes immediately; after one administrator approval granting a per-user ACL on `/etc/hosts`, later switches and saves apply without repeated password prompts, backing up the current file before every write. See [hosts profiles](docs/HOSTS-PROFILES.md).

### Energy and display

- **Keep awake.** Keep your Mac working on a timer, with the lid closed, or while selected apps, power or external displays are present.
- **Displays.** Control individual displays and brightness, with hardware control where supported, half or quarter steps for the brightness keys, optional extra dimming below a monitor's minimum, software dimming as a fallback, and the volume and mute of a monitor's built-in speakers. [Display presets](docs/DISPLAY-PRESETS.md) save each display's resolution, brightness, speaker volume and the main display, then restore the arrangement from the panel, a global shortcut, or when a chosen display connects or disconnects. Give compatible external monitors a custom name in Energy settings to tell their brightness sliders apart.
- **Extra brightness.** Use a MacBook Pro XDR display's HDR headroom to go beyond its normal maximum brightness.
- **Night warmth.** Warm every display after sunset and return to daytime colours in the morning, with an optional bedtime temperature, presets, pause until sunrise and Warmer or Cooler nudges. Uses gamma tables only, asks for no permission, and restores the original colours when turned off. See [night warmth](docs/NIGHT-WARMTH.md).
- **Wallpaper.** Browse local wallpaper collections and apply wallpapers across all Spaces.
- **Bluetooth on sleep.** Disconnect Bluetooth during sleep and restore it on wake only if Tina turned it off.
- **Charge limit (beta).** Hold a plugged-in MacBook at a chosen charge level, resuming a few points lower so it does not toggle, and charge to full once when needed. Supports Apple Silicon MacBooks whose charging is managed by firmware as well as legacy SMC charging keys, using Tina's existing privileged helper and restoring normal charging when switched off or when Tina quits. See [charge limit](docs/CHARGE-LIMIT.md).

## Private by default

Tina is local-first, with no account, analytics or tracking. See the [privacy notes](docs/PRIVACY.md#network-connections) for the features that connect to the network and what each sends.

Tina does not operate a hosted screenshot/recording sharing or feedback backend. The local capture, editing and export tools all work; the expiring-link upload buttons will report that the service is unavailable.

Permissions get the same treatment. Every one is optional, the app explains each in plain words, shows which features actually use it, and even tells you when a permission you granted is no longer needed by anything, with a shortcut to revoke it.

<p align="center">
  <img src="docs/assets/readme/permissions.png" width="720" alt="The Permissions page showing what each permission does, which features use it, and an unused permission warning">
</p>

See the [permissions guide](docs/PERMISSIONS.md) for which features need access and what remains available without it.

## What you need

- A Mac with Apple Silicon
- macOS 14 Sonoma or newer
- Xcode Command Line Tools to build

## Uninstall

To remove Tina completely, including its settings and permissions:

```sh
./Tools/uninstall.sh
```

## Development

`main` mirrors the upstream project and is used only to sync upstream changes. All development happens on `dev`, which is the repository's default branch.

## When something misbehaves

See [troubleshooting](docs/TROUBLESHOOTING.md) for launch problems, permissions and missing previews, or [support](SUPPORT.md) for help.

## Documentation

### Feature guides

- [Automatic input source](docs/AUTO-INPUT-SOURCE.md), per-app input source rules, floating switch indicator HUD and dotfiles format
- [Camera overlay](docs/CAMERA-OVERLAY.md), the presenter bubble and how it is baked into a recording
- [Charge limit](docs/CHARGE-LIMIT.md), the battery research, product design and SMC implementation
- [Clipboard history](docs/CLIPBOARD-HISTORY.md), PastePal-style collections, bottom bar shortcuts, descriptions and privacy boundaries
- [Display presets](docs/DISPLAY-PRESETS.md), saved display arrangements, automatic rules and shortcuts
- [Finder New File](docs/FINDER-NEW-FILE.md), templates, the Finder Sync extension and toolbar recovery
- [Hosts profiles](docs/HOSTS-PROFILES.md), SwitchHosts-style profiles, code editor, one-time ACL and backups
- [Key overlay](docs/KEYSTROKE-OVERLAY.md), the recorder's optional key caps, permission and privacy boundaries
- [Live captions](docs/LIVE-CAPTIONS.md), on-device speech recognition, translation, sessions and meeting-notes export
- [Menu bar organizer](docs/MENU-BAR-ORGANIZER.md), three-section hiding, Ice-style visual layout bars, floating bar and recovery
- [Multi-window tiling](docs/TILE-WINDOWS.md), the Rectangle research, layout cycle and verification
- [Night warmth](docs/NIGHT-WARMTH.md), the colour temperature schedule and how it is applied
- [Per-app scrolling](docs/PER-APP-SCROLL.md), smooth scrolling overrides, hold keys and precedence
- [System component restarts](docs/COMPONENT-RESTARTS.md), the FixTim research and the Dock, Finder, menu bar and input method restarts
- [Verification codes](docs/TOTP-AUTHENTICATOR.md), Keychain-backed TOTP codes, offline QR image import and global paste shortcuts
- [Window pinning](docs/WINDOW-PINNING.md), the Topit research, live mirror design and its limits

### Reference & project docs

- [Privacy](docs/PRIVACY.md), what does and does not leave your Mac
- [Permissions](docs/PERMISSIONS.md), every macOS permission in plain words
- [Troubleshooting](docs/TROUBLESHOOTING.md), the common fixes
- [Contributing](CONTRIBUTING.md), workflow, PR scope and review standards
- [Development](docs/DEVELOPMENT.md), code map, build flags, tests and feature contracts
- [Agent guide](docs/AGENT-GUIDE.md), [Agent diagnostics](docs/AGENT-DIAGNOSTICS.md) and [AI contributions](docs/AI-CONTRIBUTIONS.md), native verification, log/watchdog triage, screenshots and releases
- [Support](SUPPORT.md), where to get help
- [Security](SECURITY.md), how to report a vulnerability

## License

Tina’s original source code is [MIT-licensed](LICENSE). Imported files marked `GPL-3.0-or-later` retain their [upstream license](LICENSES/GPL-3.0-or-later.txt).
