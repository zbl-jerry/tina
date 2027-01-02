# Changelog

All notable changes to Tina are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

The build copies this file into the app bundle. The post-update "What's New"
window reads the entries between the version a person updated from and the
version they are running, so every release needs a dated `## [version]` section
here before the version in `Resources/Info.plist` is bumped.

## [Unreleased]

## [3.26.13] - 2027-01-02

### Fixed
- The Finder trust-and-open action now shows a checking progress card immediately while it mounts and assesses the selected disk image or app, instead of appearing unresponsive until the confirmation dialog appears.

### Changed
- App updates now record download, verification and auto-quit milestones in Tina's log so a slow or interrupted update can be traced.

## [3.26.12] - 2027-01-02

### Fixed
- The Finder trust-and-open action no longer moves the selected disk image to Trash, refuses to install while the app is already running instead of silently leaving the old version open, and shows a confirmation before launching a newly installed app.

## [3.26.11] - 2027-01-02

### Added
- Disk Image Installer now adds Remove Quarantine and Open with Tina… to Finder's menu for a single disk image or app bundle, shows the code-signature assessment before asking for confirmation, and installs or replaces the app inside an image before opening it with the download quarantine removed.

## [3.26.10] - 2027-01-02

### Changed
- AI Agents can now estimate costs for Claude Opus 5.6, Claude Sonnet 5.6, GPT-6.2 Cyber and GPT-6.3 Astra Law using the updated built-in price list.

## [3.26.9] - 2027-01-02

### Added
- LocalSend now confirms incoming file and text requests in the Dynamic Island, with the same file selection, save folder, details, trust option and Accept / Reject / Accept and Copy actions as the floating prompt; when the island is unavailable or dismissed, the floating prompt takes over.

## [3.26.8] - 2027-01-02

### Changed
- The default shortcut for opening clipboard history is now Command-Shift-V (⇧⌘V) instead of Control-Option-Command-V; a customized shortcut stays unchanged.

### Fixed
- In the clipboard history cards shelf, typing now opens the search field immediately even while an input method is still composing, instead of appearing to do nothing until a candidate is committed.

## [3.26.7] - 2027-01-01

### Fixed
- When there are no matches, the Settings sidebar now offers Clear Search and the Kill Process panel offers Clear Filter.
- macOS Settings Snapshot now shows only a Close button and explains when the saved settings already match this Mac.
- After sampling, the CPU load, GPU usage and memory usage views now show when no process data is available in the System panel and metric details.

## [3.26.6] - 2027-01-01

### Changed
- Destructive confirmation dialogs across Launchpad, Command Bar, Dynamic Island, Recent Captures and Live Captions no longer bind Return to the destructive action, and irreversible bulk or remote deletions now ask for confirmation first.
- Verification Code backup export now warns that the JSON file contains unencrypted secrets before saving and offers Show in Finder after export.
- macOS Settings Snapshot now displays localized setting names and previews changed values and Dock/Finder restarts before applying; Hosts Profiles now asks how to handle unsaved drafts before toggling a profile switch.
- Screenshot redaction review now explains why export is paused, uses labeled controls and supports arrow keys for nudging covers; Dynamic Island AI Agents no longer exposes raw Claude email addresses in the header.
- Improved keyboard navigation, VoiceOver labels, Reduce Motion support, font legibility and empty states across Settings, the menu bar panel, Dynamic Island, Switcher, Launchpad and HUDs.

### Fixed
- Fixed wrong or mismatched labels across Menu Bar Organizer, Typing Sounds, Usage Statistics, Radial Menu, Window Layout, Clipboard, Homebrew, Developer Storage, Night Warmth and Quick Toggles.
- Fixed panel utility reset omitting Verification Codes, Typing Sounds showing an accessibility warning while disabled, System CPU/memory breakdowns getting stuck on Measuring, duplicate macOS shortcut conflict messages, silent export/discovery actions and accidental single-click display power-off.
- Fixed Window Pinning settings layout, checkbox switches inside Settings cards, Window Layout settings buttons snapping the Settings window itself, nested Scratchpad tab close buttons and partial-permission guides dismissing too early.

## [3.26.5] - 2027-01-01

### Added
- LocalSend now falls back to scanning your local /24 subnet when multicast discovery is blocked or finds no devices, and supports adding peers with short #123 codes while showing your Mac's own #code.
- LocalSend now keeps up to 50 recent transfer records across sleep and restarts (metadata only; text content is never saved to disk), and sends richer notifications with file counts, sizes, missed-request alerts and Show in Finder / Copy actions.
- LocalSend now preserves file modification times, uploads up to three files concurrently, skips .DS_Store and AppleDouble files inside folders, and allows up to 10,000 files per transfer.

### Changed
- Sending no longer computes SHA-256 checksums before every transfer by default; an opt-in switch is available under Advanced settings, while receiving continues to verify checksums when provided.
- Improved the LocalSend panel, receive prompt and settings: one-click send on device rows, preselection of the last or only online device, 5-minute acceptance timeout, partial-file retry, keyboard shortcuts (Return/Esc) and selective file acceptance in the receive prompt, a 3-step first-enable guide, grouped settings, and a menu-bar drag hint.
- Empty searches now show a live diagnostic checklist (local network permission, current IP, VPN and multicast status) with inline manual adding; non-default ports, reachability hints and actionable error messages are surfaced clearly.

### Fixed
- A single failed file in a multi-file receive batch no longer aborts the remaining files, and already received files stay accessible in Finder.
- Trusted devices now stay visible while offline with their last-seen time, and explicit transport tracking ensures HTTPS trust never authorizes unencrypted HTTP requests.
- Peers that omit client-certificate authentication now report that clearly instead of showing a fingerprint mismatch error.

## [3.26.4] - 2027-01-01

### Added
- LocalSend settings now show recent transfers. Filter by direction, reveal files in Finder or copy short messages. History stays in memory only.
- Click Send files or Send text next to a nearby device to prefill a draft with matching text, images, files or folders from the clipboard. You can edit or remove items before sending.

### Changed
- The LocalSend file picker and drop area now make it clear that you can send entire folders.

### Fixed
- When you select both files and folders, LocalSend no longer shows the size of just the individual files as the total.

## [3.26.3] - 2026-12-31

### Added
- In LocalSend, turn on Trust and auto-save for a device to save its files and accept its text automatically over HTTP or HTTPS. For HTTP, a change of IP address requires confirmation again.

### Changed
- LocalSend now sends and retries without an extra confirmation for HTTP. You can still see which devices use an unencrypted connection in the device list.

### Fixed
- Fixed a LocalSend issue that could cause a phone or another Mac to report that Tina declined a transfer before you had a chance to accept it.

## [3.26.2] - 2026-12-31

### Added
- In LocalSend, click the question mark next to Encrypt incoming transfers to learn why some HTTP devices may have trouble finding your Mac.

### Changed
- LocalSend settings now put file and text actions on the same row as each nearby device. Switches let you control encryption and automatic acceptance. Your existing settings are preserved.
- LocalSend now names the recipient in each unencrypted send confirmation. You can set or change your receive PIN in a separate window.

### Fixed
- When you add a LocalSend device manually, connection errors now appear only in that window. Editing the address or port clears the message.

## [3.26.1] - 2026-12-31

### Changed
- Opening LocalSend settings now searches for nearby devices. Search again, see why discovery failed, or send files and text directly from the device list.
- LocalSend records discovery counts and failure reasons in the local log without recording peer names, addresses or message content.

### Fixed
- LocalSend now finds HTTP and HTTPS devices together regardless of the receive setting. Each device shows its encryption status, and every unencrypted send or retry requires confirmation.

## [3.26.0] - 2026-12-31

### Added
- LocalSend: transfer files, folders and text directly with nearby LocalSend devices over your local network using mutual-TLS HTTPS by default, with optional HTTP for trusted LANs, receive confirmation, PIN protection, trusted-device auto-accept and manual device probing.
- Quick send entries and transfer progress for LocalSend: drag files onto the Tina menu bar icon or send from Finder, the Shelf, screenshots and the Command Bar, and follow active transfer progress in the Dynamic Island.

## [3.25.2] - 2026-12-27

### Changed
- Verification code shortcut failures now appear on the Shortcuts settings page with the account name and a retry button, and the local log records registration, suspension, wake and paste outcomes so a shortcut that stops responding can be diagnosed.

### Fixed
- Verification code paste shortcuts rebuild their global registrations after sleep, screen unlock and session changes, and whenever the verification code settings page opens, so a shortcut that stopped responding can recover without restarting Tina.

## [3.25.1] - 2026-12-26

### Changed
- Main-thread diagnostics only attribute a hitch to a completed operation that lasted at least 40 ms and a quarter of the stall, reporting `unknown` instead of a misleading short operation name.
- Update checks time out after 15 seconds instead of waiting up to a minute, so a slow network shows a failure you can retry.

### Fixed
- Usage Stats saves its aggregates on a background queue, so a slow disk or memory-pressure episode no longer blocks the main thread for several seconds.
- System Monitor retries a failed disk metadata lookup after 30 seconds instead of reusing a blank disk identity for up to an hour, and keeps the mount-table BSD name and whole-disk I/O counters while metadata is missing.

## [3.25.0] - 2026-12-22

### Added
- Pinned items in the Settings sidebar can be reordered with drag and drop or with Move Up and Move Down in the context menu.

### Changed
- Tina no longer spends launch time prewarming the app switcher panel, so startup stays responsive while the first ⌘Tab remains instant.
- Opening Settings skips redundant synchronous layout passes, and image caches for Launchpad, wallpaper thumbnails, and recent captures are bounded and released under memory pressure.
- Main-thread diagnostics attribute completed run-loop work and periodic timers to the active operation instead of unknown, and slow System Monitor samples report a per-stage timing breakdown.

### Fixed
- Opening Settings from menu panel tools, Snippet Library, Clipboard History, Radial Menu, Command Bar, the Uninstaller, and About links clears an active sidebar search and expands collapsed sections.
- Menu Bar Organizer retries a rejected status item drag with a longer hold and logs the failing geometry when placement still cannot be confirmed.

## [3.24.1] - 2026-12-21

### Changed
- On macOS 27.3, Permissions shows when Accessibility or Full Disk Access applies only to selected apps or folders, and Cleaner, the Uninstaller and the permissions guide respect the limited grant.
- Finder cut and paste leaves the original shortcut to Finder when Accessibility cannot read the focused control, such as with a scoped Accessibility grant.
- Main-thread diagnostics attribute nested operations and periodic timers to the active operation instead of unknown.

### Fixed
- Window Layout reports when an app denies Accessibility access instead of moving another window.
- Screen Recorder no longer stops recordings or blocks video and image imports when macOS reports zero important-use free space for a disk that still has space.
- Volume Mixer keeps a pending volume change when Finder first starts playing audio.
- Window Pinning stops scanning windows while no windows are pinned and its picker is closed.
- Menu Bar Organizer waits for dividers to settle before restoring saved layouts, retries brief invalid divider readings, and unfolds only after the same rejected geometry persists across consecutive checks.

## [3.24.0] - 2026-12-21

### Added
- Settings now includes a Management Tools workspace that groups installed editors, lists, and system managers in one place, hidden automatically when none are installed.
- Pin up to 8 frequent tools, domain pages, or feature sections directly to the Settings sidebar from the toolbar or context menu. Pinned items travel in settings backups and skip uninstalled tools on restore.
- Monitor settings now offers quick section jump pills below the pinned live menu bar preview, and installing a feature in the Features hub offers an inline Open Settings action.

### Changed
- The Settings sidebar now organizes preferences by domain (Energy & Display, Sound, Mouse & Trackpad, Keyboard & Input, Windows & Dock, Clipboard & Files, Screen Capture, and Quick Tools) with shared live status overview legends, reducing full-install sidebar rows from 88 to 17 while keeping search, deep links, and back/forward history intact.
- Sidebar section collapse state now persists across launches locally without entering settings backups, and What's New and Support are reachable directly from About as well as search.

## [3.23.3] - 2026-12-21

### Fixed
- Scratchpad restores each note’s selection and scroll position when you switch between long and short notes in Dynamic Island.

## [3.23.2] - 2026-12-20

### Fixed
- Menu Bar Organizer keeps hiding working when another app's icon sits between its invisible spacer and toggle, restores saved layouts after startup settles, and places newly created spacers beside the toggle.

## [3.23.1] - 2026-12-20

### Fixed
- Menu Bar Organizer keeps its toggle icon visible and clickable while the hidden section is collapsed, so hidden icons can be expanded again.

## [3.23.0] - 2026-12-20

### Added
- Charge Limit now supports Apple Silicon MacBooks whose charging is managed by firmware, including models where the older charging keys are unavailable. Thanks to @fang2401.

### Changed
- Charge Limit falls back to the legacy charging keys on macOS 27 when the firmware keys are gated.
- Charge Limit shows its firmware notice in every supported language.

### Fixed
- Charge Limit releases a firmware-managed limit after a reboot or an update that changes the key layout.

## [3.22.0] - 2026-12-20

### Added
- Cleaner now shows disk usage by project and Git worktree. Choose which build files to move to the Trash, or copy or export the report without removing anything.
- AI Agents can open Developer Storage from a project card when Tina knows the exact working folder.

### Changed
- Menu Bar Organizer now uses its toggle to separate visible and hidden icons, freeing up the space taken by the divider.

### Fixed
- In Monitor settings, you can now drag a metric by its name or the surrounding space to reorder it.

## [3.21.5] - 2026-12-20

### Changed
- App Switcher limits memory used by window previews and checks for changes less often while idle. Thanks to @fang2401.
- Charge Limit and Fan Control check service status in the background to keep Tina responsive. Thanks to @fang2401.

### Fixed
- Quick Toggles applies Dock auto-hide without restarting the Dock. Thanks to @fang2401.
- Super key retries unconfirmed changes on each keyboard so it can restore the original mappings when turned off.
- Cleaning Mode keeps the keyboard locked even when Tina is busy. Press Escape five times to unlock it.
- If the Shelf cannot tell whether a file was saved again or replaced by another file, it asks before opening the replacement and checks it again after you confirm.
- Screenshot cleanup now recognizes private copies from older versions of Tina and leaves unidentified files alone.

## [3.21.4] - 2026-12-18

### Changed
- Window screenshot filenames now start with the app name unless the template already starts with %app. Thanks to @fang2401.

### Fixed
- App Switcher finds windows opened late in a long session on another desktop. Thanks to @JustinFB.
- After wake, dimmed displays stay dim and Tina rechecks monitor brightness even when speaker controls are off. Thanks to @maheshsaiganesh.
- Shelf files still open after an editor replaces them on save. Tina checks where the original went before accepting the replacement.
- Command Bar picks up recent clipboard changes. Recent Captures refreshes its copy state each time you open it, and screenshots can still copy as images when the file cache is unavailable.
- Cleaner runs on schedule with its page open and leaves results for review if you join a scan in progress.
- Mouse side buttons search large menus without blocking input and check the focused window again before navigating.
- Volume Mixer preserves per-app boosts edited in an older version. Auto Quit handles apps that return no window list.
- Agent Usage recognizes the default Claude profile when its settings file is a symbolic link.

## [3.21.3] - 2026-12-16

### Changed
- Scratchpad reuses the preview of a long note until its text changes.

### Fixed
- Dynamic Island uses shorter capture names in tight spaces and keeps long microphone and recording labels readable.
- Clipboard History, Command Bar and Text Snippets cancel delayed pastes if the destination changes. A late snippet no longer erases its trigger.
- Finder skips late file moves and cancels delayed image pastes when the clipboard or destination changes. The Shelf menu keeps pointing to the original file.
- Recent Captures shows elapsed time in the app language. Copied screenshots stay in a private cache that removes only files Tina can identify.
- Tina waits for a stopped video to finish saving before quitting or importing settings. You can quit again after 20 seconds if saving stalls.
- Super key restores only its own mappings on each keyboard. A delayed App Switcher shortcut no longer closes windows in two apps.
- App Updates keeps excluded apps in local package matching to avoid offering an update for the wrong app. Cleaner resumes scheduled scans after you turn it back on.
- The Features list keeps its scroll position when notices change in quick succession.

## [3.21.2] - 2026-12-15

### Fixed
- Clipboard History cards shelf now stays responsive while typing to search and pastes immediately on Return or double-click, eliminating eager off-screen card rebuilds, per-keystroke spring animations, synchronous index folding, and blocking slide-out paste delays.

## [3.21.1] - 2026-12-15

### Fixed
- Auto Input Source no longer stops switching for all apps when a background app holds macOS Secure Event Input. Only system password prompts suppress switching, Settings shows the Secure Input status banner, and switch events are logged for diagnostics.
- Verification Codes displays stored and imported accounts with their issuer prefix again when an issuer is present, without duplicating an existing prefix.

## [3.21.0] - 2026-12-15

### Added
- Click the countdown to cancel a screenshot or recording before it starts.
- Copy a screenshot directly from Recent Captures. Tina checks that the image and clipboard have not changed before copying.
- Choose which apps show Dock window previews with an inclusion or exclusion list.
- Turn off the confirmation after copying text from the screen while keeping feedback for QR codes and empty results.
- Scratchpad remembers the selection and scroll position of each note in Dynamic Island until you quit Tina.

### Changed
- App Switcher checks fewer background windows and menu bar metrics skip redundant updates.
- Recording prompts explain audio sources and sharing. The video editor explains how export quality affects resolution and frame rate.

### Fixed
- The recorder retries the last frame when the encoder is busy, so a still scene stays visible to the end.
- Scheduled Cleaner scans resume after you close the results window. The Shelf tracks original files across moves and restarts.
- Command Bar restores the keyboard layout on close and waits for a fresh key press before confirming actions.
- The mixer keeps mute and volume changes when switching outputs. Dynamic Island returns after a menu bar drag and shows boosted volume correctly.
- App Updates skips ambiguous packages and shows the last check in the selected language. Usage limits refresh when account access changes.

## [3.20.1] - 2026-12-14

### Added
- Export Verification Codes to an unencrypted backup file and import them again. Import also reads a plaintext list of otpauth links, skips accounts that already exist, and drops a conflicting paste shortcut without losing the account.

### Changed
- Verification Codes stores secrets in an owner-only file inside Tina's application support folder instead of one Keychain item per account, so upgrades and restarts no longer ask for the login Keychain password. Accounts saved by earlier versions move over the first time they are read.

## [3.20.0] - 2026-12-14

### Added
- Paste a Clipboard History item as plain text without losing the previous clipboard contents.
- Choose Dutch, Czech or Catalan in Settings. Some Tina-specific controls still use English.

### Changed
- The Fast video export preset saves 60 fps recordings at 30 fps. Recordings that end on a still screen keep their full duration.
- Volume mixer offers more boost above 100%. Saved levels keep their loudness even if the slider moves down.
- Cleaner leaves device support files unchecked and skips automatic removal of DerivedData while Xcode is open.

### Fixed
- Cut and paste follow the keyboard layout. Super Key respects existing mappings and reconnecting keyboards.
- Double-clicking a Shelf file opens the original item. Clipboard History appears above floating windows.
- Brightness remembers a reconnected monitor with a unique serial number during the same session.
- App Updates recognizes more Homebrew names and checks the installed build before offering an update.
- Dock previews stay open while you use a context menu. Mouse navigation buttons work in Open and Save dialogs.

## [3.19.0] - 2026-12-13

### Summary
Turn screenshots into a workspace: select precisely, replay and recapture history, pin and annotate content, draw on a whiteboard, and run output presets. Live captions can now hear both sides of a meeting and export a bilingual transcript.

### Added
- Screenshot adds an optional precision mode that keeps the selection open after dragging, so edges and position can be adjusted by pixel, the refreshed image reviewed, and the capture confirmed before any output runs.
- Capture a display, a region, the front window or an accessible control. Enter a region position and size relative to the display in pixels or points, and review refreshed content before reusing a mask.
- Replay recent screenshots, step through earlier regions and recapture the same area. Opening an older capture does not run its automatic outputs again.
- Pin images, text, rich text or files straight from the clipboard, history, Shelf or a drag. Edit and organize pins, draw on a blank or transparent whiteboard, and use local inputs without Screen Recording access.
- Finish a screenshot by saving, copying, printing, pinning or handing the image to another app. Each destination reports its own result, failed destinations can be retried alone, and unsaved edits survive when a pin cannot be displayed.
- Combine a capture source, delay, annotation confirmation and several outputs into a preset, then run it from a shortcut, a hot corner, the command bar or an authorized local command.
- Recognize text, QR codes and barcodes locally from a screenshot, a pin or an image file. Recognized links wait for confirmation before they open.
- Live captions can listen to system or app audio, a microphone, or both, so a headset user's replies can appear in the transcript. A resizable floating panel controls listening, translation and optional local recording.
- Hide captions while sharing your screen, pause capture, review speaker labels and export a time-aligned bilingual transcript as SRT, Markdown or plain text.

### Changed
- Screenshot history, grouped sessions and output actions share the new workspace settings. External access, local commands and pin restoration stay off until you enable them.
- Drag-to-capture remains the screenshot default; existing shortcuts, default actions and capture tools keep working without the new precision or workspace features.

### Fixed
- External screenshot presets keep their authorization when a dated save subfolder such as %year/%month moves to the next day or month. Changing the save folder or subfolder pattern still requires confirming access again.
- A clipboard-based screenshot preset uses the item it read even if the clipboard changes while the output editor is open.
- Screenshot preset shortcuts use the same system-shortcut conflict check as other shortcuts, including the plist fallback and the function-key requirement.
- Screenshot copy and OCR destinations report success from Tina's own write, so copying something else during a slow save or recognition no longer marks the destination failed or drops recognized text.
- The screenshot element-capture exclusion list travels in settings backups again.
- Clearing screenshot history reports success once the index is committed, attempts every file cleanup and no longer reports a committed removal as failed.
- In the screenshot loupe, S toggles scrolling capture instead of nudging the pointer. S, A, D and W nudge only while a selection is being adjusted.

### Migration
- Screenshot presets that had external access before this update must confirm access once more, because the stored authorization now records the configured folder and subfolder pattern rather than a dated path. The external toggle stays off until it is turned on again.

## [3.18.1] - 2026-12-13

### Changed
- Volume mixer uses less CPU while an app with an adjusted volume plays. Thanks to @yunusornek.
- Screen Recorder exports video faster when the encoder supports faster settings.

### Fixed
- Tina no longer freezes when a background task saves a preference while the main thread is busy, including when quitting with Super Key enabled. Thanks to @the1pratik.
- On macOS 14 and 15, Quit on Close quits apps again when their last window closes, including apps that keep a hidden window after it closes. Thanks to @marcfusch, @wangsub0424-del, @yahav2305, @Renginiuveidrodis and @Xander-AJ.
- With the Power automation on, a Keep Awake session set to stay on until you turn it off now ends when you unplug the Mac, including after the app restarts. Thanks to @yunusornek, @sjcorp, @Xander-AJ and @Nikhil-Nagendra.
- Clicking an app in the Dock no longer moves all of its windows to the top of the App Switcher list, only the one that takes focus. Thanks to @iva-zhu and @Roconx.
- New File now shows up in Finder on network shares and external disks, including ones connected after the app starts. Thanks to @nimakarimi97 and @tgo-dl.
- Cleaner opens a group with thousands of files right away instead of freezing the app. A group shows its 100 largest files first, with a row to show more, and its checkbox shows a dash when only part of the group is selected. Thanks to @SlimeNull.
- When macOS refuses to turn a display back on, Tina keeps trying on the next wake or lid opening and no longer turns that display off again. Thanks to @araba-u and @Revita1ize.
- With the Dynamic Island volume indicator on, volume keys pressed while the sound is muted continue from the level it had, as macOS does, instead of starting from zero. Thanks to @chanmuzi and @mirctn.
- The icons in the Finder New File menu are white in Dark Mode instead of black and hard to see. Thanks to @hexwarrior6 and @mrallanklein.
- App Switcher lists the Premiere Pro project window, and Window Layout shortcuts and the green button work on it. Thanks to @Flittis and @raulpop8.
- Dock Preview, App Switcher and Command Bar also skip the Feishu and Lark watermark overlay when the app's windows are on another desktop or in full screen. Thanks to @guoyida.
- Screen Recorder saves 30 fps recordings at 30 fps and preserves 60 fps recordings even after long stretches with no motion.

## [3.18.0] - 2026-12-12

### Added
- Swipe sideways with two fingers across the top of the open Dynamic Island to change pages. The same gesture works on the page itself outside the music player, where swipes still change tracks. Thanks to @itsonlyjames and @ilim-cell.
- With Click to open, turn on Close when the pointer leaves to close Dynamic Island after your chosen delay. Thanks to @daifuku700 and @suhrudsh.
- Give the closed Dynamic Island a glass background and adjust its transparency and frost. The glass darkens on hover, and Reduce Transparency keeps the background solid. Thanks to @In-Vitr0.
- Turn on Show levels at the bottom to see volume, brightness and keyboard light readings below the open Dynamic Island page. The reading stays in the top row when there is too little room or you are choosing a file drop destination. Thanks to @elchuckobar.
- Port Manager lists local UDP ports without a connected peer alongside listening TCP ports. Thanks to @bebricoOOOOOOf.
- Copy an image file in Finder, then open it in the Screenshot Editor from clipboard history. Thanks to @samanyudas.
- Join Zoom, Teams and Google Meet calls from the Dynamic Island calendar. An optional Join button stays available during the meeting. Thanks to @samueljim.
- Copy text from screen now has separate shortcuts for copying text and reading QR codes. Select an area to copy its text or QR contents. If the QR code contains a web link, you can open it from the confirmation. Thanks to @vabhinavrao.
- Add a description to a clipboard history item from its menu. You can find the item by its description in clipboard history or the Command Bar, even after you copy it again. Thanks to @victorioustr.
- Record Mac audio, microphone input or both without recording the screen. If you quit during recording or the save folder is unavailable, you can recover the recording in Screen Recorder settings. Thanks to @fakepooh.

### Changed
- Clicking a reading in the combined menu bar item opens the panel again, so the panel stays within reach when the app icon is hidden. To open a reading's details instead, turn on “Click a metric to open its details” in Monitor settings. Thanks to @Memphizzz, @Valexander7 and @meng-zui.
- Window Layout shortcuts skip checking running apps when there are no saved placements. Saved placements stay tied to their original window even when macOS cannot report the process start time. Thanks to @iva-zhu.

### Fixed
- With “Hide content in full screen” on, Dynamic Island no longer hides in the middle of a file drag, so the place to drop the file stays put. App Switcher also keeps Command-Tab while you drag. Thanks to @Valexander7 and @yusrmuttaqien.
- On macOS 27, Dynamic Island opens again by click, swipe or hover when a menu bar item sits at the edge of the notch or behind it. This also holds with “Show outline”, a wider “Notch fit” or “Hide gap below notch” turned on. Thanks to @signingoff-dubey and @Acfufu.
- The menu bar panel closes when you click outside it while the Quick toggles tab is open. Thanks to @signingoff-dubey.
- On macOS 27, Dynamic Island in the Notch shape closes with its animation again when it has no activity to show, instead of snapping shut. Thanks to @baniatoren, @Valexander7 and @suhrudsh.
- With Focus follows mouse on, a window you close while the pointer is over it stays closed. Thanks to @Okungurov.
- Opening the menu bar panel over a full-screen app no longer switches to a desktop. Settings opens on the Space you are looking at, including over a full-screen app, and its dropdowns open there too. Thanks to @jng011.
- Pushing a dragged file against the top of the screen makes macOS open Mission Control, which hid Dynamic Island and its Shelf from under the file. The island now stays while you hold a file over it, and hides once the file is dropped or moved away.
- A resting Dynamic Island stays in view and keeps its sides when menu bar items sit under it. It steps aside only for the item under the pointer and opens on hover everywhere else. Thanks to @ABHutton and @dusts916.
- The keyboard and mouse buttons keep working in every app while Tina is busy, such as right after the display wakes. Thanks to @GeezusChrotch and @nxbeeeel.
- Keep Awake stays off if macOS refuses to keep the Mac or its display awake. A failed request also releases any partial sleep protection. Thanks to @D4NH.
- The menu bar stays responsive while Tina checks calendar access at launch or after returning from System Settings. Thanks to @shaswat28.
- Clicking a Dynamic Island notification brings its hidden system banner back on screen so macOS can open the conversation. If the banner has expired or changed, Tina opens the source app when available. Thanks to @IORosuOI for diagnosing the offscreen banner.
- When Open on hover is off, notification banners in Dynamic Island expire even if the pointer rests on them. With it on, hovering opens the full message. Thanks to @iva-zhu and @itzmail.
- New Track previews stay centered around the camera when a title or artist name is long. Text that does not fit scrolls within the preview, or ends in an ellipsis when Reduce Motion is on. Thanks to @akshithambekar and @YuvanMichaelVivenzi.
- Clicking or dragging a Dynamic Island slider now applies the final value once, including for playback and volume. Thanks to @benjaminbourlet.
- Agent activity picks up a known Codex conversation when it resumes after days of inactivity. Thanks to @pravindurgani.
- Disk Image Installer prompts accept clicks and keyboard input while another app is in full screen. Thanks to @erdmee.
- Extra Brightness hides its overlay while the macOS screenshot picker is open so you can select the window underneath. The boost returns as soon as selection ends, including when screen recording starts. Thanks to @morhaf-ko.
- Dragging a playing app’s volume through 100% in the mixer keeps its audio playing. An explicit reset at 100% restores direct playback when the app uses the default output. Thanks to @Mahmutakin99.
- The window switcher skips the watermark overlay in Feishu and Lark while keeping their other windows available. Thanks to @iva-zhu.
- Scroll while dragging to select text in Scratchpad, both in its floating window and in Dynamic Island. Thanks to @Bald-M.
- Switching media tools clears incompatible files. Each workspace keeps its own selection and trim range, and Run Again uses the files shown there. Thanks to @xandev641.
- A resting Dynamic Island lets menu bar items receive their clicks and drags, including on displays that show a copy of the island. Thanks to @qfmmx.

## [3.17.5] - 2026-12-11

### Fixed
- Closing Settings releases its content and menu bar preview caches, keeps the window's position, size and selected page, and stops permission and secure-input polling until it reopens. Thanks to @fang2401.
- Menu Bar Organizer restores its saved layout at startup instead of treating the first screen notification as a display change, tolerates small status-item jitter, and logs why a restore was skipped when Accessibility permission is missing. Thanks to @fang2401.
- Self-updates replace the app from a private staging directory, so Finder no longer registers a temporary copy of the New File extension and shows duplicate submenus after updating.

## [3.17.4] - 2026-12-11

### Fixed
- Menu Bar Organizer stays collapsed when other apps restart or resize the Dock without changing physical displays, tolerates minor upward status-item jitter, and automatically re-collapses after real display topology changes or system wake.
- Hardened Menu Bar Organizer safety and layout reliability: guarded window ID conversions against integer overflow, serialized native drag gestures with guaranteed cleanup on lock/sleep/Space changes, prevented multi-item apps like Control Center from colliding or losing offline items, added post-apply placement verification and multi-display scoping, improved slow popover tracking, and stopped async update checks from lingering in main-thread watchdog breadcrumbs.

## [3.17.3] - 2026-12-11

### Fixed
- Menu Bar Organizer stays collapsed when macOS hides the menu bar in full screen or auto-hide mode instead of misreading the off-top control window as broken placement and unfolding.
- Eliminated false-positive main-thread hang warnings during native menu, drag, and modal panel tracking, and removed redundant post-launch feature sync passes caused by asynchronous initial permission seeding.

## [3.17.2] - 2026-12-10

### Added
- Added local owner-only rolling diagnostic logs (~/Library/Logs/<bundle id>/) with gzip rotation, 7-day / 10 MB auto-pruning, unified performance tracing, zero-idle main-thread hitch monitoring, and Menu Bar Organizer expansion reason logging.

## [3.17.1] - 2026-12-10

### Fixed
- Clicking a card in the clipboard history bottom bar now selects it, and double-clicking pastes it into the previous app; ⌘F expands the search field and focuses it while keeping the current query. Thanks to @fang2401.

## [3.17.0] - 2026-12-09

### Added
- Organize clipboard history into custom collections with custom colors and SF Symbol icons; items in collections are preserved across history limits, retention cleanup, and duplicate copies, and can be filtered across the bottom bar, list mode, and menu bar panel.
- Upgraded the bottom clipboard bar with a PastePal-style collection strip, drag-to-collection archiving, content type filters, pin-to-stay-open mode, ⌘[/⌘] and ⌃Tab/⇧⌃Tab collection switching, and clearer selection highlights while searching.

### Changed
- Streamlined Clipboard settings by grouping core options, collection management, and storage controls while collapsing advanced and privacy options by default.
- Formatted newly imported TOTP verification accounts as Issuer - emailPrefix, removed redundant issuer and shortcut caption rows, and added hover tooltips for truncated account names.
- Reduced app bundle and DMG installer size by removing unused highlight media, optimizing release build size and stripping binaries, deduplicating icon assets, and using LZMA compression for DMG packaging.

## [3.16.0] - 2026-12-08

### Added
- Assign per-account global paste shortcuts in TOTP Authenticator to paste the current verification code directly, and import accounts offline from local QR code image files.
- Show a non-activating floating indicator HUD when switching input sources or activating apps in Auto Input Source, with caret-anchored or screen placement and configurable style, size, and duration.

### Changed
- Upgraded the Menu Bar Organizer layout editor with Ice-style visual layout bars for Visible, Hidden, and Always Hidden sections, live cross-section drag reordering, native-aspect icon previews, menu bar backdrop sampling, and instant hover tooltips.
- Streamlined Auto Input Source settings into a simpler layout.

### Fixed
- Hosts Profiles editor now aligns its document width to the visible viewport (excluding the line-number ruler and insets) and enables word wrap by default.

## [3.15.0] - 2026-12-08

### Added
- View the live /etc/hosts file from a permanent read-only System Hosts item in Hosts Profiles, with copy, refresh, find (⌘F), and highlighted managed-block boundaries.
- Edit hosts profiles in a dedicated monospaced code editor with line numbers, syntax highlighting for IP addresses, host names, comments, and managed blocks, ⌘/ comment toggling, ⌥↑/⌥↓ line moving, optional word wrap, clickable validation errors, and a live status bar.

### Changed
- Redesigned Hosts Profiles in Settings and the menu bar panel with SwitchHosts-style toggle switches that update /etc/hosts immediately without extra Apply or Restore buttons; saving (⌘S) applies immediately when a profile is enabled and stays local when disabled.
- After one administrator approval, Tina grants the current account a macOS ACL on /etc/hosts (keeping 0644 root:wheel) so subsequent switches and saves apply without repeated password prompts.

## [3.14.0] - 2026-12-07

### Added
- Persist your Menu Bar Organizer layout across restarts and toggles with a drag-and-drop Visible, Hidden, and Always Hidden editor in Settings.
- Customize the Menu Bar Organizer toggle icon with arrow, ellipsis, dot, or any SF Symbol.

### Changed
- Brightened the Apple menu logo presets and switched its Settings row icon to the Apple logo.

### Fixed
- Clicking Show Tina’s icon no longer rebuilds an already-visible status item or breaks Menu Bar Organizer layout validation.

## [3.13.0] - 2026-12-06

### Added
- Search the Features page by name or description and open matching settings.

### Changed
- Finder’s New File toolbar button opens a folder chooser so you can confirm where the document goes.

### Fixed
- Restore a removed New File toolbar button from Finder settings, with guided steps when Finder needs you to finish the placement.

## [3.12.0] - 2026-12-05

### Summary
Open hidden icons from the Menu Bar Organizer in a floating bar below the menu bar.

### Added
- Turn on Floating bar in Settings → General → Menu Bar and grant Accessibility and Screen Recording. Use the organizer’s arrow or shortcut to show hidden icons below the menu bar. Click an icon to open its original menu or action. Tina returns the icon to the hidden section after the menu closes.

### Changed
- The Menu Bar Organizer positions the floating bar around a pinned Dynamic Island. If Tina lacks permission or cannot confirm the display or a safe position, it opens the hidden section in the system menu bar.

### Fixed
- Closing Tina during a temporary menu bar item move gives the organizer time to restore the item and releases any drag still in progress before quitting.

## [3.11.0] - 2026-12-03

### Summary
Group status icons in the menu bar and choose a new look for the Apple menu logo.

### Added
- Install Menu Bar Organizer from Settings → Features, then turn it on in General → Menu Bar. Hold Command and drag icons into visible, hidden, or always-hidden sections. Use the chevron or a custom shortcut to toggle the hidden section. The organizer is available on macOS 14 through 26.
- Choose an Apple menu logo style in Settings → General → Menu Bar. Pick classic rainbow, chrome, silver glass, blue glass, the frontmost app icon, a battery indicator, or a custom color, emoji, or image. GIFs use the first frame. Choosing System restores the standard logo.

### Changed
- Reopening Tina when its menu bar icon is missing reveals collapsed organizer sections before trying to restore the icon.

### Fixed
- The menu bar organizer expands its sections when divider placement can no longer be verified or Tina’s controls would become inaccessible.

## [3.10.0] - 2026-12-03

### Summary
Create documents in Finder, drag files out of the Command Bar, or open its emoji grid with a shortcut. The volume mixer can control apps such as the iOS Simulator. This update also improves the window switcher, menu bar readings, app removal and controls for displays and fans.

### Added
- Create files from Finder’s New File menu using text, Office and iWork templates or your own files. Enable the Finder extension in System Settings. Thanks to @hexwarrior6 and @buylife.
- Drag a file from Command Bar search results into Finder to copy it with its original name, or into another app to attach it. Thanks to @Yeogibeom and @tevin-cole.
- Open the Command Bar emoji grid with its own shortcut, navigate with the arrow keys and choose from three tile sizes. Taking over the system picker’s shortcut requires confirmation. Thanks to @iva-zhu.
- Press Shift while dragging to open the Shelf beside the pointer. Turn this on in Shelf settings. Thanks to @cvrpierre.
- Give an external monitor a name in Energy → Displays and use it to identify the monitor in brightness controls. This option is available for monitors the Mac can uniquely identify. Thanks to @Anest2009 and @asdafasgaed.
- Click between two points on a fan curve to add a point, then drag it to adjust the temperature and speed. Thanks to @emreertunc.
- Choose Install all during setup to select every feature your Mac supports. You can change individual selections before continuing. Thanks to @xandev641.
- The volume mixer groups audio processes without a regular app owner under Other / System audio. You can mute them, change their volume or route them to another output. Thanks to @KushagraIndurkhya and @btopn.

### Changed
- Click a reading in a combined menu bar item to see its details. Click another reading to switch, or the same one again to close it. Thanks to @wiggly-sheets.
- The Uninstaller app picker shows how much disk space each app uses. Hover over a row for the last-opened date, or sort by name, size or last use. Thanks to @anthonyonazure.
- Window previews reuse decoded thumbnails, limit retained memory and release images under memory pressure. Thanks to @iva-zhu.

### Fixed
- The window switcher keeps its search field inside the panel and readable on light backgrounds. In the icon-row layout, the field follows the selected preview. Thanks to @iva-zhu and @musaAmir.
- Brightness keys keep working on a monitor the system controls after the Mac wakes. If the system does not answer for the monitor right when the screen comes back, Tina now asks again a few times instead of settling for the monitor's own control, which some monitors lock, for example while showing HDR. Thanks to @Narangor.
- Copy remains available on screenshot previews. Copying again after Save and Copy reuses the saved file when it still matches the capture. Automatic copying skips duplicate work and respects a newer clipboard item. Thanks to @kieled.
- Shelf drag, sharing and file actions resolve slow or renamed files in the background. A delayed action follows the clicked item and expires when its panel closes. Thanks to @iva-zhu.
- Mouse Navigation and Quit Protection can resume after macOS disables an input filter and the session becomes available again. Thanks to @iva-zhu.
- Uninstalling or clearing permissions on a fresh install no longer fails over a fan helper that was never registered. Removal still waits if automatic fan control needs to be confirmed. Thanks to @reivorien.

### Contributors
Thanks to @Anest2009, @anthonyonazure, @asdafasgaed, @btopn, @buylife, @cvrpierre, @emreertunc, @hexwarrior6, @iva-zhu, @kieled, @KushagraIndurkhya, @musaAmir, @Narangor, @reivorien, @tevin-cole, @wiggly-sheets, @xandev641 and @Yeogibeom.

## [3.9.0] - 2026-12-02

### Added
- Save named window groups in Switcher settings and raise matching windows in the order you choose. Remove unavailable members from a group. Group data stays on this Mac.
- Typing Sounds plays optional keyboard and click sounds. Choose a bundled or imported sound pack, select an output device, adjust volume, and exclude individual apps.
- Live captions offer optional on-device translation on macOS 15 and later for supported language pairs. The caption bar shows the original text while translation is pending or unavailable. Saved sessions and exports still use the original transcript.
- Prepare meeting notes from a saved caption session by exporting a local Markdown transcript. Tina shows a prompt with the file path and copies it when the clipboard is available. You decide whether to share the transcript.

### Changed
- Caption session exports use distinct locations for separate sessions, even when their display names match.

### Fixed
- When autosave is enabled, stopping Live Captions saves recognized lines in order, including final results that were still waiting to appear. Repeated phrases stay in the transcript.
- Caption history keeps files with invalid timing and skips them in the session list. You can retry failed saves, and exporting again preserves existing files and your edits.

## [3.8.1-beta.1] - 2026-11-29

### Fixed
- Shortcut recording leaves keys that were already held with their original handlers, so mapped keys can release normally.
- Launch Items can change future login behavior on macOS installations that provide stock system agents through Apple Cryptex links.
- The compact output picker now shows the same device-switch errors as the full mixer.

## [3.8.0] - 2026-11-28

### Added
- Cleaner now finds older Xcode archives for manual review, includes a read-only System Data breakdown, and shows what each cleanup moved, freed, or left behind.
- Quick toggles add Dock auto-hide and locking, menu bar auto-hide, and Stage Manager.
- The menu bar can show Wi-Fi status and output volume. Click the volume reading to open output controls even when the mixer section is hidden.
- Launch Items lists launch agents and lets you manage your own agents for the current session or future logins. System items stay read-only.
- macOS Settings Snapshot saves selected Dock, Finder, keyboard, and screenshot settings. Undo restores only the settings the last apply changed.
- Usage Statistics keeps daily screen time, app usage, and input counts on this Mac without storing what you type.
- Input Remapping maps one key or shortcut to another and supports single keys without modifiers.
- App Repair helps explain why an installed app will not open and offers a repair only after its signature and system security checks pass.
- Automation rules turn one supported feature on or off on a schedule, when power or displays connect or disconnect, or when an app launches.
- Keyboard Shortcuts shows shortcuts that could not be registered and lets you retry them from one page.

## [3.7.4] - 2026-11-26

### Fixed
- The window switcher keeps the window you focused before the shortcut: it resolves a newly focused window before individual switching, honors focus outside its inventory, and keeps the focused source while switching app groups or while unrelated windows are discovered. Shortcuts stay live during an inventory refresh, and the all-window selection refreshes after a window is created.
- Microphone mute reports muted only after each adjustable input reads zero gain. Monitor speakers show mute only when the monitor confirms it, and mute controls are offered only on connections that can safely restore sound. The volume feedback sound stays on the output that was playing when the slider moved.
- Fan Control tracks hardware recovery that is still pending, shows why a safety stop happened, and keeps Apply disabled until system control is confirmed. A saved curve resumes only after a verified local stop, and the helper reserves its removal before unregistering so a new Apply cannot slip in.
- Command Bar unit conversions keep compact compound results, carry a rounded quantity into the larger unit, and accept the uppercase conversion connector.
- Screenshots keep Undo available while a caption is being edited, so a mistyped caption can be undone without closing the editor.
- Cleaner rechecks a login item before removal and leaves its plist in place when the executable cannot be confirmed gone or when moving it would require an administrator password.
- Dynamic Island checks the space beside it again when a menu bar measurement is incomplete, instead of trusting a partial reading.
- AI Agents includes GPT-6.2 usage in API cost estimates, prices specialized models correctly, and reads split Cursor responses from their response metadata so trend costs are qualified.

## [3.7.3] - 2026-11-23

### Fixed
- Microphone mute keeps its listeners across normal input changes, registers them again after the audio service restarts, and holds a requested mute on a device until that device comes back.
- The window switcher waits until an interrupted session can be dismissed before it filters keys and clicks again after macOS pauses its input tap. Suspending the feature or installing a newer switcher supersedes a stale restart.
- Volume keys on USB outputs without a compatible main volume control are handed to macOS when a reliable step or confirmation is not available, including fine repeats. Dynamic Island reports the level that same output confirmed.

## [3.7.2] - 2026-11-22

### Fixed
- Built-in updates install again. Releases are self-signed, but the installer required an Apple-anchored Developer ID signature that no release could carry, so every attempt stopped at `fail-dmg-verify`. The disk image is now signed by the same certificate as the app, and the installer pins that certificate instead of a team ID. Releases up to 3.7.1 still need one manual install.
- The fan-control helper's XPC peer requirement pins the signing certificate of the running app instead of a Developer ID team, matching how releases are actually signed.

## [3.7.1] - 2026-11-22

### Added
- Dynamic Island AI Agents count Cursor token usage from a dated response with usage counts in a local transcript. Cursor plan credits are still not read from the network.

### Fixed
- Cleaner keeps preferences, support files and caches it can match to audio plugins installed in the standard plugin folders, and checks again before moving a selected item to the Trash.

## [3.7.0] - 2026-11-22

### Added
- Window pinning: keep any window visible above other apps as a live, resizable mirror. Pinned windows follow their source, pause while minimized, on another Space or fully covered, and hand control back to the real window on click or hover. The feature is installed from the Hub, uses Screen Recording and Accessibility, and its settings join Settings backup.
- Live captions: turn the sound your Mac is playing into on-screen captions with on-device Speech recognition, a draggable click-through caption bar, a menu bar indicator and a global shortcut. Sessions are saved locally and can be exported as SRT, Markdown or plain text, copied, or removed, and captions stop cleanly when a screen recording starts because the two cannot share the system audio tap.
- Quick toggles can restart the Dock, the Finder, the menu bar or the third-party input method in use. Each row confirms first, explains what disappears for a moment, and reports whether the component came back. The input method row stays disabled with a reason when no third-party input method is running, and every action follows the Kill Process protection rules with no new permission or helper.
- Dynamic Island AI Agents now follow Cursor's live turns, project names and completion notices by reading its local agent transcripts, with no network requests and no plan credits read.

### Changed
- Tina no longer builds services for features that are turned off when it launches, so startup does less work without changing what is available. Display recovery for screens a previous run left off still runs before the rest of launch.
- Window gestures and edge snapping share one pointer tap, so a drag that needs both keeps an in-progress gesture and cancels a pending snap correctly when the drag is handed to macOS.
- Microphone mute can follow an unmute made from a call app when the opt-in option in Settings → Quick panel is turned on. Mute enforcement stays the default.

### Fixed
- Update checks ask the repository the app is built from, so they no longer fail against a renamed repository. A response GitHub rejects now reports its HTTP status instead of a placeholder.
- The post-update What's New window reads the changelog bundled with the app again, so it lists the changes made in every version between the previous install and the current one.
- Screen recording keeps the camera bubble in the editor preview and in every video, GIF and shared export by drawing it after the automatic zoom instead of baking it into the recording.
- The live key row stays inside the recorded window or area, the key switch asks for Input Monitoring when it is turned on, and a missing grant is reported when recording starts instead of silently omitting the keys.
- The screen-capture chooser offers full-screen recording, and a shortcut's recorder row is hidden while that shortcut is turned off.
- Fan control keeps a verified curve through a GPU power-down, retries a refused fan write while every fan still holds its target, and returns all fans to system control when a safe configuration cannot be verified. The panel reports a curve it could not restore.
- Clipboard history prefers the text in a copy that also carries rich text, so copied spreadsheet cells keep their text and separators instead of becoming a preview image. Image and file copies are unchanged.
- Low disk space alerts repeat at most once every six hours per volume, with one earlier alert when free space drops below half the limit.
- Super Key waits for a keyboard after login or wake instead of treating the missing mapping as refused, and captures F18 only once the mapping is written and read back.
- The window switcher hands ⌘Tab back to macOS while an exclusive full-screen game covers the display, and resumes suppression when the game leaves full screen.

## [3.6.0] - 2026-11-21

### Added
- Auto input source: assign an input method per app, with separate choices for the first activation after launch and later returns. Rules can be exported and imported as JSON, and a "never switch" list takes precedence over every rule.
- Battery charge limit: Apple Silicon MacBooks can stop charging at a chosen level between 60% and 100%, resume 5 points below it and charge to full once on demand. Turning the feature off, quitting or a helper crash restores normal charging.
- Per-app scrolling: choose follow-global, off, or a custom step and speed for each app, invert scrolling for one app only, and return to the raw wheel while a chosen key is held.
- Verification codes: standard TOTP codes in the menu bar panel and Quick panel, copied with one click, masked until the pointer rests on them and stored in the Keychain only.
- Window tiling: arrange every normal window on the current display as a balanced grid, by rows or by columns. Repeating the same action cycles to the next layout, and each row or column can hold 1–6 windows.
- Displays presets: save resolution, brightness, display volume and mute, and the main display, then restore them from the panel, a shortcut, or automatically when a display connects or disconnects, with a report of anything that could not be restored.
- Keystroke overlay for screen recording: show the keys being pressed in a corner or beside the pointer, with three sizes, a dwell time and light or dark appearance, included in the editor preview and in video and GIF exports.
- Camera bubble for screen recording: composite the camera into the recording as a round or rounded bubble with mirroring and a shadow, switch cameras during the recording, and skip a second app afterwards.

## [3.5.0] - 2026-11-21

### Added
- Hosts profiles: keep several hosts configurations in Utilities, enable only the combinations you need and apply them at once. Only Tina's marked block in `/etc/hosts` is replaced, each write is backed up and the last ten are kept, and lines are validated before an admin prompt applies them.

## [3.4.5] - 2026-11-21

### Added
- Night warmth: overlay a schedule-driven colour temperature on every display, warmer at sunset and warmer still before bed, with pause by the hour or until sunrise, presets and warmer/cooler nudges. The original gamma tables are restored when the feature is turned off, when Tina quits or after a crash.

### Changed
- Tina is an independent project: the license is MIT throughout and no fork or upstream references remain.
- Documentation now explains how night warmth works and its limits, and records the repository rules for coding agents.
