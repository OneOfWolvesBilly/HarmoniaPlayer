# Slice 25 Micro-slices Specification

## Purpose

The player panel (the right column of the main window) shows the
transport buttons — previous, play / pause, stop, next — on one row, and
the repeat and shuffle buttons on a row of their own beneath it. That
second row holds only two small icons centred in the column, so it reads
as an almost empty line between the transport row and the volume slider.

This slice moves repeat to the left of previous and shuffle to the right
of next, so the panel shows one row:

repeat ｜ previous ｜ play / pause ｜ stop ｜ next ｜ shuffle

The separate repeat / shuffle row is removed. The repeat and shuffle
icons keep their current size, colours, tooltips, actions, and enabled
rule; the transport buttons are unchanged.

## Slice 25 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 25-A | Repeat and shuffle join the transport row | Free | ✅ |

### Goals

- The panel shows repeat, previous, play / pause, stop, next, shuffle on
  one row, left to right, evenly spaced, centred in the column.
- The row that held only repeat and shuffle no longer exists; the album
  art gains the height it occupied.
- Repeat and shuffle look and act as before: default-size icons,
  secondary when off and accent when on, `repeat.1` for repeat one, the
  same tooltips, disabled on an empty playlist.
- The per-row re-render scope is kept: pressing repeat or shuffle
  re-renders only that button; play / pause re-renders only the
  transport buttons and the status label.

### Out of Scope

- The Mini Player's own transport row (`MiniPlayerView`) → unchanged
  here; its rework is recorded in the `slice_mini_player_rework` draft
  and opens as its own slice.
- The repeat / shuffle icon size → kept at the default size (Chen's
  decision); not enlarged to the transport buttons' `.title2`. No
  destination.
- The main-window ASCII diagram in `user_guide.md` ("Main window"
  section), which already shows a layout the app does not have (player
  on top, playlist below, volume on the transport line) → not redrawn
  here; it predates this slice and stays in the pre-existing drift list
  of the `slice_23_micro` draft.
- Layout, spacing, fonts, and colours of every other row of the panel →
  unchanged. No destination.

### Constraints

- **C1 — One row.** `PlayerView.body` lists `TransportRowView()` where
  it listed `TransportControlsView()` and `ModeControlsView()`; the
  `VStack(spacing: 16)` therefore has seven entries:
  `UtilityRowView()`, `AlbumArtView()`, `TrackLabelsView()`,
  `SeekBarView()`, `TransportRowView()`, `VolumeSliderView()`,
  `StatusLabelView()`.
- **C2 — Even spacing.** `TransportRowView.body` is
  `HStack(spacing: 24) { RepeatButtonView(); TransportControlsView(); ShuffleButtonView() }`;
  `TransportControlsView` keeps its own `HStack(spacing: 24)`, so all six
  buttons are 24 pt apart. Default `HStack` centre alignment keeps the
  small icons vertically centred on the larger ones.
- **C3 — Re-render scope kept.** `TransportRowView` declares no
  environment value and no state, so its `body` runs only when
  `PlayerView.body` does. `RepeatButtonView` reads only `repeatMode`,
  `playlist.tracks.isEmpty`, and `languageBundle`; `ShuffleButtonView`
  reads only `isShuffled`, `playlist.tracks.isEmpty`, and
  `languageBundle`. `TransportControlsView` is unchanged.
- **C4 — Identical buttons.** The repeat and shuffle buttons keep their
  current label, `foregroundStyle` rule, `.help` text, action,
  `.buttonStyle(.plain)`, and `.disabled(playlistCollection.playlist.tracks.isEmpty)`
  verbatim; no `.font` is added. `repeatIcon` and `repeatHelpText` move
  into `RepeatButtonView` unchanged.
- **C5 — Accessibility identifiers.** All 16 identifiers in
  `PlayerView.swift` stay on the same controls; `repeat-button` and
  `shuffle-button` move with their buttons.
- **C6 — No store change.** No `PlaybackController`,
  `PlaylistCollection`, `AppState`, or other store changes; no
  persistence key changes; no HarmoniaCore change.
- **C7 — Warning baseline.** `PlayerView.swift` builds with zero
  warnings; the app target total stays at its Slice 24 measurement (32).

### Dependencies

- None. Builds on main at b97d786 (Slice 24 closed).

### Release

Ships in **v1.0.1**; the release's contents are listed in the development
plan's Version Targets section (§11.21 once this slice's section is
added — the number moves as slices open and is fixed to its final
location when v1.0.1 ships).

---

## Slice 25-A: Repeat and shuffle join the transport row ✅

### Goal

Show repeat and shuffle at the two ends of the transport row and remove
the row that held only those two buttons.

### Scope (FROZEN as of spec commit)

**`Shared/Views/PlayerView.swift`**

`PlayerView.body`:

```swift
var body: some View {
    VStack(spacing: 16) {
        // Each row is its own view and re-renders only when the values
        // it displays change.
        UtilityRowView()
        AlbumArtView()
        TrackLabelsView()
        SeekBarView()
        TransportRowView()
        VolumeSliderView()
        StatusLabelView()
    }
    .padding(20)
    … .dropDestination unchanged …
}
```

The `// MARK: - Mode Controls` section and `ModeControlsView` are
replaced by three private structs placed in the `Transport Controls`
section, in this order:

```swift
/// Repeat, the transport buttons, and Shuffle on one row.
private struct TransportRowView: View {
    var body: some View {
        HStack(spacing: 24) {
            RepeatButtonView()
            TransportControlsView()
            ShuffleButtonView()
        }
    }
}
```

| Type | Moved from | Environment it declares | Reads in `body` |
|---|---|---|---|
| `RepeatButtonView` | the repeat `Button` of `ModeControlsView`, `repeatIcon`, `repeatHelpText` | `AppState`, `PlaybackController`, `PlaylistCollection` | `repeatMode`; `playlist.tracks.isEmpty`; `languageBundle` |
| `ShuffleButtonView` | the shuffle `Button` of `ModeControlsView` | `AppState`, `PlaybackController`, `PlaylistCollection` | `isShuffled`; `playlist.tracks.isEmpty`; `languageBundle` |

Each carries a private `L(_:)` identical to today's and applies
`.buttonStyle(.plain)` and `.disabled(playlistCollection.playlist.tracks.isEmpty)`
to its button. The comments `// Repeat cycles: off → all → one → off`
and `// Shuffle toggles on/off` move with their buttons.

Header comments: in the `PlayerView` type doc's "Displays:" list, the
line "Transport controls: Previous, Play/Pause, Stop, Next" becomes
"Transport row: Repeat, Previous, Play/Pause, Stop, Next, Shuffle", and
the line "Repeat and Shuffle mode buttons" is removed. No `DESIGN NOTES`
bullet changes.

**`HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift`** — one new test
(TDD matrix).

**Docs (at green):**

| Doc | Change |
|---|---|
| `user_guide.md` | Interface overview, Now Playing area: "transport controls, shuffle/repeat, volume" → "transport controls with repeat on the left and shuffle on the right, volume"; Repeat & Shuffle: "The current mode is shown on the transport bar." → "The repeat button sits at the left end of the transport controls and the shuffle button at the right end; each is highlighted while its mode is on." |
| `api_reference.md` | §5.16 `PlaylistCollection` purpose: "the empty-playlist checks in `PlayerView`'s transport, mode, and status rows" → "the empty-playlist checks in `PlayerView`'s transport row buttons and status row" |

**Docs (at close-out):** this spec (status tick, execution amendments),
`HarmoniaPlayer_development_plan.md` (new §11.20 Slice 25 section;
Version Targets renumbered §11.21 with the references to it updated; new
v1.0.1 contents row 25), `slice_12_micro.md` (Slice 25 warning
re-measurement note).

No `architecture.md`, `module_boundary.md`, `development_guide.md`, or
`implementation_guide_swift.md` change: no file is added or removed, no
store or boundary moves, and those docs name the panel `PlayerView`
without its rows. No HarmoniaCore surface is touched, so the 5-area
audit does not apply.

### Acceptance Criteria

1. AC1 (structure): on `Shared/Views/PlayerView.swift`,
   `grep -c "ModeControlsView"` is 0; each of `struct TransportRowView`,
   `struct RepeatButtonView`, `struct ShuffleButtonView` matches exactly
   once; each of the 16 identifiers matches exactly once
   (`grep -c '"<id>"'`).
2. AC2 (UITest): `testTransportRow_RepeatAndShuffleFlankTransportButtons`
   fails on the red build (repeat and shuffle sit on the row below) and
   passes on green.
3. AC3 (suite): full ⌘U green — unit 568 passed / 5 skipped / 0 failed
   (unchanged) and UITests 12 passed (11 + 1 new).
4. AC4 (render counts, probe build, not committed): a Release build of
   the green tree with one `NSLog` line at the top of the `body` of
   `PlayerView`, `TransportRowView`, `RepeatButtonView`,
   `TransportControlsView`, `ShuffleButtonView`, and `StatusLabelView`.
   With a track loaded:
   - a. 10 s of playback, untouched: all six 0.
   - b. click repeat three times: `RepeatButtonView` ≥ 3; the other five 0.
   - c. click shuffle twice: `ShuffleButtonView` ≥ 2; the other five 0.
   - d. pause, then play: `TransportControlsView` and `StatusLabelView`
     ≥ 1; `PlayerView`, `TransportRowView`, `RepeatButtonView`,
     `ShuffleButtonView` 0.
   The probe lines are removed before the code commit; the counts are
   recorded in the execution amendments.
5. AC5 (manual, Release build on `main`): the panel shows repeat,
   previous, play / pause, stop, next, shuffle on one row, evenly spaced
   and centred, at the column's minimum width and when widened; no row
   of two icons remains between the transport row and the volume slider;
   the album art is taller than on b97d786 at the same window size.
   Repeat cycles off → all → one (icon `repeat.1`) with the accent tint
   when on; shuffle tints when on; the tooltips are unchanged; ⌘R / ⌘S
   update the buttons; with an empty playlist all six buttons are
   disabled; language switch to 日本語 and back re-labels the tooltips.
6. AC6 (manual, must-not-affect, same build): seek, volume (label and
   fade), the "…" utility row, the status label, the lyrics column, and
   the Mini Player behave as on b97d786.
7. AC7 (warnings): clean build — `PlayerView.swift` 0, app target 32
   (C7); re-measurement note in `slice_12_micro.md` with the close-out.
8. AC8: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the added and moved
   `.swift` lines returns no forbidden match.
9. AC9: every doc in the "Docs (at green)" table has been read in full
   and cross-checked against source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

None.

### Files

- UI: modify `Shared/Views/PlayerView.swift` (`PlayerView.body`;
  `ModeControlsView` replaced by `TransportRowView`,
  `RepeatButtonView`, `ShuffleButtonView`; type doc comment)
- Tests: modify `HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift`
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change
- Docs at green: `user_guide.md`, `api_reference.md`
- Docs at close-out: this spec, `HarmoniaPlayer_development_plan.md`,
  `slice_12_micro.md`

### TDD matrix

| Test | Given | When | Then | Test File Decision |
|---|---|---|---|---|
| `testTransportRow_RepeatAndShuffleFlankTransportButtons` | app launched (setUp: English, main window clicked) | find `repeat-button`, `previous-button`, `play-pause-button`, `next-button`, `shuffle-button` | all exist; `repeat.frame.maxX ≤ previous.frame.minX`; `next.frame.maxX ≤ shuffle.frame.minX`; `repeat.frame.midY` and `shuffle.frame.midY` each within 4 pt of `play-pause.frame.midY` | Extend `HarmoniaPlayerUITests.swift` |

The row layout is observable only through the rendered view, so the red
test is a UITest; the existing `HarmoniaPlayerUITests.swift` already
covers the player panel's controls (`testRepeatButton_Exists`,
`testShuffleButton_Exists`, the utility row order test), so it is
extended. On the red build the repeat and shuffle buttons sit on the row
below, centred, so the vertical check and the horizontal order fail. No
unit test is added: no logic changes.

### Implementation notes

- The 4 pt tolerance absorbs the difference between the default-size
  icons' and the `.title` play icon's frames, both centred by the
  `HStack`.
- Width at the column's minimum (320 pt, 280 pt inside the 20 pt
  padding): four `.title2` / `.title` icons, two default-size icons, and
  five 24 pt gaps come to well under 280 pt.
- Manual recipe: only one HarmoniaPlayer instance may run at a time (the
  App Store build and an Xcode build share the bundle ID and
  `playlists.json`).

Execution amendments (recorded at close-out):

- Red set: `testTransportRow_RepeatAndShuffleFlankTransportButtons`
  failed on its first position check (`repeat-button` right edge 1455.0,
  `previous-button` left edge 1387.5). `continueAfterFailure` is false, so
  the shuffle and shared-row checks did not run on the red build; all of
  them pass on green, commit 773a3d6.
- AC1 on 773a3d6: `ModeControlsView` 0; each of the three new structs
  once; each of the 16 identifiers once. AC8: no match.
- AC3: UITests 12 passed; unit tests, run separately, 568 passed /
  5 skipped / 0 failed.
- AC4 measured on a Release probe build of the green tree (probe lines
  removed before the code commit):
  - a. 10 s of playback: all six views 0.
  - b. repeat clicked three times: `RepeatButtonView` 3; the other five 0.
  - c. shuffle clicked twice: `ShuffleButtonView` 2; the other five 0.
  - d. pause, then play: `TransportControlsView` 2, `StatusLabelView` 2;
    the other four 0.
- AC5 and AC6 checked by Chen on `main` at 773a3d6: no problem seen.
- AC7 on a clean build: `PlayerView.swift` 0; app target 32
  (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
  `AppDelegate.swift` 2), unchanged.
- Docs at close-out, beyond the three in Files:
  `appstate_refactor_plan.md` follows the Version Targets renumbering to
  §11.21.
- AC9 found two statements in `api_reference.md` that this slice did not
  cause, left for a separate documentation pass: §5.12 names `PlayerView`
  for the lyrics button that `UtilityRowView` holds, and the
  `LyricsResolution` section says the lyrics button is always shown,
  while it appears only when the utility row is expanded.
