# HarmoniaPlayer Development Plan

> This document defines the development strategy for HarmoniaPlayer,
> including slice breakdown, testing approach, and verification criteria.
>
> **Scope note:** Sections 2–10 and Appendix A are the plan as written for
> Slices 1–6 (the v1.0.0 foundation, complete) and are kept as a historical
> record; they are not updated and some details no longer match the shipped
> project. The current project structure, test commands, and git workflow
> are in [Development Guide](../development_guide.md) and
> [Workflow](../workflow.md). Slices 7 onward are defined in their own spec
> files and summarised in Section 11, which is maintained.

---

## 1. Development Philosophy

### 1.1 Core Principles

**HarmoniaPlayer is:**
1. **Reference Implementation** - Demonstrates how to use HarmoniaCore APIs correctly
2. **Validation Tool** - Ensures HarmoniaCore works as specified
3. **Real Integration** - Validates real HarmoniaCore behaviour in Slice 5 integration tests

**Therefore:**
- ✅ Test-Driven Development (TDD) with micro-slice red-green cycles
- ✅ Slices 1–4: fake service implementations for deterministic unit tests
- ✅ Slice 5-B: real HarmoniaCore-Swift services and real audio files
- ✅ `MockIAPManager` used across all slices (IAPManager is not a HarmoniaCore service)
- ❌ Do NOT call real audio I/O in unit tests (Slices 1–4)
- ❌ Do NOT use `FakePlaybackService` or `FakeTagReaderService` in integration tests (Slice 5-B)

### 1.2 Testing Strategy

**Test Pyramid for HarmoniaPlayer:**
```
               /\
              /  \
             /    \
            /      \
           /XCUITest\     Slice 6: end-to-end UI flows (XCUITest target)
          /----------\
         /Integration \   Slice 5-B: real HarmoniaCore + real audio files
        /--------------\
       /   Unit Tests   \ Slices 1–4: FakePlaybackService + FakeTagReaderService
      /------------------\
```

**Key Points:**
- Slices 1–4: all HarmoniaCore service collaborators are fakes — deterministic, no audio I/O
- Slice 5-B: `HarmoniaCoreProvider` (real adapters) + bundle audio resources
- Slice 6: XCUITest target — verifies UI flows via `accessibilityIdentifier`
- `MockIAPManager` used in all slices (IAPManager is external to HarmoniaCore)
- Both automated tests AND manual verification at each slice boundary

### 1.3 Development Workflow (TDD)

Each slice follows the SDD → TDD red → confirm → TDD green → commit cycle
in [Workflow](../workflow.md), plus the manual verification listed per
slice in §2.

---

## 2. Slice Breakdown

### Slice 1: Foundation

**Scope:**
- CoreFactory construction
- AppState initialization
- IAPManager integration (Mock IAPManager only)
- Basic state management

**Deliverables:**
1. `CoreFactory.swift`
2. `AppState.swift` (basic structure)
3. `MockIAPManager.swift` (for testing)
4. `CoreFactoryTests.swift`
5. `AppStateInitTests.swift`

**Test Files Required:**
- None (no audio needed yet)

**Tests to Write:**
```swift
// CoreFactoryTests.swift
func testCreatePlaybackService()
func testCreateTagReader()
func testFreeConfiguration()
func testProConfiguration()

// AppStateInitTests.swift
func testInitialization()
func testInitialState()
func testIAPIntegration()
```

**Verification Criteria:**
- ✅ All unit tests pass
- ✅ CoreFactory successfully creates services
- ✅ AppState initializes with correct initial state
- ✅ No crashes or errors

**Manual Verification:**
- Create Xcode project
- Run tests (⌘U)
- All tests green

---

### Slice 2: Playlist Management

**Scope:**
- Pure data operations (no metadata reading)
- load(urls:) - add URLs to playlist without reading tags
- removeTrack(trackID:)
- moveTrack(fromOffsets:toOffset:)
- clearPlaylist()

**Implementation Note:**
```swift
// Slice 2 implementation (NO metadata reading)
func load(urls: [URL]) {
    for url in urls {
        let track = Track(
            id: UUID(),
            url: url,
            title: url.lastPathComponent,  // Simple fallback
            artist: "",
            album: "",
            duration: nil
        )
        playlist.tracks.append(track)
    }
}
```

**Deliverables:**
1. Updated `AppState.swift` (playlist methods)
2. `PlaylistManagementTests.swift`

**Test Files Required:**
- `test1.mp3`, `test2.mp3`, `test3.mp3` (for URL validation)

**Tests to Write:**
```swift
func testLoadURLs()
func testLoadMultipleURLs()
func testRemoveTrack()
func testMoveTrack()
func testClearPlaylist()
func testRemoveCurrentTrack()
```

**Verification Criteria:**
- ✅ All unit tests pass
- ✅ Playlist operations work correctly
- ✅ Track order maintained properly
- ✅ Edge cases handled (remove current track, empty playlist)

**Manual Verification:**
- Add breakpoints in playlist methods
- Verify playlist state in debugger
- Check track count and order

---

### Slice 3: Metadata Reading

**Scope:**
- enrichTrack(url:) using TagReaderPort
- Read title, artist, album, duration, artworkURL
- Test various formats (MP3, AAC, WAV, ALAC)
- Handle missing metadata gracefully

**Implementation Note:**
```swift
// Slice 3 adds metadata reading
func enrichTrack(url: URL) throws -> Track {
    let tags = try tagReader.readTags(from: url)
    
    return Track(
        id: UUID(),
        url: url,
        title: tags["title"] as? String ?? url.lastPathComponent,
        artist: tags["artist"] as? String ?? "",
        album: tags["album"] as? String ?? "",
        duration: tags["duration"] as? TimeInterval,
        artworkURL: tags["artworkURL"] as? URL
    )
}
```

**Deliverables:**
1. Updated `AppState.swift` (enrichTrack method)
2. `MetadataReadingTests.swift`
3. Test audio files with proper metadata

**Test Files Required:**
- `test_with_tags.mp3` (full metadata: title, artist, album)
- `test_with_tags.m4a` (AAC with metadata)
- `test_no_tags.wav` (no metadata)
- `test_partial_tags.mp3` (some metadata missing)

**Tests to Write:**
```swift
func testReadMP3Metadata()
func testReadAACMetadata()
func testReadWAVNoMetadata()
func testPartialMetadata()
func testMissingFile()
func testCorruptFile()
```

**Verification Criteria:**
- ✅ All unit tests pass
- ✅ Correctly reads metadata from all formats
- ✅ Handles missing metadata gracefully
- ✅ Proper error handling for corrupt/missing files

**Manual Verification:**
- Load files with metadata
- Verify metadata appears correctly in Track objects
- Check fallback behavior (filename as title)

---

### Slice 4: Playback Control

**Scope:**
- play(), pause(), stop(), seek(to:)
- play(trackID:) — async load-and-play for specific track
- Playback state transitions
- Current time / duration updates
- All tests use `FakePlaybackService` for deterministic control

**Deliverables:**
1. Updated `AppState.swift` (playback methods)
2. Upgraded `FakePlaybackService` with call recording and error stubs
3. `FakePlaybackServiceTests.swift`, `AppStatePlaybackStateTests.swift`
4. `AppStatePlaybackControlTests.swift`, `AppStatePlaybackTrackTests.swift`

**Test Files Required:**
- None — all Slice 4 tests use `FakePlaybackService` stubs

**Tests to Write:**
```swift
// FakePlaybackServiceTests.swift
func testFake_Load_RecordsURL()
func testFake_Play_StubbedError_Throws()
func testFake_Seek_RecordsSeconds()

// AppStatePlaybackStateTests.swift
func testInitialPlaybackState_IsIdle()
func testInitialCurrentTime_IsZero()

// AppStatePlaybackControlTests.swift
func testPlay_SetsPlayingState()
func testPlay_OnError_SetsLastError()
func testPause_SetsPausedState()
func testStop_SetsStoppedState()
func testStop_ResetsCurrentTimeToZero()
func testSeek_Success_UpdatesCurrentTime()
func testSeek_Error_DoesNotChangePlaybackState()

// AppStatePlaybackTrackTests.swift
func testPlayTrack_SetsCurrentTrack()
func testPlayTrack_CallsLoadThenPlay()
func testPlayTrack_LoadError_DoesNotCallPlay()
func testPlayTrack_UpdatesDuration()
func testPlayTrack_InvalidID_NoServiceCalls()
```

**Verification Criteria:**
- ✅ All unit tests pass (no real audio required)
- ✅ Playback state transitions correctly (idle → loading → playing → paused → stopped)
- ✅ Duration updated from service stub after load
- ✅ Error mapping via `mapToPlaybackError` works correctly
- ✅ `currentTime` reset by `stop()`

**Manual Verification:**
- Confirm `playbackState` transitions in debugger using stub values
- Confirm `lastError` populated on stubbed failure paths

---

### Slice 5: HarmoniaCore Integration + Integration Tests

**Scope:**
- **5-A** — HarmoniaCore adapters + format gating (unit tests with `FakePlaybackService`):
  - `HarmoniaPlaybackServiceAdapter`: bridges sync `HarmoniaCore.PlaybackService`
    to async `HarmoniaPlayer.PlaybackService`
  - `HarmoniaTagReaderAdapter`: bridges `TagReaderPort` (sync, `TagBundle`)
    to async `TagReaderService` (returns `Track`)
  - `HarmoniaCoreProvider`: replace placeholder classes with real adapter instances
  - `AppState.play(trackID:)`: add format gating for FLAC/DSF/DFF on Free tier
- **5-B** — Integration tests using real `HarmoniaCoreProvider` + real audio files:
  - Complete flow: `load(urls:)` → metadata enrichment → `play(trackID:)`
  - Error handling: corrupt files, unsupported formats
  - Pro feature gating: FLAC rejected on Free tier
  - Multi-track switching, stop state reset

**Deliverables:**
1. `HarmoniaPlaybackServiceAdapter.swift`
2. `HarmoniaTagReaderAdapter.swift`
3. Updated `HarmoniaCoreProvider.swift` (real services, no placeholders)
4. Updated `AppState.swift` (format gating in `play(trackID:)`)
5. `AppStateFormatGatingTests.swift` (unit tests — `FakePlaybackService`)
6. `IntegrationTests.swift` (real `HarmoniaCoreProvider`, real audio resources)

**Test Files Required (5-A):**
- None — format gating tests use `FakePlaybackService`

**Test Files Required (5-B):**
- `test_tagged.mp3` — valid MP3, ID3 tags with title ≠ filename
- `test_playback.mp3` — valid MP3, ≥ 3 seconds
- `test_track2.mp3` — second valid MP3 for track-switching
- `test_corrupt.mp3` — zero-byte or invalid header
- `test_format.flac` — any content, `.flac` extension only

**Tests to Write:**
```swift
// AppStateFormatGatingTests.swift (5-A, FakePlaybackService)
func testFormatGating_FLAC_FreeTier_SetsUnsupportedFormat()
func testFormatGating_FLAC_FreeTier_NoServiceCalls()
func testFormatGating_DSF_FreeTier_SetsUnsupportedFormat()
func testFormatGating_FLAC_ProTier_Proceeds()
func testFormatGating_MP3_FreeTier_Proceeds()

// IntegrationTests.swift (5-B, HarmoniaCoreProvider)
func testIntegration_CompletePlaybackFlow()
func testIntegration_MetadataEnrichment()
func testIntegration_CorruptFile_SetsError()
func testIntegration_UnsupportedFormat_Free()
func testIntegration_TrackSwitching()
func testIntegration_StopResetsState()
```

**Verification Criteria:**
- ✅ All 5-A format gating tests pass (no real audio)
- ✅ All 5-B integration tests pass (real HarmoniaCore)
- ✅ Pro gating works (Free tier rejects FLAC/DSF/DFF before service call)
- ✅ Metadata enrichment reads real ID3 tags from bundle resource
- ✅ No crashes under normal and error conditions

**Manual Verification:**
- Load valid MP3 and confirm `playbackState == .playing`
- Load tagged MP3 and confirm title comes from ID3, not filename
- Load `.flac` on Free tier and confirm `lastError == .unsupportedFormat`

---

### Slice 6: UI MVP (SwiftUI Views)

**Scope:**
- Implement the minimum SwiftUI views that let a user actually play music
- Wire `AppState` into the app entry point via `@EnvironmentObject`
- Add `FreeTierIAPManager` (production Free-tier `IAPManager` implementation)
- All views are thin: display state, forward events to `AppState` only
- No `import HarmoniaCore` in any View file

**Deliverables:**
1. `Shared/Views/TrackRowView.swift` — single track row (title, duration, playing indicator)
2. `Shared/Views/PlaylistView.swift` — track list + add-files button + delete key support
3. `Shared/Views/PlayerView.swift` — now-playing info + progress slider + transport controls
4. `Shared/Views/ContentView.swift` — `HSplitView` combining playlist and player panels
5. `Shared/Services/FreeTierIAPManager.swift` — production `IAPManager` (always Free)
6. Updated `macOS/Free/HarmoniaPlayerApp.swift` — inject `AppState`, set `ContentView` as root
7. `HarmoniaPlayerUITests/UITests.swift` — XCUITest target (new target in project)

**New Files (Shared/Views/):**
```
HarmoniaPlayer/Shared/Views/
├── TrackRowView.swift
├── PlaylistView.swift
├── PlayerView.swift
└── ContentView.swift
```

**Accessibility Identifiers (required for XCUITest):**
```
"playlist-list"
"add-files-button"
"play-pause-button"
"stop-button"
"progress-slider"
"now-playing-title"
"playback-status-label"
```

**Module Boundary Rules:**
- Views import `SwiftUI` only
- Views access state via `@EnvironmentObject var appState: AppState`
- Views never import `HarmoniaCore`, `PlaybackService`, or any service directly
- `Task { await appState.someMethod() }` is the only way Views trigger actions

**Tests to Write (XCUITest):**
```swift
func testPlaylistShowsAddedTracks()
func testTapTrackStartsPlayback()
func testPlayPauseButton_TogglesState()
func testStopButton_ResetsState()
func testProgressSlider_Exists()
func testRemoveTrack_RemovesFromList()
```

**Verification Criteria:**
- ✅ App launches showing a real UI (not blank/Text placeholder)
- ✅ User can open audio files via the Add button or drag-and-drop
- ✅ User can tap a track row to start playback
- ✅ Play/Pause/Stop buttons reflect and control `playbackState`
- ✅ Progress slider displays `currentTime` / `duration`
- ✅ All XCUITest cases pass
- ✅ No `import HarmoniaCore` in any View file
- ✅ All Slice 1–5 unit tests still green

**Manual Verification:**
- Launch app, drag an MP3 into the playlist → track row appears
- Double-click track → playback starts, button changes to Pause
- Click Pause → button changes to Play, state shows "Paused"
- Click Stop → progress resets to 0:00, state shows "Stopped"

---

## 3. Test Audio File Specifications

### 3.1 File Naming Convention

```
test_<purpose>.<ext>

Examples:
- test_with_tags.mp3
- test_no_tags.wav
- test_corrupt.mp3
- test_playback.mp3
```

### 3.2 Required Test Files

Slices 1–4 require no audio files. All unit tests use `FakePlaybackService`
and `FakeTagReaderService`.

Slice 5-B requires the following audio resources added to the test target bundle:

| File | Slice | Purpose | Metadata | Duration |
|------|-------|---------|----------|----------|
| test_tagged.mp3 | 5-B | Metadata enrichment | Full (title ≠ filename) | ≥ 3s |
| test_playback.mp3 | 5-B | Complete flow, stop test | Optional | ≥ 3s |
| test_track2.mp3 | 5-B | Track switching | Optional | ≥ 3s |
| test_corrupt.mp3 | 5-B | Error handling | N/A | N/A (zero-byte) |
| test_format.flac | 5-B | Format gating verification | N/A | N/A (.flac ext) |

### 3.3 Test File Location

```
HarmoniaPlayerTests/
└── Resources/
    └── Audio/                  # Slice 5-B only
        ├── test_tagged.mp3
        ├── test_playback.mp3
        ├── test_track2.mp3
        ├── test_corrupt.mp3
        └── test_format.flac
```

All audio resources must be added to the test target under
Build Phases → Copy Bundle Resources.

---

## 4. Verification Checklist

### Per-Slice Verification

After completing each slice:

- [ ] All unit tests pass (⌘U in Xcode)
- [ ] No compiler warnings
- [ ] Code follows Swift style guidelines
- [ ] Manual verification completed
- [ ] Documentation updated
- [ ] Ready for next slice

### Final Verification (After Slice 5)

- [ ] All tests pass (full test suite)
- [ ] Manual testing of complete user workflows
- [ ] Audio output verified (can actually hear playback)
- [ ] Error handling tested (corrupt files, missing files)
- [ ] Pro gating verified (FLAC restriction works)
- [ ] Memory profiling (no leaks)
- [ ] Performance acceptable (no UI freezing)
- [ ] Code review completed
- [ ] Documentation complete

---

## 5. Development Environment Setup

### 5.1 Project Structure

```
HarmoniaPlayer/
├── App/
│   └── HarmoniaPlayer/
│       ├── HarmoniaPlayer/
│       │   ├── Shared/
│       │   │   ├── Models/
│       │   │   │   ├── AppState.swift
│       │   │   │   ├── CoreFeatureFlags.swift
│       │   │   │   ├── PlaybackError.swift
│       │   │   │   ├── PlaybackState.swift
│       │   │   │   ├── Playlist.swift
│       │   │   │   ├── Track.swift
│       │   │   │   └── ViewPreferences.swift
│       │   │   └── Services/
│       │   │       ├── CoreFactory.swift
│       │   │       ├── CoreServiceProviding.swift
│       │   │       ├── HarmoniaCoreProvider.swift
│       │   │       ├── IAPManager.swift
│       │   │       ├── PlaybackService.swift
│       │   │       └── TagReaderService.swift
│       │   └── macOS/
│       │       └── Free/
│       │           └── HarmoniaPlayerApp.swift
│       └── HarmoniaPlayerTests/
│           ├── FakeInfrastructure/
│           │   ├── FakeCoreProvider.swift
│           │   ├── FakeTagReaderService.swift
│           │   └── MockIAPManager.swift
│           ├── SharedTests/
│           │   ├── AppStateErrorHandlingTests.swift
│           │   ├── AppStateMetadataTests.swift
│           │   ├── AppStatePlaybackControlTests.swift
│           │   ├── AppStatePlaybackStateTests.swift
│           │   ├── AppStatePlaybackTrackTests.swift
│           │   ├── AppStatePlayerlistTests.swift
│           │   ├── AppStateTests.swift
│           │   ├── AppStateTrackSelectionTests.swift
│           │   ├── CoreFactoryTests.swift
│           │   ├── CoreFeatureFlagsTests.swift
│           │   ├── FakePlaybackServiceTests.swift
│           │   ├── FakeTagReaderServiceTests.swift
│           │   ├── IAPManagerTests.swift
│           │   ├── PlaybackErrorTests.swift
│           │   ├── PlaybackStateTests.swift
│           │   ├── PlaylistTests.swift
│           │   ├── TrackTests.swift
│           │   └── ViewPreferencesTests.swift
│           └── HarmoniaPlayerTests.swift
└── docs/
    └── slice/
        └── HarmoniaPlayer_development_plan.md  (this file)
```

### 5.2 Dependencies

**Package.swift:**
```swift
dependencies: [
    .package(
        url: "https://github.com/OneOfWolvesBilly/HarmoniaCore-Swift.git",
        from: "0.1.0"
    )
]
```

### 5.3 Test Target Configuration

**In Xcode Project:**
- Target: HarmoniaPlayerTests
- Host Application: HarmoniaPlayer-macOS-Free
- Bundle Resources: Tests/Resources/
- Dependencies: HarmoniaCore (via SPM)

---

## 6. Code Quality Standards

### 6.1 Testing Standards

**Every test must:**
- Have a clear, descriptive name
- Test one behavior
- Be independent (no test order dependency)
- Clean up resources (if any)
- Use XCTAssert variants appropriately

**Example:**
```swift
func testPlaybackStateTransitionsFromIdleToPlaying() throws {
    // Arrange
    let factory = CoreFactory()
    let iap = MockIAPManager(isProUser: false)
    let appState = AppState(factory: factory, iap: iap)
    
    let testURL = Bundle.module.url(forResource: "test_playback", withExtension: "mp3")!
    appState.load(urls: [testURL])
    
    // Act
    try appState.play(trackID: appState.playlist.tracks[0].id)
    
    // Assert
    XCTAssertEqual(appState.playbackState, .playing)
}
```

### 6.2 Implementation Standards

**Code must:**
- Follow Swift API Design Guidelines
- Use clear, descriptive names
- Include documentation comments for public APIs
- Handle errors explicitly
- Use `@MainActor` for UI-related code

**Example:**
```swift
/// Loads audio files into the playlist.
/// 
/// Files are added without metadata enrichment in this implementation.
/// Use `enrichTrack(url:)` separately for metadata reading.
/// 
/// - Parameter urls: Array of file URLs to load
func load(urls: [URL]) {
    for url in urls {
        let track = Track(
            id: UUID(),
            url: url,
            title: url.lastPathComponent,
            artist: "",
            album: "",
            duration: nil
        )
        playlist.tracks.append(track)
    }
}
```

---

## 7. Git Workflow

### 7.1 Branch Strategy

```
main
  ├── feat/slice-1-foundation
  ├── feat/slice-2-playlist
  ├── feat/slice-3-metadata
  ├── feat/slice-4-playback
  ├── feat/slice-5-integration
  └── feat/slice-6-ui-mvp
```

### 7.2 Commit Message Format

Commit messages follow [Workflow](../workflow.md) §5.2.

### 7.3 PR Requirements

Before merging each slice:
- [ ] All tests pass
- [ ] Manual verification completed
- [ ] Code reviewed
- [ ] Documentation updated
- [ ] No merge conflicts

---

## 8. Timeline Estimation

| Slice | Estimated Time | Complexity |
|-------|---------------|------------|
| Slice 1 | 2-3 hours | Low |
| Slice 2 | 2-3 hours | Low |
| Slice 3 | 3-4 hours | Medium |
| Slice 4 | 4-6 hours | High |
| Slice 5 | 4-6 hours | High |
| Slice 6 | 3-5 hours | Medium |
| **Total** | **18-27 hours** | - |

**Note:** These are estimates for implementation only, not including:
- Xcode project setup
- Test audio file preparation
- Documentation writing
- Code review and iteration

---

## 9. Risk Mitigation

### 9.1 Potential Issues

| Risk | Impact | Mitigation |
|------|--------|------------|
| HarmoniaCore API changes | High | Pin to specific version, update together |
| Test audio file issues | Medium | Prepare multiple backup files |
| Platform-specific bugs | Medium | Test on multiple macOS versions |
| Performance issues | Low | Profile early, optimize if needed |

### 9.2 Fallback Plans

**If HarmoniaCore has issues:**
1. Document the issue in HarmoniaCore repo
2. Implement workaround in HarmoniaPlayer (temporary)
3. Fix in HarmoniaCore
4. Remove workaround

**If tests are flaky:**
1. Investigate root cause
2. Add retry logic if necessary (audio I/O timing)
3. Use longer timeouts for CI environment

---

## 10. Success Criteria (Slices 1–6)

**Slices 1–6 are complete. All criteria below have been met:**

- ✅ All 6 slices implemented and tested
- ✅ Can load audio files and display metadata
- ✅ Can play, pause, stop, seek audio
- ✅ Playlist management works correctly
- ✅ SwiftUI UI is functional — user can operate the app without code
- ✅ Error handling is robust
- ✅ Pro feature gating works (format gating for FLAC/DSD)
- ✅ No crashes or memory leaks
- ✅ Documentation complete
- ✅ Code reviewed and approved
- ✅ Ready for user testing

---

## Appendix A: Quick Reference

### Running Tests

```bash
# All tests
swift test

# Specific test file
swift test --filter HarmoniaPlayerTests.CoreFactoryTests

# In Xcode
⌘U (Run all tests)
⌃⌥⌘U (Run tests in current file)
```

### Manual Verification

```bash
# Open project
open App/HarmoniaPlayer/HarmoniaPlayer.xcodeproj

# Build and run
⌘R

# Run with debugger
⌘Y (then ⌘R)
```

### Test Audio Generation (Slice 5-B)

```bash
# Generate silent test file (requires ffmpeg)
ffmpeg -f lavfi -i anullsrc=r=44100:cl=stereo -t 5 -acodec libmp3lame test_playback.mp3

# Add metadata tags
ffmpeg -i test_playback.mp3 -metadata title="Test Track" \
  -metadata artist="Test Artist" -metadata album="Test Album" \
  test_tagged.mp3

# Generate corrupt file
echo -n "" > test_corrupt.mp3
```
---

## 11. Slices 7–9 Overview

Slices 7–9 were scoped after Slice 6 completion. Each slice has its own
spec file; this section provides a summary for orientation.

### 11.1 Scope Evolution

The original plan targeted Slice 6 as the v1.0.0 gate. After completing
Slice 6, the gate moved twice as scope expanded:

- **Slices 7–8** — additional Free tier features required for a
  releasable v1.0.0; the v1.0.0 gate moved to Slice 8.
- **Slice 9** — initially planned as the v2.0.0 Pro tier slice; expanded
  during execution into the v1.0.0 close-out (StoreKit 2 IAP
  infrastructure, EQ, lyrics display, Now Playing integration, App
  Sandbox, App Store ship preparation). The v1.0.0 gate moved to Slice 9.
- **Pro tier** (FLAC / DSD playback + Tag Editor) for v2.0.0 — not yet
  numbered. It was once planned as Slice 10, with sub-slices 10-C
  (multi-artwork sibling reads) and 10-D (lyrics write-back); Slice 10 was
  later reassigned to the slice/version token cleanup and the Pro features
  went back to being unnumbered. Documents written before that reassignment
  still carry the old identifiers and are annotated in place rather than
  rewritten. Slice numbers are assigned when a slice opens, taking the next
  free number at that moment; reserving numbers for future work is no
  longer done. Slice 9's growth to 28 sub-slices (9-A…9-AB) came from
  bundling distinct concerns into one slice — each concern now gets its
  own numbered slice instead.
- **AppState decomposition refactor (pre-Pro milestone)** — the program
  that precedes the Pro tier. It carries no version label of its own:
  releases are cut by tagging `main` (§11.23), so each completed stage
  ships with whichever release is tagged after it lands. Design
  authority: `docs/slice/appstate_refactor_plan.md`.
  Opened stages: Slice 10 (token cleanup), Slice 12 (strict-concurrency
  baseline), Slice 13 (AlertCenter extraction), Slice 14 (LyricsStore
  extraction); later stages are numbered as they open. Slice 11 sits between them and is not part of this
  program — see §11.6. The pre-Pro milestone also carries further candidate
  slices outside this program (window-menu declarative semantics, lyrics
  expansion backlog, …) — likewise numbered when they open. Slice 15
  (drag-and-drop lyrics attach) is the first slice drawn from the lyrics
  expansion backlog and is likewise outside the program — see §11.10.
  Slice 17 (crash-on-exception policy) is a defect-fix slice against the
  shipped app, outside the program — see §11.12. Slice 18 (correcting the
  window descriptions in the living docs) is a documentation-only
  housekeeping slice, outside the program — see §11.13. Slice 21 (File
  Info source row overlap) is a defect-fix slice against the shipped app,
  outside the program — see §11.16. Slice 22 (resizable Settings window),
  Slice 23 (player utility row), and Slice 24 (player panel per-row
  views) are defect-fix slices against the shipped app, outside the
  program — see §11.17, §11.18, and §11.19. Slice 25 (repeat and shuffle
  in the transport row) is a layout-adjustment slice against the shipped
  app, outside the program — see §11.20.

### 11.2 Slice 7: UX and Data Layer (Free)

**Spec:** `docs/slice/slice_07_micro.md`

| Sub-slice | Content | Status |
|---|---|---|
| 7-A | Volume control end-to-end (AudioOutputPort → PlayerView) | ✅ |
| 7-B | Multiple playlist tabs (create, rename, delete) | ✅ |
| 7-C | M3U8 playlist import / export (absolute + relative paths) | ✅ |
| 7-D | Drag-to-reorder tracks in PlaylistView | ✅ |
| 7-E | Persistence via UserDefaults (playlists, settings, volume) | ✅ |
| 7-F | UI localisation — English, Japanese, Traditional Chinese | ✅ |
| 7-G | Column customization + sort; Track model expansion (Groups A–E) | ✅ |
| 7-H | File Info Panel (read-only technical info + editable source URL) | ✅ |

**Testing approach:** Unit tests (FakePlaybackService) for all AppState
behaviour. Column customization persisted via `@AppStorage` in the View
layer (not AppState).

### 11.3 Slice 8: UX Polish and Advanced Playback (Free)

**Spec:** `docs/slice/slice_08_micro.md`

| Sub-slice | Content | Status |
|---|---|---|
| 8-A | Menu bar UX fixes + UndoManager (⌘Z / ⌘⇧Z) | ✅ |
| 8-B | Mini Player floating window (⌘M, always on top) | ✅ |
| 8-C | ReplayGain volume normalisation (off / track / album mode) | ✅ |

### 11.4 Slice 9: v1.0.0 Close-Out (Free; StoreKit IAP infrastructure built but hidden)

**Spec:** `docs/slice/slice_09_micro.md`

Slice 9 was initially scoped as the Pro tier / Tag Editor slice (v2.0.0).
During execution it expanded into the v1.0.0 close-out: it landed the
StoreKit 2 IAP infrastructure (Paywall built but hidden in Free), plus
several Free-tier features and ship-preparation work needed before App
Store submission.

| Sub-slice | Content | Status |
|---|---|---|
| 9-A | StoreKit 2 IAP infra + Paywall (built, hidden) + v1.0.0 Free load gate | ✅ |
| 9-B | HarmoniaCore replaceItemAt fix + FileInfoView read-only + FileOriginService | ✅ |
| 9-C | Codec + Encoding fields (TagBundle → Track → FileInfoView) | ✅ |
| 9-D | FileInfoView `.sheet` → independent `WindowGroup` | ✅ |
| 9-E | Polling loop CPU fix (`CancellationError` handling) | ✅ |
| 9-F | Error reporting Phase 1 (`lastErrorDetail` + mailto) | ✅ |
| 9-G | Play/Pause menu label investigation (`@FocusedObject` limitation) | ✅ |
| 9-H | Mini Player menu bar fix (hiddenTitleBar + focusedSceneValue) | ✅ |
| 9-I | Xcode warning cleanup | ✅ |
| 9-J | Lyrics display (USLT embedded + sidecar `.lrc`, full text) | ✅ |
| 9-K | Equalizer (10-band, global, custom presets) | ✅ |
| 9-L | macOS Now Playing integration (Control Center / lock screen / media keys) | ✅ |
| 9-M | Re-enable App Sandbox + directory bookmark for sibling file access | ✅ |
| 9-N | HarmoniaCore cleanup: `MonotonicTimePort` rename + `FileAccessPort` deletion | ✅ |
| 9-O | v1.0.0 ship close-out: PrivacyInfo + Info.plist build phase + tab bar context menus | ✅ |
| 9-P | v1.0.0 ship close-out: version number alignment + scheme migration | ✅ |
| 9-Q | Mac App Store ship blockers: FreeTierIAPManager swap + release-ready docs | ✅ |
| 9-R | Main-window stable identifier + lyrics button always visible (disabled when no track) | ✅ |
| 9-S | Persist repeat and shuffle mode on change | ✅ |
| 9-T | Natural completion resolved against the playing playlist | ✅ |
| 9-U | Mini Player marquee pauses at both ends before looping | ✅ |
| 9-V | EQ persistence: named presets only + flat-preset fallback on load | ✅ |
| 9-W | File-backed playlist store (`playlists.json`) + artwork/lyrics excluded from persistence | ✅ |
| 9-X | Remove all selected tracks via `removeTracks` (multi-select batch) | ✅ |
| 9-Y | New / Import added to the per-tab playlist context menu | ✅ |
| 9-Z | Playlist table drag-to-reorder (plain-text transfer) | ✅ |
| 9-AA | Main window reopenable + mutually exclusive with Mini Player | ✅ |
| 9-AB | Mini Player / seek shortcuts aligned with macOS conventions (⇧⌘M, ⌥⌘←/→) | ✅ |

**Pro feature gating** for FLAC and DSD playback is implemented in
`AppState.play(trackID:)`. StoreKit 2 infrastructure is wired and the
Paywall UI is built; both are hidden in v1.0.0. Activating the real Pro
purchase flow and exposing the Paywall is v2.0.0 work (the Pro tier slice,
numbered when it opens).

**v1.0.0 gate:** Slice 9 complete (through the post-close-out fix sub-slices, 9-Q…9-AB).

### 11.5 Slice 10: Slice/Version Token Cleanup (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_10_micro.md`

First stage of the AppState decomposition refactor program (design
authority: `docs/slice/appstate_refactor_plan.md`). Strips forbidden
slice/version tokens from the Swift sources the refactor will **not**
touch: 44 HarmoniaPlayer files + 1 HarmoniaCore file.

| Slice | Content | Status |
|---|---|---|
| 10 | Slice/version token cleanup outside the refactor-touched set | ✅ |

### 11.6 Slice 11: Sleep/Wake Playback Recovery (v1.0.1)

**Spec:** `docs/slice/slice_11_micro.md`

Patch release against shipped v1.0.0, and not part of the AppState
decomposition refactor program that surrounds it. After a system sleep/wake
cycle playback never resumes, yet `AppState.playbackState` stays
`.playing`, so the window, Control Center and the lock screen all report
playing with no audio. Scheduled ahead of the remaining AppState-refactor
program stages so the later `PlaybackController` extraction moves corrected
behaviour rather than carrying the defect through five store extractions.

| Sub-slice | Content | Status |
|---|---|---|
| 11-A | Sleep/wake auto-resume + polling state reflection + SPM pin bump | ✅ |

The audio-pipeline half of this defect is a HarmoniaCore concern, specified
and implemented in that repository under its own `docs/specs/` structure.
Slice 11 states only the behavioural contract HarmoniaPlayer depends on
(spec §Dependencies, HC-1 / HC-2 / HC-3) and takes the satisfying revision
as an SPM pin — it does not specify HarmoniaCore ports, adapters or
services.

### 11.7 Slice 12: Strict-Concurrency Warning Baseline (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_12_micro.md`

Second stage of the AppState decomposition refactor program. Enables
`SWIFT_STRICT_CONCURRENCY = complete` on the app, test, and UITest targets
while keeping the Swift 5 language mode, and records the warning baseline
that later stages burn down.

| Slice | Content | Status |
|---|---|---|
| 12 | Complete strict-concurrency checking + warning baseline | ✅ |

### 11.8 Slice 13: Extract AlertCenter (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_13_micro.md`

Third stage of the AppState decomposition refactor program: the first
store extraction (`@MainActor @Observable AlertCenter` behind the AppState
strangler facade); serves as the structural template for the later store
extractions.

| Slice | Content | Status |
|---|---|---|
| 13 | AlertCenter extraction + @Environment view migration + test migration | ✅ |

### 11.9 Slice 14: Extract LyricsStore (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_14_micro.md`

Fourth stage of the AppState decomposition refactor program: the second
store extraction (`@MainActor @Observable LyricsStore` behind the AppState
strangler facade). Takes ownership of the lyrics service dependencies and
removes the migrated facade surface in the same slice — the lyrics state
has no internal readers left once its views and tests migrate. Remaining
program stages (SettingsStore, PlaybackController, PlaylistCollection,
Swift 6 language-mode switch) are numbered and given their own sections
when they open — scope freezes live in `appstate_refactor_plan.md` §7.

| Slice | Content | Status |
|---|---|---|
| 14 | LyricsStore extraction + @Environment view migration + test migration | ✅ |

### 11.10 Slice 15: Drag-and-Drop Lyrics Attach (pre-Pro milestone)

**Spec:** `docs/slice/slice_15_micro.md`

First slice drawn from the pre-Pro lyrics expansion backlog, outside the
AppState decomposition refactor program. Dropping a `.lrc` file onto the
now-playing surface copies it to the track's sidecar position via a
Related-Items coordinated write, persists the preference, and shows the
lyrics immediately without interrupting playback. Builds on the Slice 14
`LyricsStore` (new behavior lands as store methods; AppState untouched).

| Slice | Content | Status |
|---|---|---|
| 15 | Drag-and-drop `.lrc` attach (copy-to-sidecar) + confirm/error surfaces | ✅ |

### 11.11 Slice 16: Extract SettingsStore (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_16_micro.md`

Fifth stage of the AppState decomposition refactor program: the third
store extraction (`@MainActor @Observable SettingsStore` behind the
AppState strangler facade). Takes ownership of the IAP manager and the
three settings persistence keys, persisting each on change instead of via
AppState Combine sinks, and introduces the first root-wired store
closures (`onReplayGainModeChanged`, `onPaywallRequested`). Facade
forwarders survive only for members with remaining internal readers.

| Slice | Content | Status |
|---|---|---|
| 16 | SettingsStore extraction + persistence split + @Environment view migration + test migration | ✅ |

### 11.12 Slice 17: Crash-on-Exception Policy (defect fix)

**Spec:** `docs/slice/slice_17_micro.md`

Defect-fix slice against the shipped app, outside the AppState
decomposition refactor program. AppKit's default swallows a main-thread
exception and continues the run loop, leaving an unusable, unquittable
process — the shipped 1.0.0 app reached that state; this slice registers the
`NSApplicationCrashOnExceptions` user default at launch so an uncaught
main-thread exception terminates the process and writes a crash report,
adds a Debug-only launch-argument trigger to verify it in the real app,
and guards the registration with a hosted unit test. The Slice 9-AA
window-lifecycle decisions (D5) are unchanged. Ships in v1.0.1
(see §11.23).

| Slice | Content | Status |
|---|---|---|
| 17 | Crash-on-exception policy + debug raise trigger + registration test | ✅ |

### 11.13 Slice 18: Correct the Window Descriptions in the Living Docs (docs housekeeping)

**Spec:** `docs/slice/slice_18_micro.md`

Documentation-only follow-up to Slice 9-AA, outside the AppState
decomposition refactor program. Slice 9-AA (`slice_09_window_menu_micro.md`)
made the main window reopenable: the main window became a single
`Window` with id `"main"`, an application delegate handles the Dock
click, the Mini Player and the main window became two modes of one
player surface, and each window's automatic menu items were removed.
9-AA updated `user_guide.md` only, so three developer-facing
descriptions still show the earlier design: the development guide's
window-identification section (main window as an id-less `WindowGroup`),
the implementation guide's entry-point example (the pre-9-AA entry), and
the `AppDelegate.swift` header (Mini Player hides the main window; Dock
click always shows it). Noticed during Slice 17's full read of the
living docs. This slice rewrites those three descriptions to match what
9-AA shipped; text and comments only, no behaviour change. Not a v1.0.1
contents item; rides on `main`.

| Slice | Content | Status |
|---|---|---|
| 18 | Window-scene descriptions realigned with the shipped 9-AA design (dev guide §9.7, impl guide §6.1, AppDelegate header) | ✅ |

### 11.14 Slice 19: Extract PlaybackController (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_19_micro.md`

Sixth stage of the AppState decomposition refactor program: the fourth
and largest store extraction (`@MainActor @Observable PlaybackController`
behind the AppState strangler facade). Takes ownership of the playback
service, the transport / navigation / polling / ReplayGain / error-mapping
/ sleep-wake code, and the three playback persistence keys; replaces the
last Combine sinks and publisher hand-offs in AppState init with
store-side `didSet` logic, root-wired closures, and store-owned
publishers; introduces the transitional `PlaylistContext` protocol;
migrates the four views that read playback state; and re-homes the
playback test files on the store. Facade forwarders survive only for
members with remaining internal or un-migrated-view readers.

| Slice | Content | Status |
|---|---|---|
| 19 | PlaybackController extraction + PlaylistContext + Combine replacement + persistence split + @Environment view migration + test migration | ✅ |

### 11.15 Slice 20: Extract PlaylistCollection (pre-Pro milestone; AppState Refactor Program)

**Spec:** `docs/slice/slice_20_micro.md`

Seventh stage of the AppState decomposition refactor program: the fifth
and last store extraction (`@MainActor @Observable PlaylistCollection`
behind the AppState strangler facade). Takes ownership of the playlist
state, the playlist / tab / undo / M3U8 / persistence / metadata-refresh
code, the format statics, the undo manager, and the playlist services;
routes the playlist mutations' effects on playback through root-wired
closures into `PlaybackController` reaction methods; hands the controller
its `PlaylistContext` at construction (the collection conforms); migrates
`PlaylistView`, the Commands, and the remaining playlist readers in
`MiniPlayerView`, `PlayerView`, and `FileInfoView`; deletes every facade
forwarder whose last internal reader leaves; and re-homes the playlist
test files on the store. AppState keeps construction + wiring, the
terminate-time save-all, and the Mini Player playlist switch.

| Slice | Content | Status |
|---|---|---|
| 20 | PlaylistCollection extraction (incl. M3U8) + playlist → playback reaction closures + PlaylistContext at controller init + facade removal + @Environment view migration + test migration | ✅ |

### 11.16 Slice 21: File Info Source Row Overlap (defect fix)

**Spec:** `docs/slice/slice_21_micro.md`

Defect-fix slice against the shipped app, outside the AppState
decomposition refactor program. The File Info window's SOURCE section
caps each `kMDItemWhereFroms` row at two lines; once the user clicks into
a URL that needs more, the field editor behind the selectable text lays
the whole string out while the row keeps its two-line height, and the
extra lines are painted over the next source. This slice removes the cap
so every source row is as tall as its text, keys the rows by position so
identical sources render as separate rows, and keeps the text selectable.
Ships in v1.0.1 (see §11.23).

| Slice | Content | Status |
|---|---|---|
| 21 | Source rows grow with their text; rows keyed by position | ✅ |

### 11.17 Slice 22: Resizable Settings Window (defect fix)

**Spec:** `docs/slice/slice_22_micro.md`

Defect-fix slice against the shipped app, outside the AppState
decomposition refactor program. The Settings window is declared with the
SwiftUI `Settings` scene, which on macOS 26 creates a window without the
resizable style flag: it opens at 900 × 450 pt, its form needs about
573 pt, and the user can neither drag it larger nor reach the lower
sections without scrolling. This slice declares the window as a plain
`Window("Settings", id: "settings")` scene like the Equalizer and Mini
Player windows, supplies the app-menu "Settings…" item and ⌘, from
`HarmoniaPlayerCommands`, opens the window at a size that shows the whole
form, and leaves its frame to AppKit's per-scene autosave. Ships in
v1.0.1 (see §11.23).

| Slice | Content | Status |
|---|---|---|
| 22 | Settings as a resizable `Window` scene with its own menu command | ✅ |

### 11.18 Slice 23: Player Utility Row (defect fix)

**Spec:** `docs/slice/slice_23_micro.md`

Defect-fix slice against the shipped app, outside the AppState
decomposition refactor program. The player panel drew its lyrics,
Equalizer, and "more" controls in a `ZStack` over the album art, so at
the panel's usual widths the icons landed on the artwork. This slice
makes the panel a single column whose first row is a utility row above
the art: at rest it shows only a "more" button at the trailing edge; one
click slides in the lyrics, Equalizer, and Mini Player buttons from the
right; the row has a fixed height, so the art never moves. The row is its
own `UtilityRowView` struct, so toggling it re-renders the row alone. An
expanded row collapses on its own once the pointer has been off it for a
delay set in Settings → Now Playing (`hp.utilityRowCollapseDelay`, 3 s
default, 1–10 s or Never). Ships in v1.0.1 (see §11.23).

| Slice | Content | Status |
|---|---|---|
| 23-A | Utility controls in an expandable row above the album art | ✅ |
| 23-B | Auto-collapse after a pointer-away delay, adjustable in Settings | ✅ |

### 11.19 Slice 24: Player Panel Per-Row Views (defect fix)

**Spec:** `docs/slice/slice_24_micro.md`

Defect-fix slice against the shipped app, outside the AppState
decomposition refactor program. The album art flashed dark when the
volume slider gained or lost focus and while the window was resized,
because the whole player panel was one view: every position update,
volume change, or size change re-ran every row and decoded the artwork
again. This slice gives each row of the panel its own private view, so a
row re-renders only when the data it reads changes, and keeps the decoded
artwork in an `ArtworkImageCache` that decodes once per track. While
playing only the seek row re-renders; a resize decodes nothing; a track
change decodes once. Nothing the user sees changes apart from the flash
being gone. Ships in v1.0.1 (see §11.23).

| Slice | Content | Status |
|---|---|---|
| 24-A | Player panel as one view per row; artwork decoded once per track | ✅ |

### 11.20 Slice 25: Repeat and Shuffle in the Transport Row (layout adjustment)

**Spec:** `docs/slice/slice_25_micro.md`

Layout-adjustment slice against the shipped app, outside the AppState
decomposition refactor program. The repeat and shuffle buttons had a row
of their own beneath the transport buttons, which left an almost empty
line in the player panel. This slice moves repeat to the left of previous
and shuffle to the right of next, 24 pt apart like the other buttons, and
removes the separate row; the album art gains its height. The icons keep
their size, tints, tooltips, and enabled rule, and each button is its own
view, so pressing one re-renders that button alone. Ships in v1.0.1
(see §11.23).

| Slice | Content | Status |
|---|---|---|
| 25-A | Repeat and shuffle join the transport row | ✅ |

### 11.21 Slice 26: Volume and Active Playlist Stored on Change (defect fix)

**Spec:** `docs/slice/slice_26_micro.md`

Defect-fix slice against the shipped app, outside the AppState
decomposition refactor program. The volume was stored only when the app
quit normally, and the selected playlist tab only when a playlist's
content changed or the app quit normally, so a force quit or a crash
brought back an older volume and could reopen a tab the user had already
left. This slice stores both when they change, the way repeat, shuffle,
and the Settings values already are: `PlaybackController.volume` and
`PlaylistCollection.activePlaylistIndex` write their keys in `didSet`,
`saveVolume()` is removed, and the terminate-time save writes only the
playlists. The key names and types are unchanged, so values stored by
v1.0.0 are read as before. Ships in v1.0.1 (see §11.23).

| Slice | Content | Status |
|---|---|---|
| 26-A | Volume and active playlist index stored at change time | ✅ |

### 11.22 Slice 27: Mini Player Repeat Button at the Left End (layout adjustment)

**Spec:** `docs/slice/slice_27_micro.md`

Layout-adjustment slice against the shipped app, outside the AppState
decomposition refactor program. The Mini Player showed its repeat button
to the right of next, while the main window has it to the left of
previous. This slice moves the Mini Player's repeat button to the left
end of its row, so the row reads repeat, previous, play / pause, next,
shuffle, track list, and repeat and shuffle flank the transport buttons
in both windows. The button keeps its icon, size, colours, and action;
the row's 16 pt spacing and its other buttons are unchanged. The six
buttons of the row gain `mini-` accessibility identifiers, and a UI test
checks their order. Ships in v1.0.1 (see §11.23).

| Slice | Content | Status |
|---|---|---|
| 27-A | Mini Player repeat button at the left end of the row | ✅ |

### 11.23 Version Targets

| Version | Gate | Description |
|---|---|---|
| v1.0.0 | Slice 9 complete | Free tier feature complete; first public release |
| v1.0.1 | Every v1.0.1 item below complete | Free patch: defect fixes and responsiveness against shipped v1.0.0 (see the v1.0.1 contents table); tagged on `main`, so everything on `main` at the tag ships with it |
| v2.0.0 | Pro tier program complete (P0–P6); the pre-Pro milestone (AppState decomposition refactor + Free candidate slices, no version label) and v1.0.1 are complete first | Pro tier; Tag Editor + FLAC/DSD playback via App Store IAP |

**v1.0.1 contents.** v1.0.1 is released once every
item below is complete. Items are listed in handling order; an item whose
slice has not opened yet has no slice number (no reservations).

| Slice | Item | Status |
|---|---|---|
| 11 | Sleep/wake playback recovery | ✅ |
| 17 | Crash-on-exception policy | ✅ |
| 21 | File Info SOURCE section: a long URL overlaps the next row | ✅ |
| 22 | Settings window cannot be enlarged to fit its form without scrolling | ✅ |
| 26 | Change-time persistence of `volume` and `activePlaylistIndex` (BL-17A-01) | ✅ |
| at open | Playlist interaction latency and CPU load while playing | not opened |
| at open | Import speed for large batches | not opened |
| 23 | Player panel: the utility controls (lyrics, equalizer, Mini Player, more) sit in an expandable row above the album art instead of overlaying it; the row auto-collapses after a Settings-adjustable delay | ✅ |
| 24 | Player panel: the album art no longer flashes when the volume slider gains or loses focus or the window is resized; each row of the panel re-renders on its own data, and the artwork is decoded once per track | ✅ |
| 25 | Player panel: repeat and shuffle sit at the two ends of the transport row instead of on a row of their own | ✅ |
| at open | Secondary windows come back at relaunch: the Equalizer is restored when it was open at quit, and the Mini Player is kept away only by a close-on-launch workaround in `HarmoniaPlayerApp.init`; declare `.restorationBehavior(.disabled)` on the Mini Player, Equalizer, Settings, and File Info scenes and retire the workaround. Launch always shows the main window: today, force-quitting after ten seconds or more in the Mini Player and relaunching shows no window until the app is reopened from the Dock. The main window and the Mini Player switch through one action that closes the other and then opens the requested one, used by every entry point, instead of the present rule that waits for a window to become key (`slice_window_restoration_micro_draft.md`); its own slice, position in the order decided at open | not opened |
| 27 | Mini Player: the repeat button sits at the left end of the row, where the main window has it, instead of to the right of next; both windows share the order repeat, previous, play/pause, next, shuffle | ✅ |

Deferred past v1.0.1: legacy tag-text encoding (ID3 text without a
declared Unicode encoding) — no operational impact while tag editing
does not exist.

**Pre-Pro milestone candidates** (Free, no version label, numbered at
open):

- Window-menu declarative semantics.
- Lyrics expansion backlog (the Slice 9-J deferred list).
- Lyrics panel context menu (one slice; folds in BL-15A-01 and
  BL-9J-01). The lyrics text becomes display-only: `.textSelection(.enabled)`
  is dropped, because AppKit backs selectable text with an `NSTextView`
  whose right-click menu (Cut / Paste greyed, Font, Writing Tools,
  Summarize, Spelling and Grammar, Substitutions, Speech) is not player
  functionality. A `.contextMenu` on the panel carries exactly two items:
  - **Clear lyrics** (BL-15A-01). Slice 15 copies the dropped file next
    to the audio file and persists the `.lrc` preference, but offers no
    way to undo it: a wrongly attached file keeps resolving for that
    track until the user deletes the sidecar in Finder. Needs a detach
    action on `LyricsStore` (coordinated delete of the sidecar,
    preference cleared, resolution refreshed) behind a confirmation.
  - **Choose lyrics file** (BL-9J-01, the Slice 9-J deferred custom file
    selection). An `NSOpenPanel` limited to `.lrc`; the chosen file goes
    through the Slice 15 install path (copy to the sidecar position,
    replace confirmation when one exists), so no `customPath` no-copy
    mode is introduced.
  Time-synchronised ("dynamic") lyrics and a karaoke mode are not in the
  menu: each is added to it by its own slice when it ships
  (`slice_pro_micro_draft.md` stage P5; karaoke is post-v2.0.0).
- Lyrics editor. A dedicated editing page for the current track's
  lyrics that shows each line's timestamp apart from its text, so the
  words can be corrected without touching the timing, and writes the
  result back to the sidecar `.lrc`. Decided at open: the tier (Free, or
  the Pro Tag Editor's lyrics tab), its entry point, and whether embedded
  USLT lyrics are written back here — `slice_pro_micro_draft.md` stage
  P4 currently places lyrics write-back in the Pro Tag Editor and defers
  timestamp editing past v2.0.0, so one of the two must move.
- Alert presentation (one slice; folds in BL-22A-01). The five `NSAlert`
  sites — the "Restart Required" prompt in `SettingsView` (hard-coded
  English strings), and the export-failed / import-missing notices
  duplicated between `HarmoniaPlayerCommands` and `PlaylistView` — become
  SwiftUI `.alert` presentations routed through `AlertCenter` and
  presented by `ContentView`, as the Slice 13 alerts are; the duplicate
  pair collapses to one definition and the Settings strings get
  localised keys. The relaunch keeps `NSApplication.shared.terminate`,
  because the terminate-time save runs on `willTerminateNotification`.
  Two facts recorded at the Slice 22 product test feed this slice's
  design: the current relaunch does not work (`/usr/bin/open` on the
  still-running bundle only activates it, then the process terminates
  and nothing comes back), and in-app strings already follow
  `SettingsStore.languageBundle` live, so only the system-supplied
  strings that read `AppleLanguages` need a relaunch at all — whether
  the prompt and the relaunch are kept is decided when this slice opens.

Release base: `main`. Releases are cut by tagging `main`; no release
branch is used. v1.0.1 therefore carries everything on `main` at the
tag — the AppState-refactor stages completed by then and Slice 15
(drag-and-drop lyrics attach), whose manual acceptance flows are part of
the pre-release regression.