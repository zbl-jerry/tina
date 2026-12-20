# Menu bar organizer

Menu bar organizer groups third-party and system status icons into three
sections — **Visible**, **Hidden** and **Always Hidden** — directly inside the
macOS menu bar, with an Ice-style visual layout editor, persistent layout
restoration across restarts, a customizable toggle icon, and an optional
floating bar below the menu bar.

The feature is opt-in under **Settings → Features → Tools → Menu Bar
Organizer** and is configured in **Settings → General → Menu Bar**. It is
available on **macOS 14 through macOS 26** and is automatically disabled on
macOS 27 and later.

## What it does

- **Three menu bar sections.** Place icons in **Visible** (always shown),
  **Hidden** (toggled open or closed), or **Always Hidden** (shown only when
  explicitly expanded with Option-click on the toggle icon or **Show All** in
  Settings). The toggle marks the left edge of Visible. Icons between the
  double line and the toggle belong to Hidden. The double line appears only
  in Show All. The toggle stays compact while an invisible spacer to its left
  expands when folded, so the toggle remains visible and clickable even if
  macOS orders another app's icon between the spacer and the toggle.
- **Ice-style visual layout bars.** Settings shows three simulated menu bar
  strips tinted using the sampled menu bar backdrop, with native-aspect icon
  previews, instant hover tooltips, live cross-section drag reordering, and
  actions to sync from the live bar, apply, or reset.
- **Persistent layout.** Saving a layout remembers each icon's section and
  order across app restarts and toggles, and reapplies it when enabled.
- **Custom toggle icon.** Choose from built-in presets (chevron, double
  chevron, arrow, circle chevron, ellipsis, circle ellipsis, dot, lines,
  diamond, sparkle, grid) or any valid SF Symbol name.
- **Optional global shortcut.** Toggle the hidden section from anywhere
  (disabled by default; default combination `⌃⌥⇧⌘B`, configurable in Settings
  and **Keyboard shortcuts**).
- **Optional floating menu bar.** Show hidden icons in a floating row below the
  menu bar instead of squeezing them into a notched or crowded native bar.
  Clicking a hidden icon temporarily moves it into the menu bar, opens its
  menu or action, and returns it to the hidden section when finished.

## Permissions and privacy

- **Core native hiding:** Requires **no permissions**. Click **Show All** and
  hold `⌘` while dragging icons across the toggle or double line. Keep Tina’s
  main icon to the right of the toggle.
- **Visual layout editor & automatic arrangement:** Applying or dragging icons
  between sections from Settings uses **Accessibility** (`AXIsProcessTrusted`
  and event posting) to reposition status items, and optionally **Screen
  Recording** to capture live icon previews and sample the menu bar backdrop
  luminance (falling back to app icons when Screen Recording is not granted).
- **Floating menu bar:** Uses **Accessibility** and **Screen Recording** to
  snapshot hidden icons in memory and interact with them. Snapshots are never
  written to disk or sent over the network. If either permission is missing, or
  if Tina cannot confirm a safe position (including around a pinned Dynamic
  Island), Tina falls back to expanding the hidden section in the system menu
  bar.

## Safety and recovery

- **Divider verification.** If divider placement can no longer be verified or
  Tina's own controls would become inaccessible, the organizer automatically
  expands its sections instead of hiding icons out of reach.
- **Recovering Tina's icon.** Reopening Tina when its menu bar icon is hidden
  or clicking **Show Tina's icon** in Settings expands collapsed sections
  without tearing down an already-visible status item.
- **Clean termination.** Quitting Tina while a floating-bar item is temporarily
  moved gives the organizer time to return the item and release any active drag
  before exit.

## Storage and backups

Organizer preferences, the custom toggle icon (`menuBarOrganizerControlIcon`),
and the saved section layout (`menuBarOrganizerLayout`, storing bundle
identifiers, item names and section assignments) live in `UserDefaults` and
travel with Settings backups.

## Limitations

- **macOS 14–26 only.** Native divider-based hiding is disabled on macOS 27 and
  later (`MenuBarOrganizerLayout.supportsNativeLayout`).
- **Notch and crowded bars.** Native expansion still shares the physical menu
  bar width, especially on Macs with a camera cutout.
- **Floating bar placement.** A very crowded menu bar or ambiguous status-item
  placement across multiple displays can limit which hidden icons can be opened
  from the floating bar; native expansion remains available as a fallback.

## Verification

Run the organizer suite and staged app self-test:

```sh
./build.sh --test-suite=menu-bar-organizer
./build.sh --dev
'./build/stage.noindex/Tina (Developer).app/Contents/MacOS/TinaDeveloper' --selftest
```
