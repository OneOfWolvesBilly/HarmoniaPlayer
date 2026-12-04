# Slice 23 Micro-slices Specification

## Purpose

The player panel (the right column of the main window) stacks the album
art, the track labels, the seek slider, the transport controls, the mode
buttons, the volume slider, and the status label in one vertical column.
Its three utility controls — the lyrics toggle, the Equalizer button, and
the "more" menu — are not part of that column: they are laid over the
whole panel in a `ZStack` anchored at the top-trailing corner. Because the
art is sized to the panel's width, its top-right corner is where the
three controls sit, so the controls cover a corner of the artwork.

This slice moves the utility controls into the column as its first row,
above the album art, so they can never be drawn over the artwork at any
panel size. The row shows a single "more" button at rest; clicking it
expands the row leftwards to reveal, from left to right, the lyrics
toggle, the Equalizer button, and a Mini Player button; clicking it again
collapses the row, and the row also collapses by itself once the pointer
has been away from it for a user-adjustable delay (default 3 s, set in
Settings). The Mini Player action, today an item inside the "more" menu,
becomes a plain button; the menu is retired. The controls' actions, tint
rules, tooltips, and enabled rules are unchanged, and the Mini Player
window itself is untouched.

## Slice 23 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 23-A | Utility controls in an expandable row above the album art | Free | ✅ |
| 23-B | Auto-collapse after a pointer-away delay, adjustable in Settings | Free | ✅ |

### Goals

- No utility control is ever drawn over the album art or the placeholder,
  at any main-window size from the 620 × 480 minimum up, collapsed or
  expanded.
- At rest the row shows only the "more" button, at the panel's trailing
  edge; one click expands the row to the left with lyrics, Equalizer, and
  Mini Player buttons in that order; a second click collapses it.
- Expanding or collapsing never changes the row's height, so the album
  art and everything below it stay where they are.
- An expanded row collapses on its own once the pointer has stayed off
  the row for the configured delay; while the pointer is on the row it
  never collapses by itself.
- The delay defaults to 3 s and is adjustable in Settings, in a section
  of its own; the slider's far-right stop is "Never", which turns the
  auto-collapse off so only the "more" button collapses the row.
- The lyrics toggle and Equalizer button keep their action, icon, tint
  rule, tooltip, enabled rule, and accessibility identifier; the Mini
  Player button opens the Mini Player exactly as the retired menu item
  did.

### Out of Scope

- The album art flashing dark while the volume is adjusted → the next
  v1.0.1 item, its own slice (development plan, v1.0.1 contents).
- The Mini Player window (`MiniPlayerView`, its scene, its Settings
  section) → untouched.
- Showing the controls on pointer hover (hidden at rest) → rejected for
  this item (a hidden control the user cannot find); no destination.
- Placing the controls beside the track title, or in a window toolbar →
  rejected designs for this item; no destination.
- Persisting the expanded / collapsed state across launches → not done;
  the row starts collapsed on every main-window open. No destination.
- Collapsing on a click outside the row, or right after an action → not
  done; the delay and the "more" button are the only collapse paths. No
  destination.
- A separate on/off switch for the auto-collapse → not added; the
  slider's "Never" stop is the off state (C9). No destination.
- Putting the delay in `SettingsStore` with a unit-tested persistence
  path → not done; the value is a view preference read by two views, and
  follows the `@AppStorage` precedent of the Mini Player preferences
  (`hp.marqueeSpeed`, `hp.marqueePause`, `hp.miniPlayerAlwaysOnTop`). No
  destination.
- A menu item or keyboard shortcut for the lyrics toggle → BL-23A-01
  (Deferred Backlog).
- A tooltip or localised label for the "more" button → none today, none
  added. No destination.
- Re-tuning the column's other spacings, the 20 pt panel padding, or the
  `ContentView` column widths → unchanged.
- Stripping the slice tokens that remain in other view files
  (`EQView.swift`, `LyricsPanel.swift`, `FileInfoView.swift`) → the files
  are not touched here; they are cleaned when a slice next edits them, per
  the Slice 10 rule that excluded them from the sweep.

### Constraints

- **C1 — One column, no overlay.** `PlayerView.body` is a single
  `VStack`; the `ZStack(alignment: .topTrailing)` is removed. The utility
  row is the column's first row, an `HStack` given
  `.frame(maxWidth: .infinity, alignment: .trailing)`, inset by the
  column's existing `.padding(20)` and separated from the art by the
  column's existing `spacing: 16`. The row carries no padding of its own
  (the old `.padding(12)` goes with the `ZStack`).
- **C2 — Constant row height.** The "more" button is always in the row;
  the three expandable buttons use the same 16 pt icon font, so the row's
  height is the same collapsed and expanded and the art never moves.
- **C3 — Expansion is view state.** One `@State private var
  isUtilityRowExpanded = false`; the three buttons are inserted with
  `if isUtilityRowExpanded` and a `.move(edge: .trailing)` + `.opacity`
  transition, animated with `.easeOut(duration: 0.2)`. Collapsed, they
  are not in the hierarchy (no hit area, no accessibility element).
- **C4 — Order and identifiers.** Expanded, left to right: lyrics toggle
  (`lyrics-toggle`), Equalizer (`equalizer-button`), Mini Player
  (`mini-player-button`, new), "more" (`more-button`, new). Spacing 8, as
  today.
- **C5 — "More" is a toggle button.** A plain `Button` with
  `ellipsis.circle` collapsed and `ellipsis.circle.fill` expanded (the
  lyrics toggle's filled-when-active convention), `.secondary` tint,
  `.buttonStyle(.plain)`. The `Menu` and `.menuStyle(.borderlessButton)`
  are removed.
- **C6 — Mini Player button.** Icon `rectangle.compress.vertical` (the
  retired menu item's icon), `.secondary` tint, `.help(L("menu_mini_player"))`
  (the existing key), action `openWindow(id: "mini-player")`, always
  enabled, like the menu item was.
- **C7 — Drop target unchanged.** `.dropDestination(for: URL.self)` stays
  on the outermost view of `body` (now the `VStack`), so a `.lrc` dropped
  anywhere on the panel, utility row included, still attaches.
- **C8 — Pointer-away timer.** The auto-collapse countdown runs only
  while the row is expanded **and** the pointer is not over the row
  (`.onHover` on the row `HStack`). Pointer enters the row → the countdown
  is cancelled; pointer leaves → a fresh countdown starts; the "more"
  button collapsing the row, or the view disappearing, cancels it. The
  countdown is a `Task` sleeping the delay, in the pattern of
  `volumeLabelHideTask` in the same file; collapse uses the C3 animation.
  No `NSTrackingArea` or other AppKit bridging.
- **C9 — Delay storage, "Never" at the far right.**
  `@AppStorage("hp.utilityRowCollapseDelay")`, `Double`, default `3.0`,
  read by `PlayerView` and bound by `SettingsView`. The Settings slider
  runs 1.0 … 10.5 in 0.5 steps: stops up to 10.0 are seconds, and the
  last stop (any stored value above 10) is "Never" — `PlayerView`
  schedules no countdown for it. The sentinel is the stored value
  itself; no second key. A change in Settings applies to the next
  countdown without relaunch.
- **C10 — Settings placement.** A new `Section` headed by
  `settings_section_player`, placed after the Playlist section and before
  the Mini Player section, holding the delay slider (label on the left,
  value on the right — `"%.1f s"` for seconds, the "Never" string for
  the last stop — `Slider` below, as the Mini Player sliders are laid
  out) and a right-aligned reset button that reuses the existing
  `settings_marquee_reset` key ("Reset to Defaults") and returns 3.0.
- **C11 — Localised strings.** Three new keys, present in `en`,
  `zh-Hant`, and `ja`: `settings_section_player`,
  `settings_utility_row_collapse_delay`, and
  `settings_utility_row_collapse_never`, read through `SettingsView`'s
  `L()` helper.
- **C12 — Settings window still fits.** At the Slice 22 default
  720 × 680 pt first-open size, the form shows every section with no
  vertical scroll bar in each of the three language packs; if the new
  section breaks this, the default height is raised by a spec amendment
  before the code commit, not tuned silently.
- **C13 — Token discipline on moved lines.** The Equalizer button's
  comment `// Equalizer — opens the EQ window (Slice 9-K commit 7-A).`
  is moved by this slice and re-enters the diff; it is rewritten as
  `// Equalizer — opens the EQ window.` No other comment text changes
  except those named in Scope.
- **C14 — Warning baseline.** `PlayerView.swift` and `SettingsView.swift`
  build with zero warnings before and after the change (their Slice 19-A
  and Slice 16-A measurements in `slice_12_micro.md`).

### Dependencies

- 23-B depends on 23-A (the row it collapses). They are implemented in
  order in one red / green round and land in one code commit.

### Release

Ships in **v1.0.1**; the release's contents are listed in the development
plan's Version Targets section (§11.18 at the time of writing — the number
moves as slices open and is fixed to its final location when v1.0.1
ships).

---

## Slice 23-A: Expandable utility row above the album art ✅

### Goal

Lay the utility controls out as a collapsible first row of the player
column so they stop covering the album art and show only one button at
rest.

### Scope (FROZEN as of spec commit)

**`Shared/Views/PlayerView.swift`** — one new state, after
`volumeLabelHideTask`:

```swift
/// `true` while the utility row shows the lyrics, Equalizer, and Mini
/// Player buttons; toggled by the "more" button.
@State private var isUtilityRowExpanded = false
```

`body` becomes:

```swift
var body: some View {
    VStack(spacing: 16) {
        utilityRowView
        albumArtView
        metadataView
        seekSliderView
        transportControlsView
        modeControlsView
        volumeSliderView
        statusLabelView
    }
    .padding(20)
    // Drag-and-drop lyrics attach: a `.lrc` file dropped anywhere on
    // the player panel attaches to the current track. Acceptance is
    // decided by the store (`.lrc` extension + a current track).
    .dropDestination(for: URL.self) { urls, _ in
        … unchanged …
    }
}
```

A new private computed property before `// MARK: - Album Art`:

```swift
// MARK: - Utility Row

/// "More" button at the trailing edge; when expanded, the lyrics
/// toggle, Equalizer, and Mini Player buttons slide in to its left.
private var utilityRowView: some View {
    HStack(spacing: 8) {
        if isUtilityRowExpanded {
            Group {
                // Lyrics toggle — … existing comment and Button, unchanged …

                // Equalizer — opens the EQ window.
                // … existing comment lines and Button, unchanged …

                // Mini Player — opens the Mini Player window.
                Button {
                    openWindow(id: "mini-player")
                } label: {
                    Image(systemName: "rectangle.compress.vertical")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L("menu_mini_player"))
                .accessibilityIdentifier("mini-player-button")
            }
            .transition(.move(edge: .trailing).combined(with: .opacity))
        }

        // More — expands or collapses the row.
        Button {
            withAnimation(.easeOut(duration: 0.2)) {
                isUtilityRowExpanded.toggle()
            }
        } label: {
            Image(systemName: isUtilityRowExpanded
                  ? "ellipsis.circle.fill"
                  : "ellipsis.circle")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("more-button")
    }
    .frame(maxWidth: .infinity, alignment: .trailing)
}
```

(23-B adds the `onHover` / countdown wiring to this property and to the
"more" button's action; see 23-B Scope.)

The `ZStack`, the `// Top-trailing controls` comment, the row's
`.padding(12)`, the `Menu`, and `.menuStyle(.borderlessButton)` /
`.fixedSize()` are removed. The file's doc comment list ("Displays:")
gains "- Utility row: more button, expanding to lyrics, Equalizer, Mini
Player"; the `DESIGN NOTES` header gains one line after the album-art
note: "The utility controls form the column's first row above the album
art; only the more button is shown until it is clicked." No other
property, modifier, or string changes.

**`HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift`** — one new test in
a new `// MARK: - Utility Row Tests` section after the Mode Control tests
(see TDD matrix).

**Docs (at green):**

| Doc | Change |
|---|---|
| `user_guide.md` | §Interface overview "Now Playing area" bullet gains "a more button (…) above the artwork that expands to lyrics, Equalizer, and Mini Player buttons"; §Lyrics first paragraph: "Click the **speech-bubble button** in the top-right of the Now Playing area to open the Lyrics panel … The button is always visible and is disabled when no track is loaded." → "Click the **more button (…)** above the album artwork, then the **speech-bubble button** that appears, to open the Lyrics panel … The speech-bubble button is disabled when no track is loaded."; §Mini Player first sentence gains "or the Mini Player button in the Now Playing area's expanded more row" after the Window → Mini Player mention |
| `api_reference.md` | `EQCoordinator` entry: "`PlayerView`'s toolbar EQ button" → "`PlayerView`'s Equalizer button" (the control is not a toolbar item) |
| `slice_09_micro.md` | 9-R §4 "persistent visibility" paragraph: one appended sentence — "Revised by Slice 23-A: the lyrics toggle sits in the player's utility row and is shown while that row is expanded; the disabled rule is unchanged." |

**Docs (at close-out):** this spec (status ticks, execution amendments),
`HarmoniaPlayer_development_plan.md` (new §11 section, v1.0.1 row
reworded and ticked), `slice_12_micro.md` (Slice 23 re-measurement
note).

No `architecture.md`, `module_boundary.md`, `development_guide.md`, or
`implementation_guide_swift.md` change: the view list, the stores each
view reads, and the project tree are unchanged, and none of them
describes the panel's internal layout. No HarmoniaCore surface is
touched, so the 5-area audit does not apply. No new or removed `.swift`
file.

### Acceptance Criteria

1. AC1: on `Shared/Views/PlayerView.swift`, `grep -c "ZStack(alignment: .topTrailing)"`
   is 0; `grep -c "Menu {"` is 0; `grep -c "utilityRowView"` is 2;
   `grep -c '"more-button"'` and `grep -c '"mini-player-button"'` are 1
   each; `grep -c "Slice 9-K"` is 0 (C13).
2. AC2: `testMoreButton_ExpandsUtilityRowAboveAlbumArt` (TDD matrix)
   fails on the pre-slice build (no `more-button`) and passes on the
   post-slice build.
3. AC3 (manual, English pack, no track loaded): at the main window's
   620 × 480 minimum, the row above the placeholder square shows only
   the "…" icon at the right; the square starts below it with nothing
   drawn over it. Click "…": lyrics (disabled look), Equalizer, and Mini
   Player icons slide in from the right, in that order left to right,
   and the square does not move. Click "…" again: they slide out, the
   square does not move.
4. AC4 (manual, a track with embedded artwork playing): at the default
   window size and after dragging the window to at least 1400 × 900 pt,
   the artwork is a centred square whose top edge is below the utility
   row; expanded or collapsed, no icon touches the artwork.
5. AC5 (manual, expanded): the lyrics toggle opens and closes the lyrics
   column and shows the filled icon while open; the Equalizer button
   opens the Equalizer window and its tint follows the EQ enabled state;
   the Mini Player button opens the Mini Player and the main window
   closes, as Window → Mini Player does. Dropping a `.lrc` file on the
   utility row attaches it to the current track (C7).
6. AC6 (manual): close the main window and reopen it via Window → Main
   Window: the row is collapsed.
7. AC7: `PlayerView.swift` 0 warnings on a clean build (C14).
8. AC8: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the sub-slice's
   added `.swift` lines returns no forbidden match.
9. AC9: every doc in the "Docs (at green)" table has been read in full
   and cross-checked against source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

1. `BL-23A-01` — the lyrics toggle has no menu item or keyboard shortcut
   (the Equalizer has ⌥⌘E, the Mini Player ⇧⌘M), so with the row
   collapsed the lyrics column takes two clicks to open and cannot be
   opened from the keyboard. Target: the lyrics-panel context-menu
   candidate or a Window-menu addition, pre-Pro milestone, numbered when
   it opens.

### Files

- UI: modify `Shared/Views/PlayerView.swift` (`body`, one `@State`, new
  `utilityRowView`, the `Menu` → Button change, two header lines, one
  comment per C13)
- Tests: modify `HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift` (one
  new test)
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change
- Docs at green: `user_guide.md`, `api_reference.md`, `slice_09_micro.md`
- Docs at close-out: this spec, `HarmoniaPlayer_development_plan.md`,
  `slice_12_micro.md`

### TDD matrix

| Test | Given | When | Then | Test File Decision |
|---|---|---|---|---|
| `testMoreButton_ExpandsUtilityRowAboveAlbumArt` | App launched (English pack), main window clicked; no track loaded | `more-button` exists within 5 s; `lyrics-toggle` does not exist; `more-button` is clicked | `lyrics-toggle`, `equalizer-button`, `mini-player-button` exist within 2 s, their `frame.minX` increase in that order, and `more-button.frame.maxY <= album-art.frame.minY` | Extend `HarmoniaPlayerUITests.swift` |

The SUT is the assembled `PlayerView` hierarchy as the accessibility
tree exposes it: the expansion and the frames are only observable from
the UI test target, so the unit target has no row. `album-art` is
queried as `app.descendants(matching: .any)["album-art"]`, because the
identifier sits on a `GeometryReader` whose element type (image vs.
group) is decided by SwiftUI at runtime; the first red run records which
type it resolves to, and the query is narrowed in the same commit only
if the `.any` form is flaky. The test's pointer rests on `more-button`
after the click, so the 23-B countdown does not run during its 2 s
window. No unit test is added or changed.

### Implementation notes

- The overlap today: `albumArtView` is `.aspectRatio(1, contentMode: .fit)`
  inside the column, so at the panel's 320–380 pt widths the art fills the
  column width and its top-right corner coincides with the `ZStack`'s
  top-trailing anchor, 12 pt in from the edge; the controls (16 pt icons)
  land on the artwork.
- Moving the row into the column costs the art about 16 pt (row) + 16 pt
  (spacing) of height; at the 480 pt window minimum the art is about
  100 × 100 pt (about 132 today) because it shrinks to the remaining
  height (`min(width, height)` in `albumArtView`). In a screen-height
  window the art is width-bound at 280 pt and the surplus height becomes
  blank space above and below it, as today.
- The controls were 12 pt from the panel's edges; as a column row they are
  20 pt in, like every other row (C1).
- Expanded width: four 16 pt icons plus three 8 pt gaps ≈ 90 pt, well
  inside the 280 pt the column has at its 320 pt minimum.
- Collapsed, the three buttons are out of the hierarchy (C3), so the
  existing UITests, which never reference them, are unaffected; the
  keyboard paths ⌥⌘E and ⇧⌘M are unchanged.
- Token discipline: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` on the added
  lines before the commit (C13 is the one known match to remove).
- Manual recipe: only one HarmoniaPlayer instance may run at a time (the
  App Store build and the Xcode build share the bundle ID and
  `playlists.json`).

Execution amendments (recorded at close-out):

- Red set: `testMoreButton_ExpandsUtilityRowAboveAlbumArt` failed on the
  pre-slice build (no `more-button`); green in commit 6552086 together
  with 23-B.
- The row is not a `utilityRowView` computed property of `PlayerView`
  but a `private struct UtilityRowView: View` at the end of
  `PlayerView.swift`, placed as `UtilityRowView()` first in the column.
  Its state is `isExpanded`, `isHovered`, `collapseTask`,
  `collapseDelay`, and its helper is `scheduleCollapse()`. Reason, found
  in manual acceptance: with the state on `PlayerView`, toggling the row
  re-evaluated the whole `body`, and `albumArtView` re-decoded its
  `NSImage(data:)` inside the toggle's animation, so the art went black
  for a frame (commit ab64647). AC1's `grep -c "utilityRowView"` = 2 is
  replaced by `grep -c "UtilityRowView"` = 2 (declaration and use).
- C2 corrected: a common 16 pt font does not give a common height. The
  four symbols measure 18 (`ellipsis.circle`), 19 (`text.bubble`), 16
  (`slider.vertical.3`) and 22 pt (`rectangle.compress.vertical`) tall at
  16 pt, so the row grew 4 pt on expand and pushed the art down. The
  row's `HStack` carries `.frame(maxWidth: .infinity, minHeight: 22,
  maxHeight: 22, alignment: .trailing)` (commit cdbe43b).
- C5 addition: the "more" button's symbol swap uses
  `.contentTransition(.symbolEffect(.replace))`; the default cross-fade
  showed as a flash on every click (commit 4e80b8a).
- AC3–AC6 observed by Chen on `main` at cdbe43b: the three buttons slide
  in and out in the specified order, the art does not move and nothing is
  drawn over it, all three buttons act, the row is collapsed on reopen.
- AC7 on a clean build: `PlayerView.swift` 0 warnings.
- AC9 full-read audit found pre-existing drifts outside this slice's
  frozen scope, left for a documentation pass: the `user_guide.md`
  main-window diagram shows artwork beside the title, an "Album Name"
  line, and modes/volume on the transport row, and lacks the "…" button;
  `user_guide.md` names a "System (follow macOS)" language entry that
  `languageOptions` does not have; the Mini Player settings labels and
  the encoding list in `user_guide.md` differ from the strings;
  `HarmoniaPlayerCommands.swift:109` says ⌘M for ⇧⌘M;
  `api_reference.md`'s `hp.marqueeSpeed` / `hp.marqueePause` rows omit
  `MiniPlayerView.MarqueeSettingsPopover`; the `EQCoordinator.swift`
  header omits `PlayerView`'s `@EnvironmentObject`;
  `HarmoniaPlayerApp.swift:116` still says "PlayerView's EQ toolbar
  button".

---

## Slice 23-B: Auto-collapse after a pointer-away delay ✅

### Goal

Collapse the expanded utility row by itself once the pointer has been
off the row for a delay the user can set in Settings, so the three
buttons do not stay out after use.

### Scope (FROZEN as of spec commit)

**`Shared/Views/PlayerView.swift`** — three new properties after
`isUtilityRowExpanded`:

```swift
/// Seconds the pointer must stay off the expanded utility row before it
/// collapses on its own; above 10 means never. Set in Settings.
@AppStorage("hp.utilityRowCollapseDelay") private var utilityRowCollapseDelay: Double = 3.0

/// `true` while the pointer is over the utility row; no countdown runs
/// while it is.
@State private var isUtilityRowHovered = false

/// Countdown that collapses the utility row; cancelled whenever the
/// pointer returns to the row or the row is collapsed by hand.
@State private var utilityRowCollapseTask: Task<Void, Never>? = nil
```

`utilityRowView` gains, after `.frame(maxWidth: .infinity, alignment:
.trailing)`:

```swift
.onHover { hovering in
    isUtilityRowHovered = hovering
    if hovering {
        utilityRowCollapseTask?.cancel()
    } else if isUtilityRowExpanded {
        scheduleUtilityRowCollapse()
    }
}
.onDisappear { utilityRowCollapseTask?.cancel() }
```

The "more" button's action becomes:

```swift
utilityRowCollapseTask?.cancel()
withAnimation(.easeOut(duration: 0.2)) {
    isUtilityRowExpanded.toggle()
}
if isUtilityRowExpanded && !isUtilityRowHovered {
    scheduleUtilityRowCollapse()
}
```

(The pointer is on the "more" button when it is clicked, so the `if`
normally does not fire; it covers a keyboard-driven activation.)

A new private method in `// MARK: - Helpers`:

```swift
/// Starts the pointer-away countdown; collapses the row when it ends.
/// Does nothing when the delay is set to "Never" (above 10 s).
private func scheduleUtilityRowCollapse() {
    utilityRowCollapseTask?.cancel()
    guard utilityRowCollapseDelay <= 10 else { return }
    utilityRowCollapseTask = Task {
        try? await Task.sleep(for: .seconds(utilityRowCollapseDelay))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            isUtilityRowExpanded = false
        }
    }
}
```

The `DESIGN NOTES` line added by 23-A is extended: "… only the more
button is shown until it is clicked, and the row collapses by itself
once the pointer has been off it for `hp.utilityRowCollapseDelay`
seconds."

**`macOS/Free/Views/SettingsView.swift`** — one new `@AppStorage` after
`alwaysOnTop`:

```swift
@AppStorage("hp.utilityRowCollapseDelay") private var utilityRowCollapseDelay: Double = 3.0
```

and one new `Section` between the Playlist and Mini Player sections:

```swift
Section {
    VStack(alignment: .leading, spacing: 4) {
        HStack {
            Text(L("settings_utility_row_collapse_delay"))
            Spacer()
            Text(utilityRowCollapseDelay > 10
                 ? L("settings_utility_row_collapse_never")
                 : String(format: "%.1f s", utilityRowCollapseDelay))
                .monospacedDigit()
                .foregroundStyle(Color.secondary)
        }
        Slider(value: $utilityRowCollapseDelay, in: 1...10.5, step: 0.5)
            .accessibilityIdentifier("utility-row-collapse-delay-slider")
    }

    HStack {
        Spacer()
        Button(L("settings_marquee_reset")) {
            utilityRowCollapseDelay = 3.0
        }
        .accessibilityIdentifier("utility-row-collapse-reset-button")
    }
} header: {
    Text(L("settings_section_player"))
}
```

**`en.lproj/Localizable.strings`, `zh-Hant.lproj/Localizable.strings`,
`ja.lproj/Localizable.strings`** — three new keys each, in the settings
block after `settings_allow_duplicates_desc`:

| Key | en | zh-Hant | ja |
|---|---|---|---|
| `settings_section_player` | `Now Playing` | `播放面板` | `再生パネル` |
| `settings_utility_row_collapse_delay` | `Collapse more controls after` | `更多控制鈕自動收合` | `その他のコントロールを自動で閉じる` |
| `settings_utility_row_collapse_never` | `Never` | `永不` | `しない` |

**`HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift`** — one new test in
the `// MARK: - Utility Row Tests` section (see TDD matrix).

**Docs (at green):**

| Doc | Change |
|---|---|
| `api_reference.md` | Persistence table: new row `hp.utilityRowCollapseDelay` / `Double` (seconds, default 3.0; above 10 = never) / `@AppStorage` (`SettingsView` / `PlayerView`) after the `hp.miniPlayerAlwaysOnTop` row |
| `user_guide.md` | §Interface overview "Now Playing area" bullet: "… expands to lyrics, Equalizer, and Mini Player buttons" gains "and folds back up a few seconds after the pointer leaves it"; §Settings: new subsection "Now Playing" between Playlist and Mini Player — "**Collapse more controls after** — how long the expanded more row stays open once the pointer leaves it (1–10 s, default 3 s; drag to the far right for Never)" |

**Docs (at close-out):** as 23-A.

No `module_boundary.md` change: `@AppStorage` is not a store, and the
view-to-store reads are unchanged.

### Acceptance Criteria

1. AC1: `grep -c '"hp.utilityRowCollapseDelay"'` is 1 in
   `PlayerView.swift` and 1 in `SettingsView.swift`; `grep -c
   '"settings_section_player"'`, `grep -c
   '"settings_utility_row_collapse_delay"'`, and `grep -c
   '"settings_utility_row_collapse_never"'` are 1 in each of the three
   `Localizable.strings`; `grep -c "scheduleUtilityRowCollapse"` in
   `PlayerView.swift` is 3 (declaration, `onHover`, "more" action).
2. AC2: `testUtilityRow_CollapsesAfterPointerLeaves` (TDD matrix) fails
   on the 23-A-only build (the row stays expanded) and passes on the
   post-slice build.
3. AC3 (manual, default delay): click "…", keep the pointer on the row
   for 10 s: the row stays expanded. Move the pointer onto the playlist
   table: the row collapses about 3 s later. Click "…", move the pointer
   off, move it back onto the row within 3 s: no collapse; move it off
   again: collapse about 3 s after that second leave.
4. AC4 (manual): with the row expanded and the pointer off it, click
   "…" before the delay ends: the row collapses at once and does not
   animate a second time when the old countdown would have ended.
5. AC5 (manual): open Settings; the "Now Playing" section sits between
   Playlist and Mini Player and shows the slider at 3.0 s; set it to
   1.0 s: the next pointer-away collapse takes about 1 s; set 10.0 s:
   about 10 s; drag to the far right: the value reads "Never", and an
   expanded row stays expanded for 30 s with the pointer off it, until
   "…" is clicked; "Reset to Defaults" returns 3.0 s. Quit and relaunch:
   the slider shows the last value, including "Never".
6. AC6 (manual, each of en / zh-Hant / ja): the Settings window at its
   720 × 680 first-open size shows all five sections with no vertical
   scroll bar (C12); the two new strings read in the pack's language.
7. AC7 (manual): click "…", then click the Mini Player button while the
   countdown is not running: the Mini Player opens and no crash or
   console error follows when the main window closes (`onDisappear`
   cancels the task).
8. AC8: full ⌘U suite green: 563 passed / 5 skipped / 0 failed unit (the
   Slice 22-A count, unchanged) and 11 UITests passed (the 9 existing
   plus the two added by this slice).
9. AC9: `PlayerView.swift` and `SettingsView.swift` 0 warnings on a
   clean build (C14); the re-measurement note lands in
   `slice_12_micro.md` with the close-out.
10. AC10: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the sub-slice's
    added `.swift` lines returns no forbidden match.
11. AC11: every doc in the "Docs (at green)" table has been read in full
    and cross-checked against source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

None.

### Files

- UI: modify `Shared/Views/PlayerView.swift` (three properties, the
  `onHover` / `onDisappear` modifiers, the "more" action, one helper, one
  header line); modify `macOS/Free/Views/SettingsView.swift` (one
  `@AppStorage`, one `Section`)
- Localisation: modify `en.lproj/Localizable.strings`,
  `zh-Hant.lproj/Localizable.strings`, `ja.lproj/Localizable.strings`
  (three keys each)
- Tests: modify `HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift` (one
  new test)
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change
- Docs at green: `api_reference.md`, `user_guide.md`
- Docs at close-out: as 23-A

### TDD matrix

| Test | Given | When | Then | Test File Decision |
|---|---|---|---|---|
| `testUtilityRow_CollapsesAfterPointerLeaves` | App launched with `-hp.utilityRowCollapseDelay 1.0` added to `launchArguments` (the `UserDefaults` argument-domain override, as the suite already does for `-hp.selectedLanguage`), main window clicked | `more-button` clicked; `lyrics-toggle` exists within 2 s; `add-files-button.hover()` moves the pointer off the row | `lyrics-toggle` ceases to exist within 4 s (`waitForNonExistence(timeout: 4)`) | Extend `HarmoniaPlayerUITests.swift` |

The SUT is the same assembled hierarchy as 23-A's test; the countdown and
the hover are only observable from the UI test target. The 1 s override
keeps the test short; the 4 s wait covers the 1 s delay, the 0.2 s
animation, and accessibility-tree latency. If `hover()` on macOS does not
deliver the exit event in the red run, the test moves the pointer with a
second `hover()` on `play-pause-button` (two moves cross the row's edge
twice) before the spec is amended. No unit test is added: `@AppStorage`
and the countdown live in the view.

### Implementation notes

- `onHover` on macOS can miss an exit event when the pointer leaves fast
  and is delivered for the key window only. A missed exit leaves the row
  expanded until the user clicks "…" or the next enter/exit pair; a
  missed enter lets a countdown finish while the pointer is on the row,
  which the next "…" click undoes. Both are visible, recoverable, and
  accepted for a cosmetic row.
- `Task.sleep(for:)` reads `utilityRowCollapseDelay` when the countdown
  starts, so a Settings change applies from the next pointer-leave (C9).
- "Never" at the far right follows the macOS Energy Saver "Turn display
  off after … Never" slider; the stored sentinel is the slider's last
  stop (10.5), and `PlayerView` treats any value above 10 as never, so a
  future range change cannot turn a saved "Never" into a delay.
- Per-row hover rather than per-panel: Chen's rule is that the countdown
  runs only while the pointer is not on the row; the rest of the panel
  counts as "away".
- Settings strings: `settings_marquee_reset` ("Reset to Defaults" /
  「恢復預設值」/ 「デフォルトに戻す」) is generic and reused for the new
  section's reset button; no new reset key.
- The 720 × 680 Settings default was measured in Slice 22 with four
  sections; the new section adds roughly 80 pt. C12 / AC6 decide whether
  the height must rise.

Execution amendments (recorded at close-out):

- Red set: `testUtilityRow_CollapsesAfterPointerLeaves` failed on the
  23-A-only build (the row stayed expanded); green in commit 6552086.
  `hover()` on `add-files-button` delivered the exit event on the first
  run, so the second-`hover()` fallback was not needed.
- The three properties and the helper live on `UtilityRowView` (see the
  23-A amendment) as `collapseDelay`, `isHovered`, `collapseTask` and
  `scheduleCollapse()`; AC1's `grep -c "scheduleUtilityRowCollapse"` = 3
  is replaced by `grep -c "scheduleCollapse"` = 3 (declaration, "more"
  action, `onHover`).
- AC3–AC7 observed by Chen on `main` at cdbe43b: the countdown runs only
  while the pointer is off the row; "Never" keeps the row open; the
  slider value survives a relaunch; the Mini Player button opens the Mini
  Player with no crash.
- AC6 observed in en, zh-Hant, ja: 720 × 680 holds all five sections with
  no scroll bar; C12 needs no height change.
- AC8 on a clean build: unit 563 passed / 5 skipped / 0 failed; UITests
  11 passed.
- AC9: `PlayerView.swift` 0 and `SettingsView.swift` 0 warnings on the
  clean build; app target 32 (`PlaylistView.swift` 16,
  `HarmoniaPlayerApp.swift` 14, `AppDelegate.swift` 2), unchanged from
  the Slice 22-A measurement.
