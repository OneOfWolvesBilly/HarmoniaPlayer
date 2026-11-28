# Slice 22 Micro-slices Specification

## Purpose

The Settings window (⌘, or HarmoniaPlayer → Settings…) is declared with
SwiftUI's `Settings` scene. On macOS 26 that scene creates a window whose
style mask has no resize flag: the zoom and minimize buttons are disabled,
the edges cannot be dragged, and the `.windowResizability(.contentMinSize)`
modifier on the scene changes nothing because the drag itself is
forbidden. The window opens at 900 × 450 pt, the grouped form inside it
needs about 573 pt, so the ReplayGain and Language sections are only
reachable by scrolling and the user can never enlarge the window to see
the whole form.

This slice declares the Settings window the way the Equalizer and Mini
Player windows are declared — a plain `Window` scene with a stable id —
and supplies the app-menu "Settings…" item and ⌘, shortcut that the
`Settings` scene used to add automatically. The window then opens at a
size that shows the whole form, can be resized freely down to its minimum
and up without limit, and remembers its frame like the other windows.

## Slice 22 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 22-A | Settings as a resizable `Window` scene with its own menu command | Free | ✅ |

### Goals

- The Settings window opens showing all four sections without a vertical
  scroll bar, in each of the three language packs.
- The user can drag the window larger without limit and smaller down to
  the content minimum; the zoom button works.
- HarmoniaPlayer → Settings… and ⌘, still open the window, as the single
  instance, and the window's frame is restored on the next open.

### Out of Scope

- Rewriting the "Restart Required" `NSAlert` in `SettingsView` (and the
  four other `NSAlert` sites) as SwiftUI `.alert`, and localising its
  strings → one pre-Pro slice covering all five sites (development plan,
  pre-Pro candidates: "Alert presentation"). Recorded as BL-22A-01.
- Any change to the form's contents, section order, control identifiers,
  or the `SettingsStore` → unchanged; the 9 UITests keep their
  identifiers.
- Persisting the window size in an app-owned `UserDefaults` key → not
  needed: a `Window(id:)` scene gets AppKit frame autosave under its id,
  as the Equalizer and Mini Player windows already do.
- Removing the `MainWindowIdentitySetter` helper or any other
  window-coordinator work → the window-coordinator refactor
  (development guide §9.7).
- The next v1.0.1 items (player-panel controls over the album art; album
  art flashing on volume change) → their own slices.

### Constraints

- **C1 — Plain window scene.** The Settings window is a
  `Window("Settings", id: "settings")` scene; no `Settings` scene remains
  in `HarmoniaPlayerApp`, and no AppKit call touches the window's style
  mask, size, or frame.
- **C2 — One command source.** Exactly one menu item opens the window:
  `CommandGroup(replacing: .appSettings)` in `HarmoniaPlayerCommands`,
  carrying ⌘,. The scene itself ends in `.commandsRemoved()` so SwiftUI
  adds no second item to the Window menu (slice 9 Window-menu rule).
- **C3 — Minimum from the content.** The view keeps
  `.frame(minWidth: 420, minHeight: 320)`; the scene keeps
  `.windowResizability(.contentMinSize)` so the minimum follows the content
  and there is no maximum.
- **C4 — Not restored at launch.** `.defaultLaunchBehavior(.suppressed)`,
  as on the Mini Player, Equalizer, and File Info scenes: Settings opens
  only on the user's action.
- **C5 — Localised menu title.** The menu item title is a `Localizable.strings`
  key present in `en`, `zh-Hant`, and `ja`, read through the Commands'
  `L()` helper like every other menu item; the English value is
  `Settings…` (U+2026), the string the UITests click.
- **C6 — Warning baseline.** `HarmoniaPlayerApp.swift` (14 warnings) and
  `HarmoniaPlayerCommands.swift` (0) do not gain warnings on a clean build
  (Slice 20-A / 21-A measurement method).

### Dependencies

- None.

### Release

Ships in **v1.0.1**; the release's contents are listed in the development
plan's Version Targets section (§11.18 at the time of writing — the number
moves as slices open and is fixed to its final location when v1.0.1
ships).

---

## Slice 22-A: Settings as a resizable Window scene ✅

### Goal

Replace the `Settings` scene with a `Window` scene and a Commands entry so
the Settings window opens at a size that fits its form and can be resized
by the user.

### Scope (FROZEN as of spec commit)

**`macOS/Free/HarmoniaPlayerApp.swift`** — the `Settings { … }` block and
its `.windowResizability(.contentMinSize)` become:

```swift
// Settings — single-instance window. Opened via HarmoniaPlayer →
// Settings… (⌘,) in HarmoniaPlayerCommands; never restored at launch.
Window("Settings", id: "settings") {
    // SettingsView reads only the settings store; nothing in this
    // subtree reads AppState.
    SettingsView()
        .environment(appState.settingsStore)
}
.windowResizability(.contentMinSize)
.defaultSize(width: 720, height: 680)
.defaultLaunchBehavior(.suppressed)
.commandsRemoved()
```

The scene keeps its position as the last scene in the body. No other
scene changes.

**`macOS/Free/Views/HarmoniaPlayerCommands.swift`** — a new group,
placed before the `CommandGroup(replacing: .newItem) {}` line so the app
menu comes first in reading order:

```swift
// App menu — Settings… (⌘,). The Settings window is a plain Window
// scene, so the item SwiftUI adds for a Settings scene is supplied here.
CommandGroup(replacing: .appSettings) {
    Button(L("menu_settings")) {
        openWindow(id: "settings")
    }
    .keyboardShortcut(",", modifiers: .command)
}
```

`openWindow` is the existing `@Environment(\.openWindow)` of the struct.
`Window` scenes are single-instance, so a second ⌘, brings the existing
window forward.

**`en.lproj/Localizable.strings`, `zh-Hant.lproj/Localizable.strings`,
`ja.lproj/Localizable.strings`** — one new key each, in the menu block
next to `menu_main_window`:

| Key | en | zh-Hant | ja |
|---|---|---|---|
| `menu_settings` | `Settings…` | `設定…` | `設定…` |

**`macOS/Free/Views/SettingsView.swift`** — unchanged (the
`.frame(minWidth: 420, minHeight: 320)` is the C3 minimum; the
`.navigationTitle(L("nav_title_settings"))` remains the window title).

**Docs (at green):**

| Doc | Change |
|---|---|
| `development_guide.md` | §9.7 window table: add row `Settings` / `Window("Settings", id: "settings")` / `settings` |
| `implementation_guide_swift.md` | §6.1 scene example: the `Settings { … }` block replaced by the `Window("Settings", id: "settings")` block above (modifiers as in source) |
| `module_boundary.md` | §4.9(d): "the Settings scene" → "the Settings window scene" (wording only; the injection is unchanged) |
| `api_reference.md` | `SettingsStore` entry: same wording change as module_boundary |
| `user_guide.md` | §Settings: one sentence — the window opens showing every section and can be resized freely |

**Docs (at close-out):** this spec (status ticks, execution amendments),
`HarmoniaPlayer_development_plan.md` (slice table tick, v1.0.1 row tick),
`slice_12_micro.md` (Slice 22-A re-measurement note).

No `architecture.md` change (the view list is unchanged; no HarmoniaCore
surface is touched → the 5-area audit does not apply). No new or removed
`.swift` file; no persistence key (the frame autosave is AppKit's, keyed
by the scene id, not an app key).

### Acceptance Criteria

1. AC1: `grep -n "Settings {" App/HarmoniaPlayer/HarmoniaPlayer/macOS/Free/HarmoniaPlayerApp.swift`
   has no match; `grep -n 'Window("Settings", id: "settings")'` on the same
   file matches exactly one line; `grep -n 'replacing: .appSettings'` on
   `HarmoniaPlayerCommands.swift` matches exactly one line; `grep -c
   '"menu_settings"'` is 1 in each of the three `Localizable.strings`.
2. AC2 (manual, English pack): launch the app; HarmoniaPlayer → Settings…
   opens a window titled "Settings"; ⌘, with the main window key opens the
   same window (one Settings window in the Window list); the app menu
   holds exactly one "Settings…" item.
3. AC3 (manual, each of en / zh-Hant / ja): on first open after
   `defaults delete io.github.oneofwolvesbilly.HarmoniaPlayer "NSWindow Frame settings"`
   (or a fresh container), the window is 720 × 680 pt and shows the
   Playlist, Mini Player, ReplayGain, and Language sections with no
   vertical scroll bar.
4. AC4 (manual): the zoom and minimize buttons are enabled; dragging the
   bottom-right corner enlarges the window to at least 1200 × 900 pt and
   shrinks it to 420 × 320 pt and no further; at 420 × 320 the vertical
   scroll bar is present and the form scrolls to the Language section.
5. AC5 (manual): resize the window to a non-default size, close it with
   ⌘W, reopen with ⌘,: the window returns at the resized frame; quit and
   relaunch: Settings is not open at launch (C4), and ⌘, reopens it at
   the remembered frame.
6. AC6 (manual): the Window menu lists no "Settings" item (C2); the
   Equalizer (⌘⌥E), Mini Player (⇧⌘M) and main-window items behave as
   before.
7. AC7: full ⌘U suite green at 563 passed / 5 skipped / 0 failed unit
   (the 139b90b count, unchanged — no test is added or removed) and 9
   UITests passed, including `testSettingsWindow_OpensViaMenu` and
   `testAllowDuplicateTracksToggle_ExistsInSettings`.
8. AC8: `HarmoniaPlayerApp.swift` 14 and `HarmoniaPlayerCommands.swift` 0
   warnings on a clean build (C6); the re-measurement note lands in
   `slice_12_micro.md` with the close-out.
9. AC9: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the slice's added
   `.swift` lines returns no forbidden match.
10. AC10: every doc in the "Docs (at green)" table has been read in full
    and cross-checked against source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

1. `BL-22A-01` — `SettingsView.applyLanguageAndRestart` presents its
   "Restart Required" prompt with `NSAlert` and hard-coded English
   strings; the project's other prompts use SwiftUI `.alert` with
   localised keys (`ContentView`, `EQView`). Four more `NSAlert` sites
   exist (`HarmoniaPlayerCommands` ×2, `PlaylistView` ×2). Target: one
   pre-Pro slice covering all five sites (development plan, pre-Pro
   candidates: "Alert presentation"), numbered when it opens.

### Files

- UI / scenes: modify `macOS/Free/HarmoniaPlayerApp.swift` (Settings
  scene block only), `macOS/Free/Views/HarmoniaPlayerCommands.swift`
  (one new `CommandGroup`)
- Localisation: modify `en.lproj/Localizable.strings`,
  `zh-Hant.lproj/Localizable.strings`, `ja.lproj/Localizable.strings`
  (one key each)
- Tests: none added or changed (see TDD matrix)
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change
- Docs at green: `development_guide.md`, `implementation_guide_swift.md`,
  `module_boundary.md`, `api_reference.md`, `user_guide.md`
- Docs at close-out: this spec, `HarmoniaPlayer_development_plan.md`,
  `slice_12_micro.md`

### TDD matrix

No unit-testable rows. The change is scene and command declaration: the
window's resizability is AppKit runtime state of a window SwiftUI
creates, the menu item is a `Commands` entry, and neither has logic the
unit target can instantiate without a running `App`. The two existing
UITests that open Settings through the app menu and look for the window
and its toggle are the automated regression check (AC7); XCUITest has no
window-resize API, so the resize behaviour is verified manually (AC3–AC5).
A unit test here could only assert fixture state or a language
guarantee.

### Implementation notes

- Mechanism: `WindowResizability.automatic` gives `Settings` scenes the
  `contentSize` strategy and every other scene `contentMinSize` (SwiftUI
  doc comments, macOS 27.2 SDK); on macOS 26.6.2 the `Settings` window is
  additionally created without the resizable style flag, which no scene
  modifier changes. A `Window` scene has none of this: it is the same
  construction as the Equalizer window, which resizes today.
- `CommandGroup(replacing: .appSettings)` is the placement SwiftUI uses
  for its own Settings… item (doc comment: "Placement for commands that
  expose app settings and preferences"); replacing it, not adding after
  it, keeps a single item and a single ⌘, owner.
- `.defaultSize` applies only to the first open; afterwards AppKit's frame
  autosave for the scene id (`NSWindow Frame settings` in the container
  defaults) wins, which is what AC5 checks. The `Settings` scene's old
  autosave entry (`NSWindow Frame com_apple_SwiftUI_Settings_window`) is
  left in place — it is no longer read.
- The 720 × 680 default was chosen from the measured form: ≈ 573 pt of
  content at 900 pt width plus the 32 pt title bar, with room for the
  captions to wrap at the narrower width. If AC3 shows a scroll bar in
  any language pack, the height is raised by a spec amendment before the
  code commit; it is not tuned silently.
- Manual recipe: only one HarmoniaPlayer instance may run at a time (the
  App Store build and the Xcode build share the bundle ID and
  `playlists.json`). Language is switched in Settings → Language (restart
  prompt); the AC3 check is repeated per pack.
- Token discipline: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` on the added
  lines before the commit.

Execution amendments (recorded at close-out):

- Red set empty, as the matrix states; green is the scene block, the
  `CommandGroup`, the three strings entries, and the five living-doc
  edits, in one commit.
- AC7 on a clean build: 572 passed / 5 skipped / 0 failed = unit 563 / 5 /
  0 plus the 9 UITests, both Settings UITests included.
- AC8: deduplicated `warning:` lines on the clean build — app target 32
  (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
  `AppDelegate.swift` 2), `HarmoniaPlayerCommands.swift` 0; unchanged.
- AC2 observed: the app menu holds one "Settings…" item; the menu click
  and ⌘, open the same single window. The app menu is titled
  "Harmonia Player" (the product name), not "HarmoniaPlayer" as the Goals
  and AC2 write it; the user guide sentence edited by this slice uses the
  product name. ⌘, posted through System Events `keystroke ","` does not
  reach the app, while a `key code 43` press with the command modifier
  does; a physical ⌘, behaves like the latter.
- AC3 observed in en, zh-Hant, ja: first open 720 × 680 pt, no scroll bar,
  all four sections and the bottom card visible.
- AC4 observed: zoom and minimize enabled; resize to 1200 × 900 accepted
  once the window was moved to the top of the screen (at its default
  position the screen edge clipped the height to 854); shrinking stops at
  a window frame of 420 × 352 pt, which is the 420 × 320 content minimum
  plus the 32 pt title bar, and the vertical scroll bar is present there.
- AC5 observed: 800 × 750 restored after ⌘W / ⌘, and after quit /
  relaunch; Settings not open at launch; frame stored under
  `NSWindow Frame settings`. The old
  `NSWindow Frame com_apple_SwiftUI_Settings_window` entry stays unread.
- AC6 observed: Window menu = Minimize … Bring All to Front, Arrange in
  Front, Main Window, Mini Player, Equalizer; no Settings item; ⌘⌥E opens
  the Equalizer as before.
- AC10 full-read audit found three pre-existing drifts outside this
  slice's frozen scope, left for a documentation pass:
  `api_reference.md` §5.11 says Commands receive no SwiftUI environment,
  while `HarmoniaPlayerCommands` has read `@Environment(\.openWindow)`
  since the Window-menu slice; the `user_guide.md` menu sketch omits the
  app menu; the `HarmoniaPlayerCommands.swift` header comment lists only
  Add Files…, Undo/Redo and Playback, omitting the Window items and the
  new Settings… item.
