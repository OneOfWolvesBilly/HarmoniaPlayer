# HarmoniaPlayer Module Boundary (Apple / Swift)

> This document defines the **module boundaries** and **allowed dependencies** for
> the Apple / Swift implementation of HarmoniaPlayer.
>
> It is intended as a "contract" for contributors and reviewers, to keep the
> architecture clean and maintainable as the codebase grows.

---

## 1. Objectives

- Enforce a clear **separation of concerns** between UI, application logic,
  integration, and core services.
- Make it explicit which modules are allowed to depend on which others.
- Prevent Apple-specific details (AVFoundation, StoreKit, OSLog, etc.) from
  leaking into UI and application layers.
- Make HarmoniaPlayer a good example of a **Ports & Adapters** style app
  consuming HarmoniaCore-Swift.
- Ensure alignment with [HarmoniaCore Architecture](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/01_architecture.md).

This document applies to the macOS / Swift implementation.

---

## 2. High-Level Module List

At a high level, the codebase is divided into the following logical modules.

> Note: These are **conceptual modules**; their physical mapping to targets,
> frameworks, or directories can vary as long as the boundaries are respected.

1. **UI Layer (Views)**
   - SwiftUI views under `Shared/Views/` and platform-specific view wrappers.
2. **Application Layer (State & Models)**
   - `AppState` (composition root: constructs the feature stores and
     coordinators, wires their closures, keeps the terminate-time save-all
     and the Mini Player playlist switch)
   - `EQCoordinator` — `@MainActor` `ObservableObject` owning all EQ-related
     observable state. Lives in `Shared/Models/` parallel to `AppState`
     (state-bearing observable, not stateless service). Slice 9-K. See §4.3.
   - `NowPlayingCoordinator` — `@MainActor` class that owns NowPlaying
     wiring between the playback controller's publishers, its transport
     closures, and the system Now Playing surface via `NowPlayingService`.
     Lives in `Shared/Models/` parallel to `EQCoordinator` (lifecycle
     participant, not stateless service). Slice 9-L. See §4.5.
   - `AlertCenter` — `@MainActor @Observable` feature store owning the
     alert, paywall, and File Info request presentation state; the first
     store extracted from AppState under the AppState decomposition
     program. Lives in `Shared/Models/` parallel to `AppState`
     (state-bearing observable, not stateless service). Slice 13-A.
     See §4.8.
   - `LyricsStore` — `@MainActor @Observable` feature store owning the
     lyrics panel visibility, the lyrics resolution, and the
     `LyricsService` / `LyricsPreferenceStore` dependencies; the second
     store extracted from AppState under the AppState decomposition
     program. Lives in `Shared/Models/` parallel to `AlertCenter`.
     Slice 14-A. See §4.4(a).
   - `SettingsStore` — `@MainActor @Observable` feature store owning the
     persisted user settings, `viewPreferences`, the Free/Pro tier state,
     the UI string bundle, and the `IAPManager` dependency; the third
     store extracted from AppState under the AppState decomposition
     program. Lives in `Shared/Models/` parallel to `AlertCenter`.
     Slice 16-A. See §4.9.
   - `PlaybackController` — `@MainActor @Observable` feature store owning
     the transport state, the `PlaybackService` dependency, navigation,
     polling, ReplayGain, error mapping, sleep/wake handling, and the
     playback persistence keys; the fourth store extracted from AppState
     under the AppState decomposition program. Lives in `Shared/Models/`
     parallel to `AlertCenter`. Reads and writes playlist state through
     the `PlaylistContext` protocol, which `PlaylistCollection` conforms
     to, and reacts to playlist mutations through root-wired closures.
     See §4.10.
   - `PlaylistCollection` — `@MainActor @Observable` feature store owning
     the playlists, the active playlist index, the table selection, the
     blocking-operation flag, the `UndoManager`, the `TagReaderService` /
     `FileDropService` / `PlaylistStore` dependencies, and the playlist
     persistence; the fifth and last store extracted from AppState under
     the AppState decomposition program. Lives in `Shared/Models/`
     parallel to `AlertCenter`. Holds no playback reference. See §4.11.
   - UI-facing models (`Track`, `Playlist`, `ViewPreferences`, `AudioFileItem`,
     `PlaylistReorderItem`, `EQBand`, `EQBandState`, `EQPreset`, `EQPresets`,
     `LyricsLanguageVariant`, `LyricsSource`, `LyricsPreference`,
     `LyricsResolution`, etc.)
   - App-layer service protocols (`PlaybackService`, `TagReaderService`,
     `EQService`, `LyricsService`, `LyricsPreferenceStore`,
     `NowPlayingService`) — defined here so that `AppState` /
     coordinators can depend on them without importing platform
     frameworks.
   - Application services: `FileDropService`, `ExtendedAttributeService`, `M3U8Service`,
     `ErrorReportService`, `EQPersistenceStore`, `EQSchemaMigrator`,
     `SiblingFilePresenter` (pure Swift / Foundation utilities with no
     HarmoniaCore dependency).
   - Factory abstractions: `CoreFactory`, `CoreServiceProviding` protocol.
3. **Integration Layer** (only place where `import HarmoniaCore` or other system-bridge frameworks are allowed)
   - `HarmoniaCoreProvider` — constructs HarmoniaCore services, wires ports to adapters.
   - `HarmoniaPlaybackServiceAdapter` — wraps HarmoniaCore `DefaultPlaybackService`,
     maps `CoreError` → `PlaybackError`.
   - `HarmoniaTagReaderAdapter` — wraps `TagReaderPort`, maps `TagBundle` → `Track`.
   - `HarmoniaEQAdapter` — bridges Core PlaybackService EQ control surface
     (`setEQEnabled` / `setEQPreamp` / `setEQBandGains`) to `EQService` via closure
     binding. **Does NOT `import HarmoniaCore` by design**; closures are bound
     by `HarmoniaCoreProvider.makeEQService()` so the Core type surface stays
     confined to the provider. Counts as Integration Layer placement but does
     not consume one of the three HarmoniaCore-import slots.
   - `MPNowPlayingAdapter` — bridges `NowPlayingService` to
     `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter`. Slice 9-L. Sole
     `import MediaPlayer` site in HarmoniaPlayer; does not `import
     HarmoniaCore` because it bridges to a system-level macOS surface, not
     the audio core.
   - `IAPManager` protocol + `StoreKitIAPManager` (macOS Pro unlock) + `FreeTierIAPManager` (stub).
4. **Core Services (HarmoniaCore-Swift)**
   - `PlaybackService` - High-level audio service
5. **Ports (HarmoniaCore-Swift)**
   - Abstract interfaces: `DecoderPort`, `AudioOutputPort`, `AudioRoutePort`, `TagReaderPort`, `MonotonicTimePort`, `LoggerPort`, `TagWriterPort`, `EQPort`
   - `AudioRoutePort` is application-facing: no HarmoniaCore service consumes
     it. It exists so an application can name the current output device
     (e.g. in a resume prompt) before calling `PlaybackService.play()`.
     HarmoniaPlayer does not currently consume it.
6. **Platform Adapters (HarmoniaCore-Swift)**
   - `AVAssetReaderDecoderAdapter`
   - `AVAudioEngineOutputAdapter`
   - `SystemAudioRouteAdapter`
   - `AVAudioUnitEQAdapter`
   - `AVMetadataTagReaderAdapter`
   - `AVMutableTagWriterAdapter`
   - `MonotonicTimeAdapter`
   - `OSLogAdapter`
   - `NoopLogger`

HarmoniaCore-Swift and its adapters live in a **separate package**. From the
HarmoniaPlayer perspective, they are external dependencies.

**See HarmoniaCore Ports & Adapters:**
- [Ports Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/03_ports.md)
- [Adapters Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/02_adapters.md)

---

## 3. Allowed Dependencies

### 3.1 Overview Diagram

```mermaid
flowchart LR
    views[UI Layer
(SwiftUI Views)]
    app[Application Layer
(AppState, UI models,
app-layer service protocols)]
    integration[Integration Layer
(CoreFactory, IAPManager,
Adapter Wrappers)]
    services[Core Services
(PlaybackService)]
    ports[Ports
(DecoderPort, AudioOutputPort,
TagReaderPort, etc.)]
    adapters[Platform Adapters
(AV* / OSLog / Clock)]

    views --> app
    app --> integration
    integration --> services
    integration --> ports
    services --> ports
    ports --> adapters
```

### 3.2 Rules

1. **UI Layer** may depend on:
   - Application Layer (AppState, feature stores such as `AlertCenter` /
     `LyricsStore` / `SettingsStore` / `PlaybackController` /
     `PlaylistCollection`, UI models).
   - Standard Apple frameworks (SwiftUI, Combine, Foundation) for rendering and binding.

   UI Layer **must not**:
   - Import HarmoniaCore-Swift directly.
   - Import or reference platform adapters.
   - Call `PlaybackService` or ports directly.
   - Access any audio-related code.

2. **Application Layer** may depend on:
   - HarmoniaPlayer UI models.
   - Integration Layer abstractions (`CoreFactory` interface, `IAPManager` interface).
   - **PlaybackService interface only** (not concrete implementations).
   - **TagReaderService interface** for metadata reading.
   - **EQService interface** for equaliser control (Slice 9-K).
   - **LyricsService interface** for USLT + sidecar `.lrc` resolution (Slice 9-J).
   - **LyricsPreferenceStore interface** for per-track lyrics preference persistence (Slice 9-J).

   Application Layer **must not**:
   - Instantiate platform adapters directly.
   - Call AVFoundation APIs directly.
   - Import OSLog, StoreKit, or other Apple-specific frameworks, except through
     small, well-defined interfaces.
   - Directly use HarmoniaCore Ports (DecoderPort, AudioOutputPort, TagReaderPort, etc.).

3. **Integration Layer** may depend on:
   - Core service interfaces and their concrete implementations.
   - **All HarmoniaCore-Swift ports and platform adapters**.
   - System-bridge frameworks required to wire to system surfaces
     (e.g. StoreKit for IAP, MediaPlayer for system Now Playing).

   Integration Layer **must not**:
   - Contain UI rendering logic (no SwiftUI views).
   - Manipulate SwiftUI layout or view state directly.
   - Expose HarmoniaCore Ports or Adapters to Application Layer.

4. **Core Services (HarmoniaCore-Swift)** may depend on:
   - Ports (protocols) that abstract decoding, audio output, logging, and clocks.
   - Pure Swift utility types.

   Core Services **must not**:
   - Depend on SwiftUI, AppKit, or any UI framework.
   - Depend on IAP or licensing logic.
   - Know about Free vs Pro product variants.

5. **Platform Adapters (HarmoniaCore-Swift)** may depend on:
   - AVFoundation, AudioToolbox, OSLog, and other Apple-specific frameworks.
   - HarmoniaCore-Swift port protocols.

   Platform Adapters **must not**:
   - Import SwiftUI.
   - Know anything about `AppState` or application state.
   - Embed business decisions about Free vs Pro.

---

## 4. Special Cases and Clarifications

### 4.1 TagReaderService Usage

**PlaylistCollection uses TagReaderService (not TagReaderPort directly) for metadata reading.**

**Rationale:** Metadata reading is needed during file import to populate Track models.
TagReaderService is an application-level abstraction that wraps HarmoniaCore's TagReaderPort.

**Usage Pattern:**
```swift
// In PlaylistCollection
@MainActor @Observable
final class PlaylistCollection: PlaylistContext {
    let tagReaderService: TagReaderService

    func load(urls: [URL]) async {
        for url in urls {
            do {
                let track = try await tagReaderService.readMetadata(for: url)
                playlists[activePlaylistIndex].tracks.append(track)
            } catch {
                let track = Track(url: url)
                playlists[activePlaylistIndex].tracks.append(track)
                alertCenter.lastError = .failedToOpenFile
            }
        }
        saveState()
    }
}
```

**Not allowed:**
```swift
// ❌ Application Layer stores must NOT use Ports directly
let tagReader: TagReaderPort = factory.makeTagReader()  // FORBIDDEN
```

### 4.2 Error Mapping

**Pattern:** `HarmoniaPlaybackServiceAdapter` (Integration Layer) maps `CoreError` → `PlaybackError`
at the boundary. AppState never sees `CoreError` directly.

```swift
// In HarmoniaPlaybackServiceAdapter (Integration Layer)
static func mapCoreError(_ error: CoreError) -> PlaybackError {
    switch error {
    case .notFound:         return .failedToOpenFile
    case .unsupported:      return .unsupportedFormat
    case .decodeError:      return .failedToDecode
    case .ioError:          return .failedToOpenFile
    case .invalidState:     return .invalidState
    case .invalidArgument:  return .invalidArgument
    }
}

// In PlaybackController (Application Layer) — simplified fallback only
func mapToPlaybackError(_ error: Error) -> PlaybackError {
    if let playbackError = error as? PlaybackError { return playbackError }
    return .invalidState
}
```

**See:** [HarmoniaCore Error Models](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/05_models.md)

### 4.3 EQ Coordinator Placement and Signal Chain Wiring

Slice 9-K introduced three boundary nuances that warrant explicit clarification.

**(a) Why `EQCoordinator` lives in `Shared/Models/`, not `Shared/Services/`.**
`EQCoordinator` is a `@MainActor` `ObservableObject` that owns five `@Published`
properties (`isEnabled`, `bandGains`, `preamp`, `currentPresetName`,
`customPresets`). It is *state-bearing*, not a stateless utility — the same
reason `AppState` lives in `Shared/Models/`. By contrast, `EQPersistenceStore`
and `EQSchemaMigrator` are stateless and live in `Shared/Services/`. The
"Models vs Services" split inside the Application Layer is therefore:
observable state owners → Models, pure utilities and protocol implementations
→ Services. AppState holds a single `let eqCoordinator: EQCoordinator`
reference; views read EQ state via `appState.eqCoordinator.…` and AppState
itself has no EQ-specific `@Published` properties.

**(b) Why `HarmoniaEQAdapter` does not consume one of the three import slots.**
The Integration Layer rule "`import HarmoniaCore` is restricted to three
production files" still holds: `HarmoniaCoreProvider`,
`HarmoniaPlaybackServiceAdapter`, `HarmoniaTagReaderAdapter`.
`HarmoniaEQAdapter` lives in `Shared/Services/` for organisational reasons
(grouped with the other adapter wrappers) but is bound to the HarmoniaCore EQ
control surface via three closure hooks supplied by
`HarmoniaCoreProvider.makeEQService()`. Closures keep all `HarmoniaCore.*`
type references confined to the provider, so `HarmoniaEQAdapter` itself does
not `import HarmoniaCore`. This is what makes `EQServiceTests` able to verify
forward semantics without crossing the module boundary.

**(c) Same-instance constraint at `HarmoniaCoreProvider`.**
The `EQPort` instance constructed in `buildCore()` MUST be passed to BOTH the
`AudioOutputPort` adapter AND `DefaultPlaybackService`:

- `AudioOutputPort` splices the EQ node into the live audio chain during
  `configure(...)`.
- `DefaultPlaybackService` forwards the control surface
  (`setEQEnabled` / `setEQPreamp` / `setEQBandGains`) to the same node.

If two distinct `EQPort` instances were created (one for audio splice, one
for control), slider movements would mutate a node that is not in the audio
chain and have no audible effect. `HarmoniaCoreProvider` further caches the
constructed `HarmoniaCore.PlaybackService` in `sharedCore` so
`makeEQService()` reuses the same service instance created by
`makePlaybackService(isProUser:)`. AppState init calls `makePlaybackService`
first, so both factories operate on the same audio chain. See §6.3 for the
full constructor pattern.

### 4.4 Lyrics State and Tag Mapping

Slice 9-J introduced three boundary nuances that warrant explicit clarification.
This section is structured to parallel §4.3 so the EQ vs lyrics design
choices can be read side by side.

**(a) Where lyrics state lives: the `LyricsStore` feature store.**
Slice 9-J originally kept the two lyrics properties inline on `AppState`
(the surface was too small to justify a coordinator). Slice 14-A moved
them into `LyricsStore` — a `@MainActor @Observable` feature store under
the AppState decomposition program — which owns `showLyrics`,
`lyricsResolution`, and the `lyricsService` / `lyricsPreferenceStore`
dependencies, plus the mutator methods (`toggleLyrics`,
`recheckLyrics(for:)`, `setLyricsSource(_:for:)`,
`setLyricsLanguage(_:for:)`, `setLyricsEncoding(_:for:)`,
`updateResolution(for:)`, and the Slice 15 drag-and-drop attach trio
`attachLyricsFile(_:for:)` / `confirmPendingAttach()` /
`cancelPendingAttach()`). The store never reads current-track state:
every track-dependent method takes the track explicitly, supplied by the
caller (the `PlaybackController.onCurrentTrackChanged` closure wired by
AppState, or a view passing `playbackController.currentTrack`). Unlike
`AlertCenter` (§4.8(b)), AppState keeps **no** facade forwarders for the
lyrics surface — after the Slice 14-A view and test migration it has no
internal readers — so AppState only constructs the store and wires
`playbackController.onCurrentTrackChanged` to
`lyricsStore.updateResolution(for:)`. Views reading lyrics state
(`ContentView`'s lyrics-column condition, `PlayerView`'s lyrics button,
`LyricsPanel`) observe the store via `@Environment(LyricsStore.self)`,
injected on the main window scene (§4.8(c) injection rules apply
unchanged).

**(b) Why `LyricsService` does not wrap a HarmoniaCore port.**
`TagReaderService` wraps `HarmoniaCore.TagReaderPort` because reading audio
metadata is fundamentally a HarmoniaCore concern. `LyricsService` is
different on both inputs:

- USLT lyrics arrive on `Track.lyrics` already mapped from
  `TagBundle.lyrics` by `HarmoniaTagReaderAdapter` — by the time
  `LyricsService` sees them, they are pure Application Layer values.
- Sidecar `.lrc` files are file-system artefacts beside the audio file.
  Reading them is `Foundation`-only (`FileManager` + `Data` + encoding
  detection). HarmoniaCore offers no value here because there is no
  cross-platform decoding logic to share.

Consequently `LyricsService` lives entirely in the Application Layer and
`DefaultLyricsService` does not `import HarmoniaCore`. This also keeps the
"three import slots" rule from §4.3(b) intact — adding lyrics did not
require a new Integration Layer file.

**(c) `LyricsLanguageVariant` mapping at the boundary.**
`HarmoniaCore.LyricsLanguageVariant` and HP `LyricsLanguageVariant` are
intentionally parallel types with the same shape (`languageCode: String?` +
`text: String`). The mapping happens inside `HarmoniaTagReaderAdapter` —
already one of the three Integration Layer files allowed to
`import HarmoniaCore` — extending the existing `TagBundle → Track`
translation. AppState and views never see the HarmoniaCore type. This is
the same pattern as §4.1 TagReaderService usage; lyrics simply add a new
field to the mapping without changing the boundary topology.

### 4.5 NowPlaying Coordinator Placement and System Surface Wiring

Slice 9-L introduced two boundary nuances that warrant explicit clarification.

**(a) Why `NowPlayingCoordinator` lives in `Shared/Models/`, not
`Shared/Services/`.** Same reason as `EQCoordinator` (§4.3(a)) and `AppState`:
a `@MainActor` lifecycle participant owning Combine subscriptions and
holding the playback controller's transport closures is not a
stateless utility. Unlike `EQCoordinator`, `NowPlayingCoordinator` does
not declare any `@Published` properties — its responsibility is wiring
glue, not state ownership — but the same "lifecycle participant"
classification applies because publishers and closures are bound at
construction and live the AppState lifetime. The publishers are
`PlaybackController.currentTrackPublisher` / `playbackStatePublisher`
(§4.10(c)).

**(b) Why `MPNowPlayingAdapter` lives in `Shared/Services/` despite
being the only `import MediaPlayer` site.** Integration Layer placement
is by responsibility, not by HarmoniaCore involvement. `MPNowPlayingAdapter`
bridges the application-layer `NowPlayingService` protocol to a system
macOS surface (`MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`) — the
same shape of bridging that `HarmoniaPlaybackServiceAdapter` does for
HarmoniaCore. The Integration Layer therefore now hosts two flavours of
adapter: those that bridge to HarmoniaCore (3 files, the original `import
HarmoniaCore` slots) and those that bridge to system frameworks
(`MPNowPlayingAdapter` for MediaPlayer, future Linux equivalents to
MPRIS would slot in here). AppState and views never see the underlying
framework type.

**Why no `NowPlayingPort` in HarmoniaCore.** `MediaPlayer.framework` is
Apple-only. Linux has no equivalent — its system Now Playing surface is
MPRIS over D-Bus, with a fundamentally different shape. Pushing
`NowPlayingPort` into HarmoniaCore would either restrict it to Apple
platforms (defeating HarmoniaCore's cross-platform purpose) or force a
common abstraction over two unrelated APIs (defeating HarmoniaCore's
"Apple audio engine alignment" purpose). The application-layer
`NowPlayingService` protocol is the cross-platform abstraction; each
platform target supplies its own adapter conforming to it.

---

### 4.6 Sandbox and Sibling-File Access Boundary

The macOS App Sandbox blocks reads of files that are siblings of the
user-selected primary file (e.g. `Foo.lrc` next to `Foo.flac`) even when
the primary file's security-scoped bookmark is active —
`startAccessingSecurityScopedResource` does not extend access to siblings.
Apple's first-class mechanism for this topology is **Related Items**:
declare the sibling extension in `CFBundleDocumentTypes` with
`NSIsRelatedItemType=YES`, then read via `NSFileCoordinator` registered
with an `NSFilePresenter` whose `primaryPresentedItemURL` is the
user-selected primary file (Slice 9-M).

**Boundary placement.** The implementation lives entirely in the
Application Layer:

- `SiblingFilePresenter` (`Shared/Services/SiblingFilePresenter.swift`)
  is a minimal `NSFilePresenter` conformance — three properties and a
  constructor, no behavioural callbacks. Pure Foundation, no
  HarmoniaCore dependency.
- `LyricsService` calls `NSFileCoordinator.coordinate(readingItemAt:)`
  with a `SiblingFilePresenter` instance directly, on its own
  Foundation surface. It does **not** forward this call through any
  HarmoniaCore port.

**Why this does not violate the `import HarmoniaCore` restriction.**
Sandbox and Related Items are macOS platform I/O concerns, not audio
core concerns. HarmoniaCore is an Apple/Linux cross-platform audio
abstraction; pushing sandbox-specific file coordination into a Core
port would either restrict the port to Apple (defeating the cross-
platform contract) or force a degenerate abstraction over Linux's
unrelated file-access model. Foundation's `NSFileCoordinator` and
`NSFilePresenter` are platform APIs the Application Layer is allowed
to use directly, exactly the same way it uses `FileManager`,
`URLSession`, or `JSONDecoder`.

**Reuse plan.** `SiblingFilePresenter` is the single reuse point for
all future sibling-file features:

- Cover-art slice (Pro): `.jpg` / `.png` / `.bmp` siblings —
  each extension adds its own `CFBundleDocumentTypes` entry in its
  own slice; the presenter class is shared.
- Sibling **write** path: realized by the Slice 15 drag-and-drop lyrics
  attach — `DefaultLyricsService.installSidecar(from:for:)` uses the same
  presenter with `NSFileCoordinator.coordinate(writingItemAt:options:
  .forReplacing)` to copy a dropped `.lrc` to the sidecar position (the
  already-declared `CFBundleTypeRole = Editor` is what permits the
  write). The future tag-lyrics write-back slice (Pro) reuses this
  pattern for embedded lyrics.
- CUE sheet slice (Pro): `.cue` siblings — same pattern.

### 4.7 Sleep/Wake Trigger Placement (System Power Boundary)

The sleep/wake playback-recovery split assigns each half of the problem to
the only layer that can own it:

**(a) The wake trigger is application-side by necessity.** System
sleep/wake is observed via `NSWorkspace.willSleepNotification` /
`NSWorkspace.didWakeNotification` on
`NSWorkspace.shared.notificationCenter`. `NSWorkspace` is AppKit-only,
and HarmoniaCore targets macOS **and iOS**, so this observation cannot
live in HarmoniaCore. `AppDelegate` registers both observers and forwards
to `PlaybackController.handleSystemWillSleep()` / `handleSystemDidWake()`
(`appState.playbackController.…`) through a weak `AppState` reference
assigned by `HarmoniaPlayerApp` — the same injection pattern as
`openWindow`. The pre-sleep state is recorded at the
will-sleep notification rather than inferred from the polling loop,
because the ordering of the did-wake notification against a polling tick
is undefined.

**(b) Pipeline recovery is HarmoniaCore-side.** `handleSystemDidWake()`
calls the existing `play()` and nothing else. The playback service
rebuilds its audio output and re-seeks the decoder to the retained
position internally, on every `play()` — HarmoniaPlayer writes no resume
sequence of its own and passes no "did we sleep?" state across the
boundary. The observable contract is: an invalidated output leaves the
service in `.paused` with position retained; the next `play()` resumes
from that position.

**(c) The polling loop mirrors every reachable service state.**
`PlaybackController`'s polling loop reflects service-side `.paused` and `.error`
transitions (in addition to `.stopped` completion detection) so
`playbackState` — and everything subscribed to it, including the system
Now Playing surface — can never disagree with actual playback.

### 4.8 AlertCenter Store Placement and Strangler Facade

Slice 13-A extracted the first `@MainActor @Observable` feature store from
AppState under the AppState decomposition program
(`docs/slice/appstate_refactor_plan.md`). Three boundary nuances:

**(a) Why `AlertCenter` lives in `Shared/Models/`.** Same rule as
`EQCoordinator` (§4.3(a)): observable state owners → Models, stateless
utilities → Services. `AlertCenter` owns 11 alert/paywall/File Info
request properties and 4 presentation methods; it has no persistence and
no service dependencies.

**(b) The strangler facade kept the boundary topology unchanged during
migration, and is now gone.** While the playlist code still lived on
AppState, AppState re-exposed every migrated property as a same-named
computed forwarder (get + set) so un-migrated call sites kept writing
through it; `@Observable` tracked the store property access through the
forwarding getter, so views observing either surface re-rendered
correctly (`ObservableObject` and `@Observable` coexist in one view).
With the playlist code in `PlaylistCollection`, which writes
`alertCenter.…` directly, AppState keeps no alert forwarder, and the
former facade method `showFileInfo(trackID:)` lives on the collection.
Playback state never enters AlertCenter: dismissing
an error alert calls `alertCenter.clearLastError()`, whose
`onErrorCleared` closure — wired by AppState — calls
`PlaybackController.recoverFromError()` for the `.error → .stopped`
transition (§4.10(c)). Tier
logic never enters AlertCenter either: since Slice 16-A the paywall tier check
lives in `SettingsStore` and reaches `presentPaywall()` through a
root-wired closure (§4.9(c)).

**(c) How views reach the store.** Views whose body reads alert state
declare `@Environment(AlertCenter.self)` (with `@Bindable` for
sheet/alert bindings); `HarmoniaPlayerApp` injects the store on the main
window scene via `.environment(appState.alertCenter)`. Scenes whose
subtrees do not read alert state take no injection — a missing injection
crashes at first read by design (wiring bugs must surface in
development, not silently no-op). `HarmoniaPlayerCommands` is not a
scene subtree receiving environment; it reaches the store through the
focused `appState.alertCenter` path.

### 4.9 SettingsStore Placement, Persistence Ownership, and Root-Wired Closures

Slice 16-A extracted the third `@MainActor @Observable` feature store from
AppState. Four boundary nuances:

**(a) Why `SettingsStore` lives in `Shared/Models/` and owns
`IAPManager`.** Same Models-vs-Services rule as §4.3(a). The store owns
`allowDuplicateTracks`, `selectedLanguage`, `replayGainMode`,
`viewPreferences`, the tier state (`isProUnlocked`, `featureFlags`), the
launch-fixed `languageBundle`, and the `IAPManager` interface — so the
Free/Pro source of truth is one Application Layer store, and AppState
builds `CoreFactory` from `settingsStore.featureFlags`.

**(b) The store owns its persistence keys.** `hp.allowDuplicateTracks`,
`hp.selectedLanguage`, and `hp.replayGainMode` are restored in the
store's `init` and written by each property's `didSet` at change time,
through the `UserDefaults` instance AppState injects. AppState's
`saveState()` / `restoreState()` no longer touch them, and the former
AppState `$replayGainMode` / `$selectedLanguage` Combine sinks are gone
(`@Observable` properties have no `$` publishers). This is the first
application of the per-store persistence split
(`docs/slice/appstate_refactor_plan.md` §6.1).

**(c) No store-to-store dependency; the composition root wires
closures.** SettingsStore depends only on `IAPManager` and
`UserDefaults`. Its two outward effects leave through closures that
AppState assigns in `init`: `onReplayGainModeChanged` →
`playbackController.applyReplayGainVolume(requiresActivePlayback: true)`,
and `onPaywallRequested` → `alertCenter.presentPaywall()`. The paywall tier
policy therefore lives with the tier data (`showPaywallIfNeeded()` on the
store) while presentation stays in AlertCenter — the same
closure-injection precedent as `NowPlayingCoordinator` (§4.5).

**(d) Facade and injection.** AppState keeps `languageBundle` (get-only,
for the `L()` helper of the views still on `@EnvironmentObject` and for
the Commands) and `showPaywallIfNeeded()`; `PlaybackController` reads
`replayGainMode` and `PlaylistCollection` reads `allowDuplicateTracks`
from the store directly. `SettingsView`, `PaywallView`, `PlaylistView`,
and `MiniPlayerView` declare `@Environment(SettingsStore.self)` (with
`@Bindable` for the toggle and pickers); `HarmoniaPlayerApp` injects the
store on the main window scene (PaywallView is a sheet there), the Mini
Player scene, and the Settings window scene, whose subtree no longer reads
AppState. The §4.8(c) injection rules apply unchanged.

### 4.10 PlaybackController Placement, PlaylistContext, and Root-Wired Closures

The fourth `@MainActor @Observable` feature store extracted from AppState
owns the whole playback surface. Four boundary nuances:

**(a) Why `PlaybackController` owns `PlaybackService`.** Same
Models-vs-Services rule as §4.3(a). The store owns the transport state
(`currentTrack`, `playbackState`, `currentTime`, `duration`,
`playingPlaylistID`), the repeat / shuffle modes and shuffle queue, the
volume, the polling loop, ReplayGain application, the fallback error
mapping, and the sleep/wake handlers — and therefore the `PlaybackService`
interface they all drive. AppState builds the service through
`CoreFactory` and hands it to the store.

**(b) `PlaylistContext` is the one edge to playlist state.** The
controller resolves tracks across playlists, switches the active playlist
when a track in another playlist is played, marks a track inaccessible,
and reads the table selection. It reaches that state through
`PlaylistContext` (`playlists` get/set, `activePlaylistIndex` get/set,
`selectedTrackIDs` get) rather than through a `PlaylistCollection` or
`AppState` reference. `PlaylistCollection` conforms with no body, and
AppState passes it to the controller's `init`, which holds it as a
`let`. The protocol keeps the controller's tests independent of the
playlist store (`FakePlaylistContext`).

**(c) No store-to-store dependency beyond the declared ones; the
composition root wires closures.** The controller depends on
`PlaybackService`, `AlertCenter` (it writes the playback-error surface),
`SettingsStore` (it reads `replayGainMode`), `PlaylistContext`, and
`UserDefaults`. Everything else leaves or arrives through closures that
AppState assigns in `init`, each capturing the target store rather than
AppState: `onCurrentTrackChanged` → `lyricsStore.updateResolution(for:)`;
`onSeekCompleted` → `nowPlayingCoordinator.notifySeekCompleted(at:)`;
`settingsStore.onReplayGainModeChanged` →
`applyReplayGainVolume(requiresActivePlayback: true)`; and
`alertCenter.onErrorCleared` → `recoverFromError()`. The Now Playing
bridge is two store-owned `AnyPublisher`s
(`currentTrackPublisher` / `playbackStatePublisher`) handed to the
unchanged `NowPlayingCoordinator.init`, whose seven action closures
capture the controller.

**(d) Persistence, facade, and injection.** The store restores
`hp.volume`, `hp.repeatMode`, and `hp.isShuffled` in its `init`; repeat
and shuffle are written by `didSet` at change time, the volume by
`saveVolume()` from AppState's terminate-time `saveState()`. AppState
keeps no forwarder for the playback surface. `PlayerView`,
`MiniPlayerView`, `ContentView`, `LyricsPanel`, and `PlaylistView` declare
`@Environment(PlaybackController.self)`; `HarmoniaPlayerApp` injects the
store on the main window and Mini Player scenes (§4.8(c) injection rules
apply unchanged), and injects `appState.eqCoordinator` as an environment
object on the main window scene for `PlayerView`'s EQ button.
`HarmoniaPlayerCommands`, `AppDelegate`, and
`AppState.switchMiniPlayerPlaylist(to:)` use the
`appState.playbackController.…` path.

### 4.11 PlaylistCollection Placement, Playback Reactions, and Root-Wired Closures

The fifth and last `@MainActor @Observable` feature store extracted from
AppState owns the playlist surface. Four boundary nuances:

**(a) Why `PlaylistCollection` owns the playlist services and the undo
manager.** Same Models-vs-Services rule as §4.3(a). The store owns the
playlists, the active index, the table selection, the blocking-operation
flag, the format statics, and the `UndoManager`, and therefore the
`TagReaderService` (metadata on import), `FileDropService` (drop
validation), and `PlaylistStore` (durable playlists) interfaces that the
playlist code drives. AppState builds the tag reader through
`CoreFactory` and hands it, the drop service, and the injected-or-default
store and undo manager to the collection; AppState keeps none of them.

**(b) No edge from the collection to playback; the reactions live on the
controller.** Plan §2 declares `PlaylistCollection ← tagReaderService,
fileDropService, playlistStore, undoManager, AlertCenter, SettingsStore`
and no edge to `PlaybackController`, while the controller reaches
playlist state through `PlaylistContext` (§4.10(b)). A mutual reference
would be a cycle, so the playlist mutations that affect playback are
reported as events — six root-wired closures (`onTracksAppended`,
`onTrackRemoved`, `onTracksRemoved`, `onPlaylistCleared`,
`onPlaylistDeleted`, `onTrackQueuedNext`) — and the reactions
(shuffle-queue upkeep, stop-and-advance when the playing track is
removed, stop when the playing playlist is deleted, clearing the current
track) are `PlaybackController.handle…` methods in
`PlaybackController+PlaylistReactions.swift`, which read playlist content
through the context. The one playlist operation that needs playback input
— `playNext`, whose insertion point depends on the playing track — takes
the current track's id from its caller (`playNext(_:afterCurrent:)`),
so the collection never reads playback state.

**(c) Persistence ownership.** The collection restores the playlists
(from the `PlaylistStore`, migrating the legacy `hp.playlists` blob once)
and `hp.activePlaylistIndex` in its `init`, and writes both in
`saveState()` on every playlist mutation; AppState's terminate-time
`saveState()` is a save-all that calls `playbackController.saveVolume()`
and `playlistCollection.saveState()`. The volume is therefore written
only at terminate (plan §6.1; the change-time write is BL-17A-01's
item).

**(d) Facade and injection.** AppState keeps no forwarder for the playlist
surface. `PlaylistView` declares `@Environment(PlaylistCollection.self)`
(with `@Bindable` for the Table selection binding) alongside
`@Environment(PlaybackController.self)`, `@Environment(SettingsStore.self)`,
and `@Environment(AlertCenter.self)`, and no longer reads AppState;
`MiniPlayerView`, `PlayerView`, and `FileInfoView` declare
`@Environment(PlaylistCollection.self)` for their playlist reads and keep
`@EnvironmentObject appState` for `languageBundle` (and, in
`MiniPlayerView`, `.focusedSceneObject(appState)` and
`switchMiniPlayerPlaylist(to:)`). `HarmoniaPlayerApp` injects the
collection on the main window, Mini Player, and File Info scenes (§4.8(c)
injection rules apply unchanged); `HarmoniaPlayerCommands` uses the
`appState.playlistCollection.…` path. `AppState` keeps two stragglers —
the save-all and `switchMiniPlayerPlaylist(to:)`, the one orchestration
that spans both stores — besides construction and wiring.

---

## 5. Forbidden Dependencies (Examples)

These are examples of **explicitly forbidden** dependencies to keep the
architecture clean.

1. **Views importing HarmoniaCore-Swift**
   - ❌ `PlayerView` must not call `PlaybackService.play()` directly.
   - ✅ It should call `playbackController.play()` via `@Environment(PlaybackController.self)`.

2. **AppState creating platform adapters**
   - ❌ `AppState` must not create `AVAudioEngineOutputAdapter`.
   - ✅ `CoreFactory` builds the service graph and injects `PlaybackService`.

3. **Views importing StoreKit or IAPManager**
   - ❌ SwiftUI views must not call StoreKit APIs directly.
   - ✅ They may observe exposed state such as `isProUnlocked` on `SettingsStore` (or its `AppState` forwarder), and call `SettingsStore.purchasePro()` / `refreshEntitlements()`.

4. **Core services knowing about Free vs Pro**
   - ❌ `PlaybackService` must not perform product checks.
   - ✅ `AppState` decides which `PlaybackService` configuration to use based on
     `settingsStore.featureFlags`, derived from `IAPManager.isProUnlocked`.

5. **Adapters accessing SwiftUI state**
   - ❌ `OSLogAdapter` must not depend on any view or `AppState`.
   - ✅ It only logs messages passed by services.

6. **Application Layer stores directly using audio Ports**
   - ❌ `AppState` and the feature stores must not use `DecoderPort`, `AudioOutputPort`, `MonotonicTimePort`, `LoggerPort`, or `TagReaderPort`.
   - ✅ `PlaylistCollection` uses `TagReaderService` (application-level abstraction) for metadata reading.
     `HarmoniaTagReaderAdapter` (Integration Layer) wraps `TagReaderPort`.

7. **Views containing drag-and-drop business logic**
   - ❌ `PlaylistView` must not validate URLs or call `load(urls:)` directly from a drop closure.
   - ✅ It should call `playlistCollection.handleFileDrop(urls:)` which delegates to `FileDropService`.

8. **AudioFileItem using FileRepresentation for import**
   - ❌ `FileRepresentation(importedContentType:)` gives a temporary file copy that is
     deleted after the callback, causing playback failures.
   - ✅ Use `ProxyRepresentation(exporting:importing:)` to receive the original file URL.

9. **Application Layer importing MediaPlayer**
   - ❌ `NowPlayingCoordinator` must not call `MPNowPlayingInfoCenter`
     directly.
   - ✅ It calls methods on `NowPlayingService`, whose production
     implementation `MPNowPlayingAdapter` (Integration Layer) is the
     only file that imports `MediaPlayer`.

---

## 6. Boundary Examples

### 6.1 UI -> Stores

```swift
// One of PlayerView's row views (PlayerView.swift)
private struct TransportControlsView: View {
    @Environment(PlaybackController.self) private var playbackController

    var body: some View {
        Button {
            Task { await playbackController.play() }
        } label: {
            Image(systemName: "play.fill")
        }
    }
}
```

- `PlayerView` and its row views have **no knowledge** of `PlaybackService` or `DecoderPort`.
- They only talk to the stores: `PlaybackController`, `PlaylistCollection` (the empty-playlist checks), `LyricsStore` (the lyrics button and the `.lrc` drop), `EQCoordinator` (the EQ button), and `AppState` (the language bundle).

### 6.2 AppState -> CoreFactory -> Services -> Stores

```swift
@MainActor
final class AppState: ObservableObject {
    let settingsStore: SettingsStore
    let playlistCollection: PlaylistCollection
    let playbackController: PlaybackController

    init(iapManager: IAPManager, provider: CoreServiceProviding, ...) {
        self.alertCenter = AlertCenter()
        self.settingsStore = SettingsStore(iapManager: iapManager, userDefaults: userDefaults)
        let coreFactory = CoreFactory(featureFlags: settingsStore.featureFlags, provider: provider)
        let playlistCollection = PlaylistCollection(
            tagReaderService: coreFactory.makeTagReaderService(),
            fileDropService: FileDropService(),
            playlistStore: playlistStore ?? FilePlaylistStore(),
            undoManager: undoManager ?? UndoManager(),
            alertCenter: alertCenter,
            settingsStore: settingsStore,
            userDefaults: userDefaults
        )
        self.playlistCollection = playlistCollection
        self.playbackController = PlaybackController(
            playbackService: coreFactory.makePlaybackService(),
            alertCenter: alertCenter,
            settingsStore: settingsStore,
            playlistContext: playlistCollection,
            userDefaults: userDefaults
        )
    }
}

@MainActor @Observable
final class PlaybackController {
    let playbackService: PlaybackService

    func pause() async {
        await playbackService.pause()
        playbackState = .paused
    }
}
```

**Note:** the application state is split across these files:
- `AppState.swift` — composition root: stores, coordinators, closure wiring, terminate-time save-all, Mini Player playlist switch
- `PlaylistCollection.swift` — playlists, tabs, undo/redo, File Info request, persistence, metadata refresh
- `PlaylistCollection+M3U8.swift` — M3U8 import/export
- `PlaybackController.swift` — transport state and controls, track selection, polling, ReplayGain, error mapping, sleep/wake, persistence
- `PlaybackController+Navigation.swift` — next/previous, trackDidFinishPlaying, shuffle queue
- `PlaybackController+PlaylistReactions.swift` — reactions to playlist mutations
- `PlaylistContext.swift` — the protocol through which the controller reaches playlist state

- `AppState` and the stores do not know **how** services are built, only that they conform to their interfaces.
- `PlaylistCollection` uses `TagReaderService`, not `TagReaderPort` directly.

### 6.3 CoreFactory -> HarmoniaCoreProvider -> HarmoniaCore-Swift

`CoreFactory` delegates to a `CoreServiceProviding` implementation. It does not
construct adapters directly:

```swift
struct CoreFactory {
    let featureFlags: CoreFeatureFlags
    private let provider: CoreServiceProviding

    func makePlaybackService() -> PlaybackService {
        let isProUser = featureFlags.supportsFLAC
        return provider.makePlaybackService(isProUser: isProUser)
    }

    func makeTagReaderService() -> TagReaderService {
        return provider.makeTagReaderService()
    }

    func makeLyricsService() -> LyricsService {
        return provider.makeLyricsService()
    }

    func makeNowPlayingService() -> NowPlayingService {
        return provider.makeNowPlayingService()
    }
}
```

`HarmoniaCoreProvider` (Integration Layer) is the only class that constructs
real HarmoniaCore adapters. It also caches the constructed
`HarmoniaCore.PlaybackService` so `makePlaybackService(isProUser:)` and
`makeEQService()` operate on the same audio chain (the EQ node injected at
construction time must be the node that EQ control surface mutates):

```swift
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
        // See §4.4(b) for the rationale.
        DefaultLyricsService()
    }

    func makeEQService() -> EQService {
        // Closure binding: HarmoniaEQAdapter does not import HarmoniaCore.
        let core = sharedCore ?? buildCore()
        self.sharedCore = core
        return HarmoniaEQAdapter(
            setEnabled:   { core.setEQEnabled($0)   },
            setPreamp:    { core.setEQPreamp($0)    },
            setBandGains: { core.setEQBandGains($0) }
        )
    }

    func makeNowPlayingService() -> NowPlayingService {
        // System surface adapter; does not bind to HarmoniaCore.
        return MPNowPlayingAdapter()
    }

    private func buildCore() -> HarmoniaCore.PlaybackService {
        let logger  = OSLogAdapter(subsystem: "HarmoniaPlayer", category: "Playback")
        let time    = MonotonicTimeAdapter()
        let decoder = AVAssetReaderDecoderAdapter(logger: logger)
        let eq      = AVAudioUnitEQAdapter()
        // The same `eq` instance is handed to both the audio output adapter
        // (which splices its node into the real signal chain during
        // configure) AND DefaultPlaybackService (which forwards the EQ
        // control surface). Sharing one instance is what makes
        // setEQEnabled / setEQPreamp / setEQBandGains audible — see §4.3(c).
        let audio   = AVAudioEngineOutputAdapter(logger: logger, eq: eq)
        return DefaultPlaybackService(
            decoder: decoder, audio: audio, time: time, logger: logger, eq: eq
        )
    }
}
```

- All platform-specific details are contained here.
- The rest of the app only sees `PlaybackService`, `TagReaderService`,
  `EQService`, and `NowPlayingService` interfaces.
- The `eq` instance must be constructed **before** `audio` so the audio
  adapter can adopt it during initialisation. Reversing the order would
  compile but leave the audio chain without an EQ node.

---

## 7. Testing Strategy and Boundaries

The module boundaries strongly influence how tests should be written.

1. **UI Layer**
   - Tested with SwiftUI snapshot tests or view inspection.
   - Use mocked `AppState`.

2. **Application Layer**
   - Tested with unit tests using mocked `PlaybackService`, `TagReaderService`, and `IAPManager`.
   - Ensure business rules (e.g. format gating, playlist operations) are covered.

3. **Integration Layer**
   - Tested with integration tests that build real `CoreFactory` graphs but may
     still mock OS-level concerns when possible.

4. **Core Services and Adapters**
   - Primarily tested in the HarmoniaCore-Swift repository.
   - HarmoniaPlayer should rely on those tests and treat the package as a
     tested dependency.
   - **See:** [HarmoniaCore Testing Strategy](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/01_architecture.md#testing-strategy)

---

## 8. Enforcement Checklist

When reviewing code, check these rules:

**UI Layer:**
- [ ] No imports of `HarmoniaCore`
- [ ] No direct calls to `PlaybackService`
- [ ] No access to Ports or Adapters
- [ ] Only depends on `AppState`, the feature stores (`AlertCenter`, `LyricsStore`, `SettingsStore`, `PlaybackController`, `PlaylistCollection`), and UI models

**Application Layer:**
- [ ] Uses `PlaybackService` interface only
- [ ] Uses `TagReaderService` for metadata reading (not `TagReaderPort`)
- [ ] Uses `EQService` for equaliser control (not direct EQ adapter / not `EQPort`)
- [ ] Uses `LyricsService` for lyrics resolution
- [ ] Uses `LyricsPreferenceStore` for per-track lyrics preference persistence (not direct UserDefaults access for `hp.lyrics.prefs.*`)
- [ ] No direct use of any HarmoniaCore Ports
- [ ] No AVFoundation, StoreKit, or OSLog imports
- [ ] Errors are mapped to `PlaybackError` (typed, no String payloads)
- [ ] Drag-and-drop URL validation goes through `FileDropService`
- [ ] `AudioFileItem.transferRepresentation` uses `ProxyRepresentation`, not `FileRepresentation` for import

**Integration Layer:**
- [ ] No SwiftUI imports
- [ ] No UI state manipulation
- [ ] Properly wires Ports to Adapters
- [ ] Contains all platform-specific code
- [ ] `CoreError` → `PlaybackError` mapping in `HarmoniaPlaybackServiceAdapter`
- [ ] `TagBundle` → `Track` mapping in `HarmoniaTagReaderAdapter` (no AVFoundation)

**HarmoniaCore-Swift Usage:**
- [ ] Services are obtained through `CoreFactory`
- [ ] No direct adapter instantiation outside Integration Layer
- [ ] Free vs Pro decisions made in the app (`SettingsStore` tier state + AppState wiring), not in Core

---

## 9. Migration Path (If Violations Exist)

If existing code violates these boundaries:

1. **Identify the violation** - Which layer depends on what it shouldn't?
2. **Create the proper interface** - Add to AppState or CoreFactory
3. **Inject the dependency** - Pass it through constructor
4. **Remove the direct dependency** - Replace with injected interface
5. **Add tests** - Ensure the refactored code works

Example:
```swift
// ❌ Before: View directly uses PlaybackService
struct PlayerView: View {
    let playbackService: PlaybackService
}

// ✅ After: View uses the store
struct PlayerView: View {
    @Environment(PlaybackController.self) private var playbackController
}
```

---

## 10. Summary

- **Views** depend on AppState and the feature stores (`AlertCenter`,
  `LyricsStore`, `SettingsStore`, `PlaybackController`, `PlaylistCollection`) only.
- **AppState** depends on CoreFactory, hands the `IAPManager` to `SettingsStore`, the `TagReaderService` / `FileDropService` / `PlaylistStore` / `UndoManager` to `PlaylistCollection`, and the `PlaybackService` and the collection (as `PlaylistContext`) to `PlaybackController`, and wires the stores' closures.
- **PlaylistCollection** depends on the `TagReaderService` and
  `PlaylistStore` interfaces, `FileDropService`, `UndoManager`,
  `AlertCenter`, `SettingsStore`, and `UserDefaults`; it holds no playback
  reference — its effects on playback go through closures wired by
  AppState. See §4.11.
- **PlaybackController** depends on the `PlaybackService` interface,
  `AlertCenter`, `SettingsStore`, `PlaylistContext`, and `UserDefaults`;
  its other effects go through closures and publishers wired by AppState.
  See §4.10.
- **LyricsStore** depends on the `LyricsService` and `LyricsPreferenceStore`
  interfaces it owns.
- **SettingsStore** depends on the `IAPManager` interface and `UserDefaults`;
  it references no other store — its outward effects go through closures
  wired by AppState. See §4.9.
- **CoreFactory** depends on HarmoniaCore-Swift services, ports, and platform adapters.
- **Platform adapters** depend on Apple frameworks and HarmoniaCore-Swift port
  protocols.
- **Free vs Pro decisions** live in the app (`SettingsStore` + IAPManager, wired by AppState), not in the core engine.
- **TagReaderService** is an application-level abstraction that wraps HarmoniaCore's TagReaderPort.
- **EQService** is bound to the shared `HarmoniaCore.PlaybackService` EQ control
  surface via closure binding inside `HarmoniaCoreProvider`. `HarmoniaEQAdapter`
  itself does not import HarmoniaCore — the closure-binding pattern keeps the
  Core type surface confined to the provider.
- **LyricsService** is pure Application Layer — `DefaultLyricsService` does
  not import HarmoniaCore. USLT lyrics arrive on `Track.lyrics` already
  mapped by `HarmoniaTagReaderAdapter` from `TagBundle.lyrics`; sidecar
  `.lrc` files are read directly via `Foundation` with encoding detection.
  See §4.4 for the boundary rationale.
- **NowPlayingService** is pure Application Layer — `NowPlayingCoordinator`
  routes the playback controller's publishers and transport closures to
  `NowPlayingService` push and pull surfaces. The production implementation
  `MPNowPlayingAdapter` is the only file in HarmoniaPlayer that imports
  `MediaPlayer`. See §4.5 for the boundary rationale.

Any pull request that crosses these boundaries (e.g. a view that imports
HarmoniaCore-Swift, or an adapter that accesses SwiftUI, or AppState using audio Ports)
should be rejected or refactored to restore the module separation.

---

## 11. Cross-References

**HarmoniaCore Architecture:**
- [Ports & Adapters Pattern](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/01_architecture.md)
- [Ports Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/03_ports.md)
- [Services Specification](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/04_services.md)

**HarmoniaPlayer Documentation:**
- [Architecture](architecture.md) - System-level architecture
- [API Reference](api_reference.md) - Interface definitions
- [Implementation Guide (Swift)](implementation_guide_swift.md) - Swift-specific patterns
- [Development Guide](development_guide.md) - Setup and guidelines