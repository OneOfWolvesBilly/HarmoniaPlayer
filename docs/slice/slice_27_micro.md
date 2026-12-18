# Slice 27 Micro-slices Specification

## Purpose

The main window's player panel shows its buttons in the order repeat,
previous, play / pause, stop, next, shuffle: repeat at the left end and
shuffle at the right end. The Mini Player shows previous, play / pause,
next, repeat, shuffle, track list: repeat sits to the right of next. The
same button is therefore in a different place in the two windows.

This slice moves the Mini Player's repeat button to the left end of its
row, so the Mini Player shows:

repeat ｜ previous ｜ play / pause ｜ next ｜ shuffle ｜ track list

Repeat is then left of previous and shuffle right of next in both
windows. Only the position of the repeat button changes; its icon, size,
colours, and action, and every other button of the row, stay as they
are.

## Slice 27 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 27-A | Mini Player repeat button at the left end of the row | Free | ✅ |

### Goals

- The Mini Player's row reads repeat, previous, play / pause, next,
  shuffle, track list, left to right.
- The repeat button looks and acts as before: 12 pt icon, `repeat.1` for
  repeat one, accent colour when repeat is on and primary when off,
  cycling off → all → one on click.
- The six buttons of the row can be found by UI tests through
  accessibility identifiers, so the order is checked by a test.

### Out of Scope

- The spacing of the Mini Player row (16 pt; the main window uses 24 pt)
  and the icon sizes → unchanged here; recorded as undecided in the
  `slice_mini_player_rework` draft.
- The wider Mini Player rework (which parts re-render during playback,
  the artwork decoded on every re-render, the overall look and feel) →
  the `slice_mini_player_rework` draft; opens as its own slice.
- The track list button → stays the last button of the row.
- The `PURPOSE` line of the `MiniPlayerView.swift` header, which names
  ⌘M while the shortcut is ⇧⌘M → predates this slice; noted in the
  `slice_mini_player_rework` draft.
- The main window's player panel → unchanged. No destination.

### Constraints

- **C1 — Position only.** In `MiniPlayerView.transportRow` the repeat
  `Button` moves from after the next button to before the previous
  button. Its label, `.font(.system(size: 12))`, `foregroundStyle` rule,
  action, and `.buttonStyle(.plain)` are kept verbatim; no `.disabled`
  and no `.help` is added.
- **C2 — Row otherwise unchanged.** `HStack(spacing: 16)`, the two
  `Spacer()`s, `.frame(height: 28)`, and the previous, play / pause,
  next, shuffle, and track list buttons keep their code and their
  relative order.
- **C3 — Accessibility identifiers.** The six buttons of the row gain
  `mini-repeat-button`, `mini-previous-button`, `mini-play-pause-button`,
  `mini-next-button`, `mini-shuffle-button`, `mini-track-list-button`.
  The `mini-` prefix keeps them distinct from the main window's
  `repeat-button`, `previous-button`, `play-pause-button`, `next-button`,
  and `shuffle-button`, which are unchanged.
- **C4 — No store change.** No `PlaybackController`,
  `PlaylistCollection`, `AppState`, or other store changes; no
  persistence key changes; no HarmoniaCore change.
- **C5 — Warning baseline.** `MiniPlayerView.swift` builds with zero
  warnings; the app target total stays at 32.

### Dependencies

- None. Builds on main at f55dd41 (Slice 26 closed).

### Release

Ships in **v1.0.1**; the release's contents are listed in the development
plan's Version Targets section (§11.23 once this slice's section is
added — the number moves as slices open and is fixed to its final
location when v1.0.1 ships).

---

## Slice 27-A: Mini Player repeat button at the left end of the row ✅

### Goal

Show the Mini Player's repeat button to the left of previous, where the
main window has it, instead of to the right of next.

### Scope (FROZEN as of spec commit)

**`macOS/Free/Views/MiniPlayerView.swift`**

`transportRow` becomes, in this order:

```swift
private var transportRow: some View {
    HStack(spacing: 16) {
        Spacer()

        // Repeat
        Button { playbackController.cycleRepeatMode() } label: { … unchanged … }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mini-repeat-button")

        Button { … playPreviousTrack … } label: { … unchanged … }
            .buttonStyle(.plain)
            .disabled(playlistCollection.playlist.tracks.isEmpty)
            .accessibilityIdentifier("mini-previous-button")

        Button { … play / pause … } label: { … unchanged … }
            .buttonStyle(.plain)
            .disabled(playlistCollection.playlist.tracks.isEmpty)
            .accessibilityIdentifier("mini-play-pause-button")

        Button { … playNextTrack … } label: { … unchanged … }
            .buttonStyle(.plain)
            .disabled(playlistCollection.playlist.tracks.isEmpty)
            .accessibilityIdentifier("mini-next-button")

        // Shuffle
        Button { playbackController.toggleShuffle() } label: { … unchanged … }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mini-shuffle-button")

        // Track list — comment unchanged
        Button { showTrackList.toggle() } label: { … unchanged … }
            .buttonStyle(.plain)
            .disabled(playlistCollection.playlist.tracks.isEmpty)
            .accessibilityIdentifier("mini-track-list-button")
            .popover(isPresented: $showTrackList, arrowEdge: .top) {
                trackListPopover
            }

        Spacer()
    }
    .frame(height: 28)
}
```

Each identifier is applied to the `Button`, after `.disabled` where the
button has one and before `.popover` on the track list button.

Header comment, `LAYOUT` diagram: the button line

```
//  │          ◀◀   ⏸   ▶▶   🔁   🔀              │
```

becomes

```
//  │        🔁   ◀◀   ⏸   ▶▶   🔀   ☰            │
```

(the track list button, which the row already has, is drawn with it).
No other header line changes.

**`HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift`** — one new test
(TDD matrix).

**Docs (at green):**

| Doc | Change |
|---|---|
| `user_guide.md` | Mini Player section: "Provides previous / play / pause / next controls" → "Provides repeat, previous, play / pause, next, and shuffle controls in the same left-to-right order as the main window, followed by a track list button" |

**Docs (at close-out):** this spec (status tick, execution amendments),
`HarmoniaPlayer_development_plan.md` (new §11.22 Slice 27 section;
Version Targets renumbered §11.23 with the references to it updated; the
v1.0.1 contents row for the Mini Player repeat position takes slice
number 27 and ✅), `slice_12_micro.md` (Slice 27 warning re-measurement
note).

No `api_reference.md`, `architecture.md`, `module_boundary.md`,
`development_guide.md`, or `implementation_guide_swift.md` change: no
file is added or removed, no store or boundary moves, and those docs
name `MiniPlayerView` without its buttons. No HarmoniaCore surface is
touched, so the 5-area audit does not apply.

### Acceptance Criteria

1. AC1 (structure): on `macOS/Free/Views/MiniPlayerView.swift`, each of
   the six `mini-…` identifiers of C3 matches exactly once
   (`grep -c '"<id>"'`); within `transportRow`, the line containing
   `cycleRepeatMode()` comes before the line containing
   `playPreviousTrack()`.
2. AC2 (UITest): `testMiniPlayer_RepeatSitsLeftOfPrevious` fails on the
   red build on its repeat / previous position check and passes on
   green. The red build is the green tree's test and identifiers with
   the repeat button still after next.
3. AC3 (suite): full ⌘U green — unit 569 passed / 5 skipped / 0 failed
   (unchanged) and UITests 13 passed (12 + 1 new).
4. AC4 (manual, Release build on `main`): the Mini Player shows repeat,
   previous, play / pause, next, shuffle, track list, left to right, on
   one row, centred, the same distance apart as on f55dd41. Repeat
   cycles off → all → one (icon `repeat.1`), accent colour when on; ⌘R
   updates it; shuffle colours when on; the track list button, still at
   the right end, opens the track list as before; with an empty playlist, previous, play / pause, next, and
   track list are disabled, repeat and shuffle are not (as on f55dd41).
5. AC5 (manual, must-not-affect, same build): the Mini Player's playlist
   picker, title and artist marquee, artwork, seek slider, volume
   slider, right-click menu, and ⇧⌘M switching, and the main window's
   player panel, behave as on f55dd41.
6. AC6 (warnings): clean build — `MiniPlayerView.swift` 0, app target 32
   (C5); re-measurement note in `slice_12_micro.md` with the close-out.
7. AC7: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the added and moved
   `.swift` lines returns no forbidden match.
8. AC8: `user_guide.md` has been read in full and cross-checked against
   source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

None.

### Files

- UI: modify `macOS/Free/Views/MiniPlayerView.swift` (`transportRow`;
  header `LAYOUT` diagram)
- Tests: modify `HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift`
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change
- Docs at green: `user_guide.md`
- Docs at close-out: this spec, `HarmoniaPlayer_development_plan.md`,
  `slice_12_micro.md`

### TDD matrix

| Test | Given | When | Then | Test File Decision |
|---|---|---|---|---|
| `testMiniPlayer_RepeatSitsLeftOfPrevious` | app launched (setUp: English, main window clicked) | press ⇧⌘M; find `mini-repeat-button`, `mini-previous-button`, `mini-play-pause-button`, `mini-next-button`, `mini-shuffle-button`, `mini-track-list-button` | all six exist; `repeat.frame.maxX ≤ previous.frame.minX`; `previous.maxX ≤ playPause.minX`; `playPause.maxX ≤ next.minX`; `next.maxX ≤ shuffle.minX`; `shuffle.maxX ≤ trackList.minX`; `repeat.frame.midY` within 4 pt of `play-pause.frame.midY` | Extend `HarmoniaPlayerUITests.swift` |

The order of the buttons is observable only through the rendered view,
so the red test is a UITest; `HarmoniaPlayerUITests.swift` is the app's
one UI test file and already holds the main window's order test
(`testTransportRow_RepeatAndShuffleFlankTransportButtons`), so it is
extended. `MiniPlayerViewTests.swift` holds unit tests of initialisation
and the playlist switch and cannot see button positions. No unit test is
added: no logic changes.

### Implementation notes

- The test registers a teardown block that presses ⇧⌘M again and waits
  for the main window's `repeat-button`, so the app is back on the main
  window when the test ends and the next test's `setUp` finds it.
- The repeat / previous check is the first position assertion, so with
  `continueAfterFailure = false` it is the one that fails on the red
  build.
- Manual recipe: only one HarmoniaPlayer instance may run at a time (the
  App Store build and an Xcode build share the bundle ID and
  `playlists.json`).

Execution amendments (recorded at close-out):

- Red set: `testMiniPlayer_RepeatSitsLeftOfPrevious` failed on its first
  position check (`mini-repeat-button` right edge 1553.5,
  `mini-previous-button` left edge 1438.0); the six existence checks
  passed. `continueAfterFailure` is false, so the later order checks and
  the shared-row check did not run on the red build; all of them pass on
  green, commit bf9c9db.
- AC1 on bf9c9db: each of the six identifiers once; `cycleRepeatMode()`
  on line 400, `playPreviousTrack()` on line 409. AC7: no match.
- AC3: unit 569 passed / 5 skipped / 0 failed; UITests 13 passed.
- AC4 and AC5 checked by Chen on `main` at bf9c9db: passed.
- AC6 on a clean build: `MiniPlayerView.swift` 0; app target 32
  (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
  `AppDelegate.swift` 2), unchanged. The new UI test adds 8 main-actor
  isolation diagnostics to the UITest target, of the kind
  `HarmoniaPlayerUITests.swift` already has; C5 covers the app target.
- Docs at close-out, beyond the three in Files:
  `appstate_refactor_plan.md` follows the Version Targets renumbering to
  §11.23.
- AC8: `user_guide.md`'s Mini Player section does not mention the
  playlist picker, seek slider, or volume slider; nothing it states is
  wrong, and it is left as it is.
