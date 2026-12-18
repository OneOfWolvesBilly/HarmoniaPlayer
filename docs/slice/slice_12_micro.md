# Slice 12 Micro-slices Specification

## Purpose

Second stage of the v1.1.0 AppState decomposition refactor program
(design authority: `appstate_refactor_plan.md`, language-mode plan §6.3).
Surfaces all Swift-6-level concurrency diagnostics as warnings **now**,
so the store-extraction slices burn the debt down scope-by-scope instead
of hitting one cliff at the final language-mode flip. Program constraint
C8 (verified): `SWIFT_STRICT_CONCURRENCY = complete` under the Swift 5
language mode produces warnings, never errors.

## Slice 12 Overview

### Sub-slice summary

| Sub-slice | Content | Tier | Status |
|---|---|---|---|
| 12-A | Enable complete strict-concurrency checking + record warning baseline | — | ✅ |

### Goals

- Swift-6-level concurrency diagnostics visible on every build of the
  app, test, and UITest targets.
- A committed per-file warning baseline that later program stages
  subtract from, reaching zero at the language-mode close-out stage.

### Out of Scope

- Fixing any surfaced warning → the store-extraction stages (each clears
  the warnings of the code it moves) and the language-mode close-out
  stage (residuals).
- Switching `SWIFT_VERSION` to 6.0 → the program's close-out stage.

### Constraints

- Build-settings-only change; no source file is touched.
- `SWIFT_VERSION = 5.0` target overrides stay in place.

### Dependencies

- Slice 10 (program order; keeps cleanup and settings changes in
  separate, reviewable slices).

---

## Slice 12-A: Enable Complete Checking + Record Baseline ✅

### Goal

Turn on `SWIFT_STRICT_CONCURRENCY = complete` for all three targets and
freeze the resulting warning inventory as the program's burn-down
baseline.

### Scope (FROZEN as of spec commit)

- `HarmoniaPlayer.xcodeproj/project.pbxproj`: add
  `SWIFT_STRICT_CONCURRENCY = complete;` to all six target-level build
  configurations (app, tests, UITests × Debug/Release).
- Build once; record the warning inventory in the Baseline table below
  (file → warning count → dominant diagnostic kind).
- `docs/development_guide.md` line-4 build-setting summary gains the
  strict-concurrency note (the same sentence flips at the close-out
  stage).

### Acceptance Criteria

1. AC1: `project.pbxproj` contains exactly six
   `SWIFT_STRICT_CONCURRENCY = complete;` entries, one per target-level
   configuration.
2. AC2: the six `SWIFT_VERSION = 5.0` target overrides are unchanged.
3. AC3: the build succeeds with zero **errors** (warnings expected). An
   error means constraint C8 was violated → stop and re-investigate
   before any further step.
4. AC4: full ⌘U suite green; test count unchanged.
5. AC5: the Baseline table below is filled in and committed.
6. AC6: `development_guide.md` line 4 mentions complete
   strict-concurrency checking.

### Out of Scope

- Warning fixes → store-extraction stages + close-out stage (see
  slice-level Out of Scope).

### Deferred Backlog

None.

### Files

- Build settings: `App/HarmoniaPlayer/HarmoniaPlayer.xcodeproj/project.pbxproj`
- Docs: `docs/development_guide.md`, `docs/slice/slice_12_micro.md`
  (baseline table)

### TDD matrix

No new tests — build-settings-only change; no behavior a test could
exercise. Verification is AC1–AC6.

### Baseline (filled at execution)

Recorded 2026-08-26 from a full Debug build of all three targets
(deduplicated diagnostics; app 32 + tests 466 + UITests 50 = 548 total).
The `appintentsmetadataprocessor` "No AppIntents.framework dependency
found" build-log line is pre-existing toolchain output, not a Swift
diagnostic, and is excluded.

**Slice 13-A re-measurement (2026-08-29).** The AlertCenter extraction
moved the 11 alert-surface `@Published` properties and their presentation
methods out of `AppState.swift`, which carries no row in this baseline —
the moved code had zero baseline warnings, so no rows retire. Every file
the slice touched was rebuilt and re-measured: `AlertCenter.swift`,
`AlertCenterTests.swift`, `AppState.swift`, `ContentView.swift`,
`PaywallView.swift`, and `HarmoniaPlayerCommands.swift` build with zero
warnings; `PlaylistView.swift` (16), `HarmoniaPlayerApp.swift` (14), and
`AppStateTests.swift` (2) keep their baseline counts and dominant kinds
unchanged. The tables below therefore stand as recorded.

**Slice 14-A re-measurement (2026-08-31).** The LyricsStore extraction
moved the 2 lyrics `@Published` properties, the six lyrics methods, and the
two lyrics dependencies out of `AppState.swift` and the lyrics test rows
out of `AppStateLyricsTests.swift` — neither file carries a row in this
baseline, and neither do the migrated views (`ContentView.swift`,
`PlayerView.swift`, `LyricsPanel.swift`), so no rows retire. Every file
the slice touched was rebuilt and re-measured: `LyricsStore.swift`,
`LyricsStoreTests.swift`, `AppState.swift`, `ContentView.swift`,
`PlayerView.swift`, and `LyricsPanel.swift` build with zero warnings;
`HarmoniaPlayerApp.swift` (14) keeps its baseline count and dominant kind
unchanged. The tables below therefore stand as recorded.

**Slice 15-A re-measurement (2026-09-16).** The drag-and-drop lyrics
attach touched no file that carries an app-target baseline row. Every
touched file was rebuilt and re-measured: `LyricsService.swift`,
`LyricsStore.swift`, `ContentView.swift`, `PlayerView.swift`,
`LyricsPanel.swift`, `LyricsStoreTests.swift`, and
`LyricsServiceTests.swift` build with zero warnings;
`FakeCoreProvider.swift` (1) keeps its baseline count and dominant kind
unchanged. The tables below therefore stand as recorded.

**Slice 16-A re-measurement (2026-09-29) — first row retirement.** The
SettingsStore extraction moved the settings rows out of
`AppSettingsTests.swift` and deleted the file, so its row (14) retires and
the test-target total drops from 466 to 452 — the first baseline row
removed by an extraction stage. The other files carrying rows that the
slice touched were re-measured against a clean build of the pre-slice
tree with an identical counting method: `AppStatePersistenceTests.swift`,
`AppStateReplayGainTests.swift`, `AppStateTests.swift`, and
`HarmoniaPlayerApp.swift` each measure the same before and after the
slice, so their rows (20, 20, 2, 14) stand with unchanged dominant kinds.
`SettingsStore.swift`, `SettingsStoreTests.swift`, `AppState.swift`,
`AppState+Playback.swift`, `ViewPreferences.swift`, `SettingsView.swift`,
`PaywallView.swift`, `MockIAPManager.swift`, `IAPManagerTests.swift`, and
`AppStatePlayerlistTests.swift` build with zero warnings.

**Slice 17-A re-measurement (2026-10-01).** The crash-on-exception policy
touched two files carrying app-target rows. Re-measured on a clean build:
`HarmoniaPlayerApp.swift` (14) and `AppDelegate.swift` (2) keep their
baseline counts and dominant kinds unchanged — the registration statement
and the `#if DEBUG` timer trigger add no diagnostic. The new
`HarmoniaPlayerAppTests.swift` builds with zero warnings. The tables below
therefore stand as recorded.

**Slice 19-A re-measurement — seven rows retire.** The PlaybackController
extraction re-homed the playback tests on the store and deleted nine test
files; the seven of them that carried rows retire —
`AppStatePlaybackControlTests.swift` (14),
`AppStatePlaybackStateTests.swift` (14),
`AppStatePlaybackTrackTests.swift` (14),
`AppStateTrackSelectionTests.swift` (14), `AppStatePollingTests.swift`
(14), `AppStateVolumeTests.swift` (14), and `RepeatModeTests.swift` (2) —
so the test-target total drops from 452 to 366. The other two deleted
files (`AppStateNavigationTests.swift`, `AppStateShuffleTests.swift`)
carried no row. The files carrying rows that the slice touched were
re-measured against a clean build of the pre-slice tree with an identical
counting method: `AppStateReplayGainTests.swift`,
`AppStatePersistenceTests.swift`, `AppStateTests.swift`,
`HarmoniaPlayerApp.swift`, and `AppDelegate.swift` each measure the same
before and after the slice, so their rows (20, 20, 2, 14, 2) stand with
unchanged dominant kinds, and no file gains a diagnostic.
`PlaybackController.swift`, `PlaybackController+Navigation.swift`,
`PlaylistContext.swift`, `AppState.swift`, `AppState+Playlist.swift`,
`AlertCenter.swift`, `Track.swift`, `PlayerView.swift`,
`MiniPlayerView.swift`, `ContentView.swift`, `LyricsPanel.swift`,
`HarmoniaPlayerCommands.swift`, `PlaybackFocusedValues.swift`,
`FakePlaylistContext.swift`, the seven `PlaybackController*Tests.swift`
files, `TrackTests.swift`, `AppStateErrorHandlingTests.swift`,
`IntegrationTests.swift`, and `AppStateMultiPlaylistTests.swift` build
with zero warnings. `AlertCenterTests.swift` measures one diagnostic both
before and after the slice (its file-level `makeTrack` helper calling a
main-actor-isolated initialiser); it predates this slice and carries no
row.

**Slice 20-A re-measurement — three rows retire.** The PlaylistCollection
extraction re-homed the playlist tests on the store and deleted nine test
files; the three of them that carried rows retire —
`AppStatePersistenceTests.swift` (20), `AppStateFormatGatingTests.swift`
(8), and `AppStateUndoTests.swift` (2) — so the test-target total drops
from 366 to 336. The other six deleted files
(`AppStatePlayerlistTests.swift`, `AppStateMultiPlaylistTests.swift`,
`AppStateDragReorderTests.swift`, `AppStateMetadataTests.swift`,
`AppStateErrorHandlingTests.swift`, `AppStateFileInfoTests.swift`) carried
no row. The files carrying rows that the slice touched were re-measured
against a clean build of the pre-slice tree with an identical counting
method: `PlaylistView.swift`, `HarmoniaPlayerApp.swift`,
`AppStateReplayGainTests.swift`, `AppStateTests.swift`, and
`MiniPlayerViewTests.swift` each measure the same before and after the
slice, so their rows (16, 14, 20, 2, 2) stand with unchanged dominant
kinds, and no file gains a diagnostic. `PlaylistCollection.swift`,
`PlaylistCollection+M3U8.swift`,
`PlaybackController+PlaylistReactions.swift`, `PlaybackController.swift`,
`PlaybackController+Navigation.swift`, `PlaylistContext.swift`,
`AppState.swift`, `PlayerView.swift`, `FileInfoView.swift`,
`MiniPlayerView.swift`, `HarmoniaPlayerCommands.swift`, the eight new
test files, the seven `PlaybackController*Tests.swift` files, and
`IntegrationTests.swift` build with zero warnings.

**Slice 21-A re-measurement.** The File Info source-row fix touched one
file carrying no row. Re-measured on a clean build with the same counting
method: `FileInfoView.swift` keeps zero warnings; the app-target rows
(`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
`AppDelegate.swift` 2) and the deduplicated total (417) are unchanged.
The tables below stand as recorded.

**Slice 22-A re-measurement.** The Settings window change replaced one
scene block in `HarmoniaPlayerApp.swift` (a row of 14) and added one
`CommandGroup` to `HarmoniaPlayerCommands.swift` (no row). Re-measured on a
clean build with the same counting method: `HarmoniaPlayerApp.swift` stays
at 14 with the same dominant kind, `HarmoniaPlayerCommands.swift` keeps
zero warnings, and the app-target rows (`PlaylistView.swift` 16,
`HarmoniaPlayerApp.swift` 14, `AppDelegate.swift` 2) are unchanged. The
tables below stand as recorded.

**Slice 23 re-measurement.** The utility-row change rewrote the player
panel's column in `PlayerView.swift` and added one section to
`SettingsView.swift`, both files with no row. Re-measured on a clean
build with the same counting method: both keep zero warnings, and the
app-target rows (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
`AppDelegate.swift` 2) are unchanged. The tables below stand as recorded.

**Slice 24 re-measurement.** The per-row split rewrote `PlayerView.swift`
(no row) and added `ArtworkImageCache.swift` and
`ArtworkImageCacheTests.swift`. Re-measured on a clean build with the
same counting method: all three have zero warnings, and the app-target
rows (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
`AppDelegate.swift` 2) are unchanged. The tables below stand as recorded.

**Slice 25 re-measurement.** The transport-row change touched
`PlayerView.swift` (no row). Re-measured on a clean build with the same
counting method: it keeps zero warnings, and the app-target rows
(`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
`AppDelegate.swift` 2) are unchanged. The tables below stand as recorded.

**Slice 26 re-measurement.** The change-time persistence fix touched
`PlaybackController.swift`, `PlaylistCollection.swift`, and
`AppState.swift` (no rows). Re-measured on a clean build with the same
counting method: all three have zero warnings, and the app-target rows
(`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
`AppDelegate.swift` 2) are unchanged. The tables below stand as recorded.

**Slice 27 re-measurement.** The Mini Player repeat-position change
touched `MiniPlayerView.swift` (no row). Re-measured on a clean build
with the same counting method: it keeps zero warnings, and the app-target
rows (`PlaylistView.swift` 16, `HarmoniaPlayerApp.swift` 14,
`AppDelegate.swift` 2) are unchanged. The new UI test adds 8 main-actor
isolation diagnostics of the kind the UITest row already holds; that row
is not re-recorded here. The tables below stand as recorded.

**App target — 32**

| File | Warnings | Dominant kind |
| --- | --- | --- |
| `HarmoniaPlayer/Shared/Views/PlaylistView.swift` | 16 | non-Sendable `KeyPath<Track, _>` crossing actor boundary (16/16) |
| `HarmoniaPlayer/macOS/Free/HarmoniaPlayerApp.swift` | 14 | main-actor API referenced from nonisolated / Sendable-closure context (14/14) |
| `HarmoniaPlayer/macOS/Free/AppDelegate.swift` | 2 | main-actor API referenced from nonisolated / Sendable-closure context (2/2) |

**Test target — 336** (466 at recording; `AppSettingsTests.swift` 14 retired by Slice 16-A; seven playback test files, 86, retired by Slice 19-A; three playlist test files, 30, retired by Slice 20-A)

| File | Warnings | Dominant kind |
| --- | --- | --- |
| `HarmoniaPlayerTests/SharedTests/PlaylistTests.swift` | 51 | main-actor isolation violation (45/51) |
| `HarmoniaPlayerTests/SharedTests/LyricsServiceTests.swift` | 45 | main-actor isolation violation (45/45) |
| `HarmoniaPlayerTests/SharedTests/CoreFeatureFlagsTests.swift` | 44 | main-actor isolation violation (44/44) |
| `HarmoniaPlayerTests/SharedTests/CoreFactoryTests.swift` | 34 | main-actor isolation violation (23/34) |
| `HarmoniaPlayerTests/SharedTests/AppStateReplayGainTests.swift` | 20 | main-actor isolation violation (8/20) |
| `HarmoniaPlayerTests/SharedTests/FileOriginServiceTests.swift` | 18 | sending non-Sendable value across isolation (9/18) |
| `HarmoniaPlayerTests/SharedTests/LyricsPreferenceStoreTests.swift` | 17 | main-actor isolation violation (16/17) |
| `HarmoniaPlayerTests/SharedTests/EQCoordinatorTests.swift` | 17 | main-actor isolation violation (7/17) |
| `HarmoniaPlayerTests/SharedTests/EncodingDetectionTests.swift` | 12 | main-actor isolation violation (12/12) |
| `HarmoniaPlayerTests/SharedTests/EQServiceTests.swift` | 12 | main-actor isolation violation (7/12) |
| `HarmoniaPlayerTests/SharedTests/LRCStripTests.swift` | 11 | main-actor isolation violation (11/11) |
| `HarmoniaPlayerTests/SharedTests/EQPresetsTests.swift` | 11 | main-actor isolation violation (11/11) |
| `HarmoniaPlayerTests/SharedTests/EQSchemaMigratorTests.swift` | 10 | main-actor isolation violation (10/10) |
| `HarmoniaPlayerTests/SharedTests/EQPersistenceStoreTests.swift` | 10 | main-actor isolation violation (10/10) |
| `HarmoniaPlayerTests/SharedTests/FileDropServiceTests.swift` | 7 | main-actor isolation violation (7/7) |
| `HarmoniaPlayerTests/SharedTests/SiblingFilePresenterTests.swift` | 5 | main-actor isolation violation (5/5) |
| `HarmoniaPlayerTests/SharedTests/ErrorReportServiceTests.swift` | 4 | main-actor isolation violation (4/4) |
| `HarmoniaPlayerTests/SharedTests/MiniPlayerViewTests.swift` | 2 | main-actor isolation violation (2/2) |
| `HarmoniaPlayerTests/SharedTests/M3U8ServiceTests.swift` | 2 | main-actor isolation violation (2/2) |
| `HarmoniaPlayerTests/SharedTests/AppStateTests.swift` | 2 | main-actor isolation violation (2/2) |
| `HarmoniaPlayerTests/FakeInfrastructure/FakeNowPlayingService.swift` | 1 | default initializer both nonisolated and main-actor-isolated (1/1) |
| `HarmoniaPlayerTests/FakeInfrastructure/FakeCoreProvider.swift` | 1 | main-actor default value in nonisolated context (1/1) |

**UITest target — 50**

| File | Warnings | Dominant kind |
| --- | --- | --- |
| `HarmoniaPlayerUITests/HarmoniaPlayerUITests.swift` | 50 | main-actor isolation violation (49/50) |
