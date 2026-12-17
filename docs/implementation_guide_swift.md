# HarmoniaPlayer Implementation Guide (Swift)

> **Platform:** macOS 15.6+
> **Language:** Swift 6
> **Framework:** SwiftUI, HarmoniaCore-Swift (SPM)
>
> This guide provides concrete implementation patterns for building HarmoniaPlayer
> on macOS using Swift 6 and HarmoniaCore-Swift.

---

## 1. Overview

This guide demonstrates:
- How the Integration Layer bridges HarmoniaCore-Swift to the app
- How `AppState` is wired with dependency injection
- How to integrate StoreKit 2 for Pro unlock
- How errors flow from `CoreError` to `PlaybackError` to the UI
- SwiftUI view patterns and async/await usage
- Testing patterns with test doubles

**Prerequisites:**
- Read [API Reference](api_reference.md) for the complete interface surface
- Review [Module Boundaries](module_boundary.md) for dependency rules
- Understand [HarmoniaCore Architecture](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/01_architecture.md)

**Key mental model:**

```
[HC] PlaybackService  — synchronous (throws CoreError)
              ↓ wrapped by
[HP] HarmoniaPlaybackServiceAdapter  — bridges sync → async, maps CoreError → PlaybackError
              ↓ conforms to
[HP] PlaybackService (app-layer protocol)  — async throws PlaybackError
              ↓ used by
[HP] PlaybackController  — async methods consumed by SwiftUI Views via Task { await ... }
```

HarmoniaCore's own APIs are synchronous. The app-layer `PlaybackService`
protocol defined in HarmoniaPlayer is **async throws**. The Integration Layer
bridges the two.

---

## 2. Integration Layer

The Integration Layer is the **only** place in HarmoniaPlayer where
`import HarmoniaCore` or `import MediaPlayer` is allowed. It consists
of exactly three HarmoniaCore-importing files, one closure-binding
adapter that does not import HarmoniaCore, and one MediaPlayer-importing
adapter for the system Now Playing surface:

1. `HarmoniaCoreProvider.swift` — constructs real HarmoniaCore services
2. `HarmoniaPlaybackServiceAdapter.swift` — wraps `DefaultPlaybackService`
3. `HarmoniaTagReaderAdapter.swift` — wraps `TagReaderPort`
4. `HarmoniaEQAdapter.swift` — bridges Core EQ control surface to `EQService`
   via closures (no `import HarmoniaCore` — see §2.5)
5. `MPNowPlayingAdapter.swift` — bridges `NowPlayingService` to system
   `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter` (only `import
   MediaPlayer` site — see §2.6)

### 2.1 HarmoniaCoreProvider

The single production implementation of `CoreServiceProviding`. Constructs
all platform adapters and wires them into HarmoniaCore services. It also
caches the constructed `HarmoniaCore.PlaybackService` in `sharedCore` so
`makePlaybackService(isProUser:)` and `makeEQService()` operate on the same
audio chain — the EQ node injected at construction time must be the node
that the EQ control surface mutates.

```swift
import Foundation
import HarmoniaCore

final class HarmoniaCoreProvider: CoreServiceProviding {

    private var sharedCore: HarmoniaCore.PlaybackService?

    func makePlaybackService(isProUser: Bool) -> PlaybackService {
        let core = buildCore()
        self.sharedCore = core
        return HarmoniaPlaybackServiceAdapter(core: core)
    }

    func makeTagReaderService() -> TagReaderService {
        HarmoniaTagReaderAdapter(port: AVMetadataTagReaderAdapter())
    }

    func makeLyricsService() -> LyricsService {
        // Pure Application Layer — no HarmoniaCore type to bind, so no
        // closure-binding pattern is needed (unlike makeEQService below).
        // See module_boundary.md §4.4(b) for the rationale.
        DefaultLyricsService()
    }

    func makeEQService() -> EQService {
        // Closure binding — keeps HarmoniaCore types out of HarmoniaEQAdapter.
        let core = sharedCore ?? buildCore()
        self.sharedCore = core
        return HarmoniaEQAdapter(
            setEnabled:   { core.setEQEnabled($0)   },
            setPreamp:    { core.setEQPreamp($0)    },
            setBandGains: { core.setEQBandGains($0) }
        )
    }

    func makeNowPlayingService() -> NowPlayingService {
        // System surface, not the audio core — see §2.6.
        MPNowPlayingAdapter()
    }

    private func buildCore() -> HarmoniaCore.PlaybackService {
        let logger  = OSLogAdapter(subsystem: "HarmoniaPlayer", category: "Playback")
        let time    = MonotonicTimeAdapter()
        let decoder = AVAssetReaderDecoderAdapter(logger: logger)
        let eq      = AVAudioUnitEQAdapter()
        // The same `eq` instance is handed to BOTH the audio output adapter
        // (which splices its node into the live signal chain during configure)
        // AND DefaultPlaybackService (which forwards the EQ control surface).
        // Sharing one instance is what makes setEQEnabled / setEQPreamp /
        // setEQBandGains audible — see module_boundary.md §4.3(c).
        let audio   = AVAudioEngineOutputAdapter(logger: logger, eq: eq)
        return DefaultPlaybackService(
            decoder: decoder,
            audio:   audio,
            time:    time,
            logger:  logger,
            eq:      eq
        )
    }
}
```

The `isProUser` parameter is forwarded for future Pro-tier decoder selection.
Currently the same adapter is used for both tiers.

### 2.2 HarmoniaPlaybackServiceAdapter

Bridges synchronous HarmoniaCore to the async app-layer protocol. Handles
`CoreError` → `PlaybackError` mapping at the module boundary so the app
never sees `CoreError` directly.

```swift
import Foundation
import HarmoniaCore

final class HarmoniaPlaybackServiceAdapter: PlaybackService {

    private let core: HarmoniaCore.PlaybackService

    init(core: HarmoniaCore.PlaybackService) { self.core = core }

    var state: PlaybackState {
        switch core.state {
        case .stopped:      return .stopped
        case .playing:      return .playing
        case .paused:       return .paused
        case .buffering:    return .loading
        case .error(let e): return .error(Self.mapCoreError(e))
        }
    }

    func load(url: URL) async throws {
        do { try core.load(url: url) }
        catch let error as CoreError { throw Self.mapCoreError(error) }
    }

    func play() async throws {
        do { try core.play() }
        catch let error as CoreError { throw Self.mapCoreError(error) }
    }

    func pause() async             { core.pause() }
    func stop() async              { core.stop() }

    func seek(to seconds: TimeInterval) async throws {
        do { try core.seek(to: seconds) }
        catch let error as CoreError { throw Self.mapCoreError(error) }
    }

    func currentTime() async -> TimeInterval { core.currentTime() }
    func duration() async -> TimeInterval    { core.duration() }
    func setVolume(_ volume: Float) async    { core.setVolume(volume) }

    // Boundary: CoreError → PlaybackError.
    // No String payload crosses the module boundary.
    static func mapCoreError(_ error: CoreError) -> PlaybackError {
        switch error {
        case .notFound:        return .failedToOpenFile
        case .ioError:         return .failedToOpenFile
        case .unsupported:     return .unsupportedFormat
        case .decodeError:     return .failedToDecode
        case .invalidState:    return .invalidState
        case .invalidArgument: return .invalidArgument
        }
    }
}
```

Note the fully-qualified `HarmoniaCore.PlaybackService` — `PlaybackService`
alone inside HarmoniaPlayer refers to the app-layer protocol.

### 2.3 HarmoniaTagReaderAdapter

Pure value mapping from HarmoniaCore's `TagBundle` to HarmoniaPlayer's `Track`.
No AVFoundation calls — all metadata reading is done inside HarmoniaCore:

```swift
import Foundation
import HarmoniaCore

final class HarmoniaTagReaderAdapter: TagReaderService {

    private let port: TagReaderPort

    init(port: TagReaderPort) { self.port = port }

    var currentSchemaVersion: Int { TagBundle.currentSchemaVersion }

    func readMetadata(for url: URL) async throws -> Track {
        let bundle = try port.read(url: url)
        let fileFormat = url.pathExtension.uppercased()

        return Track(
            url:              url,
            title:            bundle.title       ?? url.deletingPathExtension().lastPathComponent,
            artist:           bundle.artist      ?? "",
            album:            bundle.album       ?? "",
            duration:         bundle.duration    ?? 0,
            artworkData:      bundle.artworkData,
            albumArtist:      bundle.albumArtist ?? "",
            composer:         bundle.composer    ?? "",
            genre:            bundle.genre       ?? "",
            year:             bundle.year,
            trackNumber:      bundle.trackNumber,
            trackTotal:       bundle.trackTotal,
            discNumber:       bundle.discNumber,
            discTotal:        bundle.discTotal,
            bpm:              bundle.bpm,
            replayGainTrack:  bundle.replayGainTrack,
            replayGainAlbum:  bundle.replayGainAlbum,
            comment:          bundle.comment     ?? "",
            bitrate:          bundle.bitrate,
            sampleRate:       bundle.sampleRate,
            channels:         bundle.channels,
            fileSize:         bundle.fileSize,
            fileFormat:       fileFormat,
            codec:            bundle.codec    ?? "",
            encoding:         bundle.encoding ?? "",
            metadataVersion:  TagBundle.currentSchemaVersion,
            lyrics:           bundle.lyrics.map { hcVariants in
                hcVariants.map { LyricsLanguageVariant(languageCode: $0.languageCode, text: $0.text) }
            }
        )
    }
}
```

### 2.4 CoreFactory (Application Layer)

`CoreFactory` is in the **Application Layer** — it does **not** import
HarmoniaCore. It delegates construction to a `CoreServiceProviding`
implementation, enabling test injection:

```swift
struct CoreFactory {
    let featureFlags: CoreFeatureFlags
    private let provider: CoreServiceProviding

    init(featureFlags: CoreFeatureFlags, provider: CoreServiceProviding) {
        self.featureFlags = featureFlags
        self.provider = provider
    }

    func makePlaybackService() -> PlaybackService {
        let isProUser = featureFlags.supportsFLAC
        return provider.makePlaybackService(isProUser: isProUser)
    }

    func makeTagReaderService() -> TagReaderService {
        provider.makeTagReaderService()
    }

    func makeLyricsService() -> LyricsService {
        provider.makeLyricsService()
    }

    func makeEQService() -> EQService {
        provider.makeEQService()
    }

    func makeNowPlayingService() -> NowPlayingService {
        provider.makeNowPlayingService()
    }
}
```

Production wiring uses `HarmoniaCoreProvider`; tests use `FakeCoreProvider`.

### 2.5 HarmoniaEQAdapter (Integration Layer, no HarmoniaCore import)

`HarmoniaEQAdapter` lives in the Integration Layer alongside the three
importing adapters above, but it **does not** `import HarmoniaCore`. Instead
of holding a `HarmoniaCore.PlaybackService` reference directly, it holds
three closures bound by `HarmoniaCoreProvider.makeEQService()`. The closures
forward `EQService` calls to the Core PlaybackService EQ control surface.

This pattern buys two things:

1. The `import HarmoniaCore` count in HarmoniaPlayer stays at three files
   (see `module_boundary.md` Section 3.2 rule 2).
2. `EQServiceTests` can verify forward semantics without importing
   HarmoniaCore — `IntegrationTests.swift` line 28 forbids HarmoniaCore in
   tests; this adapter side-steps that constraint by design.

```swift
import Foundation

final class HarmoniaEQAdapter: EQService {

    private let setEnabledHook:   (Bool)    -> Void
    private let setPreampHook:    (Float)   -> Void
    private let setBandGainsHook: ([Float]) -> Void

    init(
        setEnabled:   @escaping (Bool)    -> Void,
        setPreamp:    @escaping (Float)   -> Void,
        setBandGains: @escaping ([Float]) -> Void
    ) {
        self.setEnabledHook   = setEnabled
        self.setPreampHook    = setPreamp
        self.setBandGainsHook = setBandGains
    }

    func setEnabled(_ enabled: Bool)    { setEnabledHook(enabled) }
    func setPreamp(_ db: Float)         { setPreampHook(db) }
    func setBandGains(_ gains: [Float]) { setBandGainsHook(gains) }

    // Xcode 26 beta workaround — see development_guide.md §9.6.
    nonisolated deinit { }
}
```

**Swift 6 / Xcode 26 notes:**

- Stored closure types are plain `(Bool) -> Void` / `(Float) -> Void` /
  `([Float]) -> Void`, **not** `@Sendable`. They inherit MainActor isolation
  from `HarmoniaCoreProvider.makeEQService()` and capture the non-Sendable
  `HarmoniaCore.PlaybackService` without crossing an isolation boundary, so
  no Sendable warning is emitted.
- The class declares an **explicit** `nonisolated deinit { }` to sidestep
  the Xcode 26 beta `swift_task_deinitOnExecutorImpl` TaskLocal teardown
  crash. Earlier comments in this section claimed *"no explicit deinit
  avoids the bug"* — that was wrong: it is the **compiler-synthesised**
  deinit on an inferred-`@MainActor` class that fires the bug, and only the
  explicit `nonisolated deinit { }` forces deallocation down the synchronous
  ARC path. The same pattern is applied to `EQCoordinator`, `AppState`, and
  the test-side `FakeEQService` — see `development_guide.md` §9.6 for the
  full rationale and inventory.

### 2.6 MPNowPlayingAdapter (Integration Layer, imports MediaPlayer)

Slice 9-L. `MPNowPlayingAdapter` is the only file in HarmoniaPlayer that
imports the `MediaPlayer` framework. It bridges the application-layer
`NowPlayingService` protocol to two system singletons:

- `MPNowPlayingInfoCenter.default()` — receives push updates (metadata,
  playback state, elapsed time) so the system Now Playing widget reflects
  HarmoniaPlayer state.
- `MPRemoteCommandCenter.shared()` — receives user actions on the system
  surface (Control Center widget, lock screen, AirPods, media keys, Siri)
  and routes them to the seven `NowPlayingService` pull-side callbacks
  that `NowPlayingCoordinator` has assigned.

Constructed once at app launch via `HarmoniaCoreProvider.makeNowPlayingService()`;
lives the process lifetime so Bluetooth / media-key / Siri commands work
at any moment regardless of current playback state.

```swift
import Foundation
import AppKit
import MediaPlayer

final class MPNowPlayingAdapter: NowPlayingService {

    var onPlay: (() -> Void)?
    var onPause: (() -> Void)?
    var onTogglePlayPause: (() -> Void)?
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onStop: (() -> Void)?
    var onSeek: ((Double) -> Void)?

    private let infoCenter = MPNowPlayingInfoCenter.default()
    private let commandCenter = MPRemoteCommandCenter.shared()

    init() {
        registerSupportedCommands()
        disableUnsupportedCommands()
        observeAppTermination()
    }

    func updateCurrentTrack(_ track: Track?) { /* push metadata, artwork */ }
    func updatePlaybackState(_ state: PlaybackState, rate: Double) { /* push state + rate */ }
    func updateElapsedTime(_ seconds: Double) { /* re-anchor scrubber */ }
    func clear() {
        infoCenter.nowPlayingInfo = nil
        infoCenter.playbackState = .unknown
    }

    // ... see api_reference.md §6.5 for the full list of pushed keys,
    //     registered commands, disabled commands, artwork fallback rules,
    //     and app-termination cleanup.
}
```

**Why no `import HarmoniaCore`:** this adapter bridges to a system macOS
surface, not the audio core. `MediaPlayer.framework` does not exist on
Linux; the cross-platform abstraction is `NowPlayingService` (Application
Layer protocol). See `module_boundary.md` §4.5 for the full rationale.

---

## 3. AppState Implementation

`AppState` is the composition root for the feature stores: it constructs
them, wires their closures, and keeps the terminate-time playlist save and
the Mini Player playlist switch. It is `@MainActor` and one file; the playlist
and playback surfaces live in the stores beside it:

| File | Responsibility |
|------|----------------|
| `AppState.swift` | Composition root: stores, coordinators, closure wiring, terminate-time `saveState()`, `switchMiniPlayerPlaylist(to:)` |
| `PlaylistCollection.swift` | Playlists, active index, selection, blocking flag, format statics, undo/redo, File Info request, persistence, metadata refresh |
| `PlaylistCollection+M3U8.swift` | M3U8 import/export |
| `PlaybackController.swift` | Transport state and controls, volume, ReplayGain, polling, error mapping, sleep/wake, persistence |
| `PlaybackController+Navigation.swift` | Next/previous, track-finished handling, shuffle queue |
| `PlaybackController+PlaylistReactions.swift` | Reactions to playlist mutations (shuffle-queue upkeep, stop / advance) |
| `PlaylistContext.swift` | Protocol through which the controller reaches playlist state (`PlaylistCollection` conforms) |

### 3.1 Initialization (Dependency Injection)

```swift
@MainActor
final class AppState: ObservableObject {

    // Alert-surface store. Owns alert, paywall, and File Info request
    // state; views observe it via @Environment(AlertCenter.self).
    let alertCenter: AlertCenter

    // Lyrics store. Owns showLyrics / lyricsResolution and the
    // LyricsService + LyricsPreferenceStore dependencies; views observe it
    // via @Environment(LyricsStore.self).
    let lyricsStore: LyricsStore

    // Settings store. Owns the persisted settings, the tier state
    // (isProUnlocked, featureFlags), languageBundle, and the IAPManager;
    // persists its own keys on change. Views observe it via
    // @Environment(SettingsStore.self).
    let settingsStore: SettingsStore

    // Playlist collection. Owns the playlists, the active index, the table
    // selection, the blocking flag, the UndoManager, the TagReaderService /
    // FileDropService / PlaylistStore dependencies, and the playlist
    // persistence; views observe it via @Environment(PlaylistCollection.self).
    let playlistCollection: PlaylistCollection

    // Playback controller. Owns the playback service, the transport state,
    // navigation, ReplayGain, polling, the playlist reactions, and the
    // playback persistence keys; views observe it via
    // @Environment(PlaybackController.self).
    let playbackController: PlaybackController

    // Owns observable EQ state; views read EQ via `appState.eqCoordinator.…`
    // or @EnvironmentObject.
    let eqCoordinator: EQCoordinator

    // NowPlaying coordinator. Routes the playback controller's publishers
    // and transport methods to the system Now Playing surface via
    // NowPlayingService. A `let`: the controller is constructed first, so
    // the seven action closures capture the controller, not `self`.
    let nowPlayingCoordinator: NowPlayingCoordinator

    // The one forwarder left: the UI string bundle for the views still on
    // @EnvironmentObject and for the Commands.
    var languageBundle: Bundle { settingsStore.languageBundle }

    init(
        iapManager: IAPManager,
        provider: CoreServiceProviding,
        userDefaults: UserDefaults = .standard,
        playlistStore: PlaylistStore? = nil,
        undoManager: UndoManager? = nil,
        lyricsPreferenceStore: LyricsPreferenceStore? = nil,
        eqCoordinator: EQCoordinator? = nil
    ) {
        // Alert store first — no dependencies (Slice 13-A).
        self.alertCenter   = AlertCenter()
        // Settings store — owns the IAP manager, derives the feature flags,
        // and restores the settings keys from userDefaults (Slice 16-A).
        self.settingsStore = SettingsStore(
            iapManager:   iapManager,
            userDefaults: userDefaults
        )

        let coreFactory = CoreFactory(
            featureFlags: settingsStore.featureFlags,
            provider:     provider
        )
        let playbackService  = coreFactory.makePlaybackService()
        let tagReaderService = coreFactory.makeTagReaderService()
        let fileDropService  = FileDropService()

        // Lyrics store — takes ownership of the factory-made service and the
        // injected-or-default preference store. Production builds the
        // default preference store backed by the same userDefaults; tests
        // inject a stub via the parameter.
        let lyricsService = coreFactory.makeLyricsService()
        let lyricsPreferenceStore = lyricsPreferenceStore
            ?? DefaultLyricsPreferenceStore(userDefaults: userDefaults)
        self.lyricsStore = LyricsStore(
            lyricsService: lyricsService,
            lyricsPreferenceStore: lyricsPreferenceStore
        )

        // EQ coordinator — injected variant for tests, default for production.
        // The default uses the same provider's EQService and a store backed by
        // the same `userDefaults` instance, so coordinator state and persisted
        // state stay in sync from t=0.
        self.eqCoordinator = eqCoordinator
            ?? EQCoordinator(
                service: coreFactory.makeEQService(),
                store:   EQPersistenceStore(defaults: userDefaults)
            )

        // Playlist collection — owns the playlist services, the undo manager,
        // and the durable store, and restores the persisted playlists. The
        // store and the manager default to nil and are built here, because a
        // @MainActor initializer cannot run in the nonisolated default-arg
        // context.
        let playlistCollection = PlaylistCollection(
            tagReaderService: tagReaderService,
            fileDropService:  fileDropService,
            playlistStore:    playlistStore ?? FilePlaylistStore(),
            undoManager:      undoManager ?? UndoManager(),
            alertCenter:      alertCenter,
            settingsStore:    settingsStore,
            userDefaults:     userDefaults
        )
        self.playlistCollection = playlistCollection

        // Playback controller — owns the playback service, takes the
        // collection as its playlist context, and restores its own keys
        // (hp.volume, hp.repeatMode, hp.isShuffled) from userDefaults.
        let playbackController = PlaybackController(
            playbackService: playbackService,
            alertCenter:     alertCenter,
            settingsStore:   settingsStore,
            playlistContext: playlistCollection,
            userDefaults:    userDefaults
        )
        self.playbackController = playbackController

        // NowPlayingCoordinator (Slice 9-L). Built from the controller's
        // publishers and transport methods; the closures capture the
        // controller, so no `self` is needed and the property is a `let`.
        // The coordinator never holds an AppState reference.
        self.nowPlayingCoordinator = NowPlayingCoordinator(
            service: coreFactory.makeNowPlayingService(),
            currentTrackPublisher: playbackController.currentTrackPublisher,
            playbackStatePublisher: playbackController.playbackStatePublisher,
            currentTimeProvider: { playbackController.currentTime },
            play: { await playbackController.play() },
            pause: { await playbackController.pause() },
            stop: { await playbackController.stop() },
            seek: { s in await playbackController.seek(to: s) },
            next: { await playbackController.playNextTrack() },
            previous: { await playbackController.playPreviousTrack() },
            togglePlayPause: {
                if playbackController.playbackState == .playing { await playbackController.pause() }
                else { await playbackController.play() }
            }
        )

        // Wiring — after every stored property is initialised. Each closure
        // captures the store it targets, never `self`. Playlist mutations
        // reach the controller's reactions:
        playlistCollection.onTracksAppended  = { ids in playbackController.handleTracksAppended(ids) }
        playlistCollection.onTrackRemoved    = { id in playbackController.handleTrackRemoved(id) }
        playlistCollection.onTracksRemoved   = { ids in playbackController.handleTracksRemoved(ids) }
        playlistCollection.onPlaylistCleared = { playbackController.handlePlaylistCleared() }
        playlistCollection.onPlaylistDeleted = { id in playbackController.handlePlaylistDeleted(id) }
        playlistCollection.onTrackQueuedNext = { id in playbackController.handleTrackQueuedNext(id) }
        settingsStore.onReplayGainModeChanged = { _ in
            Task { @MainActor in
                await playbackController.applyReplayGainVolume(requiresActivePlayback: true)
            }
        }
        playbackController.onCurrentTrackChanged = { [lyricsStore] track in
            lyricsStore.updateResolution(for: track)
        }
        playbackController.onSeekCompleted = { [weak nowPlayingCoordinator] seconds in
            nowPlayingCoordinator?.notifySeekCompleted(at: seconds)
        }
        alertCenter.onErrorCleared = { playbackController.recoverFromError() }
        settingsStore.onPaywallRequested = { [weak alertCenter = self.alertCenter] in
            alertCenter?.presentPaywall()
        }
    }

    // Xcode 26 beta workaround — see development_guide.md §9.6.
    nonisolated deinit {}
}
```

**Wiring flow:** `IAPManager` → `SettingsStore` (derives `CoreFeatureFlags`) → `CoreFactory` → Services → `PlaylistCollection` → `PlaybackController` → `NowPlayingCoordinator`.

Besides `init`, AppState has `saveState()` — the terminate-time save of
the playlists (`playlistCollection.saveState()`) that `HarmoniaPlayerApp`
calls on `willTerminateNotification`; every other persisted value is
written by its store at change time — and
`switchMiniPlayerPlaylist(to:)`, the Mini Player's stop → switch → play
orchestration over the two stores.

### 3.2 Async Playback Methods

All transport methods live on `PlaybackController` and are `async` because
the app-layer `PlaybackService` protocol is async. Errors from the
Integration Layer arrive already mapped to `PlaybackError`. Playlist state
is read through the controller's `PlaylistContext`:

```swift
@MainActor @Observable
final class PlaybackController {

    // Resumes from current position. If no track loaded, resolves one from
    // selection or the first track in the active playlist.
    func play() async {
        let context = playlistContext

        if currentTrack == nil {
            let tracks = context.playlists[context.activePlaylistIndex].tracks
            let selectedTrackIDs = context.selectedTrackIDs
            if !selectedTrackIDs.isEmpty,
               let selected = tracks.first(where: { selectedTrackIDs.contains($0.id) }) {
                await play(trackID: selected.id)
            } else if let first = tracks.first {
                await play(trackID: first.id)
            }
            return
        }

        do {
            try await playbackService.play()
            playbackState = .playing
            startPolling()
        } catch {
            let mapped = mapToPlaybackError(error)
            alertCenter.lastError = mapped
            alertCenter.lastErrorDetail = makeErrorDetail(code: mapped, track: nil)
            playbackState = .error(mapped)
        }
    }

    func pause() async {
        await playbackService.pause()
        playbackState = .paused
    }

    func stop() async {
        stopPolling()
        await playbackService.stop()
        playbackState = .stopped
        currentTrack = nil
        currentTime = 0
        pendingSeekTime = 0
        playingPlaylistID = nil
    }
}
```

`currentTrack` and `playbackState` feed the Now Playing publishers from
their `didSet`; `currentTrack`'s `didSet` also calls the root-wired
`onCurrentTrackChanged`. `volume`, `repeatMode`, and `isShuffled` persist
their keys in `didSet`.

### 3.3 Fallback Error Mapping

`CoreError` → `PlaybackError` mapping happens in
`HarmoniaPlaybackServiceAdapter` (Integration Layer). `PlaybackController`
only needs a thin fallback for unexpected non-`PlaybackError` errors:

```swift
// In PlaybackController (Application Layer)
func mapToPlaybackError(_ error: Error) -> PlaybackError {
    if let playbackError = error as? PlaybackError { return playbackError }
    // Should not happen if Integration Layer mapping is complete.
    // Logged as invalidState for diagnostic purposes.
    return .invalidState
}
```

---

## 4. Sandbox File Access (Slice 9-M)

HarmoniaPlayer ships with `ENABLE_APP_SANDBOX = YES`. This section documents the two patterns the codebase uses for file access under sandbox.

### 4.1 Track Bookmark — Security-Scoped

`Track` persists URLs as security-scoped bookmarks so that imported tracks remain accessible across cold-launch.

**Encode (Track.swift, generated by JSONEncoder):**

```swift
if url.isFileURL,
   let bookmark = try? url.bookmarkData(
       options: [.withSecurityScope],
       includingResourceValuesForKeys: nil,
       relativeTo: nil
   ) {
    try c.encode(bookmark, forKey: .accessBookmark)
}
```

The bookmark capture must happen while an active sandbox extension exists on `url`. `PlaylistCollection.load(urls:)` ensures this by wrapping each URL with `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` (paired via `defer` inside the `for` loop body — Swift `defer` is per-scope, so the loop body is the relevant scope and the pair fires per-iteration).

**Decode (Track.swift, JSONDecoder init):**

```swift
if let bookmark = try c.decodeIfPresent(Data.self, forKey: .accessBookmark) {
    var stale = false
    if let resolved = try? URL(
        resolvingBookmarkData: bookmark,
        options: [.withSecurityScope],
        relativeTo: nil,
        bookmarkDataIsStale: &stale
    ) {
        url = resolved
        // Hold the security-scoped extension for the URL's lifetime.
        // Calling stopAccessingSecurityScopedResource() after verification
        // releases the extension and makes every subsequent
        // PlaybackService open / TagReader read fail with FigFile err=-12203.
        let started = resolved.startAccessingSecurityScopedResource()
        isAccessible = started
        // stale flag is captured but no explicit refresh helper:
        // url is updated to the resolved value, so the next encode
        // pass regenerates a fresh bookmark from the current URL.
    } else {
        // Falls through to urlPath path with isAccessible = false.
        // Catches legacy .minimalBookmark bytes from any pre-9-M build —
        // those bytes lack security scope and fail this resolve.
        ...
    }
}
```

### 4.2 Sibling Read — Related Items + NSFileCoordinator

For sibling reads (e.g. `.lrc` next to `.flac`), Apple's Related Items mechanism is required. See `LyricsService.swift` for the production usage:

```swift
case .lrc:
    guard let lrcURL = findSidecarURL(for: track) else {
        throw LyricsServiceError.sidecarNotFound
    }

    let presenter = SiblingFilePresenter(
        primaryItemURL: track.url,
        presentedItemURL: lrcURL
    )
    NSFileCoordinator.addFilePresenter(presenter)
    defer { NSFileCoordinator.removeFilePresenter(presenter) }

    let coordinator = NSFileCoordinator(filePresenter: presenter)
    var coordError: NSError?
    var readData: Data?
    coordinator.coordinate(
        readingItemAt: lrcURL,
        options: [],
        error: &coordError
    ) { effectiveURL in
        readData = try? Data(contentsOf: effectiveURL)
    }
    if let coordError { throw coordError }
    guard let data = readData else { throw LyricsServiceError.decodingFailed }
    // ... encoding detect + String(data:encoding:) ...
```

`SiblingFilePresenter` (`Shared/Services/SiblingFilePresenter.swift`) is a minimal `NSFilePresenter` conformance — three properties and a constructor, no behavioural callbacks needed for read-only sibling access:

```swift
final class SiblingFilePresenter: NSObject, NSFilePresenter {
    var primaryPresentedItemURL: URL?
    var presentedItemURL: URL?
    var presentedItemOperationQueue: OperationQueue = .main

    init(primaryItemURL: URL, presentedItemURL: URL) {
        self.primaryPresentedItemURL = primaryItemURL
        self.presentedItemURL = presentedItemURL
        super.init()
    }
}
```

**Info.plist requirement:** the sibling extension must be declared with `NSIsRelatedItemType=YES` and `CFBundleTypeRole=Editor` in `CFBundleDocumentTypes`. Without this, `NSFileCoordinator.addFilePresenter` silently fails and reads error with `Code=257`. See `App/HarmoniaPlayer/HarmoniaPlayer/Info.plist`.

### 4.3 Error Categorisation for UI

`LyricsPanel` uses `lyricsErrorMessageKey(for: Error)` (free function in `LyricsService.swift`) to map errors to localisable keys:

```swift
func lyricsErrorMessageKey(for error: Error) -> String {
    let nsError = error as NSError
    if nsError.domain == NSCocoaErrorDomain && nsError.code == 257 {
        return "lyrics_file_inaccessible"
    }
    return "lyrics_decode_failed"
}
```

`LyricsPanel` calls it from the catch path:

```swift
} catch {
    content = nil
    errorMessage = L(lyricsErrorMessageKey(for: error))
}
```

`.noEmbeddedLyrics` and `.sidecarNotFound` are not categorised here because the surrounding `LyricsPanel.reload()` flow short-circuits via `LyricsResolution.hasAny == false` before either error can be thrown.

---

## 5. IAPManager Implementation

Three implementations exist, all conforming to the `IAPManager` protocol:

| Implementation | Use Case |
|----------------|----------|
| `StoreKitIAPManager` | Production (StoreKit 2 + UserDefaults cache) |
| `FreeTierIAPManager` | Free-tier build stub (always `isProUnlocked == false`) |
| `MockIAPManager` | Tests (deterministic + configurable purchase result) |

### 5.1 StoreKitIAPManager (Production)

Uses StoreKit 2 with a UserDefaults cache so `SettingsStore`'s synchronous
init can read `isProUnlocked` without awaiting:

```swift
import Foundation
import StoreKit

final class StoreKitIAPManager: IAPManager {

    static let productID = "harmoniaplayer.pro"
    private static let defaultsKey = "hp.isProUnlocked"

    private(set) var isProUnlocked: Bool {
        didSet {
            defaults.set(isProUnlocked, forKey: Self.defaultsKey)
        }
    }

    private let defaults: UserDefaults

    // Long-running listener for transactions completed outside the app
    // (Ask to Buy approvals, Family Sharing, purchases on another device).
    private var updatesTask: Task<Void, Never>?

    init(userDefaults: UserDefaults = .standard) {
        self.defaults = userDefaults
        // Fast-read cache; refreshed async by refreshEntitlements().
        self.isProUnlocked = userDefaults.bool(forKey: Self.defaultsKey)
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                await self.handleTransactionUpdate(result)
            }
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    private func handleTransactionUpdate(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result,
              transaction.productID == Self.productID else { return }
        isProUnlocked = true
        await transaction.finish()
    }

    func refreshEntitlements() async {
        // currentEntitlements(for:) is an AsyncSequence; any verified
        // transaction for the product unlocks Pro.
        var foundVerified = false
        for await result in Transaction.currentEntitlements(for: Self.productID) {
            switch result {
            case .verified:
                foundVerified = true
            case .unverified:
                break
            }
        }
        isProUnlocked = foundVerified
    }

    func purchasePro() async throws {
        // 1. Fetch the product from App Store Connect.
        let products: [Product]
        do {
            products = try await Product.products(for: [Self.productID])
        } catch {
            throw IAPError.purchaseFailed(error.localizedDescription)
        }

        guard let product = products.first else {
            throw IAPError.productNotFound
        }

        // 2. Present the purchase sheet.
        let result: Product.PurchaseResult
        do {
            result = try await product.purchase()
        } catch {
            throw IAPError.purchaseFailed(error.localizedDescription)
        }

        // 3. Handle the result.
        switch result {
        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                isProUnlocked = true
                await transaction.finish()
            case .unverified:
                throw IAPError.verificationFailed
            }
        case .userCancelled:
            throw IAPError.userCancelled
        case .pending:
            // Ask to Buy or deferred — treated as cancelled from the user's perspective.
            throw IAPError.userCancelled
        @unknown default:
            throw IAPError.purchaseFailed("Unknown purchase result")
        }
    }
}
```

`IAPError` cases (see `[HP] IAPManager.swift`):
- `.productNotFound` — product not found in App Store Connect
- `.verificationFailed` — StoreKit could not verify result
- `.userCancelled` — user dismissed the purchase sheet
- `.purchaseFailed(String)` — underlying failure with reason
- `.notAvailable` — IAP not available (e.g. Free-tier stub)

### 5.2 FreeTierIAPManager (Stub)

For Free-tier builds where IAP is not wired up:

```swift
final class FreeTierIAPManager: IAPManager {
    var isProUnlocked: Bool { false }
    func refreshEntitlements() async { }
    func purchasePro() async throws {
        throw IAPError.notAvailable
    }
}
```

### 5.3 SettingsStore IAP Surface

The IAP surface lives on `SettingsStore` (Slice 16-A), which owns the
`IAPManager`. `PaywallView` calls it via `@Environment(SettingsStore.self)`:

```swift
@MainActor @Observable
final class SettingsStore {
    func purchasePro() async throws {
        try await iapManager.purchasePro()
        refreshTierState()
    }

    func refreshEntitlements() async {
        await iapManager.refreshEntitlements()
        refreshTierState()
    }

    private func refreshTierState() {
        isProUnlocked = iapManager.isProUnlocked
        featureFlags = CoreFeatureFlags(iapManager: iapManager)
    }
}
```

Note that `featureFlags` is **rebuilt** after purchase/refresh so downstream
gating uses the fresh tier info.

---

## 6. SwiftUI Integration

### 6.1 App Entry Point

`HarmoniaPlayerApp` builds `AppState` with production dependencies. The
app entry uses `@StateObject` so AppState survives view redraws. The
application delegate receives `openWindow` and `appState` from the main
window's `.onAppear`, because SwiftUI does not fill in `@Environment`
values while `App.init` runs. The excerpt below leaves out the File Info
`WindowGroup(for: Track.ID.self)` scene and the window-exclusivity
observers registered in `init()`:

```swift
import SwiftUI

@main
struct HarmoniaPlayerApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    init() {
        // Crash-on-exception policy: without it AppKit catches a main-thread
        // exception and keeps a corrupted, unquittable process alive. AppKit
        // reads the value from user defaults when the exception occurs; an
        // Info.plist entry has no effect. See development_guide.md §10.1.
        UserDefaults.standard.register(
            defaults: ["NSApplicationCrashOnExceptions": true]
        )

        let savedLang = UserDefaults.standard.string(forKey: "hp.selectedLanguage")

        if let lang = savedLang, lang != "system" {
            // User has explicitly chosen a language — apply it.
            UserDefaults.standard.set([lang], forKey: "AppleLanguages")
        } else if savedLang == nil {
            // First launch — default to English so menus are consistent.
            UserDefaults.standard.set(["en"], forKey: "AppleLanguages")
            UserDefaults.standard.set("en", forKey: "hp.selectedLanguage")
        }
        // "system" → remove override, let OS decide.
        if savedLang == "system" {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
    }

    @StateObject private var appState = AppState(
        iapManager: FreeTierIAPManager(),
        provider: HarmoniaCoreProvider()
    )

    var body: some Scene {
        Window("Harmonia Player", id: "main") {
            ContentView()
                .environmentObject(appState)
                // Alert-surface store — required by ContentView, PaywallView,
                // and PlaylistView.
                .environment(appState.alertCenter)
                // Lyrics store — required by ContentView, PlayerView, and
                // LyricsPanel.
                .environment(appState.lyricsStore)
                // Settings store — required by PaywallView (presented as a
                // sheet from ContentView) and PlaylistView.
                .environment(appState.settingsStore)
                // Playback controller — required by ContentView, PlayerView,
                // LyricsPanel, and PlaylistView.
                .environment(appState.playbackController)
                // Playlist collection — required by PlaylistView and PlayerView.
                .environment(appState.playlistCollection)
                // EQ coordinator — required by PlayerView's EQ toolbar button.
                .environmentObject(appState.eqCoordinator)
                .focusedSceneObject(appState)
                // Hand the open-window action and the state container to
                // the app delegate; SwiftUI does not populate @Environment
                // values during App.init.
                .onAppear {
                    appDelegate.openWindow = openWindow
                    appDelegate.appState = appState
                }
                .onReceive(
                    NotificationCenter.default.publisher(
                        for: NSApplication.willTerminateNotification
                    )
                ) { _ in
                    appState.saveState()
                }
        }
        .commandsRemoved()
        .commands {
            HarmoniaPlayerCommands()
        }

        // Mini Player — compact floating window (always on top).
        Window("Mini Player", id: "mini-player") {
            MiniPlayerView()
                .environmentObject(appState)
                .environment(appState.playbackController)
                .environment(appState.playlistCollection)
                .environment(appState.settingsStore)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.topTrailing)
        .windowStyle(.hiddenTitleBar)
        .defaultLaunchBehavior(.suppressed)
        .commandsRemoved()

        // Equalizer — single-instance floating utility window.
        Window("Equalizer", id: "equalizer-window") {
            EQWindow()
                .environmentObject(appState)
        }
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
        .commandsRemoved()

        // Settings — single-instance window. Opened via the app menu's
        // Settings… item (⌘,) in HarmoniaPlayerCommands; never restored at launch.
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
    }
}
```

### 6.2 Calling Async Transport Methods from SwiftUI

Every transport method on `PlaybackController` is `async`. SwiftUI button
handlers are synchronous, so wrap calls in `Task { await ... }`:

```swift
struct TransportControls: View {
    @Environment(PlaybackController.self) private var playbackController

    var body: some View {
        HStack {
            Button {
                Task { await playbackController.playPreviousTrack() }
            } label: { Image(systemName: "backward.fill") }

            Button {
                Task {
                    if playbackController.playbackState == .playing {
                        await playbackController.pause()
                    } else {
                        await playbackController.play()
                    }
                }
            } label: {
                Image(systemName: playbackController.playbackState == .playing
                      ? "pause.fill" : "play.fill")
            }

            Button {
                Task { await playbackController.stop() }
            } label: { Image(systemName: "stop.fill") }

            Button {
                Task { await playbackController.playNextTrack() }
            } label: { Image(systemName: "forward.fill") }
        }
    }
}
```

Because `PlaybackController` is `@Observable`, a view re-renders only when
a property its `body` actually read changes — a `currentTime` tick
re-renders the views that read `currentTime`, not every transport view.

### 6.3 Seeking from a Slider Binding

Sliders need synchronous getters. Keep a local `@State` for the displayed
value and dispatch the async seek in the change handler:

```swift
struct ProgressBar: View {
    @Environment(PlaybackController.self) private var playbackController

    var body: some View {
        Slider(
            value: Binding(
                get: { playbackController.currentTime },
                set: { newValue in
                    Task { await playbackController.seek(to: newValue) }
                }
            ),
            in: 0...max(playbackController.duration, 1)
        )
    }
}
```

### 6.4 Error Presentation

`alertCenter.lastError` is a `PlaybackError` enum with no String payload
(Slice 13-A: alert state lives in `AlertCenter`, observed via
`@Environment(AlertCenter.self)`). Map each case to a localised user-facing
message in the View. Dismissal calls `alertCenter.clearLastError()`; its
`onErrorCleared` closure, wired by AppState to
`playbackController.recoverFromError()`, performs the `.error → .stopped`
playback-state transition:

```swift
struct ErrorAlert: ViewModifier {
    @Environment(AlertCenter.self) private var alertCenter

    func body(content: Content) -> some View {
        content.alert(
            "Playback Error",
            isPresented: Binding(
                get: { alertCenter.lastError != nil },
                set: { if !$0 { alertCenter.clearLastError() } }
            ),
            presenting: alertCenter.lastError
        ) { _ in
            Button("OK") { alertCenter.clearLastError() }
        } message: { error in
            Text(message(for: error))
        }
    }

    private func message(for error: PlaybackError) -> String {
        switch error {
        case .unsupportedFormat: return NSLocalizedString("error.unsupported_format", comment: "")
        case .failedToOpenFile:  return NSLocalizedString("error.file_not_found",     comment: "")
        case .failedToDecode:    return NSLocalizedString("error.decode_failed",      comment: "")
        case .outputError:       return NSLocalizedString("error.output",             comment: "")
        case .invalidState,
             .invalidArgument:   return NSLocalizedString("error.internal",           comment: "")
        }
    }
}
```

### 6.5 Drag-and-Drop

Drag-and-drop validation goes through `FileDropService` via
`PlaylistCollection.handleFileDrop(urls:)`. Views should never validate
URLs or call `load(urls:)` directly:

```swift
struct PlaylistView: View {
    @Environment(PlaylistCollection.self) private var playlistCollection

    var body: some View {
        List(playlistCollection.playlist.tracks) { track in
            TrackRow(track: track)
        }
        .dropDestination(for: AudioFileItem.self) { items, _ in
            guard !playlistCollection.isPerformingBlockingOperation else { return false }
            Task {
                await playlistCollection.handleFileDrop(urls: items.map { $0.url })
            }
            return true
        }
    }
}
```

`AudioFileItem` uses `ProxyRepresentation` (not `FileRepresentation`) to
receive the original file URL — `FileRepresentation` creates a temporary
copy that is deleted after the callback, breaking playback.

---

## 7. Testing Patterns

### 7.1 Test Doubles

Test infrastructure lives in `HarmoniaPlayerTests/FakeInfrastructure/`:

| Double | Replaces | Notable features |
|--------|----------|------------------|
| `FakeCoreProvider` | `CoreServiceProviding` | Injectable `FakePlaybackService`, `TagReaderService`, `FakeLyricsService`, `FakeEQService`, and `FakeNowPlayingService` stubs |
| `FakePlaybackService` | `PlaybackService` | Call counts, error stubs, `resetCounts()` for post-setup tests |
| `FakeTagReaderService` | `TagReaderService` | Per-URL metadata stubs, per-URL error stubs, configurable schema version |
| `FakeLyricsService` | `LyricsService` | No-op fake: `resolveAvailability` returns `.none`, `resolveContent` throws `noEmbeddedLyrics`. Defined inline in `FakeCoreProvider.swift`, not a separate file (Slice 9-J). Avoids `DefaultLyricsService`'s Xcode 26 beta runtime double-free when many short-lived instances coexist |
| `StubLyricsService` | `LyricsService` | Configurable: `stubbedResolution` dictates `resolveAvailability` output; `resolveAvailabilityCallCount` and `lastResolvedTrack` for assertion. Defined inline in `FakeCoreProvider.swift` (Slice 9-J) |
| `FakeEQService` | `EQService` | Call counts (`setEnabledCallCount`, `setPreampCallCount`, `setBandGainsCallCount`) plus last-value capture; defined inline in `FakeCoreProvider.swift`, not a separate file (Slice 9-K) |
| `FakeNowPlayingService` | `NowPlayingService` | Push call counters, last-value captures, `updatedElapsedHistory` array, and pull-side callback properties tests can invoke directly to simulate system commands. Standalone file in `FakeInfrastructure/` (Slice 9-L) |
| `FakePlaylistContext` | `PlaylistContext` | In-memory playlist state passed to `PlaybackController.init` in the controller tests: one empty playlist at index 0, no selection |
| `FakePlaylistStore` | `PlaylistStore` | In-memory `stored` playlists with `saveCallCount` and an optional `loadError`; shared between two collections to simulate a relaunch |
| `MockIAPManager` | `IAPManager` | Configurable `purchaseResult` enum, `entitlementAfterRefresh` applied by `refreshEntitlements()` (Slice 16-A), call counts |

### 7.2 @MainActor Test Classes (Swift 6)

`AppState` and the feature stores are `@MainActor`. Test classes that use
them must also be `@MainActor` — XCTest runs `@MainActor`-isolated classes
on the main actor automatically, so individual methods don't need
`await MainActor.run {}`. A test constructs the type it tests: a
`PlaybackController` test builds the controller directly with a
`FakePlaylistContext`, not an `AppState`:

```swift
import XCTest
@testable import Harmonia_Player

@MainActor
final class PlaybackControllerTransportTests: XCTestCase {

    private var createdSuiteNames: [String] = []

    override func tearDown() async throws {
        for name in createdSuiteNames {
            UserDefaults(suiteName: name)?.removePersistentDomain(forName: name)
        }
        createdSuiteNames.removeAll()
        try await super.tearDown()
    }

    private struct Fixture {
        let sut: PlaybackController
        let fake: FakePlaybackService
        let context: FakePlaylistContext
        let alertCenter: AlertCenter
    }

    private func makeSUT() -> Fixture {
        let suiteName = "hp-test-\(UUID().uuidString)"
        createdSuiteNames.append(suiteName)
        let defaults = UserDefaults(suiteName: suiteName)!
        let fake = FakePlaybackService()
        let context = FakePlaylistContext()
        let alertCenter = AlertCenter()
        let sut = PlaybackController(
            playbackService: fake,
            alertCenter:     alertCenter,
            settingsStore:   SettingsStore(iapManager: MockIAPManager(), userDefaults: defaults),
            playlistContext: context,
            userDefaults:    defaults
        )
        return Fixture(sut: sut, fake: fake, context: context, alertCenter: alertCenter)
    }

    func testPlay_CallsPlaybackServicePlay() async {
        let f = makeSUT()
        await loadTrackIntoSUT(f)

        await f.sut.play()

        XCTAssertEqual(f.fake.playCallCount, 1)
    }

    // Helper: seeds a track and plays it so play() can proceed past the
    // "no currentTrack / stopped state" guards, then clears the call counts.
    private func loadTrackIntoSUT(_ f: Fixture) async {
        let track = Track(url: URL(fileURLWithPath: "/tmp/test.mp3"))
        f.context.playlists[0].tracks = [track]
        await f.sut.play(trackID: track.id)
        f.fake.resetCounts()
    }

    nonisolated deinit {}
}
```

Key points:
- `@MainActor` on the test class — do not put it on individual methods
- Use a fresh `UserDefaults(suiteName:)` per test and clean up in the
  `async` `tearDown`; building the SUT in `makeSUT()` (instead of assigning
  fixture properties in a synchronous `setUp()`) keeps the file free of
  strict-concurrency warnings
- Seed `FakePlaylistContext.playlists` with `Track(url:)` values and pass
  the context to the controller's `init`
- A test that does construct an `AppState` (composition-root and cross-store
  tests) injects a fresh `FakePlaylistStore()` alongside the isolated `UserDefaults` — `AppState` defaults `playlistStore` to a real `FilePlaylistStore` writing to the shared Application Support directory, so any test that omits it cross-contaminates the on-disk `playlists.json`. A `PlaylistCollection` test builds the collection directly on a `FakePlaylistStore`; tests that exercise relaunch (a second collection over the same data) share one store instance across both.
- Setup helpers like `loadTrackIntoSUT()` should reset call counts so
  assertions target the operation under test, not the setup

### 7.3 Configuring Fakes

```swift
// Stub a metadata response
let fakeTagReader = FakeTagReaderService()
let url = URL(fileURLWithPath: "/tmp/song.mp3")
fakeTagReader.stubbedMetadata[url] = Track(
    url: url, title: "Real Title", artist: "Artist X"
)

// Stub an error for a specific URL
fakeTagReader.stubbedErrors[url] = PlaybackError.failedToOpenFile

// Stub a playback error
let fakePlayback = FakePlaybackService()
fakePlayback.stubbedPlayError = PlaybackError.outputError

// Mock IAP purchase behavior
let mockIAP = MockIAPManager(isProUnlocked: false)
mockIAP.purchaseResult = .success
// or
mockIAP.purchaseResult = .failure(.userCancelled)
// Mock an entitlement refresh that finds a purchase
mockIAP.entitlementAfterRefresh = true

// Settings store built directly (Slice 16-A) — relaunch is a second store
// on the same isolated suite
let settingsStore = SettingsStore(iapManager: mockIAP, userDefaults: testDefaults)
settingsStore.replayGainMode = .album
let relaunched = SettingsStore(iapManager: mockIAP, userDefaults: testDefaults)
XCTAssertEqual(relaunched.replayGainMode, .album)

// Playback controller built directly — playlist state comes from a
// FakePlaylistContext passed at init; relaunch is a second controller on
// the same suite
let context = FakePlaylistContext()
let controller = PlaybackController(
    playbackService: fakePlayback,
    alertCenter: AlertCenter(),
    settingsStore: settingsStore,
    playlistContext: context,
    userDefaults: testDefaults
)
context.playlists[0].tracks = [Track(url: url)]
controller.cycleRepeatMode()                      // persists hp.repeatMode on change
let relaunchedController = PlaybackController(
    playbackService: FakePlaybackService(),
    alertCenter: AlertCenter(),
    settingsStore: settingsStore,
    playlistContext: FakePlaylistContext(),
    userDefaults: testDefaults
)
XCTAssertEqual(relaunchedController.repeatMode, .all)

// Playlist collection built directly — relaunch is a second collection on
// the same FakePlaylistStore and suite
let store = FakePlaylistStore()
let collection = PlaylistCollection(
    tagReaderService: fakeTagReader,
    fileDropService: FileDropService(),
    playlistStore: store,
    undoManager: UndoManager(),
    alertCenter: AlertCenter(),
    settingsStore: settingsStore,
    userDefaults: testDefaults
)
await collection.load(urls: [url])                // saves to the store
let relaunchedCollection = PlaylistCollection(
    tagReaderService: FakeTagReaderService(),
    fileDropService: FileDropService(),
    playlistStore: store,
    undoManager: UndoManager(),
    alertCenter: AlertCenter(),
    settingsStore: settingsStore,
    userDefaults: testDefaults
)
XCTAssertEqual(relaunchedCollection.playlist.tracks.count, 1)

// Stub a lyrics resolution (Slice 14-A: the SUT is LyricsStore, built
// directly — no AppState needed)
let stubLyrics = StubLyricsService()
stubLyrics.stubbedResolution = LyricsResolution(
    hasAny: true,
    currentSource: .embedded,
    availableSources: [.embedded],
    availableLanguages: ["eng"],
    currentLanguage: "eng",
    content: nil
)
let lyricsStore = LyricsStore(
    lyricsService: stubLyrics,
    lyricsPreferenceStore: DefaultLyricsPreferenceStore(userDefaults: testDefaults)
)
lyricsStore.updateResolution(for: expectedTrack)
XCTAssertEqual(stubLyrics.resolveAvailabilityCallCount, 1)
XCTAssertEqual(stubLyrics.lastResolvedTrack?.id, expectedTrack.id)
```

---

## 8. Architecture Patterns Summary

### 8.1 Dependency Flow

```
SwiftUI Views
    ↓ @EnvironmentObject / @Environment(<Store>.self)
AppState (@MainActor) + feature stores (PlaybackController, …)
    ↓ constructor-injected
CoreFactory (Application Layer)
    ↓ delegates to
CoreServiceProviding (HarmoniaCoreProvider in prod)
    ↓ constructs
HarmoniaPlaybackServiceAdapter, HarmoniaTagReaderAdapter (Integration Layer)
    ↓ wraps
DefaultPlaybackService, TagReaderPort (HarmoniaCore-Swift)
    ↓ use
AVAssetReaderDecoder, AVAudioEngine, AVMetadataTagReader (AVFoundation)
```

### 8.2 Key Principles

1. **Sync/async boundary at Integration Layer**
   - HarmoniaCore is synchronous; HarmoniaPlayer's protocols are async
   - `HarmoniaPlaybackServiceAdapter` does the bridging

2. **Typed errors at the boundary**
   - `CoreError` (with String payloads) is mapped to `PlaybackError` (no payloads)
   - Technical details stay in HarmoniaCore's logger, never cross into the app

3. **Dependency injection everywhere**
   - All services injected via constructor
   - No singletons in services (app entry point creates the graph)
   - `CoreServiceProviding` protocol enables test swap-in

4. **`import HarmoniaCore` restricted to 3 files; `import MediaPlayer` restricted to 1 file**
   - HarmoniaCore: `HarmoniaCoreProvider`, `HarmoniaPlaybackServiceAdapter`, `HarmoniaTagReaderAdapter`
   - MediaPlayer: `MPNowPlayingAdapter` (Slice 9-L, system Now Playing surface)
   - Any other file importing either is a boundary violation

5. **Views use AppState and the feature stores only**
   - No ViewModels — the extracted `@Observable` feature stores
     (`AlertCenter`, `LyricsStore`, `SettingsStore`, `PlaybackController`,
     `PlaylistCollection`) are the observable state; AppState is their
     composition root
   - No direct service access from Views
   - Async store methods dispatched via `Task { await ... }`

---

## 9. Common Pitfalls

### ❌ Don't: Call async transport methods without `Task`

```swift
Button("Play") {
    playbackController.play()  // ❌ error: async call in sync context
}
```

### ✅ Do: Wrap in `Task { await ... }`

```swift
Button("Play") {
    Task { await playbackController.play() }
}
```

---

### ❌ Don't: Import HarmoniaCore outside the 3 Integration Layer files

```swift
// In PlaybackController.swift
import HarmoniaCore  // ❌ boundary violation
```

### ✅ Do: Use app-layer protocols

```swift
// PlaybackController uses PlaybackService (app-layer protocol)
// No HarmoniaCore import needed.
try await playbackService.play()
```

---

### ❌ Don't: Propagate String payloads from CoreError

```swift
case .unsupported(let msg):
    throw PlaybackError.unsupportedFormat(msg)  // ❌ carries String payload
```

### ✅ Do: Map to typed codes with no payload

```swift
case .unsupported:
    return .unsupportedFormat  // ✓ typed code only
```

---

### ❌ Don't: Use `FileRepresentation` for drag-and-drop import

```swift
static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(contentType: .audio) { received in
        AudioFileItem(url: received.file)  // ❌ received.file is a temporary copy
    }
}
```

### ✅ Do: Use `ProxyRepresentation` via URL

```swift
static var transferRepresentation: some TransferRepresentation {
    ProxyRepresentation(
        exporting: { $0.url },
        importing: { AudioFileItem(url: $0) }  // ✓ original file URL
    )
}
```

---

### ❌ Don't: Forget to rebuild `featureFlags` after purchase

In `SettingsStore`:

```swift
func purchasePro() async throws {
    try await iapManager.purchasePro()
    isProUnlocked = iapManager.isProUnlocked
    // ❌ featureFlags still reflects the old tier
}
```

### ✅ Do: Rebuild `featureFlags` from the refreshed manager

```swift
func purchasePro() async throws {
    try await iapManager.purchasePro()
    isProUnlocked = iapManager.isProUnlocked
    featureFlags = CoreFeatureFlags(iapManager: iapManager)  // ✓
}
```

---

### ❌ Don't: Put `@MainActor` on individual test methods

```swift
final class AppStateTests: XCTestCase {
    func testSomething() async {
        await MainActor.run {  // ❌ unnecessary boilerplate
            sut.doSomething()
        }
    }
}
```

### ✅ Do: Mark the whole class `@MainActor`

```swift
@MainActor
final class AppStateTests: XCTestCase {
    func testSomething() async {
        sut.doSomething()  // ✓ automatically on main actor
    }
}
```

---

## 10. Cross-References

**HarmoniaCore Documentation:**
- [Services Implementation](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/impl/04_services_impl.md)
- [Apple Adapters](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/impl/02_01_apple_adapters_impl.md)
- [Models (CoreError, TagBundle)](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/05_models.md)

**HarmoniaPlayer Documentation:**
- [API Reference](api_reference.md) — complete interface surface
- [Architecture](architecture.md) — system design and C4 diagrams
- [Module Boundaries](module_boundary.md) — dependency rules and enforcement
- [Development Guide](development_guide.md) — setup and cross-repo workflow
- [Workflow](workflow.md) — SDD → TDD → commit cycle