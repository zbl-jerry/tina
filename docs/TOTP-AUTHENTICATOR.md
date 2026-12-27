# Verification codes

Verification codes bring standard time-based one-time passwords (TOTP) to the
menu bar. They replace reaching for a phone, unlocking it, finding the right
authenticator entry and typing six digits into the Mac. Tina already sits in the
menu bar, so the code is one click away, and no account, sync service or browser
extension is involved.

The feature follows issue #7 and the local-first part of the upstream
[TOTPBar](https://github.com/jerry-pond/TOTPBar) idea. It implements the
standard TOTP core together with offline QR image import and per-account global
paste shortcuts; the optional HTTP API is not implemented.

## What it does

- **Menu bar list.** Utilities gains a Verification Codes tile. The panel lists
  every account as a single display name (`account.displayName`) with a live
  code, the seconds left in the step, and the assigned shortcut badge when
  configured. Truncated names reveal the full name in a hover tooltip. Clicking
  a row copies the code.
- **Quick panel.** The same tile is available in the floating quick panel, where
  it opens the list inside the launcher instead of the menu bar popover.
- **Per-account global paste shortcuts.** Assign a global shortcut to any
  account (or pick a one-click recommended shortcut such as `⇧⌘1`–`⇧⌘9` /
  `⇧⌘0`) in the add sheet or Settings row, with conflict checks against other
  accounts, Tina shortcuts and macOS system shortcuts. Pressing the shortcut
  pastes the live code directly into the active app via `TransientPaste`
  (synthesized ⌘V with `org.nspasteboard.ConcealedType` and pasteboard restore)
  and shows a brief HUD confirmation. Requires Accessibility.
- **Masked by default.** A code shows dots until the pointer rests on it, so a
  passing glance or a screenshot of the list does not carry a working code. The
  panel window and the Settings window are excluded from screen capture while
  the list is visible; the codes return when the view leaves the screen.
- **Add from a setup link.** Paste the `otpauth://totp/...` link a service shows
  next to its QR code. The label, issuer, algorithm, digit count and period are
  filled into the same form a manual entry uses. Imported names are formatted
  as `Issuer - emailPrefix` when an issuer and email address are present.
- **Add from a QR code on screen.** The existing screen text tool selects an
  area, reads matrix codes offline with Vision, and returns the first `otpauth`
  payload to the add form. Nothing is uploaded.
- **Add from a local QR image file.** Choose an image file to decode QR,
  Micro QR, Aztec, Data Matrix or PDF417 codes offline via Vision (with a
  CoreImage QR fallback). This path requires neither Screen Recording nor the
  Screen OCR feature.
- **Add manually.** Enter a name, optional issuer and Base32 key. Advanced
  controls choose SHA1, SHA256 or SHA512, 6 or 8 digits, and a period from 1 to
  3600 seconds (30 by default).
- **Edit and order.** Rename an account, change its issuer, assign or clear its
  paste shortcut, move it up or down, and delete it. Changing the key itself
  means adding the account again, so a typo cannot silently replace a working
  secret.
- **Clipboard hygiene.** A copied code is written with the nspasteboard.org
  concealed mark, so clipboard history skips it. The existing auto-clear rules
  still see the copy and apply. The copy is signed as Tina's own.

## Product decisions

The MVP from issue #7 was kept deliberately small:

- **Standard TOTP only.** SHA1, SHA256 and SHA512, 6 or 8 digits, a custom
  period. Counter-based HOTP links are refused with an explanation.
- **Local only.** No account, no cloud sync, no local HTTP API, no passkey or
  WebAuthn, and no password-manager features.
- **One setup path at a time.** A setup link fills the manual form rather than
  creating a parallel import model. Every add therefore runs the same validation
  and the same Keychain write.
- **Codes are read-only after save.** Algorithm, digits, period and secret
  cannot be edited in place. Renaming is safe; replacing a secret requires a
  fresh add.
- **The panel lists and copies.** Adding and editing live on the Settings page,
  where the setup form and QR selection have room and do not dismiss the menu
  panel.
- **Not in this version.** Camera scanning, importing Google Authenticator's
  `otpauth-migration` export file, and the upstream HTTP API.

These choices keep the feature small, avoid new permissions for the core, and
leave the riskiest surfaces, the Keychain and the on-screen code, with fewer
moving parts.

## How it works

| Part | Responsibility |
|---|---|
| `Services/TOTPAuthenticator/TOTPSupport.swift` | Pure logic: Base32, the `otpauth` grammar, imported name formatting (`Issuer - emailPrefix`), recommended shortcuts, RFC 6238 code generation, counters, grouping and masking. |
| `Services/TOTPAuthenticator/TOTPKeychainStore.swift` | Local owner-only secret file store (`TOTPFileSecretStore`), legacy Keychain fallback (`TOTPKeychainStore`), and one-time migration wrapper (`TOTPMigratingSecretStore`). |
| `Services/TOTPAuthenticator/TOTPAuthenticatorService.swift` | Account metadata, ordering, Keychain reads, code generation and the concealed pasteboard copy. |
| `Services/TOTPAuthenticator/TOTPAuthenticatorHotkeyService.swift` | Carbon global hotkeys per account, conflict/takeover coordination, concealment, registration audit reporting, wake/unlock self-healing and concealed `TransientPaste` dispatch. |
| `Services/TOTPAuthenticator/TOTPQRImageReader.swift` | Offline QR/barcode decoding from local image files via Vision with CoreImage fallback. |
| `UI/Settings/TOTPAuthenticatorSettings.swift` | Settings page, add sheet, shortcut assignment and rename sheet. |
| `UI/MenuPanel/PanelTOTPAuthenticatorView.swift` | Panel list, hover reveal, truncated-name tooltip, shortcut badge, copy and capture exclusion. |
| `Services/QuickTools/ScreenTextService.swift` | One-shot QR payload read for the add form, reusing the screen text capture. |

### Adding an account

1. A setup link is parsed by `TOTPSupport.parse`: scheme and type are checked,
   the secret is decoded as Base32, and the label, issuer, algorithm, digits and
   period are validated. Duplicated parameters are refused rather than resolved
   silently.
2. The parsed values fill the manual form, with the secret re-encoded to Base32
   so the person can review exactly what will be saved.
3. Saving writes the secret to the Keychain first. Only when that succeeds is
   the account appended and the metadata string persisted. A failed Keychain
   write leaves no half-saved row.
4. Manual entries go through the same path; the Base32 decoder is the single
   rule for both.

### Producing a code

Each visible list is wrapped in a one-second `TimelineView`. For every row the
service computes the current counter from the Mac clock, HMACs the counter with
the account's algorithm, applies dynamic truncation and pads to the requested
digit count. The Keychain is read once per account and the secret is cached in
memory for the rest of the session.

There is no timer while the list is not visible. Closing the panel or leaving
the Settings page stops the redraw.

### Storage and backups

- **Secrets.** Stored locally in an owner-only JSON file under Tina's
  Application Support container
  (`~/Library/Application Support/<bundle id>/totp-secrets.json`, `0700`
  directory and `0600` file via `PrivateFileStore`). Secrets are never synced
  to iCloud and avoid macOS login-keychain password prompts on app upgrades or
  restarts. Accounts saved by older versions in the login Keychain
  (`<bundle id>.totp`) are migrated automatically into `totp-secrets.json` on
  first read, after which the Keychain is no longer queried.
- **Metadata.** The account labels, issuer, optional global paste shortcut and
  TOTP parameters are one JSON string in `totpAccountsData`. The key stays
  excluded from global settings backups (`SettingsBackupSupport`) so secrets
  are never mixed into dotfiles backups. Deleting an account or clearing its
  shortcut releases any system-shortcut takeover claim.
- **Unencrypted backup and import.** The Verification Codes settings page
  provides Export and Import buttons. Export writes an unencrypted JSON file
  (`Tina Verification Codes.json`) containing all accounts, Base32 secrets,
  TOTP parameters, and shortcuts. Import accepts Tina's JSON backup format (or
  a plaintext list of `otpauth://totp/...` links), skips duplicate accounts,
  and drops conflicting shortcuts without dropping the account.
- **Deletion.** Deleting an account removes its secret from `totp-secrets.json`
  (plus best-effort cleanup of any legacy Keychain item) and then removes the
  metadata. Uninstalling Tina removes its Application Support container.

### Hotkey registration, diagnostics and self-healing

- **Every sync rebuilds from preferences.** `syncWithPreferences()` unregisters
  and re-registers the saved per-account shortcuts at launch, when availability
  changes, after shortcut recording ends and when the verification-code
  settings page appears. A held Carbon `EventHotKeyRef` is not treated as proof
  that macOS still delivers the key.
- **Self-healing after sleep and lock.** The service observes workspace wake,
  screens wake, session activation and `com.apple.screenIsUnlocked`. The
  notifications are coalesced with a short delay and then rebuild every saved
  hotkey once the system has settled. While a shortcut recorder is capturing,
  the rebuild is deferred until recording ends.
- **Audit on the central Shortcuts page.** Each account's registration result
  is reported under `totpAccountShortcut.<uuid>`. A refused registration is
  counted in the page's failure banner, listed by account name with the usual
  “shortcut unavailable” text, and retried by both the banner's Try Again
  button and `ShortcutRegistrationAudit.retryAll()`.
- **Diagnostics in the rolling log.** The `totp-hotkeys` category records the
  guard reason (`feature_unavailable`, `not_running`, `shortcut_capture`),
  `shortcut_registered` / `shortcut_refused` with the OSStatus,
  `hotkeys_suspended`, `hotkeys_resync_*`, `hotkeys_refresh_*`, and each press as
  `hotkey_pressed` followed by `paste_posted` or `paste_failed` with a reason
  token (for example `no_secret`, `accessibility_not_granted`, `paste_busy`).
  No code, secret or setup link is written. The logs distinguish “the shortcut
  handler never fired” from “it fired but paste was blocked”.

### Security boundaries

- Neither the key nor the setup link is put into an error message, a log, the
  preferences file or a backup.
- Error messages are chosen texts from the string catalog, not echoes of input.
- Labels are stripped of control characters and capped in length. Setup links
  are capped at 4 KB, secrets at 128 bytes, and Base32 padding is only accepted
  at the end.
- The core list, manual entry, setup-link import and local QR image import ask
  for no system permission. Reading a QR code on screen is optional and uses the
  existing Screen Recording permission and Screen OCR feature; the add form says
  so when that feature is unavailable and asks for the permission when it is
  missing. Per-account global paste shortcuts require **Accessibility** so Tina
  can synthesize ⌘V via `TransientPaste`; without Accessibility, Settings shows
  a permission banner when any account has a shortcut, and pressing a shortcut
  prompts once per launch and beeps on subsequent presses.
- While a code list is visible, the hosting window's `sharingType` is `.none`.
  This is the same public CoreGraphics/AppKit switch Tina's brightness overlay
  uses; it keeps the window out of screen recordings and screenshots. The
  previous value is restored when the view disappears.
- Secrets stay in memory while Tina runs, as they must to redraw codes without
  prompting the Keychain every second.

## Setup link support

`otpauth://totp/LABEL?secret=...` with these parameters:

| Parameter | Values | Default |
|---|---|---|
| `secret` | Base32; spaces, hyphens and trailing `=` tolerated; 5 to 128 decoded bytes | required |
| `issuer` | free text; overrides the label's `Issuer:` prefix | label prefix |
| `algorithm` | `SHA1`, `SHA256`, `SHA512` (also `SHA-1` etc.) | `SHA1` |
| `digits` | `6` or `8` | `6` |
| `period` | `1` to `3600` seconds | `30` |

Unknown parameters such as `image` are ignored. A duplicated recognised
parameter, a `hotp` link, a missing or invalid secret, an out-of-range value or
an empty label is refused with a message that names the problem but not the
input.

## Limitations

- **No sync or accounts.** Entries are local to this Mac and do not follow the
  user through iCloud or a settings backup.
- **No HOTP.** Only time-based codes are supported.
- **No camera scan or export-file import.** QR codes can be read from the
  screen through Screen OCR or imported offline from local image files; a
  phone-camera scan and Google Authenticator's `otpauth-migration` export are
  not implemented.
- **The key cannot be edited.** Delete and add the account again to replace a
  key.
- **The period is capped at an hour.** Values outside 1 to 3600 seconds are
  refused, and only 6 or 8 digit codes are accepted.
- **The Mac clock is the only clock.** If it is wrong, services reject the
  codes; Tina does not contact a time service.
- **Keychain items survive uninstalling.** They are device-only, but deleting
  Tina or the feature does not purge them.
- **The whole window is excluded from capture while a list is visible.** This is
  intentional; a screenshot of the panel or the verification page shows neither
  the codes nor the rest of that window.
- **Global shortcuts paste rather than type.** Per-account shortcuts use
  Accessibility and `TransientPaste` (synthesized ⌘V with concealed pasteboard
  restore) instead of simulating individual keystrokes, so fields that block
  paste still require manual entry.

## Testing notes

The pure half lives in
`Sources/Tina/Services/TOTPAuthenticator/TOTPSupport.swift`.
`Tests/TOTPAuthenticatorTests.swift` pins:

- the RFC 6238 Appendix B vectors for SHA1, SHA256 and SHA512, all six times,
  plus six-digit truncation and leading zeros;
- Base32 decode/encode examples, case and separator tolerance, invalid
  alphabets, mid-string padding and an all-bytes round trip;
- counter and countdown boundaries, including the first second of a step and
  times before the epoch;
- setup-link parsing for percent-encoded labels, issuer precedence, unknown
  parameters, hyphenated algorithm names and every refusal case;
- the service through an in-memory secret store and an isolated preferences
  domain: add, reload, rename, reorder, delete, failed Keychain writes, missing
  Keychain items, damaged metadata and duplicate ids;
- grouping, masking, imported-name formatting (`Issuer - emailPrefix`),
  recommended shortcuts, local QR image decoding, the stable algorithm list,
  the hotkey gate precedence and audit-failure account filtering, and JSON
  round trips that contain no secret.

Run the test suite and build the staged Developer app:

```sh
./build.sh --test-suite=utilities
./build.sh --dev
'./build/stage.noindex/Tina (Developer).app/Contents/MacOS/TinaDeveloper' --selftest
```

The window behaviour, the Keychain write and the Vision QR read are not
exercised by that harness. They need a real Mac and a manual pass: add an
account from a setup link and compare its code with the service, add one from a
QR code on screen, hover and copy a code, confirm clipboard history does not keep
it, confirm a screen recording of the panel does not show the window, and check
in Keychain Access that deleting an account removes its `<uuid>` item under the
`<bundle id>.totp` service.
