# HarmoniaPlayer Development Guide

> **Platform:** macOS 15.6+
> **Language:** Swift (project `SWIFT_VERSION = 6.0`; the app and test targets currently override to the Swift 5 language mode with `SWIFT_STRICT_CONCURRENCY = complete`, so Swift-6-level concurrency diagnostics surface as warnings)
> **Framework:** SwiftUI, HarmoniaCore-Swift (SPM)
>
> This guide walks a new contributor through setting up the development
> environment, understanding the cross-repo structure, and following the
> established conventions for HarmoniaPlayer.

---

## 1. Repository Structure

HarmoniaPlayer lives in a three-repo ecosystem:

### 1.1 Three Repositories

1. **[HarmoniaCore](https://github.com/OneOfWolvesBilly/HarmoniaCore)** — source-of-truth specification and implementation
   - Contains both `apple-swift/` and `linux-cpp/` (deferred) side by side
   - Platform-agnostic specifications in `docs/specs/`
   - This is where Swift audio engine development happens

2. **[HarmoniaCore-Swift](https://github.com/OneOfWolvesBilly/HarmoniaCore-Swift)** — standalone Swift Package
   - Created via `git subtree split` from `HarmoniaCore/apple-swift/`
   - Required because SPM cannot consume a subdirectory of a repository
   - The commit HarmoniaPlayer pins (§6.2) lives in this repo

3. **[HarmoniaPlayer](https://github.com/OneOfWolvesBilly/HarmoniaPlayer)** (this repo) — macOS application
   - SwiftUI-based UI, application state, integration layer, tests
   - Depends on HarmoniaCore-Swift via SPM

### 1.2 Layout on disk

The Xcode project depends on **HarmoniaCore-Swift** through its GitHub
URL, pinned to an exact commit (§6.2), so HarmoniaPlayer builds from its
own clone alone. Clone HarmoniaCore beside it only when you work on the
audio engine itself:

```
~/Projects/
├── HarmoniaCore/                    # Engine source repo (only when developing the engine)
│   ├── apple-swift/                 # Swift package root; `swift test` runs here
│   │   ├── Package.swift
│   │   ├── Sources/HarmoniaCore/
│   │   └── Tests/HarmoniaCoreTests/
│   ├── linux-cpp/                   # (deferred)
│   └── docs/specs/
│
├── HarmoniaCore-Swift/              # Subtree split of apple-swift/; the app's SPM
│   └── (subtree split of apple-swift/)   dependency points here (clone only when tagging)
│
└── HarmoniaPlayer/                  # This repo
    └── App/HarmoniaPlayer/HarmoniaPlayer.xcodeproj
```

Xcode fetches HarmoniaCore-Swift from GitHub on the first build and
records the resolved commit in `Package.resolved`. To build against an
engine change that is not yet pushed and pinned, see §6.1.

---

## 2. Prerequisites

- **macOS 15.6+**
- **Xcode 26 beta** (the project deployment target is `26.2` for SDK features; macOS runtime target is `15.6`)
- **Swift 6**
- **Git**

---

## 3. Setup

### 3.1 Clone

```bash
# HarmoniaPlayer alone is enough to build the app; clone HarmoniaCore
# beside it only when you also work on the engine (§1.2)
mkdir -p ~/Projects && cd ~/Projects
git clone https://github.com/OneOfWolvesBilly/HarmoniaPlayer.git
git clone https://github.com/OneOfWolvesBilly/HarmoniaCore.git
```

### 3.2 Open in Xcode

```bash
cd ~/Projects/HarmoniaPlayer
open App/HarmoniaPlayer/HarmoniaPlayer.xcodeproj
```

The scheme is **`HarmoniaPlayer`**. Build and run with ⌘R.

### 3.3 Verify HarmoniaCore is wired correctly

Build the project once. If HarmoniaCore cannot be resolved:

1. Xcode → File → Packages → Reset Package Caches
2. If still failing: Project settings → Package Dependencies → remove the broken entry → Add Package Dependency → `https://github.com/OneOfWolvesBilly/HarmoniaCore-Swift.git`, dependency rule **Commit** with the revision from §6.2

Sanity check inside one of the Integration Layer files:

```swift
// [HP] Shared/Services/HarmoniaCoreProvider.swift
import HarmoniaCore

// These types should resolve:
let logger  = OSLogAdapter(subsystem: "HarmoniaPlayer", category: "Playback")
let time    = MonotonicTimeAdapter()
let decoder = AVAssetReaderDecoderAdapter(logger: logger)
```

If this compiles, the SPM link is good.

---

## 4. Project Structure

```
HarmoniaPlayer/
├── App/
│   └── HarmoniaPlayer/
│       ├── HarmoniaPlayer.storekit               # StoreKit configuration (testing)
│       ├── HarmoniaPlayer.xcodeproj/
│       ├── HarmoniaPlayer/                       # Main app target
│       │   ├── Shared/                           # Platform-independent code
│       │   │   ├── Models/
│       │   │   │   ├── AlertCenter.swift            # Alert/paywall/File Info store
│       │   │   │   ├── AppState.swift               # Composition root: stores, wiring, terminate-time playlist save
│       │   │   │   ├── AudioFileItem.swift          # Drag-and-drop Transferable (file import)
│       │   │   │   ├── PlaylistReorderItem.swift    # Drag-and-drop Transferable (row reorder)
│       │   │   │   ├── CoreFeatureFlags.swift       # Free/Pro feature flags
│       │   │   │   ├── EQBand.swift                 # Static band config
│       │   │   │   ├── EQBandState.swift            # Editable per-band state
│       │   │   │   ├── EQCoordinator.swift          # @MainActor EQ observable
│       │   │   │   ├── EQPreset.swift               # Named EQ configuration
│       │   │   │   ├── EQPresets.swift              # Built-in presets
│       │   │   │   ├── LyricsLanguageVariant.swift  # USLT language variant
│       │   │   │   ├── LyricsPreference.swift       # Per-track lyrics preference
│       │   │   │   ├── LyricsResolution.swift       # Lyrics availability + content
│       │   │   │   ├── LyricsSource.swift           # .embedded / .lrc enum
│       │   │   │   ├── LyricsStore.swift            # Lyrics store
│       │   │   │   ├── NowPlayingCoordinator.swift  # @MainActor NowPlaying wiring
│       │   │   │   ├── PlaybackController.swift     # Playback store: transport, volume, ReplayGain, polling
│       │   │   │   ├── PlaybackController+Navigation.swift  # Next/previous, track-finish, shuffle queue
│       │   │   │   ├── PlaybackController+PlaylistReactions.swift  # Reactions to playlist mutations
│       │   │   │   ├── PlaybackError.swift          # Typed errors (no String payload)
│       │   │   │   ├── PlaybackState.swift          # idle/loading/playing/paused/stopped/error
│       │   │   │   ├── Playlist.swift               # Playlist model + sort state
│       │   │   │   ├── PlaylistCollection.swift     # Playlist store: playlists, tabs, undo/redo, persistence
│       │   │   │   ├── PlaylistCollection+M3U8.swift  # M3U8 import/export
│       │   │   │   ├── PlaylistContext.swift        # Playlist state the playback store reads/writes
│       │   │   │   ├── RepeatMode.swift             # off/all/one
│       │   │   │   ├── ReplayGainMode.swift         # off/track/album
│       │   │   │   ├── SettingsStore.swift          # Settings/tier/language-bundle store
│       │   │   │   ├── ShuffleMode.swift            # off/on
│       │   │   │   ├── Track.swift                  # Track model (Codable, Sendable)
│       │   │   │   └── ViewPreferences.swift        # Layout preferences
│       │   │   ├── Services/
│       │   │   │   ├── CoreFactory.swift                     # (App Layer) factory
│       │   │   │   ├── CoreServiceProviding.swift            # (App Layer) provider protocol
│       │   │   │   ├── DarwinFileOriginAdapter.swift         # kMDItemWhereFroms via xattr
│       │   │   │   ├── EQPersistenceStore.swift              # (App Layer) UserDefaults EQ store
│       │   │   │   ├── EQSchemaMigrator.swift                # (App Layer) EQ schema versioning
│       │   │   │   ├── EQService.swift                       # (App Layer) EQ protocol
│       │   │   │   ├── ErrorReportService.swift              # mailto: issue-report URL builder
│       │   │   │   ├── ExtendedAttributeService.swift        # xattr for kMDItemWhereFroms
│       │   │   │   ├── FileDropService.swift                 # URL validation + dir expand
│       │   │   │   ├── FileOriginService.swift               # (App Layer) file-origin protocol
│       │   │   │   ├── FreeTierIAPManager.swift              # Stub IAP (Free tier)
│       │   │   │   ├── HarmoniaCoreProvider.swift            # ⚠ Integration Layer
│       │   │   │   ├── HarmoniaEQAdapter.swift               # Integration Layer (closure-binding, no HarmoniaCore import)
│       │   │   │   ├── HarmoniaPlaybackServiceAdapter.swift  # ⚠ Integration Layer
│       │   │   │   ├── HarmoniaTagReaderAdapter.swift        # ⚠ Integration Layer
│       │   │   │   ├── IAPManager.swift                      # IAPManager protocol + IAPError
│       │   │   │   ├── LyricsPreferenceStore.swift           # (App Layer) per-track lyrics prefs
│       │   │   │   ├── LyricsService.swift                   # (App Layer) USLT + sidecar resolver
│       │   │   │   ├── M3U8Service.swift                     # M3U8 parse/export
│       │   │   │   ├── MPNowPlayingAdapter.swift             # Integration Layer (imports MediaPlayer, not HarmoniaCore)
│       │   │   │   ├── NowPlayingService.swift               # (App Layer) NowPlaying protocol
│       │   │   │   ├── PlaybackService.swift                 # App-layer protocol (async)
│       │   │   │   ├── PlaylistStore.swift                   # playlists.json store
│       │   │   │   ├── SiblingFilePresenter.swift            # Related-items .lrc access
│       │   │   │   ├── StoreKitIAPManager.swift              # StoreKit 2 implementation
│       │   │   │   └── TagReaderService.swift                # App-layer protocol (async)
│       │   │   └── Views/
│       │   │       ├── ArtworkImageCache.swift               # Decode-once album art for PlayerView
│       │   │       ├── ContentView.swift                     # Root view
│       │   │       ├── EQView.swift                          # EQ window content
│       │   │       ├── EQWindow.swift                        # EQ window wrapper
│       │   │       ├── FileInfoView.swift                    # File Info panel
│       │   │       ├── LyricsPanel.swift                     # Lyrics display panel
│       │   │       ├── PaywallView.swift                     # Pro paywall sheet
│       │   │       ├── PlaybackFocusedValues.swift           # FocusedValue for Commands
│       │   │       ├── PlayerView.swift                      # Main player
│       │   │       └── PlaylistView.swift                    # Playlist table + tab bar
│       │   ├── macOS/
│       │   │   └── Free/
│       │   │       ├── AppDelegate.swift                     # Dock-click reopen + sleep/wake observation + Debug exception trigger
│       │   │       ├── HarmoniaPlayerApp.swift               # @main entry; launch bootstrap (crash-on-exception policy, UI language)
│       │   │       └── Views/
│       │   │           ├── HarmoniaPlayerCommands.swift
│       │   │           ├── MarqueeText.swift
│       │   │           ├── MiniPlayerView.swift
│       │   │           └── SettingsView.swift
│       │   ├── Assets.xcassets
│       │   ├── en.lproj/Localizable.strings
│       │   ├── zh-Hant.lproj/Localizable.strings
│       │   └── ja.lproj/Localizable.strings
│       ├── HarmoniaPlayerTests/
│       │   ├── FakeInfrastructure/
│       │   │   ├── FakeCoreProvider.swift                    # CoreServiceProviding double
│       │   │   ├── FakeFileOriginService.swift               # FileOriginService double
│       │   │   ├── FakeNowPlayingService.swift               # NowPlayingService double
│       │   │   ├── FakePlaylistContext.swift                 # PlaylistContext double
│       │   │   ├── FakePlaylistStore.swift                   # PlaylistStore double
│       │   │   ├── FakeTagReaderService.swift                # TagReaderService double
│       │   │   └── MockIAPManager.swift                      # IAPManager double
│       │   └── SharedTests/                                  # Unit tests (one per SUT)
│       └── HarmoniaPlayerUITests/
├── docs/
│   ├── api_reference.md
│   ├── architecture.md
│   ├── development_guide.md           ← this file
│   ├── documentation_strategy.md
│   ├── implementation_guide_swift.md
│   ├── module_boundary.md
│   ├── user_guide.md
│   ├── workflow.md
│   └── slice/
│       ├── HarmoniaPlayer_development_plan.md
│       └── slice_NN_micro.md
├── README.md
└── LICENSE
```

**Key rules:**
- `import HarmoniaCore` is **only** allowed in 3 files in `Shared/Services/` (marked ⚠ Integration Layer)
- `import MediaPlayer` is **only** allowed in `MPNowPlayingAdapter.swift`
- `Shared/` contains all cross-platform code; `macOS/Free/` contains the entry point and macOS-only views
- Test doubles live in `FakeInfrastructure/`; test cases in `SharedTests/` (one file per system under test)

See [Module Boundaries](module_boundary.md) for enforcement rules.

---

## 5. HarmoniaCore Integration

### 5.1 The 3-file rule

Only these three files may `import HarmoniaCore`. Everything else in the app
depends on app-layer protocols:

| File | Purpose |
|------|---------|
| `[HP] HarmoniaCoreProvider.swift` | Constructs real HarmoniaCore services and platform adapters |
| `[HP] HarmoniaPlaybackServiceAdapter.swift` | Wraps `[HC] DefaultPlaybackService`; maps `CoreError` → `PlaybackError`; sync → async |
| `[HP] HarmoniaTagReaderAdapter.swift` | Wraps `[HC] TagReaderPort`; maps `TagBundle` → `Track` |

Any other file importing HarmoniaCore is a boundary violation.

> `HarmoniaEQAdapter.swift` is in the Integration Layer
> too, but it does **not** `import HarmoniaCore`. It bridges the Core
> PlaybackService EQ control surface to `EQService` via three closures bound
> by `HarmoniaCoreProvider.makeEQService()`, so the Core type surface stays
> confined to the provider. The 3-file rule above is unchanged.

> `MPNowPlayingAdapter.swift` is also in the Integration
> Layer but imports `MediaPlayer` (not `HarmoniaCore`). It bridges
> `NowPlayingService` to `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter`
> — system surfaces, not the audio core. This is the only `import MediaPlayer`
> site in HarmoniaPlayer. The 3-file rule above is unchanged.

### 5.2 Dependency flow

```
SwiftUI Views
    ↓ @EnvironmentObject / @Environment(<Store>.self)
AppState (@MainActor, ObservableObject) + feature stores (PlaybackController, …)
    ↓ constructor-injected via CoreFactory
PlaybackService, TagReaderService   (app-layer protocols)
    ↓ implemented by
HarmoniaPlaybackServiceAdapter, HarmoniaTagReaderAdapter   (Integration Layer)
    ↓ wraps
DefaultPlaybackService, TagReaderPort   (HarmoniaCore-Swift)
    ↓ use
AVAssetReader, AVAudioEngine, AVMetadata*   (AVFoundation)
```

### 5.3 AppState wiring

AppState does **not** import HarmoniaCore. The `HarmoniaPlayerApp` entry point
constructs production dependencies and passes them into AppState's init:

```swift
// [HP] HarmoniaPlayerApp.swift
@main
struct HarmoniaPlayerApp: App {
    @StateObject private var appState = AppState(
        iapManager: FreeTierIAPManager(),
        provider:   HarmoniaCoreProvider()
    )
    // ...
}
```

Inside AppState — a composition root with no state of its own:

```swift
@MainActor
final class AppState: ObservableObject {
    let alertCenter: AlertCenter                // alert/paywall/File Info store
    let lyricsStore: LyricsStore                // lyrics store
    let settingsStore: SettingsStore            // settings/tier/language-bundle store
    let playlistCollection: PlaylistCollection  // playlist store (owns TagReaderService, FileDropService, PlaylistStore, UndoManager)
    let playbackController: PlaybackController  // playback store (owns PlaybackService)
    let eqCoordinator: EQCoordinator
    let nowPlayingCoordinator: NowPlayingCoordinator

    /// Read-only forwarder for the views' and Commands' L() helper.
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
        self.alertCenter   = AlertCenter()      // constructed first — no dependencies
        self.settingsStore = SettingsStore(     // owns the IAP manager + settings keys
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
        let lyricsService = coreFactory.makeLyricsService()
        let lyricsPreferenceStore = lyricsPreferenceStore
            ?? DefaultLyricsPreferenceStore(userDefaults: userDefaults)
        // ... eqCoordinator (injected or default) ...
        self.lyricsStore = LyricsStore(         // owns the lyrics dependencies
            lyricsService: lyricsService,
            lyricsPreferenceStore: lyricsPreferenceStore
        )
        let playlistCollection = PlaylistCollection(   // owns the playlist services + keys; restores the playlists
            tagReaderService: tagReaderService,
            fileDropService:  fileDropService,
            playlistStore:    playlistStore ?? FilePlaylistStore(),
            undoManager:      undoManager ?? UndoManager(),
            alertCenter:      alertCenter,
            settingsStore:    settingsStore,
            userDefaults:     userDefaults
        )
        self.playlistCollection = playlistCollection
        let playbackController = PlaybackController(   // owns the playback service + keys
            playbackService: playbackService,
            alertCenter:     alertCenter,
            settingsStore:   settingsStore,
            playlistContext: playlistCollection,
            userDefaults:    userDefaults
        )
        self.playbackController = playbackController
        // NowPlayingCoordinator is built here from the controller's
        // publishers and transport methods.
        // ... after every stored property is set, the closures are wired:
        //   playlistCollection.onTracksAppended / onTrackRemoved / onTracksRemoved /
        //     onPlaylistCleared / onPlaylistDeleted / onTrackQueuedNext
        //                                         → playbackController.handle…
        //   settingsStore.onReplayGainModeChanged → playbackController.applyReplayGainVolume(requiresActivePlayback: true)
        //   playbackController.onCurrentTrackChanged → lyricsStore.updateResolution(for:)
        //   playbackController.onSeekCompleted    → nowPlayingCoordinator.notifySeekCompleted(at:)
        //   alertCenter.onErrorCleared            → playbackController.recoverFromError()
        //   settingsStore.onPaywallRequested      → alertCenter.presentPaywall()
    }
}
```

For the full adapter and provider implementations, see
[Implementation Guide (Swift)](implementation_guide_swift.md).

---

## 6. Cross-Repo Workflow

HarmoniaPlayer and HarmoniaCore are separate repos with their own commit
histories. Changes that span both repos must be coordinated.

### 6.1 Building against an unreleased HarmoniaCore change

The Xcode project references HarmoniaCore-Swift by URL in every build
(§6.2); there is no separate development mode checked in. To build
HarmoniaPlayer against engine changes that are not yet pushed and
pinned, use Xcode's local-package override: add the local
`../HarmoniaCore/apple-swift` folder to the project (drag it into the
Project navigator, or File → Add Package Dependencies… → Add Local…).
While the local package is present, Xcode builds from that folder
instead of the remote package, and edits under
`HarmoniaCore/apple-swift/Sources/` are picked up on the next build.
Remove the local reference before committing — `project.pbxproj` keeps
only the URL reference — and run HarmoniaCore's own `swift test` in
`apple-swift/` for the engine-side change.

### 6.2 The pinned GitHub dependency

Every build resolves the SPM dependency from the **HarmoniaCore-Swift**
repo (not HarmoniaCore) at a pinned revision. The workflow to move the
pin is:

1. Commit + push changes in `HarmoniaCore`
2. Cut a tag on `HarmoniaCore` (e.g. `v0.3.0`)
3. `git subtree split` the `apple-swift/` directory into HarmoniaCore-Swift
4. Push the subtree-split branch + tag to HarmoniaCore-Swift
5. In HarmoniaPlayer, update the SPM pin to the new tag
6. Commit the updated `Package.resolved` in HarmoniaPlayer

This two-step tag flow (HarmoniaCore → HarmoniaCore-Swift) exists because
SPM cannot consume a subdirectory of a repository — HarmoniaCore-Swift is
the valid Package.swift root needed for remote resolution.

The current pin uses `kind = revision` (an exact commit SHA) rather than a
tag. Pinned revision of HarmoniaCore-Swift:

```
1ccbbbfad90399070612020d83cd061f274160e0
```

To bump the pin: edit the `XCRemoteSwiftPackageReference
"HarmoniaCore-Swift"` revision in `project.pbxproj`, then regenerate
`Package.resolved` with Xcode's File → Packages → Resolve Package Versions
(never hand-edit `Package.resolved`), and commit both files together.

### 6.3 When to make a cross-repo change

A typical cross-repo fix flow:

1. Reproduce the issue in HarmoniaPlayer (usually surfaced by a failing test)
2. Trace through the Integration Layer adapter to locate the root cause —
   is it in `[HP]` adapter code or in `[HC]` service/adapter code?
3. If root cause is in HarmoniaCore: fix + test in HarmoniaCore first
4. Back in HarmoniaPlayer: add a test that verifies the adapter behaviour
   with the fixed core
5. Commit both repos separately (HarmoniaCore first, then HarmoniaPlayer)
6. Move HarmoniaPlayer's pin to the new HarmoniaCore-Swift commit (6.2)

### 6.4 Commit formats

Both repos use conventional commits, but with repo-specific scopes:

**HarmoniaPlayer** (`type(scope): description`):
```
feat(slice 9-B): add tag editor basic fields
fix(slice 7): remove duplicate format gate in load(urls:)
```
- Scope is the active slice; message format and atomicity rules are in
  [Workflow](workflow.md) §5

**HarmoniaCore** (standard conventional commits):
```
feat(ports): add TagWriterPort
fix(adapters): handle nil duration from AVURLAsset
refactor(services): rename PlaybackState.buffering to .loading
```
- Scope is the module (ports, adapters, services, models)

---

## 7. Sandbox File Access Patterns

HarmoniaPlayer ships with `ENABLE_APP_SANDBOX = YES` for App Store distribution. Two file-access scenarios occur and use different mechanisms:

### 7.1 User-selected primary files: security-scoped bookmarks

The user grants access by selecting an audio file via `NSOpenPanel` or drag-drop. The system issues an in-process sandbox extension on that URL. To persist this access across cold-launch:

1. Encode the URL with `URL.bookmarkData(options: [.withSecurityScope])`. This must happen while the in-process extension is active — `PlaylistCollection.load(urls:)` wraps the body of its `for url in urls` loop with `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` (paired via `defer` inside the loop body, which is per-iteration scope, not method scope) so the bookmark capture succeeds.
2. On decode, resolve with `URL(resolvingBookmarkData:options:)` using `[.withSecurityScope]` and capture `bookmarkDataIsStale: &stale`.
3. Call `startAccessingSecurityScopedResource()` on the resolved URL — `Track.isAccessible` is set to its return value. Do NOT call `stopAccessingSecurityScopedResource()` after success: the macOS sandbox requires an active extension at every read, and stopping releases the extension so PlaybackService open returns FigFile err=-12203 / "File Not Found". The extension is held for the URL's lifetime and released as a side effect when the Track value is dropped from the playlist (NSURL ref count → 0).
4. The resolved URL replaces the in-memory `Track.url`. On the next `JSONEncoder().encode(track)` pass, `URL.bookmarkData(.withSecurityScope)` regenerates the bookmark from the now-current URL — this implicitly handles `bookmarkDataIsStale = true` without an explicit refresh helper.

Legacy `.minimalBookmark` data (in case any made it to a development build) fails to resolve under `[.withSecurityScope]`; the decode path falls through to `urlPath` with `isAccessible = false`. No migration tool is shipped — v1.0.0 is HarmoniaPlayer's first public release.

### 7.2 Sibling files: Related Items + NSFileCoordinator

Sibling reads (e.g. `Foo.lrc` next to `Foo.flac`) cannot use the primary file's bookmark — `startAccessingSecurityScopedResource` does not extend access to siblings. Apple's first-class mechanism for this topology is **Related Items**:

1. Declare the sibling extension in `Info.plist` `CFBundleDocumentTypes`:
   ```xml
        <key>CFBundleTypeName</key>
        <string>LRC Lyrics File</string>
        <key>CFBundleTypeExtensions</key>
        <array>
            <string>lrc</string>
        </array>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>NSIsRelatedItemType</key>
        <true/>
        <key>LSHandlerRank</key>
        <string>Alternate</string>
   ```
   `CFBundleTypeRole = Editor` is mandatory; `None` and `Viewer` cause the sandbox to silently refuse the related-item extension (Apple Developer Forum thread 14718).

2. At read site, register an `NSFilePresenter` whose `primaryPresentedItemURL` is the user-selected primary file and `presentedItemURL` is the candidate sibling:
   ```swift
   let presenter = SiblingFilePresenter(
       primaryItemURL: track.url,
       presentedItemURL: lrcURL
   )
   NSFileCoordinator.addFilePresenter(presenter)
   defer { NSFileCoordinator.removeFilePresenter(presenter) }
   ```

3. Issue a coordinated read:
   ```swift
   let coordinator = NSFileCoordinator(filePresenter: presenter)
   var coordError: NSError?
   var data: Data?
   coordinator.coordinate(readingItemAt: lrcURL, options: [], error: &coordError) { url in
       data = try? Data(contentsOf: url)
   }
   ```
   The sandbox issues a related-item extension for the duration of the coordinated block.

`SiblingFilePresenter` (`Shared/Services/SiblingFilePresenter.swift`) is a minimal `NSFilePresenter` conformance with three properties and a constructor — no behavioural callbacks. Each sibling extension that needs Related Items access requires its own `CFBundleDocumentTypes` entry with `NSIsRelatedItemType=YES` and `CFBundleTypeRole=Editor`.

### 7.3 What does NOT work

- **`Data(contentsOf: lrcURL)`** without coordinated read — fails with `NSCocoaErrorDomain Code=257` regardless of bookmarks.
- **Calling `startAccessingSecurityScopedResource` on the sibling URL** — this only works for security-scoped URLs (i.e. those resolved from a bookmark). Sibling URLs are not security-scoped; the call returns `false` and the read still fails.
- **`NSFileCoordinator` without an `NSFilePresenter` registered** — the sandbox refuses to issue a related-item extension; the system log prints `NSFileSandboxingRequestRelatedItemExtension: Failed to issue extension`.
- **`NSFileCoordinator` with `CFBundleTypeRole = None` or `Viewer`** — `addFilePresenter` silently fails; subsequent reads still error with Code=257 and no diagnostic output.

### 7.4 Error categorisation

`LyricsPanel`'s error UI uses the free function `lyricsErrorMessageKey(for: Error)` to map errors to user-facing messages. `Code=257` surfaces as `lyrics_file_inaccessible` ("Lyrics file is not accessible. Try removing and re-adding the track."); `LyricsServiceError.decodingFailed` and any other unrecognised error fall back to `lyrics_decode_failed`.

---

## 8. Testing

### 8.1 Test doubles

All test infrastructure lives in
`HarmoniaPlayerTests/FakeInfrastructure/`:

| Double | Replaces | Key features |
|--------|----------|--------------|
| `FakeCoreProvider` | `CoreServiceProviding` | Accepts injectable `FakePlaybackService`, `TagReaderService`, `FakeLyricsService`, `FakeEQService`, and `FakeNowPlayingService` stubs; records `makePlaybackService` / `makeTagReaderService` / `makeLyricsService` / `makeEQService` / `makeNowPlayingService` call counts |
| `FakePlaybackService` | `PlaybackService` | Call counts for every method; error stubs (`stubbedLoadError`, `stubbedPlayError`, `stubbedSeekError`); `resetCounts()` for post-setup tests |
| `FakeTagReaderService` | `TagReaderService` | Per-URL metadata stubs (`stubbedMetadata[url]`) and per-URL error stubs (`stubbedErrors[url]`); configurable `stubbedSchemaVersion` |
| `FakeLyricsService` | `LyricsService` | No-op fake: `resolveAvailability` returns `.none`, `resolveContent` throws `noEmbeddedLyrics`, `stripLRCTimestamps` returns input unchanged. Defined inline in `FakeCoreProvider.swift`, not a separate file. **Why a fake instead of `DefaultLyricsService`:** the real service triggers an Xcode 26 beta Swift runtime double-free when many short-lived instances coexist across the test suite — the fake sidesteps the toolchain bug entirely with no closure storage and no Locale dependency |
| `StubLyricsService` | `LyricsService` | Configurable stub for tests verifying `LyricsStore` reactions to specific resolutions: `stubbedResolution` lets the test dictate `resolveAvailability` output; `resolveAvailabilityCallCount` and `lastResolvedTrack` for assertion. Also defined inline in `FakeCoreProvider.swift`. Same toolchain-bug-avoidance rationale as `FakeLyricsService` |
| `FakeEQService` | `EQService` | Call counts (`setEnabledCallCount`, `setPreampCallCount`, `setBandGainsCallCount`) plus last value captured (`lastSetEnabled`, `lastSetPreamp`, `lastSetBandGains`); defined inline in `FakeCoreProvider.swift`, not a separate file |
| `FakeNowPlayingService` | `NowPlayingService` | Push call counters (`updateCurrentTrackCallCount` / `updatePlaybackStateCallCount` / `updateElapsedTimeCallCount` / `clearCallCount`) plus last-value captures (`lastUpdatedTrack` / `lastUpdatedState` / `lastUpdatedRate` / `lastUpdatedElapsed`) and `updatedElapsedHistory` array; pull-side callback properties (`onPlay` / `onPause` / `onTogglePlayPause` / `onNext` / `onPrevious` / `onStop` / `onSeek`) tests can invoke directly to simulate system commands. Standalone file in `FakeInfrastructure/` |
| `FakePlaylistContext` | `PlaylistContext` | In-memory playlist state for `PlaybackController` tests, passed to the controller's `init`: one empty playlist at index 0, no selection; tests seed `playlists[0].tracks` directly instead of calling `load(urls:)`. Standalone file in `FakeInfrastructure/` |
| `FakePlaylistStore` | `PlaylistStore` | In-memory `stored: [Playlist]?` with `saveCallCount` and an optional `loadError`; one instance shared between two `PlaylistCollection`s (or two `AppState`s) simulates a relaunch. Standalone file in `FakeInfrastructure/` |
| `MockIAPManager` | `IAPManager` | `purchaseResult` enum (`.success` / `.failure(IAPError)`); `entitlementAfterRefresh: Bool?` applied by `refreshEntitlements()` when set; call counts for `refreshEntitlements` and `purchasePro` |

### 8.2 Test class conventions (Swift 6)

AppState and the feature stores are `@MainActor`, so test classes that
use them must also be `@MainActor` — XCTest runs `@MainActor`-isolated
classes on the main actor automatically, so individual test methods don't
need `await MainActor.run {}`.

Per-test `UserDefaults` must use a unique `suiteName` to avoid cross-test
contamination, and must be cleaned up in `tearDown`. A test builds the
type it tests directly — a store test constructs the store, not an
`AppState`. Build the SUT in a `makeSUT()` helper and clean up in the
`async` `tearDown`; this shape compiles without strict-concurrency
warnings, unlike synchronous `setUp()` / `tearDown()` overrides that
assign fixture properties:

```swift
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
        // Seed a track and play it (bumps counts), then reset the counts
        // before the operation under test.
        await loadTrackIntoSUT(f)

        await f.sut.play()

        XCTAssertEqual(f.fake.playCallCount, 1)
    }

    private func loadTrackIntoSUT(_ f: Fixture) async {
        let track = Track(url: URL(fileURLWithPath: "/tmp/test.mp3"))
        f.context.playlists[0].tracks = [track]
        await f.sut.play(trackID: track.id)
        f.fake.resetCounts()
    }

    nonisolated deinit {}
}
```

Rules:
- A test that does construct an `AppState` (composition-root and
  cross-store tests) injects `FakePlaylistStore()` alongside the isolated
  `UserDefaults` — without it `AppState` falls back to the real
  `FilePlaylistStore` and the test reads and writes the shared
  `playlists.json`. `PlaylistCollection` tests build the store directly
  with a `FakePlaylistStore`, a `FakeTagReaderService`, a `FileDropService`,
  an `UndoManager`, an `AlertCenter`, and a `SettingsStore` on the same
  isolated suite; a relaunch is a second collection on the same store
- `PlaybackController` tests seed `FakePlaylistContext.playlists` with
  `Track(url:)` values instead of calling `load(urls:)` and pass the
  context at `init`
- One operation per test — setup helpers call `resetCounts()` before the
  assertion target so the count reflects the operation under test only
- Use `await` for every async call — `play`, `pause`, `stop`, `seek`,
  `play(trackID:)`, `playNextTrack`, `playPreviousTrack` on the
  controller; `load`, `handleFileDrop`, `importPlaylist`,
  `refreshMetadataIfNeeded` on the collection
- `final class` and unique `suiteName` per test

### 8.3 Running tests

```
Xcode: Product → Test (⌘U)
```

The Xcode project is not an SPM package, so `swift test` does not apply.

---

## 9. Coding Conventions

### 9.1 Swift 6 requirements

- `@MainActor` on `AppState`, all test classes that use AppState, and any
  UI-facing types
- `nonisolated deinit {}` on every inferred-`@MainActor` `final class`
  (Xcode 26 beta workaround for the `swift_task_deinitOnExecutorImpl` /
  `TaskLocal::StopLookupScope` crash). Applies to long-lived production
  classes too, not just test-deallocated ones — see §9.6 for the full
  rationale and inventory.
- `Sendable` on all models crossing actor boundaries (`Track`, `Playlist`,
  `PlaybackState`, `PlaybackError`, `ViewPreferences`, `CoreFeatureFlags`)

### 9.2 Access control

- Services the stores expose for the composition-root tests
  (`PlaybackController.playbackService`,
  `PlaylistCollection.tagReaderService`) are `let` (internal), not
  `private let` — Views observe the stores, not the services directly,
  but the boundary is architectural, not enforced by Swift access
  modifiers; the stores' other dependencies are `private`
- `@Published` / store properties are `var` by default; use `private(set)`
  only when the View should never write (e.g. `SettingsStore.isProUnlocked`)

### 9.3 SwiftUI patterns

- Views use `@EnvironmentObject private var appState: AppState`
- Views whose body reads state owned by an extracted feature store declare
  `@Environment(<Store>.self)` (e.g. `@Environment(AlertCenter.self)`),
  with `@Bindable var store = store` at the top of `body` when sheet/alert
  bindings are needed; the store is injected per scene via
  `.environment(appState.<store>)` in `HarmoniaPlayerApp`
- Button handlers wrap async store calls: `Task { await playbackController.play() }`
- Never inject services directly into a View

```swift
// ✓ Correct
struct PlayerView: View {
    @Environment(PlaybackController.self) private var playbackController
    @Environment(LyricsStore.self) private var lyricsStore
}

// ✗ Incorrect — boundary violation
struct PlayerView: View {
    let playbackService: PlaybackService
}
```

### 9.4 Error handling

The boundary does the mapping. `PlaybackController` only sees `PlaybackError`:

```swift
// Inside [HP] HarmoniaPlaybackServiceAdapter (Integration Layer)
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

// Inside PlaybackController — only sees PlaybackError, never CoreError
func play() async {
    do {
        try await playbackService.play()
        playbackState = .playing
    } catch {
        let mapped = mapToPlaybackError(error)
        alertCenter.lastError = mapped
        playbackState = .error(mapped)
    }
}

func mapToPlaybackError(_ error: Error) -> PlaybackError {
    if let playbackError = error as? PlaybackError { return playbackError }
    return .invalidState   // fallback for unexpected errors
}
```

No `String` payload crosses the module boundary. `PlaybackError` cases
are all pure typed codes.

### 9.5 Language rules

Swift code, comments, commit messages, and documentation are English
only; see [Documentation Strategy](documentation_strategy.md) §6–§7.

### 9.6 `nonisolated deinit` pattern (Xcode 26 beta workaround)

The HarmoniaPlayer module is built with
`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, which causes every `final class`
without an explicit isolation annotation to be **inferred** as `@MainActor`.
On Xcode 26 beta, the compiler-synthesised deinit on such a class routes
deallocation through `swift_task_deinitOnExecutorImpl`, and the runtime
double-frees TaskLocal storage during teardown
(`TaskLocal::StopLookupScope`), causing a crash.

**Mitigation:** declare an empty `nonisolated deinit { }` on every affected
class. Methods stay on the MainActor, but deallocation falls back to the
synchronous ARC path that does not touch TaskLocal storage.

```swift
@MainActor                       // explicit OR inferred — both apply
final class SomeObservable: ObservableObject {
    // … MainActor-isolated state and methods …

    nonisolated deinit { }       // forces synchronous ARC deallocation
}
```

**When the workaround IS needed.** Any class that is `@MainActor` (explicit
or inferred). The `final` modifier is independent — it does not change the
deinit behaviour. Twelve known production / test-double sites in HarmoniaPlayer:

| Class | File | Why |
|-------|------|-----|
| `AppState` | `Shared/Models/AppState.swift` | Explicit `@MainActor`; long-lived but still hits the bug on test teardown |
| `AlertCenter` | `Shared/Models/AlertCenter.swift` | Explicit `@MainActor`; deallocated in test contexts (`AlertCenterTests` and every AppState test teardown) |
| `LyricsStore` | `Shared/Models/LyricsStore.swift` | Explicit `@MainActor`; deallocated in test contexts (`LyricsStoreTests` and every AppState test teardown) |
| `SettingsStore` | `Shared/Models/SettingsStore.swift` | Explicit `@MainActor`; deallocated in test contexts (`SettingsStoreTests` and every AppState test teardown) |
| `PlaybackController` | `Shared/Models/PlaybackController.swift` | Explicit `@MainActor`; deallocated in test contexts (the `PlaybackController*Tests` family and every AppState test teardown) |
| `PlaylistCollection` | `Shared/Models/PlaylistCollection.swift` | Explicit `@MainActor`; deallocated in test contexts (the `PlaylistCollection*Tests` family and every AppState test teardown) |
| `EQCoordinator` | `Shared/Models/EQCoordinator.swift` | Explicit `@MainActor`; long-lived but holds `EQService` reference that captures Core types |
| `NowPlayingCoordinator` | `Shared/Models/NowPlayingCoordinator.swift` | Explicit `@MainActor`; deallocated in test contexts (`NowPlayingCoordinatorTests` and every AppState test teardown) |
| `HarmoniaEQAdapter` | `Shared/Services/HarmoniaEQAdapter.swift` | Inferred `@MainActor`; three escaping closures capture `HarmoniaCore.PlaybackService` — releasing them through the isolated deinit triggers the bug |
| `FakeEQService` | `HarmoniaPlayerTests/FakeInfrastructure/FakeCoreProvider.swift` | Inferred `@MainActor` in the main module's actor isolation; many short-lived test instances exercise the crash path repeatedly |
| `FakeNowPlayingService` | `HarmoniaPlayerTests/FakeInfrastructure/FakeNowPlayingService.swift` | Inferred `@MainActor` in the main module's actor isolation; one instance per AppState / NowPlayingCoordinator test |
| `FakePlaylistContext` | `HarmoniaPlayerTests/FakeInfrastructure/FakePlaylistContext.swift` | Explicit `@MainActor`; one instance per `PlaybackController` test |

Several `XCTestCase` subclasses that hold an `AppState` or a store declare
the same `nonisolated deinit {}` for the same reason (e.g.
`IntegrationTests` and the `PlaybackController*Tests` family).

**When the workaround is NOT needed.** Classes already declared
`nonisolated`, structs, enums, and actors are unaffected because their
deinit is not `@MainActor`-isolated. Examples in HarmoniaPlayer:

- `nonisolated final class EQPersistenceStore` — no workaround needed
  (whole class is non-isolated)
- `nonisolated enum EQSchemaMigrator` — no instance, no deinit
- `struct EQBand` / `EQBandState` / `EQPreset` / `EQPresets` — value types

**Common mistake:** earlier in-source comments (now corrected) claimed *"if
the class has no explicit deinit body, the bug is avoided."* That was wrong.
The compiler-synthesised deinit on an inferred-`@MainActor` class still
hits the bug — only an **explicit `nonisolated deinit { }`** sidesteps it.
If you see such a comment in a stale branch, replace it with a reference to
this section.

When the upstream fix lands, this workaround can be removed in one sweep.
Until then, every new `@MainActor` `final class` added to the codebase
should ship with `nonisolated deinit { }` from the first commit.

### 9.7 App identity and window identification

The produced application is named **Harmonia Player**. This naming is canonical
and frozen.

| Layer | Value |
|-------|-------|
| `PRODUCT_NAME` | `Harmonia Player` |
| `CFBundleDisplayName` | `Harmonia Player` |
| Built artifact (`.app`) | `Harmonia Player.app` |
| Bundle Identifier | `io.github.oneofwolvesbilly.HarmoniaPlayer` |

Top-level windows are located and operated on by their stable
`NSWindow.identifier`, **never by display title** — the title tracks the
localized app name and changes per language and on rename.

| Window | SwiftUI scene | Stable identifier |
|--------|---------------|-------------------|
| Main window | `Window("Harmonia Player", id: "main")` | `main` |
| MiniPlayer | `Window("Mini Player", id: "mini-player")` | `mini-player` |
| Equalizer | `Window("Equalizer", id: "equalizer-window")` | `equalizer-window` |
| Settings | `Window("Settings", id: "settings")` | `settings` |
| File Info | `WindowGroup(for: Track.ID.self)` | keyed by `Track.ID` |

Every top-level `Window` scene receives its identifier from the `Window(id:)`
it is declared with. macOS does not store that id verbatim: SwiftUI derives
the `NSWindow.identifier` as `{id}-AppWindow-{n}` (for example
`main-AppWindow-1`), so the app matches a window to a scene with the tolerant
test `raw == id || raw.hasPrefix(id + "-")`. That test is the private function
`windowMatchesScene(_:id:)`, defined separately in `HarmoniaPlayerApp.swift`,
`AppDelegate.swift`, and `HarmoniaPlayerCommands.swift`; comparing against
the bare id alone is not how lookups are done. An older helper still exists:
`ContentView` attaches `MainWindowIdentitySetter` (an `NSViewRepresentable`),
which overwrites the main window's identifier with the plain string `main`.
The tolerant test matches both forms, so the helper is harmless today;
removing it is part of the window-coordinator refactor.

---

## 10. Workflow

The project follows SDD → TDD red → confirm → TDD green → commit. The
detailed workflow and commit atomicity rules are in [Workflow](workflow.md).

### 10.1 Debugging

- Logs: `OSLogAdapter` in HarmoniaCore emits to OSLog subsystem
  `HarmoniaPlayer` / category `Playback`. View in Console.app or Xcode Console.
- Useful breakpoints: `PlaybackController.play()`,
  `PlaybackController.play(trackID:)`, `PlaylistCollection.load(urls:)`,
  `HarmoniaPlaybackServiceAdapter.mapCoreError`
- StoreKit: use `HarmoniaPlayer.storekit` configuration file for local IAP
  testing (Scheme → Edit Scheme → Run → Options → StoreKit Configuration)

#### Crash-on-exception policy

`HarmoniaPlayerApp.init` registers the `NSApplicationCrashOnExceptions`
user default. Without it, AppKit catches an `NSException` raised on the
main thread inside the run loop (event dispatch, timers, main-actor jobs)
and keeps running; Cocoa is not exception-safe, so the result is a
corrupted process that can be neither used nor quit. With the policy, the
exception terminates the process (`EXC_BREAKPOINT / SIGTRAP`) and macOS
writes a crash report to `~/Library/Logs/DiagnosticReports`. The policy
is a user default read at exception time — an Info.plist entry has no
effect — and it does not change exceptions on secondary threads or inside
GCD blocks, which already terminate the process. Because the exception
was caught before AppKit decided to crash, the report's crashed thread
shows `+[NSApplication _crashOnException:]` ← `-[NSApplication
reportException:]` ← `-[NSApplication run]` and **not** the throw site;
locating the exception needs reproduction at the throw site.

To verify the policy end to end, run a **Debug** build with the launch
argument `--hp-raise-test-exception` (the scheme's Run action uses the
Release configuration, so build Debug explicitly):

```bash
xcodebuild build -project HarmoniaPlayer.xcodeproj -scheme HarmoniaPlayer -configuration Debug -destination 'platform=macOS'
open -a "<DerivedData>/Build/Products/Debug/Harmonia Player.app" --args --hp-raise-test-exception
```

`AppDelegate.applicationDidFinishLaunching` (under `#if DEBUG`) raises a
test `NSException` from a run-loop timer one second after launch. Expected:
the window appears, the process is gone about a second later, macOS shows
its "unexpectedly quit" dialog, and a new `Harmonia Player-<date>.ips`
report names `_crashOnException` on the crashed thread. Release builds
contain neither the argument string nor the raise.

### 10.2 Common issues

| Symptom | Likely cause |
|---------|--------------|
| "Cannot find type 'PlaybackService'" | Missing the import or confusing app-layer with `[HC]` — check file header |
| SPM resolution fails | No access to GitHub, or a stale package cache — File → Packages → Reset Package Caches (§3.3) |
| Test crashes on deinit | Missing `nonisolated deinit {}` on a `@MainActor` class |
| `@MainActor` error in test | Add `@MainActor` to the whole test class, not individual methods |
| Duplicate state after purchase | `featureFlags` not refreshed alongside `isProUnlocked` in `SettingsStore` (both come from the IAP manager) |
| App quits with `EXC_BREAKPOINT` in `+[NSApplication _crashOnException:]` | An `NSException` was raised on the main thread; the crash-on-exception policy (§10.1) terminated the process. The report does not contain the throw site — reproduce to find it |

---

## 11. Documentation References

### HarmoniaPlayer (this repo)

- [README](../README.md) — project overview
- [Architecture](architecture.md) — system design and C4 diagrams
- [API Reference](api_reference.md) — complete interface surface
- [Module Boundaries](module_boundary.md) — dependency rules
- [Implementation Guide (Swift)](implementation_guide_swift.md) — patterns and complete code examples
- [Workflow](workflow.md) — SDD → TDD → commit cycle
- [Documentation Strategy](documentation_strategy.md) — doc naming and update rules
- [User Guide](user_guide.md) — end-user feature documentation

### HarmoniaCore

- [Architecture Overview](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/01_architecture.md)
- [Adapters Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/02_adapters.md)
- [Ports Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/03_ports.md)
- [Services Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/04_services.md)
- [Models Specification (CoreError, TagBundle)](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/05_models.md)

### HarmoniaCore-Swift

- [Swift Package README](https://github.com/OneOfWolvesBilly/HarmoniaCore-Swift/blob/main/README.md)

---

## 12. App Store Review Considerations

| Phase | Recommendation |
|-------|----------------|
| Initial submission | Ship Free functionality only. Paywall UI hidden in v1.0.0; Pro code paths reserved for v2.0.0. |
| After IAP approval | Enable visible Paywall and Pro feature entry points. |
| External payments | Never include external payment links (PayPal, Buy Me a Coffee) inside the app. Such links belong only in GitHub/README. |

---

## 13. Contact

For questions about HarmoniaPlayer development or the Harmonia Suite:

- **Email**: [harmonia.audio.project@gmail.com](mailto:harmonia.audio.project@gmail.com)
- **GitHub**: [@OneOfWolvesBilly](https://github.com/OneOfWolvesBilly)