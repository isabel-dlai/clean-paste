# Clean Paste — Spec

A macOS menu bar app that makes every paste plain text by default. Open-source hobby clone of [Pure Paste](https://sindresorhus.com/pure-paste), distributed as a signed + notarized DMG via GitHub Releases.

## Goals

- Every text copy lands on the pasteboard as plain text, automatically.
- Never touch non-text content (files, images).
- Never clobber secrets from password managers.
- Preserve URLs and optionally strip tracking parameters.
- Zero-config for the common case; a small Settings window for the rest.

## Non-goals (v1)

- Per-app exclusions
- Hiding the menu bar icon
- Clipboard history
- iCloud sync
- Custom tracking-param denylist editor
- App Store distribution

---

## Stack

- **Language:** Swift 5.10+
- **UI:** SwiftUI (`MenuBarExtra`, `Settings` scene)
- **Clipboard:** AppKit `NSPasteboard`
- **Login item:** `ServiceManagement.SMAppService`
- **Minimum macOS:** **macOS 14 Sonoma**
  - Current release is macOS 26 Tahoe (26.4.1, April 2026).
  - Sonoma is two major versions back — covers the vast majority of active Macs while giving us mature `MenuBarExtra`, modern `SMAppService`, and all the SwiftUI settings-scene conveniences.
- **Project type:** single-target Xcode project, no third-party dependencies.

---

## Core behavior

### Clipboard watcher

1. On launch, start a polling loop on a background `DispatchQueue` that reads `NSPasteboard.general.changeCount` every **200ms**.
2. On every tick where `changeCount` differs from the last value *and* from the last value we ourselves wrote:
   1. Read the pasteboard's `types`.
   2. **Skip** if any of:
      - It contains `org.nspasteboard.ConcealedType` (password manager marker).
      - It contains file types (`public.file-url`, `NSFilenamesPboardType`) or image types (`public.png`, `public.tiff`, etc.) — even if `.string` is also present, to avoid destroying file/image references.
      - It contains no textual types at all.
      - The app is disabled via the menu toggle.
   3. Otherwise, extract plain text (see below), apply link cleaning, and rewrite the pasteboard with the cleaned `.string` type. If the cleaned result is a single URL, also write `public.url` so URL-aware apps (e.g. Safari address bar) consume it natively.
   4. Store the resulting `changeCount` as "ours" so the next tick doesn't re-process our own write.

### Text extraction

Priority order when reading the clipboard:
1. If `.rtf` data is present → decode via `NSAttributedString(data:options:documentAttributes:)` with `.rtf`, take `.string`.
2. Else if `.html` data is present → decode via the same API with `.html`, take `.string`.
3. Else if `.string` is present → use as-is (still passes through link cleaning in case it's a bare URL).
4. Else skip.

Edge cases to respect: emoji, CJK, zero-width joiners. Always go through `NSAttributedString` rather than hand-parsing.

### Link cleaning

A pure function `LinkCleaner.clean(_ text: String) -> String` that:
1. Detects whether the entire string is a single URL (trimmed). If yes, rewrite it through the tracking-param filter.
2. Otherwise, scans for `http(s)://` substrings via `NSDataDetector` and rewrites each.
3. Tracking-param denylist (regex, case-insensitive):
   ```
   ^(utm_.*|fbclid|gclid|mc_eid|mc_cid|_hsenc|_hsmi|ref|ref_src|igshid|yclid|msclkid)$
   ```
4. Query-param order of survivors is preserved. Fragments (`#…`) are left alone. If all query params are stripped, the trailing `?` is left as-is.
5. Toggleable via Settings (`stripTrackingParams`, default **on**).

Hyperlink preservation note: v1 strips rich text down to its plain representation. If the original rich text contained an anchor like `[Pure Paste](https://…)`, only the visible text ("Pure Paste") survives — the URL is lost. This matches Pure Paste's default behavior when "Preserve hyperlinks" is off. A richer mode that inlines URLs is a v2 nice-to-have.

**Error handling:** If text extraction or link cleaning fails (e.g. malformed RTF), silently skip — leave the pasteboard untouched and move on. No user-visible error. Trust `NSDataDetector` for URL detection; no regex fallback for malformed URLs.

---

## UI

### Menu bar

Icon: SF Symbol `doc.on.clipboard`. When the app is disabled via the toggle, switch to a visually distinct icon (e.g. `doc.on.clipboard.fill` with a slash or dimmed variant) so users can see status at a glance.

Menu items:
- `Enabled` — toggle (checkmark when on)
- `Settings…`
- `About Clean Paste` — opens a standard macOS About window (icon, version, copyright)
- `Quit`

### Settings window

SwiftUI `Settings` scene with a single pane:

- **Launch at login** — toggle, wired to `SMAppService.mainApp`.
- **Strip URL tracking parameters** — toggle, default on.
- **About / GitHub** — link row.

Persistence: `@AppStorage` (`UserDefaults` under the app bundle ID).

---

## Project layout

```
CleanPaste/
  CleanPasteApp.swift        // @main, MenuBarExtra, Settings scene
  ClipboardMonitor.swift     // polling loop, changeCount tracking, enable toggle
  PasteboardRewriter.swift   // type detection, text extraction, write-back
  LinkCleaner.swift          // pure URL/query-param cleaning
  SettingsView.swift         // SwiftUI settings pane
  Assets.xcassets            // app icon, menu bar template icon
CleanPasteTests/
  LinkCleanerTests.swift     // table-driven URL in/out cases
  PasteboardRewriterTests.swift
```

---

## Milestones

1. **Day 1** — Xcode project, `MenuBarExtra` skeleton, polling loop that logs `changeCount` changes to the console.
2. **Day 1** — `PasteboardRewriter`: strip rich text to plain, skip files/images, skip `ConcealedType`. Verify against Safari, Notes, 1Password.
3. **Day 2** — `LinkCleaner` + unit tests. Table-driven: bare URLs, URLs inside sentences, URLs with/without tracking params, URLs with fragments, non-URL text.
4. **Day 2** — Settings pane, `@AppStorage`, launch-at-login via `SMAppService`.
5. **Day 3** — App icon, code signing with Developer ID Application cert, notarization via `notarytool`, DMG packaging via `create-dmg`, GitHub Release + README.

---

## Distribution

- **Signing:** Developer ID Application certificate (you have an Apple Developer account).
- **Notarization:** `xcrun notarytool submit … --wait` in a release script, then `xcrun stapler staple` the `.app` before DMG'ing.
- **Packaging:** `create-dmg` with a simple background + drag-to-Applications layout.
- **Release:** GitHub Releases, versioned tags (`v1.0.0`), SHA-256 in the release notes.
- **Updates:** none in v1. If it sticks, add [Sparkle](https://sparkle-project.org/) in v1.1.

---

## Risks & gotchas

- **Feedback loops.** Writing to the pasteboard bumps `changeCount`. Always stash the post-write value and ignore it on the next tick.
- **Owner detection.** There's no reliable API for "which app put this on the pasteboard." `org.nspasteboard.ConcealedType` is the primary defense against clobbering secrets; it's the convention 1Password, Bitwarden, etc. already follow.
- **Rich-text round-tripping.** RTF/HTML → attributed string → plain string can mangle edge characters. Always prefer `NSAttributedString` over manual parsing. Add regression tests for emoji, CJK, and ZWJ sequences.
- **Polling cost.** 200ms polling is negligible, but verify with Instruments that the app sits near 0% CPU when idle.
- **Sandboxing.** Not sandboxed → simpler, but App Store path is closed. Acceptable for a signed + notarized GitHub release; flag it in the README.
- **Permissions.** Reading/writing the general pasteboard does **not** require Accessibility permissions on modern macOS. No TCC prompts needed. Verify on a clean macOS 14 VM before release.

---

## Resolved decisions

- **Bypass shortcut:** No — skip for v1. Users toggle off from the menu if they need rich text.
- **Disabled icon:** Yes — menu bar icon changes visually when disabled.
- **File/image safety:** Skip the entire pasteboard if file or image types are present, even if `.string` is also there.
- **URL pasteboard type:** Write `public.url` alongside `.string` when the result is a single URL.
- **Error handling:** Silently skip on extraction/cleaning failure.
- **URL detection:** Trust `NSDataDetector` only, no regex fallback.
- **Empty query string:** Leave trailing `?` if all query params are stripped.
- **About menu:** Standard macOS About window.

---

## Sources

- [Pure Paste — Sindre Sorhus](https://sindresorhus.com/pure-paste)
- [Pure Paste on the Mac App Store](https://apps.apple.com/us/app/pure-paste/id1611378436)
- [Apple macOS release history — endoflife.date](https://endoflife.date/macos)
- [macOS Tahoe — Apple Support](https://support.apple.com/en-us/122868)
- [nspasteboard.org conventions](http://nspasteboard.org)
