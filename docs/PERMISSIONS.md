# Permissions

Tina asks for a macOS permission only when a feature actually needs it, and every one of them is optional. Skip a permission and the feature that leans on it simply stays off or runs in a lighter mode, while the rest of the app carries on as normal. The first run walks you through each grant, and you can come back to it anytime from Settings under About.

You can review or change every grant in System Settings, under Privacy and Security, and reset them whenever you like. The [troubleshooting guide](TROUBLESHOOTING.md) shows how.

| Permission | Optional | Powers |
|---|---|---|
| Accessibility | Yes | Mouse and scroll enhancements, Input Remapping, Typing Sounds, Text Snippets, Super Key, Layout Fix, Window Layout, Window Pinning hand-off, App Switcher and Window Groups, Dock Preview, Dock clicks, Window Maximizer, Quit on close, Quit and close protection, Cleaning Mode, Clipboard Paste Stack & Paste as plain text, TOTP per-account paste shortcuts, Automatic input source caret HUD, Menu Bar Organizer layout editor & floating bar, Finder shortcuts, Command Bar, Music app blocker, Radial menu key actions, global keystroke count in Usage Statistics, optional Dynamic Island notification mirroring and keyboard feedback |
| Screen Recording | Yes | Window previews, live window mirrors, Menu Bar Organizer live icon previews & floating bar, Dynamic Island Screen Watch, screenshots, copy text & QR codes from screen, magnified color picking, screen recordings and Mac sound in audio-only recordings |
| Input Monitoring | Yes | The optional key overlay in screen recordings |
| System Audio Recording | Yes | Volume mixer, optional live equalizer, system audio capture for screen/audio-only recordings and live captions |
| Speech Recognition | Yes | Apple Speech in Live captions |
| Microphone | Yes | Microphone input for Live captions and screen or audio-only recordings |
| Camera | Yes | The camera preview mirror (floating or inside Dynamic Island) and the screen recorder's optional camera bubble |
| Calendars | Yes | Upcoming appointments and meeting join links in Dynamic Island |
| Bluetooth | Yes | Accessory battery levels in Monitor, optional accessory alerts in Dynamic Island and Bluetooth on sleep |
| Local Network | Yes | LocalSend discovery and transfers on macOS 15 and later |
| Files and Folders | Yes | Saving LocalSend files, download monitoring, messaging downloads cleanup, Cleaner scans of protected folders and Finder New File destinations |
| Notifications | Yes | LocalSend, keep awake, battery, Monitor, Cleaner, Screen Watch, AI Agents, audio-recording and update alerts |
| Full Disk Access | Yes | Deeper Uninstaller and Cleaner scans and the optional cleanup offer for apps moved to the Trash |
| Privileged Helper (Background Daemon) | Yes | Fan Control (beta) and Charge Limit (beta) via Tina's shared root XPC helper (`com.tina.utils.fan-control`) |
| Finder Sync Extension | Yes | New File in Finder, its toolbar button and Send via LocalSend in the context menu |
| Administrator (one time) | Yes | Password-free closed-lid toggling (`sudoers`) and persistent per-user ACL write access on `/etc/hosts` for Hosts Profiles |
| Administrator (on demand) | Yes | Stopping root/other-user processes in Kill Process and replacing the app bundle in `/Applications` during self-updates |
| Automation | Yes | Finder actions (cut/paste, Uninstaller, Cleaner, Empty Trash, Restart Finder), Command Bar system/Finder actions, Music app blocker hand-off and supported music playback controls |
| App Management | Yes | App installs, updates and removal |

## Accessibility

**Why it comes up.** macOS keeps control of keyboard and pointer input, along with the ability to read other apps' windows, behind the Accessibility permission.

**What uses it.**

- **Dynamic Island**, for optional mirroring of new visible notifications, opening their original native action and optionally hiding the original banner, plus system key feedback. Scrolling gestures inside the island window need no global input permission.
- **Menu bar organizer**, for rearranging status items through the Ice-style visual layout editor (saving/applying section layouts) and opening hidden items from the optional floating bar. The floating bar and live icon previews also use Screen Recording; core native hiding needs no permission.
- **Mouse and scroll enhancements**, including smooth scrolling, linear scrolling, scroll direction inversion, horizontal scroll while holding a key, scroll speed, scroll zoom, focus follows mouse, mouse side buttons, mouse button shortcuts and Spaces gestures, extra click filter and trackpad three-finger middle click.
- **Keyboard enhancements**, including Text Snippets, Input Remapping, Typing Sounds (pauses automatically during Secure Event Input), Key Debounce, Super Key, Layout Fix, Cleaning Mode and the Music app blocker.
- **Window Layout & Tile Windows**, which move or resize windows from shortcuts, screen edges or modifier-drag gestures, plus **Window Maximizer** (green-button fill).
- **Window pinning**, which raises the real window on click hand-off when keep-focus is on. Capturing the mirror itself needs Screen Recording; without Accessibility the mirror still shows and drags, and disabling keep-focus lets clicks activate the source app.
- **App and window switcher & Window Groups**, which capture the switcher hotkey, read window attributes and raise grouped windows in order.
- **Dock Preview & Dock clicks**, which read Dock items, peek windows, and minimize, hide or cycle an active app's windows on Dock icon click.
- **Quit on close & Quit and close protection**, which watch window closes and guard `⌘Q` / `⌘W`.
- **Clipboard History (direct paste & Paste Stack) and Paste as plain text**, which synthesize `⌘V` (and watch `⌘V` while a paste stack is active). Browsing and copying history entries needs no permission.
- **Verification codes (TOTP) per-account global paste shortcuts**, which synthesize `⌘V` via concealed `TransientPaste`. Copying codes from the panel, setup-link import and local QR image import need no permission.
- **Automatic input source (optional caret-anchored HUD)**, which reads the focused text caret bounds when caret placement is enabled; automatic switching itself and screen/pointer HUD placement need no permission.
- **Finder shortcuts**, including `⌘X`/`⌘V` cut and paste and `F2` rename (plus optional automatic toolbar button restoration in Finder New File settings).
- **Command Bar & Radial menu**, for menu-item search/invocation and actions that synthesize key combos or media keys (plus optional side-button trigger).
- **Usage Statistics (optional global key count)**, because macOS delivers global key-down counts only with Accessibility (screen time, app usage and click counts work without it; key codes and typed text are never read).
- **Optional sub-features**, including Keep Awake mouse jiggle, Displays brightness/OSD/speaker-volume key hooks, Volume Mixer precise volume roller, Screen Recorder typing-timing detection and Automation Rules toggling Accessibility-dependent features.

**If you say no.** These features stay off. Tina sees the moment you grant the permission and brings them to life with no relaunch.

**Optional.** Yes. macOS shows its prompt the first time a feature needs it, and you can also grant it later in System Settings, under Privacy and Security, Accessibility.

## Screen Recording

**Why it comes up.** On macOS, reading other windows' titles and grabbing their thumbnails counts as screen recording.

**What uses it.** The window switcher and Dock Preview for live thumbnails and titles, window pinning for the live mirror of a chosen window, Menu Bar Organizer for live icon previews (both the Settings visual layout bars and the optional floating bar), Dynamic Island Screen Watch for monitoring a chosen window or region locally, screenshots, copy text and QR code scanning from screen (including TOTP on-screen QR import — importing from a local QR image file needs no Screen Recording), and the screen recorder for the area, window or display you choose.

Screen capture and live refresh require Screen Recording. Precision selection can use Accessibility to identify control bounds. You can still select a rectangle manually without Accessibility. Pinning local files or clipboard content, scanning an image file and drawing on a blank board work without Screen Recording.

Recording Mac sound uses the screen capture service even for audio-only recordings. Recording just the microphone skips screen capture and input tracking.

The color picker also uses this permission for Tina's magnifier and keyboard controls. Arrow keys select a pixel; Return or keypad Enter copies its color and closes the picker. C copies without closing. Without this permission, the native macOS color picker remains available.

**If you say no.** The switcher falls back to app icons. Dock Preview, screenshots, copy text from screen and screen recording stay unavailable. Previews and text recognition remain local. Check your screenshot default action and preset outputs to see which captures are saved or handed to another app.

**Optional.** Yes.

## Input Monitoring

**Why it comes up.** macOS withholds key events from apps that have not been
granted Input Monitoring. The recorder's optional key overlay listens to key
presses while a recording runs, so it needs that grant.

**What uses it.** Only the **Show keys while recording** switch in the screen
recorder settings, and only while a recording is running. The listener is
read-only: it cannot change, block or replay what other apps receive. It shows
the combination as key caps, such as `⌘⇧4`, and never stores the raw event,
typed text or the app that received it.

Secure Event Input, the state a password field requests, is respected twice:
macOS hides the keys from the listener, and Tina clears the row and stops
capturing while the flag is on. The keys that are shown are kept only in the
recording's private, temporary folder so the editor and export can draw them.
They are not logged and are not written into the video's metadata; the folder
is deleted with the recording.

**If you say no.** Screen recording still works. The key switch stays enabled so turning it on prompts for Input Monitoring alongside a request button and a shortcut to System Settings; appearance controls remain hidden until granted, and starting a recording without the grant records normally with a notice that keys were omitted. The grant takes effect without relaunching Tina.

**Optional.** Yes. The listener exists only while a recording with the switch
on is running.

## System Audio Recording

**Why it comes up.** macOS gates app audio taps behind the System Audio Recording permission.

**What uses it.** Volume Mixer, the optional live equalizer, the standalone recorder and Live captions use system audio when selected.

**If you say no.** Apps keep using normal system audio. The mixer cannot adjust or route individual apps, and the island uses animated music bars. The recorder can fall back to the screen capture stream's audio when available. In Live captions, choose the microphone alone.

**Optional.** Yes. The mixer and equalizer process audio in memory. Apps routed through macOS AirPlay stream from memory to the speaker you select on your local network. The recorder and Live captions save audio only when you explicitly start a recording. If just one of the two selected audio sources provides data in an audio-only recording, Tina saves that source and warns you. If neither provides data, recording fails. Creating a temporary link in the video editor uploads the finished video with the audio tracks you keep.

## Speech Recognition

**Why it comes up.** macOS asks before an app can turn audio into text with Apple's Speech framework.

**What uses it.** Apple Speech in Live captions requires an on-device language model.

**If you say no.** The Apple Speech path cannot start. The optional [local Whisper model](LIVE-CAPTIONS.md#optional-mixed-chinese-and-english-recognition) works without Speech Recognition permission. You still need the permissions for your audio sources.

**Optional.** Yes. Disabling Speech Recognition does not delete existing transcripts or recordings.

## Microphone

**Why it comes up.** macOS asks before an app can use your microphone.

**What uses it.** Screen recording, audio-only recording and Live captions when microphone input is selected. Screen recordings keep your voice on a separate track for editing. Live captions can combine microphone and computer audio into a single recording. Microphone-only listening does not start screen capture or input tracking.

**If you say no.** Screen recording, system-audio-only recording and computer-only captions can still work without microphone access.

**Optional.** Yes. Live captions processes microphone audio in memory unless you also start a recording. Saved audio stays on your Mac unless you share it.

## Camera

**Why it comes up.** macOS asks before any app can show the camera image.

**What uses it.** Camera preview, either in its floating mirror or inside the notch, and the screen recorder's optional camera bubble. The camera starts only from an explicit action and stops when the preview closes, its notch section is hidden, the feature is disabled or the Mac locks. With the bubble on, the recorder also keeps a private camera sidecar beside the recording for the editor to draw from.

**If you say no.** The preview window explains the state and offers the System Settings shortcut. Recording still works without the bubble. Everything else in the app carries on as normal.

**Optional.** Yes. The preview image goes straight to the local output. The recorder's camera frames stay in the recording's private, temporary folder, are deleted with the recording and are written into a video only when you export or share one. Visible notch content can still appear in a screenshot or recording when you include the notch in captures.

## Calendars

The optional notch calendar asks for access when you press its permission button. macOS calls this full calendar access; Tina uses it only to read appointments and never modifies them. If access is denied, the calendar shows a System Settings shortcut while the rest of the notch remains available. Event content stays on this Mac.

## Bluetooth

**Why it comes up.** macOS asks before an app can use Bluetooth. Some accessories report their battery level only when an app talks to them over Bluetooth, and recent macOS versions also ask before an app checks or switches Bluetooth itself.

**What uses it.**

- **Monitor**, for the battery level of keyboards, mice, headphones and other accessories. It is read only while the battery details are open or while you show it in the menu bar or in the Power card. Both stay off until you turn them on.
- **Notch**, for the optional accessory alerts when an accessory connects or runs low.
- **Bluetooth on sleep**, which checks and switches Bluetooth around sleep while you have it turned on.

**If you say no.** Accessories that report their battery to macOS directly, as many keyboards, mice and trackpads do, still show it. Others can be missing from the list and from accessory alerts. Bluetooth on sleep may be unable to switch Bluetooth off and back on.

**Optional.** Yes. Battery levels and the Bluetooth state are read on your Mac and never leave it.

## Local Network

On macOS 15 and later, the first attempt to discover or contact a nearby LocalSend device can prompt for access. Review it in System Settings → Privacy & Security → Local Network. macOS 14 requires no separate Local Network grant. Tina estimates connectivity from network activity. If it reports that access may be limited, select **Open System Settings** in the warning. You can check the network status and listening port under **⋯** next to the LocalSend title.

Opening LocalSend settings starts a search for both HTTP and HTTPS devices. If the list stays empty, check that both devices are on the same Wi-Fi and select **Search for devices**. To connect directly, choose **Add manually…**, enter the IP address or hostname and port, then select **Test connection**. If the test succeeds, select **Add**. The test uses your Mac’s receiving protocol. A system block can prevent direct connections too.

With **Encrypt incoming transfers** on, some HTTP clients may fail to find your Mac or send to it. Try enabling encryption on both devices and searching again. You can still send to HTTP devices. Check for **HTTP** in the panel or **Unencrypted** in Settings before sending. Tina shows no HTTP warning or confirmation when you send or retry. [Incoming transfers](PRIVACY.md#localsend) still require approval by default.

The macOS application firewall may separately ask whether Tina can accept incoming connections. Allow incoming connections for discovery over UDP 53317 and transfers on TCP 53317 or the fallback port shown in LocalSend. Tina advertises only this primary receiving port through multicast and device registration. A second TCP port in the 53317–53327 range accepts only cancellations for transfers your Mac started over the other protocol.

## Files and Folders

- **LocalSend** may ask to save received files in Downloads or another protected destination. This also applies when you enable [Trust and auto-save](PRIVACY.md#localsend) for a device over HTTP or HTTPS. Tina keeps existing files and renames incoming duplicates. If access is denied, choose a writable folder in LocalSend settings.
- **Dynamic Island download monitoring** watches only the folder you choose in the system picker. Folder access is stored as a local bookmark and does not travel in a settings backup. If the folder becomes unavailable or access is revoked, the island asks you to choose it again.
- **Messaging downloads** and **Cleaner** (when scanning Desktop, Documents, Downloads or removable volumes for forgotten screenshots or attachments) request macOS folder access only when scanning those locations.
- **New File in Finder** may trigger a standard macOS folder prompt when creating a document inside a protected folder.

None of these requires Full Disk Access.

## Notifications

**Why it comes up.** So the app can post the odd alert when something you set up actually happens.

**What uses it.**

- **LocalSend**, with incoming requests and transfer results. The panel and confirmation card remain usable without notifications.
- **Keep awake**, with a note when a keep awake timer finishes.
- **Battery**, with the battery protection alerts.
- **Monitor**, with optional alerts for the conditions you turn on.
- **Cleaner & Messaging downloads**, with scheduled cleanup or download retention notices.
- **Dynamic Island Screen Watch & AI Agents**, with watch rule matches, long task finish notices and plan-limit alerts.
- **Audio-only recording**, if an active audio device changes mid-recording.
- **Updates**, with a one time note when a new version shows up, and only while automatic update checks are on.
- **App updates**, with a note when other apps on the Mac have a newer version, and only while the background check is on.

**If you say no.** These system notifications are not posted. Status remains available inside the app, and alarms from timers you start still work. Mirroring existing system banners uses Accessibility instead of this permission.

**Optional.** Yes.

## Full Disk Access

**Why it comes up.** The Uninstaller and Cleaner look for app leftovers, caches, preferences and logs. Some of those locations are protected by macOS and only open up with Full Disk Access.

**What uses it.** The **Uninstaller** and **Cleaner**, for deeper scans across protected folders, plus the optional Finder cleanup offer that watches for an app moving from an Applications folder into your local Trash. You choose the data to remove and confirm before anything is moved.

**If you say no.** Both tools still work and scan the places they can reach. They simply skip protected folders, and the cleanup offer for trashed apps stays off.

**Optional.** Yes. There is no pop up for Full Disk Access. You add Tina in System Settings, under Privacy and Security, Full Disk Access, and Tina opens that pane for you when the feature calls for it.

## Privileged Helper (Background Daemon)

**Why it comes up.** Setting fan speeds and MacBook battery charge limits writes Apple SMC keys, which macOS restricts to root processes.

**What uses it.** **Fan Control (beta)** and **Charge Limit (beta)** share a single privileged LaunchDaemon (`com.tina.utils.fan-control`) registered through `SMAppService.daemon`. The daemon pins the signing certificate of the running Tina app over XPC and restores normal system fan control and charging whenever both features are off, when Tina quits or when you uninstall.

**If you say no.** Both beta features stay off; no helper is registered until you opt in and approve it in System Settings → Login Items & Extensions.

**Optional.** Yes.

## Finder Sync Extension

**Why it comes up.** Adding items to Finder's right-click menu and toolbar requires a sandboxed Finder Sync extension (`com.tina.utils.finder-new-file`) enabled in System Settings → Login Items & Extensions.

**What uses it.** **New File in Finder** and **Send via LocalSend** share the extension. You can enable either feature separately. Finder supplies the selection when it requests a menu. Choosing Send via LocalSend passes the selected file and folder paths to Tina in an authenticated Apple event. Tina opens a draft and waits for you to select a device and send. The extension does not crawl the filesystem.

**If you say no.** The Finder actions stay unavailable. You can still send from the LocalSend panel, the menu bar icon, the Shelf or a screenshot preview.

**Optional.** Yes.

## Administrator, one time and optional

**Why it comes up.** Two features optionally request a one-time administrator approval so you do not have to type your password on every toggle:

- **Closed-lid keep awake:** Relies on `pmset disablesleep`, which needs root rights. Tina can install a tightly scoped `/etc/sudoers.d/` rule allowing only that single command. Without it, closed-lid mode still works and prompts for your administrator password on each toggle.
- **Hosts Profiles:** `/etc/hosts` is owned by `root:wheel` (`0644`). On your first toggle or save of an enabled profile, Tina elevates once to write its marked block and attach a per-user macOS ACL (`user:<username>:allow:read,write,append`) on `/etc/hosts` while keeping `0644 root:wheel`. Subsequent switches and saves apply immediately in-place without repeated password prompts (unless a macOS update resets `/etc/hosts` permissions). Before every write, Tina saves a backup of the full file under Application Support; no resident helper, launch agent or `sudoers` rule is installed.

**If you say no.** Cancelling a prompt leaves the system file unchanged and reports that the change did not land.

**Optional.** Yes. The closed-lid `sudoers` rule is removed automatically when you uninstall Tina or reset permissions from Settings → Advanced. You can remove the `/etc/hosts` ACL anytime with `sudo chmod -N /etc/hosts`.

## Administrator, on demand

**Why it comes up.** Certain explicit actions touch root-owned processes or protected folders such as `/Applications`.

**What uses it.**

- **Kill Process (beta)**, only when you explicitly stop a root or other-user process and standard `kill()` returns `EPERM`.
- **Built-in updates**, only when replacing Tina inside a protected folder like `/Applications` requires elevation.

**If you say no.** The action is cancelled and nothing is changed.

## Automation

**Why it comes up.** A few features ask another app to carry out an action you choose. macOS protects that interaction with permission for each target app.

**What uses it.**

- **Finder cut and paste**, which reads the current Finder selection and the destination folder, then moves the files.
- **Uninstaller & Cleaner**, which ask Finder to move leftover files to the Trash or empty it.
- **Quick toggles**, for **Empty the Trash** and **Restart Finder** (the restart falls back to `killall` without Automation; other quick toggles such as Dark Mode, Dock/menu bar auto-hide and Stage Manager need no permission).
- **Command Bar**, when invoking `System Events` for Restart / Shut Down / Log Out or reading the active Finder selection for inline app uninstall.
- **Music app blocker**, when forwarding a playback command to a replacement player.
- **Dynamic Island playback**, when a music app requires Automation to control its own playback while another app is active. Only playback commands declared by the selected app are used; an explicit button requests permission before a new action can be sent. The shuffle button on the music page reads and switches only the shuffle setting the app declares, and reads whether shuffle is available for what is playing when the app declares that too. Until the app is allowed, its first press only asks for this permission, even for an app whose playback controls work without it.

**If you say no.** Those Finder, system or directed playback steps will not go through. Music stays visible, and you can open its player to control it there. You can switch Automation back on in System Settings, under Privacy and Security, Automation.

**Optional.** Yes.

## App Management

**Why it comes up.** macOS protects installed app bundles from changes by apps signed by another developer.

**What uses it.** The package manager, App updates and disk image installer, when they install, replace or remove apps.

**If you say no.** Package updates keep working, but operations that change installed apps can be blocked. You can grant access later in System Settings, under Privacy and Security, App Management.

**Optional.** Yes. macOS records the request when an update first tries to change an installed app, so Tina cannot check the status beforehand.

## Resetting permissions

To clear what you have granted and start over, follow the reset steps in the [troubleshooting guide](TROUBLESHOOTING.md#resetting-permissions), or use **Settings → Advanced → Clear all permissions**, which clears every TCC permission, disables the Finder New File extension, restores normal charging and fan control, unregisters the privileged helper daemon, removes the login item and closed-lid rule, and leaves the app in place.
