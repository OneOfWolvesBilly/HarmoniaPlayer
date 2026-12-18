# Slice 26 Micro-slices Specification

## Purpose

HarmoniaPlayer remembers the volume and the selected playlist tab between
launches, but it stores them at the wrong moment. The volume is stored
only when the app quits normally. The selected tab is stored when a
playlist's content changes and when the app quits normally; clicking
another tab stores nothing. If the app is force-quit or crashes, the
volume returns to its value at the last normal quit, and the app may open
on a tab the user had already left.

Every other setting (repeat, shuffle, ReplayGain, language, duplicates,
equalizer) is stored the moment it changes. This slice makes the volume
and the selected tab behave the same way.

## Slice 26 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 26-A | Volume and active playlist index stored at change time | Free | ✅ |

### Goals

- A volume change is stored when it happens, from either player window.
- A change of the active playlist is stored when it happens, whatever
  caused it: a tab click, the Mini Player's playlist picker, creating or
  deleting a playlist, or playback moving to a track in another playlist.
- After a force quit or a crash, the next launch restores the last volume
  and the last active playlist.

### Out of Scope

- Saving `playlists.json` → unchanged; every playlist mutation already
  saves it. Its cost for large libraries belongs to the v1.0.1 items for
  playlist latency and import speed.
- Restoring the current track, the playback position, or the track
  selection at launch → never persisted today; no destination.
- Surviving a power failure or a macOS crash in the moment after a change
  → macOS writes preferences to disk on its own schedule; no destination.
- The volume slider's look and its 0.1 % steps → unchanged. No
  destination.

### Constraints

- **C1 — Write point.** `PlaybackController.volume` and
  `PlaylistCollection.activePlaylistIndex` write their keys in `didSet`,
  like `repeatMode` and `isShuffled`. No timer, delay, or
  equal-value check is added.
- **C2 — One writer per key.** `PlaybackController.saveVolume()` is
  removed, and `PlaylistCollection.saveState()` no longer writes the
  index. The `didSet` is the only writer of `hp.volume` and of
  `hp.activePlaylistIndex`.
- **C3 — Stored data unchanged.** The key names, their types (`Float`,
  `Int`), and the restore code stay as they are, so values stored by
  v1.0.0 are read as before.
- **C4 — Restore.** Restoring the volume in `PlaybackController.init`
  still writes nothing. `PlaylistCollection.restoreState()` assigns the
  index after the store is fully initialised, so its `didSet` runs and
  stores the restored index again. The value is the same, except when the
  stored index was out of range; then the corrected index is stored.
- **C5 — Guarantee.** The stored values survive the end of the process,
  including a forced kill: `UserDefaults` hands each change to the
  system's preferences service when it is set. `synchronize()` is not
  called.
- **C6 — Cost while dragging.** The volume slider sets the volume many
  times a second and each set writes one `Float`. These writes must not
  re-render views that do not show the volume (AC5).
- **C7 — Terminate-time save kept.** `AppState.saveState()` stays and
  calls only `playlistCollection.saveState()`, which still stores
  metadata that a background refresh has read but not yet saved.
- **C8 — Warning baseline.** The changed app files build with zero
  warnings; the app target total stays at 32.

### Dependencies

- None. Builds on main at bc0ae81 (Slice 25 closed).

### Release

Ships in **v1.0.1**; the release's contents are listed in the development
plan's Version Targets section (§11.22 once this slice's section is
added — the number moves as slices open and is fixed to its final
location when v1.0.1 ships).

---

## Slice 26-A: Volume and active playlist index stored at change time ✅

### Goal

Store the volume and the active playlist index when they change, so that
a force quit or a crash no longer loses them.

### Scope (FROZEN as of spec commit)

**`Shared/Models/PlaybackController.swift`**

```swift
var volume: Float = 1.0 {
    didSet { userDefaults.set(volume, forKey: PersistenceKey.volume) }
}
```

- Remove `saveVolume()` and its `// MARK: - Persistence` header.
- `setVolume(_:)` is unchanged: it assigns the clamped value, so the
  clamped value is what gets stored.
- Doc comments: the type's **Persistence** paragraph says all three keys
  are written on change; the `volume` comment says "Persisted on change".

**`Shared/Models/PlaylistCollection.swift`**

```swift
var activePlaylistIndex: Int = 0 {
    didSet {
        userDefaults.set(activePlaylistIndex, forKey: PersistenceKey.activePlaylistIndex)
    }
}
```

- `saveState()` keeps only `try? playlistStore.save(playlists)`.
- Doc comments: the type's **Persistence** paragraph, the
  `activePlaylistIndex` comment, and the `saveState()` comment describe
  the split (playlists by `saveState()`, index on change).

These are all the places that assign the index; none of them changes:

| Assignment | Trigger |
|---|---|
| `PlaylistCollection.switchPlaylist(to:)` | tab click |
| `PlaylistCollection.newPlaylist(name:)` | new playlist, M3U8 import |
| `PlaylistCollection.deletePlaylist(at:)` | delete playlist |
| `PlaylistCollection.restoreState()` | launch (C4) |
| `AppState.switchMiniPlayerPlaylist(to:)` | Mini Player picker |
| `PlaybackController.play(trackID:)`, through `PlaylistContext` | playing a track owned by another playlist |

**`Shared/Models/AppState.swift`**

- `saveState()` calls only `playlistCollection.saveState()`; its doc
  comment says that everything else is persisted at change time.

**Docs (at green):**

| Doc | Change |
|---|---|
| `user_guide.md` | Playlists: "saved automatically on quit and restored on next launch" → saved as they change. "Playlists didn't restore": the statement that playlists and settings are saved when the app quits is corrected to change-time saving. "The app quit unexpectedly": the volume and the selected tab join the things saved as they change; the sentence that they may revert is removed |
| `api_reference.md` | §3.3 `saveState()` row; §5.14 property comment, `saveVolume()` line removed, **Persistence** paragraph; §5.16 `saveState()` comment, **Persistence** and **Tabs** paragraphs; §8 rows `hp.activePlaylistIndex` and `hp.volume`, **Playback keys** and **Playlist keys** paragraphs |
| `module_boundary.md` | the `PlaybackController` and `PlaylistCollection` persistence paragraphs |
| `implementation_guide_swift.md` | the two descriptions of `saveState()` / `saveVolume()` |

**Docs (at close-out):** this spec (status tick, execution amendments),
`HarmoniaPlayer_development_plan.md` (new §11.21 Slice 26 section;
Version Targets renumbered §11.22 with the references to it updated; the
v1.0.1 contents row "Change-time persistence of `volume` and
`activePlaylistIndex`" gets number 26 and its tick),
`appstate_refactor_plan.md` (Version Targets reference; the §7.4 line
saying the volume is written only at terminate), `slice_12_micro.md` (Slice 26 warning
re-measurement note).

No `architecture.md` or `development_guide.md` change: no file is added
or removed, no module boundary moves, and neither names the write points.
No HarmoniaCore surface is touched, so the 5-area audit does not apply.

### Acceptance Criteria

1. AC1 (structure): in `App/HarmoniaPlayer`, `saveVolume` has no match in
   any `.swift` file; `forKey: PersistenceKey.volume` and
   `forKey: PersistenceKey.activePlaylistIndex` each appear in exactly one
   `userDefaults.set` call, inside the property's `didSet`.
2. AC2 (red): on the red build exactly the four tests of the TDD matrix
   fail.
3. AC3 (suite): full ⌘U green — unit 569 passed / 5 skipped / 0 failed
   (568 + 1 net new) and UITests 12 passed (unchanged).
4. AC4 (forced kill, Release build): set the volume to a new value and
   click another playlist tab, change nothing else, then run `kill -9` on
   the app's process. After relaunch the volume and the active tab are
   the ones last set. The same steps on bc0ae81 restore the old volume
   and the old tab.
5. AC5 (render counts, probe build, not committed): a Release build of
   the green tree with one `NSLog` line at the top of the `body` of
   `PlayerView`, `UtilityRowView`, `VolumeSliderView`, and
   `PlaylistView`. With a playlist loaded and playback stopped, dragging
   the volume slider for about 5 s logs `VolumeSliderView` ≥ 1 and the
   other three 0. The probe lines are removed before the code commit; the
   counts are recorded in the execution amendments.
6. AC6 (manual, Release build on `main`): after each of these, followed
   by `kill -9` and a relaunch, the last state is restored:
   - a. volume changed in the Mini Player;
   - b. playlist chosen in the Mini Player's picker;
   - c. new playlist created;
   - d. a playlist to the left of the active one deleted (the same
     playlist is still active).
7. AC7 (manual, must-not-affect, same build): a normal ⌘Q and relaunch
   restores the playlists, the volume, the active tab, repeat, and
   shuffle; the volume label appears and fades as before; switching tabs
   does not interrupt playback.
8. AC8 (warnings): clean build — `PlaybackController.swift`,
   `PlaylistCollection.swift`, and `AppState.swift` 0, app target 32 (C8);
   re-measurement note in `slice_12_micro.md` with the close-out.
9. AC9: `grep -nE "Slice [0-9]|v[0-9]+\.[0-9]"` over the added and changed
   `.swift` lines returns no match.
10. AC10: every doc in the "Docs (at green)" table has been read in full
    and cross-checked against source, not grep-patched.

### Out of Scope

- See slice-level Out of Scope.

### Deferred Backlog

None. This slice completes an item that `slice_17_micro.md` deferred
(its Deferred Backlog, item BL-17A-01): store the volume and the active
playlist when they change, instead of only when the app saves its state.

### Files

- Application Layer:
  - modify `Shared/Models/PlaybackController.swift`
  - modify `Shared/Models/PlaylistCollection.swift`
  - modify `Shared/Models/AppState.swift`
- Tests:
  - modify `HarmoniaPlayerTests/SharedTests/PlaybackControllerPersistenceTests.swift`
  - modify `HarmoniaPlayerTests/SharedTests/PlaylistCollectionPersistenceTests.swift`
- Project: `HarmoniaPlayer.xcodeproj/project.pbxproj` — no change
- Docs at green: `user_guide.md`, `api_reference.md`,
  `module_boundary.md`, `implementation_guide_swift.md`
- Docs at close-out: this spec, `HarmoniaPlayer_development_plan.md`,
  `appstate_refactor_plan.md`, `slice_12_micro.md`

### TDD matrix

| Test | Given | When | Then | Test File Decision |
|---|---|---|---|---|
| `testVolume_PersistsOnChange` | a controller on an empty defaults suite | `setVolume(0.3)` | `hp.volume` is 0.3 | Extend `PlaybackControllerPersistenceTests.swift` |
| `testVolume_SurvivesRelaunch` | a controller; `setVolume(0.7)` | a second controller is built on the same suite | its `volume` is 0.7 | Extend `PlaybackControllerPersistenceTests.swift` |
| `testActivePlaylistIndex_PersistsOnChange` | a collection with a second playlist created, so the stored index is 1 | `activePlaylistIndex = 0` | `hp.activePlaylistIndex` is 0 | Extend `PlaylistCollectionPersistenceTests.swift` |
| `testSwitchPlaylist_SurvivesRelaunch` | a collection with a second playlist created, so the stored index is 1 | `switchPlaylist(to: 0)`, then a second collection is built on the same store and suite | its `activePlaylistIndex` is 0 | Extend `PlaylistCollectionPersistenceTests.swift` |

Existing tests replaced, because they describe the behaviour this slice
ends:

| Removed test | Replaced by |
|---|---|
| `testVolume_NotPersistedBeforeSaveVolume` | `testVolume_PersistsOnChange` |
| `testVolume_SurvivesRelaunch_AfterSaveVolume` | `testVolume_SurvivesRelaunch` |
| `testSaveState_WritesActivePlaylistIndex` | `testActivePlaylistIndex_PersistsOnChange` |

Four tests in, three out: one net new. No test calls `saveVolume()` any
more, so the red build compiles with the method still present.
`testInit_RestoresPersistedPlaybackSettings` and
`testInit_ClampsActivePlaylistIndexToRange` cover the restore and stay
unchanged.

### Implementation notes

- `PlaylistContext` declares `activePlaylistIndex` as `{ get set }`; an
  assignment through the protocol runs the store's `didSet`, so the
  controller needs no change for the index.
- On a fresh install the index key is absent until the first change;
  `integer(forKey:)` then returns 0, the default index.
- `newPlaylist` and `deletePlaylist` store the index just before they save
  the playlists. If the process ends between the two, the restore clamps
  the index into range as it does today.
- Manual recipe: only one HarmoniaPlayer instance may run at a time (the
  App Store build and an Xcode build share the bundle ID and
  `playlists.json`). Use `kill -9`, not ⌘Q: a normal quit also stores the
  values on bc0ae81 and hides the difference.

Execution amendments (recorded at close-out):

- Red set: exactly the four tests of the TDD matrix failed; 565 passed /
  5 skipped. Green, commit 0bf8f54: unit 569 passed / 5 skipped /
  0 failed; UITests 12 passed.
- AC1 on 0bf8f54: `saveVolume` 0 matches; one `userDefaults.set` per key,
  in `didSet` (`PlaybackController.swift:92`,
  `PlaylistCollection.swift:50`). AC9: no match.
- AC4 on a signed Release build of the green tree, with the state read
  through the Accessibility API: volume 0.734 → 0.42 and third tab →
  first tab, `kill -9`, relaunch: 0.42, first tab. The same steps on a
  bc0ae81 build (0.42 → 0.6, first tab → second tab): relaunch showed
  0.42 and the first tab.
- AC5 on a Release probe build of the green tree (probe lines removed
  before the code commit): the volume was set 100 times over about 5 s
  through the slider's accessibility value, not by a mouse drag, with
  playback stopped. `VolumeSliderView` 1; `PlayerView`, `UtilityRowView`,
  and `PlaylistView` 0.
- AC6 (a–d) and AC7 checked by Chen on `main` at 0bf8f54: all passed.
- AC8 on a clean Release build: the three changed files 0; app target 32
  (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
  `AppDelegate.swift` 2), unchanged.
- AC10: lines changed beyond the "Docs (at green)" table, found while
  reading the four docs in full: `api_reference.md` §3 intro, §5.14
  `setVolume`, and §5.16 Tabs; `module_boundary.md` §4.11(d).
- Docs at close-out, beyond the four in Files: `development_guide.md`.
  Its project-structure comment for `AppState.swift` said "save-all",
  which this slice ended; it now says "terminate-time playlist save".
  The Docs paragraph above says the guide needs no change; that
  statement missed this comment.
- The development plan's v1.0.1 contents row for windows at relaunch is
  extended in the same commit. A force quit after ten seconds or more in
  the Mini Player, followed by a relaunch, shows no window; bc0ae81
  behaves the same, so this slice did not cause it. The row now also
  states that launch always shows the main window and that the main
  window and the Mini Player switch through one action.
