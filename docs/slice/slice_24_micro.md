# Slice 24 Micro-slices Specification

## Purpose

The player panel (the right column of the main window) is one SwiftUI
view, `PlayerView`, whose `body` evaluates every row of the column: the
album art, the track labels, the seek slider, the transport buttons, the
repeat / shuffle buttons, the volume slider, and the status label. Each
row reads its own `PlaybackController` properties, but because all of
them are read inside the one `body`, a change to any of them re-runs the
whole column. While a track plays, the position update re-runs it about
four times a second; while the volume is dragged, every value change
re-runs it. The album art row decodes the track's embedded artwork with
`NSImage(data:)` inside that evaluation, so the artwork is decoded again
on every one of those runs, and on every frame of a window or split
resize (the art sits in a `GeometryReader`, whose content re-runs on
every size change).

The visible defect: the album art flashes dark for a moment when the
volume slider gains or loses focus — the first press on the slider after
the app becomes active, and the next click anywhere else. The artwork is
drawn from an image object created on that very render, and the redraw
shows it before it is ready.

This slice splits the column into one view per row, each reading only
the properties it displays, so a change re-runs only the row that shows
it; and the art row decodes the artwork once per track and keeps that
image across renders. The panel's appearance, controls, strings,
animations, and accessibility identifiers are unchanged; nothing outside
`PlayerView.swift` changes behaviour.

## Slice 24 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 24-A | Player panel as one view per row; artwork decoded once per track | Free | ✅ |

### Goals

- While a track plays and nothing else happens, only the seek slider and
  its two time labels re-render; the art, labels, buttons, volume slider,
  and status label do not.
- Dragging the volume slider re-renders only the volume row.
- A track change re-renders the art, the track labels, and the seek row;
  the art decodes the new track's artwork once.
- Play / pause / stop re-renders only the transport row and the status
  label; repeat / shuffle re-renders only the mode row.
- A window or split resize re-lays out the panel and re-scales the art
  from the image already decoded; the artwork is never decoded for a
  size change.
- The album art does not flash when the volume slider gains or loses
  focus, when a drag starts or ends, when the volume label fades, or
  while the window or the split dividers are resized.
- Every other part of the app behaves exactly as before (C9).

### Out of Scope

- The Mini Player (`MiniPlayerView`), which has the same single-view
  structure → its own slice, opened after this one; recorded in the
  `slice_mini_player_rework` draft together with Chen's request to adjust
  its overall feel. `MiniPlayerView.swift` is not touched here.
- `PlaylistView` re-running its `body` on every width change (window
  resize, split divider, lyrics column) → unchanged here; it predates
  this slice and is evidence for the v1.0.1 "playlist interaction latency
  and CPU load while playing" item.
- The volume label's fade-in / fade-out (0.1 s in, 0.4 s out 1.5 s after
  release) → kept exactly as is (C6); not the cause of the flash. No
  destination.
- The Now Playing artwork (`MPNowPlayingAdapter.makeArtwork`, which
  decodes `artworkData` itself when it publishes Now Playing info) →
  unchanged; it is not on a view render path. No destination.
- The File Info window's artwork (`FileInfoView`, its own
  `NSImage(data:)`) → unchanged; the window shows one track and does not
  read the playback position or volume. No destination.
- Storing a decoded image on `Track` or in a store → not done; the image
  is a display artefact of one view (C3). No destination.
- Layout, spacing, sizes, fonts, colours, tooltips, and strings of the
  panel → unchanged. No destination.
- Stripping slice tokens in other view files → the files are not touched
  here; cleaned when a slice next edits them, per the Slice 10 rule.

### Constraints

- **C1 — One struct per row.** `PlayerView.body` is a `VStack(spacing: 16)`
  of eight views, top to bottom: `UtilityRowView()` (unchanged),
  `AlbumArtView()`, `TrackLabelsView()`, `SeekBarView()`,
  `TransportControlsView()`, `ModeControlsView()`, `VolumeSliderView()`,
  `StatusLabelView()`. The seven new types are `private struct … : View`
  in `PlayerView.swift`, after `PlayerView` and before `UtilityRowView`,
  each with its own `// MARK:` header. `.padding(20)` and the
  `.dropDestination(for: URL.self)` block stay on the `VStack` unchanged.
- **C2 — Each row reads only what it shows.** A row declares only the
  environment values its `body` uses; its `body` reads only the
  `PlaybackController` / `PlaylistCollection` properties listed in the
  Scope table. `PlayerView` itself keeps only `playbackController` and
  `lyricsStore` (read inside the drop closure, not during `body`) and no
  `@State`.
- **C3 — Decode once per track.** A new type `ArtworkImageCache`
  (`Shared/Views/ArtworkImageCache.swift`) returns a decoded `NSImage` for
  a `Track?` and hands back the same instance as long as the track's `id`
  and `artworkData` are unchanged; it decodes again only when either
  changes. `AlbumArtView` owns one instance in `@State` and asks it for
  the image in `body`, outside the `GeometryReader`; the `GeometryReader`
  closure only lays out that image. `PlayerView.swift` contains no
  `NSImage(data:)`.
- **C4 — Identical output.** Every row keeps the current modifiers,
  fonts, colours, spacings, help texts, enabled rules, and actions
  verbatim; the moved code changes only in how it reaches its data
  (a row's own `@Environment` instead of `PlayerView`'s). Strings go
  through each row's `L()` helper with `appState.languageBundle`, as
  today.
- **C5 — State moves with its row.** `isSeeking` / `seekValue` move to
  `SeekBarView`; `volumeLabelOpacity` / `volumeLabelHideTask` move to
  `VolumeSliderView`. Their behaviour (seek freeze during drag, seek on
  release; label shown on press, hidden 1.5 s after release) is
  unchanged.
- **C6 — Volume label animation unchanged.** The `withAnimation` calls
  and the `.animation(.easeOut(duration: 0.15), value:)` on the label
  are kept as they are.
- **C7 — Accessibility identifiers.** All 16 identifiers in
  `PlayerView.swift` stay on the same controls: `album-art`,
  `now-playing-title`, `now-playing-artist`, `progress-slider`,
  `previous-button`, `play-pause-button`, `stop-button`, `next-button`,
  `repeat-button`, `shuffle-button`, `volume-slider`,
  `playback-status-label`, `lyrics-toggle`, `equalizer-button`,
  `mini-player-button`, `more-button`.
- **C8 — No new dependency or store.** No `PlaybackController`,
  `PlaylistCollection`, `AppState`, or other store changes; no
  persistence key changes; no HarmoniaCore change.
- **C9 — Nothing else is affected.** Every behaviour in the AC6
  checklist is the same before and after.
- **C10 — Warning baseline.** `PlayerView.swift` and
  `ArtworkImageCache.swift` build with zero warnings; the app target
  total stays at its Slice 23 measurement (32).

### Dependencies

- None. Builds on main at 58d76ab (Slice 23 closed).

### Release

Ships in **v1.0.1**; the release's contents are listed in the development
plan's Version Targets section (§11.19 at the time of writing — the
number moves as slices open and is fixed to its final location when
v1.0.1 ships).

---

## Slice 24-A: Player panel as one view per row; artwork decoded once per track ✅

### Goal

Make each row of the player panel re-render only when its own data
changes, and keep the album art's decoded image for the whole track, so
that the art stops flashing and the panel stops re-running every row
four times a second.

### Scope (FROZEN as of spec commit)

**`Shared/Views/ArtworkImageCache.swift`** — new file:

```swift
import AppKit

/// Decodes a track's embedded artwork once and returns the same image
/// until the track or its artwork changes.
///
/// Owned by the player panel's album art view, so the art is not decoded
/// again when the view re-renders or is resized.
@MainActor
final class ArtworkImageCache {

    private var trackID: UUID?
    private var artworkData: Data?
    private var image: NSImage?

    /// The decoded artwork of `track`, or `nil` when there is no track,
    /// the track has no artwork, or the data is not a decodable image.
    /// Decodes only when `track.id` or `track.artworkData` differs from
    /// the previous call.
    func image(for track: Track?) -> NSImage? {
        guard let track, let data = track.artworkData else {
            trackID = nil
            artworkData = nil
            image = nil
            return nil
        }
        if track.id == trackID, data == artworkData {
            return image
        }
        trackID = track.id
        artworkData = data
        image = NSImage(data: data)
        return image
    }
}
```

**`Shared/Views/PlayerView.swift`**

`PlayerView` keeps `playbackController` and `lyricsStore`; `appState`,
`playlistCollection`, `eqCoordinator`, `openWindow`, the four `@State`
properties, `L()`, and every computed row property and helper move into
the row types below. `body` becomes:

```swift
var body: some View {
    VStack(spacing: 16) {
        // Each row is its own view and re-renders only when the values
        // it displays change.
        UtilityRowView()
        AlbumArtView()
        TrackLabelsView()
        SeekBarView()
        TransportControlsView()
        ModeControlsView()
        VolumeSliderView()
        StatusLabelView()
    }
    .padding(20)
    // Drag-and-drop lyrics attach: … unchanged …
    .dropDestination(for: URL.self) { … unchanged … }
}
```

The seven rows, each a `private struct … : View` built from the
existing property of the same content, moved verbatim except for C4's
data access:

| Row type | Moved from | Environment it declares | `PlaybackController` / other reads in `body` | `@State` |
|---|---|---|---|---|
| `AlbumArtView` | `albumArtView` | `PlaybackController` | `currentTrack` (via the cache) | `cache = ArtworkImageCache()` |
| `TrackLabelsView` | `metadataView` | `AppState`, `PlaybackController` | `currentTrack`; `languageBundle` | — |
| `SeekBarView` | `seekSliderView`, `formatTime` | `PlaybackController` | `currentTime`, `duration` | `isSeeking`, `seekValue` |
| `TransportControlsView` | `transportControlsView` | `AppState`, `PlaybackController`, `PlaylistCollection` | `playbackState`; `playlist.tracks.isEmpty`; `languageBundle` | — |
| `ModeControlsView` | `modeControlsView`, `repeatIcon`, `repeatHelpText` | `AppState`, `PlaybackController`, `PlaylistCollection` | `repeatMode`, `isShuffled`; `playlist.tracks.isEmpty`; `languageBundle` | — |
| `VolumeSliderView` | `volumeSliderView`, `volumePercentLabel` | `PlaybackController` | `volume` | `volumeLabelOpacity`, `volumeLabelHideTask` |
| `StatusLabelView` | `statusLabelView`, `statusText` | `AppState`, `PlaybackController`, `PlaylistCollection` | `playbackState`; `playlist.tracks.isEmpty`; `languageBundle` | — |

`AlbumArtView.body`:

```swift
var body: some View {
    let image = cache.image(for: playbackController.currentTrack)
    GeometryReader { geo in
        let size = min(geo.size.width, geo.size.height)
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                … placeholder ZStack, unchanged …
            }
        }
        … .frame / .clipShape / .position, unchanged …
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityIdentifier("album-art")
}
```

Rows that show localised strings carry a private `L(_:)` identical to
today's. `formatTime` lives in `SeekBarView` (its only user).

Header comments: the `PURPOSE` block is unchanged; `DESIGN NOTES` — the
album-art bullet becomes "Album art is decoded from
`currentTrack.artworkData` once per track by `ArtworkImageCache` and
kept across re-renders and resizes; otherwise a grey rounded-rectangle
placeholder with a music note icon is shown."; one new first bullet:
"Each row of the column is its own view that reads only the values it
displays, so a position update re-renders the seek row alone, a volume
change the volume row alone, and a track change the art, labels, and
seek row." The `isSeeking` bullet names `SeekBarView`. No other comment
text changes except where a comment moves with its code.

**`HarmoniaPlayerTests/SharedTests/ArtworkImageCacheTests.swift`** — new
file, five tests (TDD matrix).

**Docs (at green):**

| Doc | Change |
|---|---|
| `development_guide.md` | §4 project tree: new line `├── ArtworkImageCache.swift              # Decode-once album art for PlayerView` before `ContentView.swift` under `Shared/Views/` |
| `api_reference.md` | New §5.17 `ArtworkImageCache`: purpose (decode-once artwork for the player panel's art view; `@MainActor`; lives in `Shared/Views/` as a view-support type), the `image(for:)` signature, and the re-decode rule (track `id` or `artworkData` changed); §10 cross-references unchanged |

**Docs (at close-out):** this spec (status tick, execution amendments),
`HarmoniaPlayer_development_plan.md` (new §11 section; the v1.0.1 album
art row numbered 24, reworded to the cause found, and ticked),
`slice_12_micro.md` (Slice 24 warning re-measurement note).

No `architecture.md`, `module_boundary.md`, `implementation_guide_swift.md`,
or `user_guide.md` change: the views each store is read by are unchanged
(the row types live inside `PlayerView.swift`, and the docs name the
panel `PlayerView`), no boundary moves, and nothing the user sees
changes. No HarmoniaCore surface is touched, so the 5-area audit does not
apply.

### Acceptance Criteria

1. AC1 (structure): on `Shared/Views/PlayerView.swift`,
   `grep -c "NSImage(data:"` is 0; each of `struct AlbumArtView`,
   `struct TrackLabelsView`, `struct SeekBarView`,
   `struct TransportControlsView`, `struct ModeControlsView`,
   `struct VolumeSliderView`, `struct StatusLabelView` matches exactly
   once; `grep -c "ArtworkImageCache()"` is 1; each of the 16 identifiers
   in C7 matches exactly once (`grep -c '"<id>"'`).
2. AC2 (unit): the five `ArtworkImageCacheTests` (TDD matrix) fail on the
   red build (type absent — compile failure) and pass on green.
3. AC3 (suite): full ⌘U green — unit 568 passed / 5 skipped / 0 failed
   (563 at 58d76ab + 5 new) and UITests 11 passed (unchanged; they find
   every control by the C7 identifiers).
4. AC4 (render counts, probe build, not committed): a Release build of
   the green tree with one `NSLog` line at the top of the `body` of
   `PlayerView`, `UtilityRowView`, and each row, in `ArtworkImageCache`
   where it decodes, inside `AlbumArtView`'s
   `GeometryReader` closure, and at the top of the `body` of
   `ContentView`, `PlaylistView`, `LyricsPanel`, `EQView`, `SettingsView`.
   With a track with embedded artwork:
   - a. 10 s of playback, untouched: `SeekBarView` ≥ 30 runs; every other
     row, `PlayerView`, `UtilityRowView`, and the five other views 0;
     decodes 0.
   - b. one volume drag and release, then 3 s: `VolumeSliderView` ≥ 1;
     `AlbumArtView`, `TrackLabelsView`, `TransportControlsView`,
     `ModeControlsView`, `StatusLabelView` 0; decodes 0.
   - c. one window resize (drag the corner larger, then smaller) and one
     split-divider drag: `AlbumArtView` body 0, decodes 0; the
     `GeometryReader` line > 0.
   - d. next track (with artwork): decodes exactly 1;
     `AlbumArtView` and `TrackLabelsView` ≥ 1.
   - e. pause, then play: `TransportControlsView` and `StatusLabelView`
     ≥ 1; `AlbumArtView`, `TrackLabelsView`, `VolumeSliderView` 0.
   - f. Equalizer window open and Settings window open, 5 s of playback
     each: `EQView` and `SettingsView` run only when opened (no runs in
     the 5 s).
   The probe lines are removed before the code commit; the counts are
   recorded in the execution amendments.
5. AC5 (manual, flash, Release build on `main`, a track with embedded
   artwork): the art shows no dark frame when (a) the volume slider is
   pressed for the first time after switching back from another app,
   (b) a click lands anywhere else afterwards, (c) the volume is dragged
   and released and the label fades out, (d) the window corner and the
   playlist / player divider are dragged, (e) the lyrics column is opened
   and closed. On "next track" the new artwork appears at once.
6. AC6 (manual, must-not-affect checklist, same build): each item
   behaves as on 58d76ab —
   - **Playlist (left):** list shows; playing-row indicator follows the
     current track and playing playlist; click selects, double-click
     plays, multi-select remove; drag-to-reorder; drop import of files
     and a folder; column sort; tab new / rename / delete; M3U8
     import / export.
   - **Player panel:** "…" expands and auto-collapses; lyrics /
     Equalizer / Mini Player buttons act; seek drag holds its position
     and seeks on release; time labels advance; previous / play-pause /
     stop / next act and the play / pause icon follows; repeat cycles
     off → all → one (icon `repeat.1`) and shuffle tints; volume drag
     snaps to 0.1 %, label appears above the thumb and fades after
     release; a `.lrc` dropped on the panel attaches; with no track the
     placeholder square and "no track" title show and the buttons are
     disabled on an empty playlist.
   - **Lyrics column:** opens / closes; follows track changes.
   - **Equalizer window:** opens from the button and ⌥⌘E; a band and a
     preset change take effect; enable toggle.
   - **Settings window:** opens; the collapse-delay slider changes the
     "…" countdown; language switch to 日本語 and back re-labels the
     player panel without relaunch.
   - **File Info window:** opens for a track.
   - **Mini Player:** ⇧⌘M switches to it; its seek and volume act; ⇧⌘M
     back.
   - **App:** ⌥⌘← / ⌥⌘→ seek; menu play / pause label follows the state;
     Control Center shows the track and artwork and its play / pause
     acts; the volume set before quitting is restored at relaunch.
7. AC7 (warnings): clean build — `PlayerView.swift` 0,
   `ArtworkImageCache.swift` 0, app target 32 (C10); re-measurement note
   in `slice_12_micro.md` with the close-out.
8. AC8: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the added and moved
   `.swift` lines returns no forbidden match.
9. AC9: every doc in the "Docs (at green)" table has been read in full
   and cross-checked against source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

None.

### Files

- UI: new `Shared/Views/ArtworkImageCache.swift`; modify
  `Shared/Views/PlayerView.swift` (`PlayerView` reduced to the column and
  the drop target; seven new private row structs; header comments)
- Tests: new `HarmoniaPlayerTests/SharedTests/ArtworkImageCacheTests.swift`
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change (both
  folders are file-system-synchronised groups)
- Docs at green: `development_guide.md`, `api_reference.md`
- Docs at close-out: this spec, `HarmoniaPlayer_development_plan.md`,
  `slice_12_micro.md`

### TDD matrix

| Test | Given | When | Then | Test File Decision |
|---|---|---|---|---|
| `testImage_SameTrackTwice_ReturnsSameInstance` | a cache; track T with valid PNG `artworkData` | `image(for: T)` twice | both non-nil and `===` | New `ArtworkImageCacheTests.swift` |
| `testImage_DifferentTrack_DecodesNewInstance` | a cache that has returned T's image; track U (other `id`, valid PNG) | `image(for: U)` | non-nil and `!==` T's image | New `ArtworkImageCacheTests.swift` |
| `testImage_SameTrackChangedArtwork_DecodesNewInstance` | a cache that has returned T's image; T′ = T with other valid PNG bytes (same `id`) | `image(for: T′)` | non-nil and `!==` T's image | New `ArtworkImageCacheTests.swift` |
| `testImage_NoTrackOrNoArtwork_ReturnsNil` | a cache | `image(for: nil)`; `image(for:)` a track with `artworkData == nil` | both `nil` | New `ArtworkImageCacheTests.swift` |
| `testImage_UndecodableData_ReturnsNil` | a cache; track with `artworkData = Data([0x00, 0x01, 0x02])` | `image(for:)` | `nil`, no crash | New `ArtworkImageCacheTests.swift` |

`ArtworkImageCache` is a new SUT, so its tests get a new file
(`unit-test-core` Rule 1). The PNG bytes are built in the test from a
small `NSBitmapImageRep` (two different fill colours give two different
byte strings); no resource file is added. The row split is observable
only at runtime: AC4 (render counts) and AC5 / AC6 (manual) verify it,
and the existing UITests guard the identifiers (AC3); no UITest is added.

### Implementation notes

- Why splitting stops the re-runs: `PlaybackController` is `@Observable`;
  SwiftUI records which properties a view's `body` read and re-runs that
  view only when one of them changes. With every row inside one `body`,
  the union of all reads re-ran everything; with one view per row each
  row has its own set.
- `UtilityRowView` re-ran with its parent on every position update
  before this slice (it was re-created by `PlayerView.body`); after it,
  `PlayerView.body` no longer re-runs on position or volume changes, so
  the row re-runs only on its own state.
- `ArtworkImageCache` compares `artworkData` with `==` only when
  `AlbumArtView.body` runs, which after the split is a track change, so
  the byte comparison is not on any per-tick path.
- The cache is a class held in `@State`, so assigning its stored fields
  during `body` does not trigger a render.
- Measured on the 58d76ab baseline (probe, process draft): about 4
  whole-panel runs a second while playing, 788 art decodes in about
  2.5 minutes, about 216 decodes during a 4 s window resize; on a
  prototype of this design: seek row only, 1 decode, 0 decodes while
  resizing, no flash.
- Manual recipe: only one HarmoniaPlayer instance may run at a time (the
  App Store build and an Xcode build share the bundle ID and
  `playlists.json`).

Execution amendments (recorded at close-out):

- Red set: the five `ArtworkImageCacheTests` failed to compile on the
  red build ("cannot find type 'ArtworkImageCache'"); green in commit
  48748fa. The red file's synchronous `setUp` / `tearDown` drew two
  main-actor warnings; they take the `async throws` form that
  `AlertCenterTests` uses, with 0 warnings.
- AC1 on 48748fa: `NSImage(data:` 0; each of the seven row structs once;
  `ArtworkImageCache()` once; each of the 16 identifiers once.
- AC3 on 48748fa: unit 568 passed / 5 skipped / 0 failed; UITests 11
  passed.
- AC4 measured on a Release probe build of the green tree (probe lines
  removed before the code commit):
  - a. 33 s of playback: `SeekBarView` 126; every other counted view 0;
    decodes 0.
  - b. volume drag and release, then 3 s: `VolumeSliderView` 2;
    `AlbumArtView`, `TrackLabelsView`, `TransportControlsView`,
    `ModeControlsView`, `StatusLabelView` 0; decodes 0. The row's `body`
    runs on the label's opacity change only: the slider and the label
    read `volume` inside the row's `GeometryReader` closure, so a value
    change re-runs that closure, not the `body`.
  - c. corner resize and divider drag: `AlbumArtView` body 0, decodes 0;
    `GeometryReader` line 114.
  - d. next track: decodes 1; `AlbumArtView` 1, `TrackLabelsView` 1.
    A second track was added to the playlist within the same segment,
    which accounts for the transport, mode, status, and playlist runs
    counted there.
  - e. pause, then play: `TransportControlsView` 2, `StatusLabelView` 2;
    `AlbumArtView`, `TrackLabelsView`, `VolumeSliderView` 0.
    `ContentView` also runs, because it reads `playbackState`; that read
    predates this slice.
  - f. `EQView` and `SettingsView` each ran only when its window opened,
    with no runs in the following 5 s.
- AC5 and AC6 observed by Chen on `main` at 48748fa with a Release
  build: no dark frame in any of the five cases, the next track's art
  appears at once, and every checklist item behaves as on 58d76ab.
- AC7 on a clean build: `PlayerView.swift` 0, `ArtworkImageCache.swift`
  0, `ArtworkImageCacheTests.swift` 0; app target 32
  (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
  `AppDelegate.swift` 2), unchanged.
- Docs at green, beyond the two in Files: the AC9 read found three
  places that the split itself made wrong, corrected in 48748fa —
  `api_reference.md` (the empty-playlist checks now sit in `PlayerView`'s
  transport, mode, and status rows), `development_guide.md` §9.3 (the
  "Correct" example shows `PlayerView`'s two real environment
  declarations), and `module_boundary.md` §6.1 and §9 (the examples use
  the real `TransportControlsView` and `PlaybackController` instead of
  `appState`).
- AC9 also found drifts that this slice did not cause, left for a
  separate documentation pass: `api_reference.md`'s `eqCoordinator` row,
  §5.8, and the `hp.utilityRowCollapseDelay` persistence row name
  `PlayerView` for what `UtilityRowView` holds; "PlayerView's EQ toolbar
  button" in `implementation_guide_swift.md` and the
  `HarmoniaPlayerApp.swift` injection comment (the button sits in the
  utility row); the `PlayerView.swift` header names
  `String(localized:bundle:)` while the code calls
  `NSLocalizedString(_:bundle:comment:)`.
