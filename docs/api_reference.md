# HarmoniaPlayer API Reference

> Complete interface reference for HarmoniaPlayer.
> Generated from source code as of 2026-09-29.
>
> For architecture overview, see [Architecture](architecture.md).
> For dependency rules, see [Module Boundaries](module_boundary.md).

---

## 1. Data Models

### 1.1 Track

Audio track model representing a single audio file in the playlist.

```swift
struct Track: Identifiable, Equatable, Sendable, Codable {

    // Core
    let id: UUID
    let url: URL
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var artworkData: Data?

    // Extended tags (Group A)
    var albumArtist: String
    var composer: String
    var genre: String
    var year: Int?
    var trackNumber: Int?
    var trackTotal: Int?
    var discNumber: Int?
    var discTotal: Int?
    var bpm: Int?

    // Replay Gain (Group B)
    var replayGainTrack: Double?
    var replayGainAlbum: Double?

    // Comment (Group C)
    var comment: String

    // Technical info (Group D)
    var bitrate: Int?           // kbps
    var sampleRate: Double?     // Hz
    var channels: Int?
    var fileSize: Int?          // bytes
    var fileFormat: String      // e.g. "MP3", "AAC"
    var codec: String           // e.g. "MP3", "AAC", "ALAC" (Slice 9-C)
    var encoding: String        // "lossy" / "lossless" (Slice 9-C)

    // Lyrics (Group F — Slice 9-J)
    // USLT embedded variants populated by HarmoniaTagReaderAdapter from
    // TagBundle.lyrics. nil when no USLT frames present. Sidecar `.lrc`
    // lyrics are NOT stored here; they are resolved at display time by
    // LyricsService.
    var lyrics: [LyricsLanguageVariant]?

    // Playback statistics (Group E — reserved, no UI yet)
    var playCount: Int
    var lastPlayedAt: Date?
    var rating: Double?

    // Metadata version (matches TagBundle.currentSchemaVersion)
    var metadataVersion: Int

    // Runtime-only (not persisted via Codable)
    var isAccessible: Bool      // false if file missing or in Trash
    var originalPath: String    // path at encode time, for Trash detection

    // Sort helpers (nil maps to -1 for SwiftUI Table Comparable requirement)
    var sortYear: Int
    var sortTrackNumber: Int
    var sortDiscNumber: Int
    var sortBpm: Int
    var sortBitrate: Int
    var sortSampleRate: Double
    var sortChannels: Int
    var sortFileSize: Int

    // Display name (extension): "title - artist", the title alone, the
    // artist alone, or the file name of `originalPath` without extension
    var displayName: String

    // Initializers
    init(url: URL, title: String, artist: String = "", album: String = "",
         duration: TimeInterval = 0, artworkData: Data? = nil, ...)
    init(url: URL)  // derives title from filename
}
```

Persistence: encoded with security-scoped URL bookmark (`[.withSecurityScope]`) for file access across cold-launch under the App Sandbox (Slice 9-M). Decoding resolves the bookmark under `[.withSecurityScope]`, then urlPath, then legacy URL key.

`artworkData` and `lyrics` are **not** persisted (Slice 9-W) — they are the only large per-track payloads and would overflow persistence at scale. After launch they are restored on demand: `PlaylistCollection.refreshMetadataIfNeeded()` re-reads the file's tags for any accessible track whose `artworkData` is `nil` and refills both fields.

`isAccessible` (runtime-only, not persisted via Codable, defaults `true`) is set during decode according to:

- Bookmark resolves successfully AND `startAccessingSecurityScopedResource()` returns `true` → `isAccessible = true`. The security-scoped extension is held for the URL's lifetime; the macOS sandbox requires an active extension at every read, so calling `stopAccessingSecurityScopedResource()` after verification releases the extension and breaks all subsequent access (PlaybackService open returns FigFile err=-12203 / "File Not Found"). The extension is released as a side effect when the Track value is dropped from the playlist (NSURL ref count → 0).
- Bookmark resolution fails (e.g. legacy `.minimalBookmark` bytes from any pre-9-M development build, or the bookmark target was deleted) → fall through to `urlPath` with `isAccessible = false`.
- `bookmarkDataIsStale: &stale` is captured during resolve. The resolved URL is propagated to `Track.url`, so the next encode pass regenerates a fresh bookmark from the (potentially relocated) URL — no explicit refresh helper is needed on `Track` itself.

`PlaylistCollection.load(urls:)` wraps each input URL with `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` via `defer` inside the `for url in urls` loop body so that the security-scoped bookmark is captured against an active sandbox extension at encode time.

### 1.2 Playlist

```swift
enum PlaylistSortKey: String, Equatable, Sendable, Codable {
    case none
    case title, artist, album, duration
    case albumArtist, composer, genre, year
    case trackNumber, discNumber, bpm
    case bitrate, sampleRate, channels, fileSize, fileFormat
}

struct Playlist: Identifiable, Equatable, Sendable, Codable {
    let id: UUID
    var name: String
    var tracks: [Track]
    var sortKey: PlaylistSortKey = .none
    var sortAscending: Bool = true
    var insertionOrder: [Track.ID] = []

    var isEmpty: Bool { tracks.isEmpty }
    var count: Int    { tracks.count }
}
```

### 1.3 PlaybackState

```swift
enum PlaybackState: Equatable, Sendable {
    case idle
    case loading
    case playing
    case paused
    case stopped
    case error(PlaybackError)
}
```

### 1.4 PlaybackError

Typed error codes with no String payloads. View layer maps each case to a localised message.

```swift
enum PlaybackError: Error, Equatable, Sendable {
    case unsupportedFormat
    case failedToOpenFile
    case failedToDecode
    case outputError
    case invalidState
    case invalidArgument
}
```

### 1.5 RepeatMode

```swift
enum RepeatMode: String, Equatable, Sendable, Codable {
    case off
    case all
    case one
}
```

### 1.6 ShuffleMode

```swift
typealias ShuffleMode = Bool

extension ShuffleMode {
    static let off: ShuffleMode = false
    static let on: ShuffleMode = true
}
```

### 1.7 ReplayGainMode

```swift
enum ReplayGainMode: String, CaseIterable, Codable {
    case off
    case track
    case album
}
```

### 1.8 ViewPreferences

```swift
enum LayoutPreset: String, CaseIterable, Equatable, Sendable {
    case compact
    case standard
    case waveformFocused
}

struct ViewPreferences: Equatable, Sendable {
    var isWaveformVisible: Bool
    var isPlaylistVisible: Bool
    var layoutPreset: LayoutPreset

    static let defaultPreferences: ViewPreferences
}
```

### 1.9 AudioFileItem

Transferable type for drag-and-drop. Uses `ProxyRepresentation` (not `FileRepresentation`) to receive original file URLs.

```swift
struct AudioFileItem: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation
}
```

### 1.10 CoreFeatureFlags

Derived from `IAPManager.isProUnlocked`. Determines which formats and features are available.

```swift
struct CoreFeatureFlags: Sendable {
    let supportsMP3: Bool               // always true
    let supportsAAC: Bool               // always true
    let supportsALAC: Bool              // always true
    let supportsWAV: Bool               // always true
    let supportsAIFF: Bool              // always true
    let supportsFLAC: Bool              // Pro only
    let supportsDSD: Bool               // Pro only
    let supportsGaplessPlayback: Bool   // Pro only
    let supportsMetadataEditing: Bool   // Pro only
    let supportsBitPerfectOutput: Bool  // Pro only

    init(isPro: Bool)
    init(iapManager: IAPManager)
}
```

### 1.11 EQBand

Static configuration of one band of the 10-band graphic EQ. Slice 9-K.

```swift
struct EQBand: Codable, Equatable, Sendable {
    let frequency: Float    // Centre frequency in Hz
    let defaultGain: Float  // Default gain in dB applied on reset to flat
}
```

User-editable per-band state lives in `EQBandState`; this struct only carries the immutable band layout.

### 1.12 EQBandState

Mutable per-band state stored in presets and in `EQCoordinator.bandGains`. Slice 9-K.

```swift
struct EQBandState: Codable, nonisolated Equatable, Sendable {
    var gain: Float    // Band gain in dB; range ±12 dB (clamped by EQCoordinator)
    var q: Float       // Q factor; 9-K uses fixed 0.7071 across bands
}
```

The `q` field is included for forward compatibility with future variable-Q designs; in 9-K it is informational only.

### 1.13 EQPreset

A named EQ configuration: 10 band states + preamp. Slice 9-K.

```swift
struct EQPreset: Codable, nonisolated Equatable, Sendable, Identifiable {
    let name: String          // Display name; built-in names are reserved
    let bands: [EQBandState]  // Exactly 10 entries, ordered low → high
    let preamp: Float         // Preamp gain in dB; range ±12 dB
    let isBuiltin: Bool       // true for built-in, false for user-saved

    var id: String { name }
}
```

Built-in presets have `isBuiltin = true` and live in `EQPresets.builtin`. Custom presets are persisted via `EQPersistenceStore` with `isBuiltin = false`.

### 1.14 EQPresets

Statically-defined built-in presets. Slice 9-K.

```swift
enum EQPresets {
    static let builtin: [EQPreset]  // 8 presets in display order
}
```

Built-in set: `Flat`, `Rock`, `Pop`, `Jazz`, `Classical`, `Vocal`, `Bass Boost`, `Treble Boost`. Every preset uses preamp 0 dB and Q 0.7071. Band order (low → high): 32, 64, 125, 250, 500, 1k, 2k, 4k, 8k, 16k Hz.

### 1.15 LyricsLanguageVariant

Application Layer representation of one language variant of embedded USLT lyrics. Mirrors `HarmoniaCore.LyricsLanguageVariant` but lives in the Application Layer so `Track` and `AppState` can use it without importing HarmoniaCore. Slice 9-J.

```swift
struct LyricsLanguageVariant: Codable, Equatable, Sendable {
    let languageCode: String?  // ISO 639-2 (e.g. "eng", "chi", "jpn"); nil when undeclared
    let text: String           // Raw lyrics text; not yet stripped of LRC timestamps

    init(languageCode: String?, text: String)
}
```

Mapping from `HarmoniaCore.LyricsLanguageVariant` happens inside `HarmoniaTagReaderAdapter` (Integration Layer). LRC timestamp stripping is performed at display time by `LyricsService.stripLRCTimestamps(_:)`.

### 1.16 LyricsSource

The source from which lyrics content is resolved. Slice 9-J.

```swift
enum LyricsSource: String, Codable, Sendable {
    case embedded  // USLT frame(s) in the audio file
    case lrc       // Sidecar `.lrc` file alongside the audio file
}
```

### 1.17 LyricsPreference

Per-track user preference for lyrics source, encoding, and language. Persisted via `LyricsPreferenceStore` (UserDefaults-backed). Slice 9-J.

```swift
struct LyricsPreference: Codable, Equatable {
    var source: LyricsSource     // .embedded or .lrc
    var encoding: String         // IANA charset name; "auto" = auto-detect
    var languageCode: String?    // ISO 639-2; nil = auto (locale match)
    var customPath: String?      // reserved for custom file selection, always nil

    init(source: LyricsSource,
         encoding: String = "auto",
         languageCode: String? = nil,
         customPath: String? = nil)
}
```

Persistence key: `hp.lyrics.prefs.<absolute-file-path>` (see §8). The `customPath` field is latent in 9-J — present in the schema for forward compatibility but never written.

### 1.18 LyricsResolution

Result of a lyrics availability check and optional content resolution. Produced by `LyricsService.resolveAvailability(for:)`. Slice 9-J.

```swift
struct LyricsResolution {
    let hasAny: Bool                       // Drives the lyrics panel's content-vs-empty state
    let currentSource: LyricsSource?       // nil when hasAny == false
    let availableSources: Set<LyricsSource>
    let availableLanguages: [String?]      // ISO 639-2 codes; nil entries for undeclared frames
    let currentLanguage: String?
    let content: String?                   // Lazy: nil until LyricsPanel opens

    static let none: LyricsResolution      // hasAny: false, all empty
}
```

**Lazy-content strategy:** `resolveAvailability` fills everything except `content`, which is `nil` until the user opens `LyricsPanel`. At that point `LyricsPanel.reload()` calls `resolveContent` and keeps the loaded text in view-local `@State`. `hasAny` drives the panel's "No lyrics available" + Recheck placeholder, not the toggle button's visibility — the button is always shown and is disabled only when no track is loaded.

`currentLanguage` is `nil` when:
- source is `.lrc` (no language variants in 9-J), or
- source is `.embedded` with a single variant whose `languageCode` is `nil`.

---

### 1.19 SiblingFilePresenter

Slice 9-M. Minimal `NSFilePresenter` conformance for reading a sibling file (same base name, different extension) of a user-selected primary file under the App Sandbox.

```swift
final class SiblingFilePresenter: NSObject, NSFilePresenter {
    var primaryPresentedItemURL: URL?
    var presentedItemURL: URL?
    var presentedItemOperationQueue: OperationQueue   // .main

    init(primaryItemURL: URL, presentedItemURL: URL)
}
```

Used together with `NSFileCoordinator.coordinate(readingItemAt:)` after registering with `NSFileCoordinator.addFilePresenter(_:)`. The register / deregister pair must be tightly scoped (typically via `defer`) around the coordinated read.

The sibling extension MUST be declared in the app bundle's `CFBundleDocumentTypes` with `NSIsRelatedItemType=YES` and `CFBundleTypeRole=Editor` — without this, the App Sandbox refuses to issue a related-item extension and the coordinated read fails with `NSCocoaErrorDomain Code=257`.

Used by `LyricsService` `.lrc` sidecar reads.

### 1.20 PlaylistReorderItem

Slice 9-Z. Transferable payload carrying a dragged `Track.ID` for in-table drag-to-reorder. Transfers the ID as plain text (the UUID string) via `ProxyRepresentation`, so no custom UTType declaration / Info.plist registration is needed. It stays distinct from `AudioFileItem` (which transfers a file URL) by representation kind, so a Finder file drop and an in-app reorder drop do not collide on the playlist Table.

```swift
struct PlaylistReorderItem: Transferable {
    let id: Track.ID
    static var transferRepresentation: some TransferRepresentation
}
```

Consumed by `PlaylistView`'s per-row `dropDestination(for: PlaylistReorderItem.self)`, which calls `PlaylistCollection.moveTrack(id:before:)`. A non-UUID text drop resolves to an unknown id and is a safe no-op.

---

## 2. Error Types

### 2.1 PlaybackError

See [1.4 PlaybackError](#14-playbackerror).

### 2.2 IAPError

```swift
enum IAPError: Error, Equatable {
    case productNotFound
    case verificationFailed
    case userCancelled
    case purchaseFailed(String)
    case notAvailable
}
```

### 2.3 ExtendedAttributeError

```swift
enum ExtendedAttributeError: Error, LocalizedError {
    case plistSerializationFailed(Error)
    case writeFailed(Int32)
    case removeFailed(Int32)
}
```

### 2.4 LyricsServiceError

Slice 9-J. Thrown by `LyricsService.resolveContent(...)` when content cannot be obtained.

```swift
enum LyricsServiceError: Error {
    case noEmbeddedLyrics  // source == .embedded but no USLT frames present
    case sidecarNotFound   // source == .lrc but no `.lrc` file beside the audio
    case decodingFailed    // sidecar bytes could not be decoded with any encoding candidate
}
```

#### lyricsErrorMessageKey(for:)

Slice 9-M. View-layer-facing helper that maps any error from `LyricsService` to a `Localizable.strings` key for `LyricsPanel` to display.

```swift
func lyricsErrorMessageKey(for error: Error) -> String
```

Categories:

- `NSError` with `domain == NSCocoaErrorDomain && code == 257` (sandbox permission denied) → `"lyrics_file_inaccessible"`.
- `LyricsServiceError.decodingFailed` and any other unrecognised error → `"lyrics_decode_failed"` (catch-all fallback).

`.noEmbeddedLyrics` and `.sidecarNotFound` are handled by the surrounding `LyricsPanel.reload()` flow's `LyricsResolution.hasAny == false` branch and do not reach `LyricsPanel.errorMessage` — they are not categorised here.

Lives in `LyricsService.swift` (free function, not a method on the service) so it can be unit tested without instantiating SwiftUI views.

---

## 3. AppState

Composition root of the application state. `@MainActor`, `ObservableObject`. One file: `AppState.swift`.

AppState constructs the five `@MainActor @Observable` feature stores and the two coordinators, wires their closures to one another, and keeps exactly four members of its own: the get-only `languageBundle` forwarder (read by the `L()` helper of the views and the Commands), the `showPaywallIfNeeded()` forwarder, the terminate-time `saveState()` save-all, and the Mini Player playlist switch `switchMiniPlayerPlaylist(to:)`, the one orchestration that spans two stores. It has no `@Published` property; `ObservableObject` is kept for the `@EnvironmentObject` and `@FocusedObject` mechanisms through which the views and the Commands still reach it.

Where the state lives:

| State | Store | Section |
|-------|-------|---------|
| Alert, paywall, and File Info request surface | `AlertCenter` | §5.11 |
| Lyrics panel visibility and resolution | `LyricsStore` | §5.12 |
| Settings, tier, UI string bundle | `SettingsStore` | §5.13 |
| Transport state, repeat / shuffle, volume, playback keys | `PlaybackController` | §5.14 |
| Playlists, active index, selection, blocking flag, undo manager, playlist keys | `PlaylistCollection` | §5.16 |

Views observe the stores via `@Environment(<Store>.self)`; `HarmoniaPlayerCommands` reaches them through the focused `appState.<store>` path. No store property or method is re-exposed on AppState.

### 3.1 Initialization

```swift
init(
    iapManager: IAPManager,
    provider: CoreServiceProviding,
    userDefaults: UserDefaults = .standard,
    playlistStore: PlaylistStore? = nil,
    undoManager: UndoManager? = nil,
    lyricsPreferenceStore: LyricsPreferenceStore? = nil,
    eqCoordinator: EQCoordinator? = nil
)
```

Wiring flow: `IAPManager` → `SettingsStore` (derives `CoreFeatureFlags`) → `CoreFactory` → Services → `PlaylistCollection` → `PlaybackController` → `NowPlayingCoordinator`. The `AlertCenter` store is constructed first in `init` (it has no dependencies). The `SettingsStore` is constructed next from the injected `iapManager` and `userDefaults`, restoring the persisted settings, and `CoreFactory` is built from `settingsStore.featureFlags`. The factory-made services are local values: the tag reader and the `FileDropService` go to the `PlaylistCollection`, the playback service to the `PlaybackController`, the lyrics service and the injected-or-default preference store to the `LyricsStore`. The `PlaylistCollection` is constructed from those services, the injected-or-default `playlistStore` and `undoManager`, `alertCenter`, `settingsStore`, and `userDefaults`, restoring the persisted playlists in its `init`. The `PlaybackController` is constructed next from the playback service, `alertCenter`, `settingsStore`, the collection as its `PlaylistContext`, and `userDefaults`, restoring its own keys; the `NowPlayingCoordinator` is built immediately after from the controller's publishers and transport methods (so it is a `let`). After every stored property is initialised, `init` wires the stores' closures, each capturing the store it targets rather than `self`: the six `PlaylistCollection` notifications (`onTracksAppended`, `onTrackRemoved`, `onTracksRemoved`, `onPlaylistCleared`, `onPlaylistDeleted`, `onTrackQueuedNext`) → the matching `playbackController.handle…` reaction (see §5.14), `settingsStore.onReplayGainModeChanged` → `playbackController.applyReplayGainVolume(requiresActivePlayback: true)` (asynchronous hop), `playbackController.onCurrentTrackChanged` → `lyricsStore.updateResolution(for:)`, `playbackController.onSeekCompleted` → `nowPlayingCoordinator.notifySeekCompleted(at:)`, `alertCenter.onErrorCleared` → `playbackController.recoverFromError()`, and `settingsStore.onPaywallRequested` → `alertCenter.presentPaywall()`. The injected `eqCoordinator` parameter is for tests that need a pre-seeded coordinator; production builds the default from the same `provider`'s `EQService` and an `EQPersistenceStore` backed by the same `userDefaults` instance. The injected `lyricsPreferenceStore` parameter is similarly for tests and is handed into the `LyricsStore`; production builds a `DefaultLyricsPreferenceStore` backed by the same `userDefaults`. The injected `playlistStore` and `undoManager` parameters are for tests and are handed into the `PlaylistCollection`; production defaults to a `FilePlaylistStore` writing playlists to the Application Support directory and a fresh `UndoManager`.

### 3.2 Stores and coordinators

| Property | Type | Description |
|----------|------|-------------|
| `alertCenter` | `AlertCenter` | Alert-surface store owning alert, paywall, and File Info request state; constructed first in `init`; views observe it via `@Environment(AlertCenter.self)` (see §5.11) |
| `lyricsStore` | `LyricsStore` | Lyrics store owning `showLyrics` / `lyricsResolution` and the `lyricsService` / `lyricsPreferenceStore` dependencies; views observe it via `@Environment(LyricsStore.self)` (see §5.12) |
| `settingsStore` | `SettingsStore` | Settings store owning the persisted settings, `viewPreferences`, the tier state, `languageBundle`, and the `IAPManager`; views observe it via `@Environment(SettingsStore.self)` (see §5.13) |
| `playlistCollection` | `PlaylistCollection` | Playlist store owning the playlists, the active index, the table selection, the blocking flag, the `UndoManager`, `tagReaderService`, `fileDropService`, `playlistStore`, and the `hp.activePlaylistIndex` key; views observe it via `@Environment(PlaylistCollection.self)` (see §5.16) |
| `playbackController` | `PlaybackController` | Playback store owning the transport state, `playbackService`, navigation, ReplayGain, polling, sleep/wake, the playlist reactions, and the `hp.volume` / `hp.repeatMode` / `hp.isShuffled` keys; views observe it via `@Environment(PlaybackController.self)` (see §5.14) |
| `eqCoordinator` | `EQCoordinator` | Owns observable EQ state; views access EQ via `appState.eqCoordinator.…`, and `PlayerView` observes it via `@EnvironmentObject` |
| `nowPlayingCoordinator` | `NowPlayingCoordinator` | `let`; routes the playback controller's publishers and transport methods to the system Now Playing surface via `NowPlayingService` |

### 3.3 Members

AppState declares no `@Published` property and no store forwarder other than `languageBundle`.

| Member | Type | Description |
|--------|------|-------------|
| `languageBundle` | `Bundle` (get-only) | Forwarder to `settingsStore.languageBundle`; read by the `L()` helper of the views still on `@EnvironmentObject` and by `HarmoniaPlayerCommands` |
| `showPaywallIfNeeded() -> Bool` | method | Forwarder to `settingsStore.showPaywallIfNeeded()`; the Free-tier request reaches `alertCenter.presentPaywall()` through the root-wired `onPaywallRequested` closure; returns `true` if blocked |
| `saveState()` | method | Terminate-time save-all: `playbackController.saveVolume()`, then `playlistCollection.saveState()`. Called by `HarmoniaPlayerApp` on `NSApplication.willTerminateNotification`. Settings keys, `repeatMode`, and `isShuffled` are persisted by their stores at change time; the playlists and `activePlaylistIndex` also on every playlist mutation |
| `switchMiniPlayerPlaylist(to:) async` | method | Mini Player playlist switch: range guard, `playbackController.stop()`, `playlistCollection.activePlaylistIndex = index`, `playlistCollection.undoManager.removeAllActions()`, then `playbackController.play(trackID:)` of the playlist's first track when there is one. Choosing the current playlist restarts it |

Where the former AppState surface went: the playlist properties, operations, tabs, undo / redo, M3U8, persistence, metadata refresh, format statics, and `showFileInfo(trackID:)` → `PlaylistCollection` (§5.16); the transport, navigation, ReplayGain, error mapping, sleep/wake, and `Track.displayName` → `PlaybackController` (§5.14) and `Track` (§1.1); the alert surface and `clearLastError()` → `AlertCenter` (§5.11); the settings and tier state → `SettingsStore` (§5.13).

---

## 4. Service Protocols

### 4.1 PlaybackService

```swift
protocol PlaybackService: AnyObject {
    func load(url: URL) async throws
    func play() async throws
    func pause() async
    func stop() async
    func seek(to seconds: TimeInterval) async throws
    func currentTime() async -> TimeInterval
    func duration() async -> TimeInterval
    func setVolume(_ volume: Float) async
    var state: PlaybackState { get }
}
```

Implementations: `HarmoniaPlaybackServiceAdapter` (production), `FakePlaybackService` (test).

### 4.2 TagReaderService

```swift
protocol TagReaderService: AnyObject {
    func readMetadata(for url: URL) async throws -> Track
    var currentSchemaVersion: Int { get }
}
```

Implementations: `HarmoniaTagReaderAdapter` (production), `FakeTagReaderService` (test).

### 4.3 IAPManager

```swift
protocol IAPManager: AnyObject {
    var isProUnlocked: Bool { get }
    func refreshEntitlements() async
    func purchasePro() async throws  // throws IAPError
}
```

Implementations: `StoreKitIAPManager` (production), `FreeTierIAPManager` (stub), `MockIAPManager` (test).

### 4.4 EQService

```swift
protocol EQService: AnyObject {
    func setEnabled(_ enabled: Bool)
    func setPreamp(_ db: Float)
    func setBandGains(_ gains: [Float])
}
```

Implementations: `HarmoniaEQAdapter` (production, closure-binding — does not
import HarmoniaCore), `FakeEQService` (test).

Slice 9-K. Sync, non-throwing, mirrors the underlying HarmoniaCore
PlaybackService EQ control surface (`setEQEnabled` / `setEQPreamp` /
`setEQBandGains`). Clamping (±12 dB band, ±12 dB preamp) is performed
downstream by `AVAudioUnitEQAdapter`.

### 4.5 LyricsService

```swift
protocol LyricsService: AnyObject {
    /// Fast synchronous check: which sources are available and what is the default.
    /// Does NOT read file content (only checks existence).
    func resolveAvailability(for track: Track) -> LyricsResolution

    /// Slow path: read actual content for the given source/language/encoding.
    /// - languageCode: ISO 639-2; nil uses first variant.
    /// - encodingName: IANA charset; nil or "auto" triggers auto-detection.
    func resolveContent(
        for track: Track,
        source: LyricsSource,
        languageCode: String?,
        encodingName: String?
    ) throws -> String

    /// Strips LRC-style timestamps and metadata headers from raw text.
    func stripLRCTimestamps(_ raw: String) -> String

    /// Auto-detects encoding using a fallback chain.
    func detectEncoding(of data: Data) -> String.Encoding

    /// Copies the given lyrics file to the track's primary sidecar position
    /// (`<dir>/<name>.lrc`), replacing any existing file there. No-op when
    /// the source already is that destination. Throws on read or write
    /// failure. (Slice 15-A)
    func installSidecar(from sourceURL: URL, for track: Track) throws
}
```

Implementations: `DefaultLyricsService` (production).

`installSidecar(from:for:)` (Slice 15-A) is the write twin of the
`resolveContent(.lrc)` coordinated read: it performs a Related-Items
coordinated write (`NSFileCoordinator.coordinate(writingItemAt:options:.forReplacing)`)
through a `SiblingFilePresenter` whose primary is the track's audio file,
backed by the same `.lrc` `CFBundleDocumentTypes` declaration. The source
is read once under the drop interaction's own sandbox grant.

Slice 9-J. Pure Application Layer service — does not import HarmoniaCore. The production initializer takes `preferredLanguageCode: String` for testability; default is `Locale.current.language.languageCode?.identifier ?? ""`. `DefaultLyricsService` exposes two static helper constants for non-public Swift encodings: `gb18030` (Simplified Chinese) and `big5` (Traditional Chinese), constructed via `CFStringConvertEncodingToNSStringEncoding`. Throws `LyricsServiceError` (see §2.4) when content cannot be obtained.

### 4.6 LyricsPreferenceStore

```swift
protocol LyricsPreferenceStore: AnyObject {
    /// Returns the UserDefaults key for the given track.
    func key(for track: Track) -> String

    /// Loads the persisted preference, or nil if absent or unreadable.
    func load(for track: Track) -> LyricsPreference?

    /// Saves the preference. Failures (e.g. encoder errors) are silently ignored —
    /// preferences are best-effort and must not break playback.
    func save(_ pref: LyricsPreference, for track: Track)
}
```

Implementations: `DefaultLyricsPreferenceStore` (production).

Slice 9-J. UserDefaults-backed, keyed by absolute file path with optional `#track=<n>` suffix for CUE virtual tracks (latent in 9-J; activated when CUE-sheet support lands). Preferences are shared across playlists — the same file in playlist A and playlist B uses the same preference. See §8 for the full key format.

### 4.7 NowPlayingService

```swift
protocol NowPlayingService: AnyObject {
    // Push (coordinator → service)
    func updateCurrentTrack(_ track: Track?)
    func updatePlaybackState(_ state: PlaybackState, rate: Double)
    func updateElapsedTime(_ seconds: Double)
    func clear()

    // Pull (service → coordinator, set by NowPlayingCoordinator)
    var onPlay: (() -> Void)? { get set }
    var onPause: (() -> Void)? { get set }
    var onTogglePlayPause: (() -> Void)? { get set }
    var onNext: (() -> Void)? { get set }
    var onPrevious: (() -> Void)? { get set }
    var onStop: (() -> Void)? { get set }
    var onSeek: ((Double) -> Void)? { get set }
}
```

Implementations: `MPNowPlayingAdapter` (production, see §6.5), `FakeNowPlayingService` (test).

Slice 9-L. Application Layer abstraction over the system Now Playing surface (Control Center widget, lock screen, AirPods, media keys, Siri). Push methods deliver metadata, state, and elapsed-time updates from `NowPlayingCoordinator` to whatever system implementation is bound. Pull-side closures are assigned by the coordinator at construction so user actions on the system widget reach the playback controller's transport methods.

### 4.8 CoreServiceProviding

```swift
protocol CoreServiceProviding: AnyObject {
    func makePlaybackService(isProUser: Bool) -> PlaybackService
    func makeTagReaderService() -> TagReaderService
    func makeLyricsService() -> LyricsService
    func makeEQService() -> EQService
    func makeNowPlayingService() -> NowPlayingService
}
```

Implementations: `HarmoniaCoreProvider` (production), `FakeCoreProvider` (test).

---

## 5. Application Services

### 5.1 CoreFactory

Constructs services from `CoreServiceProviding` with `CoreFeatureFlags`.

```swift
struct CoreFactory {
    init(featureFlags: CoreFeatureFlags, provider: CoreServiceProviding)
    func makePlaybackService() -> PlaybackService
    func makeTagReaderService() -> TagReaderService
    func makeLyricsService() -> LyricsService
    func makeEQService() -> EQService
    func makeNowPlayingService() -> NowPlayingService
}
```

### 5.2 FileDropService

Validates drag-and-drop URLs. Recursively expands directories into audio files.

```swift
struct FileDropService {
    func validate(_ urls: [URL]) -> [URL]
}
```

Criteria: `isFileURL` + `UTType.conforms(to: .audio)`. Directories enumerated recursively (hidden files skipped).

### 5.3 M3U8Service

Pure value type for M3U8 serialisation and parsing. No I/O.

```swift
enum M3U8PathStyle {
    case absolute
    case relative(to: URL)
}

struct M3U8Service {
    func export(playlist: Playlist, pathStyle: M3U8PathStyle) -> String
    func parse(m3u8: String, baseURL: URL?) -> [URL]
}
```

### 5.4 ExtendedAttributeService

Reads/writes `kMDItemWhereFroms` extended attribute via Darwin xattr APIs.

```swift
struct ExtendedAttributeService {
    static let whereFromsKey: String  // "com.apple.metadata:kMDItemWhereFroms"
    func readWhereFroms(url: URL) -> [String]
    func writeWhereFroms(_ sources: [String], url: URL) throws
    func clearWhereFroms(url: URL) throws
}
```

### 5.5 ErrorReportService

**Location:** `Shared/Services/ErrorReportService.swift`

**Purpose:** Application Layer pure struct. Builds a `mailto:` URL for the
"Report Issue" button in the playback-error alert. No I/O — only URL
construction. No `import HarmoniaCore`.

```swift
struct ErrorReportService {
    static let reportEmail = "harmonia.audio.project+harmonia_player@gmail.com"
    static let subjectLine = "[HarmoniaPlayer] Error Report"

    static func buildMailtoURL(
        detail: String,
        appVersion: String,
        osVersion: String
    ) -> URL?
}
```

The caller (`ContentView`) is responsible for reading runtime versions
(`Bundle.main` / `ProcessInfo`) and invoking `NSWorkspace.shared.open(_:)`.
This split keeps `ErrorReportService` itself free of side effects and
trivially unit-testable.

### 5.6 EQPersistenceStore

**Location:** `Shared/Services/EQPersistenceStore.swift`

**Purpose:** UserDefaults-backed persistence for EQ state (enabled / preamp / band gains / current preset name / custom presets) with explicit schema versioning. Slice 9-K. `nonisolated final class`; safe to construct from any actor. Does not import HarmoniaCore.

```swift
/// Snapshot of all EQ state persisted to UserDefaults.
struct EQPersistedState: Codable, nonisolated Equatable, Sendable {
    var isEnabled: Bool
    var preamp: Float
    var bandGains: [Float]
    var currentPresetName: String?
    var customPresets: [EQPreset]

    nonisolated static let defaults: EQPersistedState
}

/// Current schema version this build of HarmoniaPlayer writes.
nonisolated let eqCurrentSchemaVersion: Int  // = 1 in 9-K

nonisolated final class EQPersistenceStore {
    init(defaults: UserDefaults = .standard)

    func save(_ state: EQPersistedState)
    func load() -> EQPersistedState
    func currentSchemaVersion() -> Int?  // nil on fresh install
}
```

`save(_:)` writes all keys atomically with the current schema version. `load()` returns `EQPersistedState.defaults` on fresh install (and stamps the schema version), otherwise decodes and migrates via `EQSchemaMigrator` to the current version. See §8 for the full key list.

### 5.7 EQSchemaMigrator

**Location:** `Shared/Services/EQSchemaMigrator.swift`

**Purpose:** Forward migration of EQ persisted state between schema versions. Slice 9-K. `nonisolated enum`; pure transformation, no I/O.

```swift
nonisolated enum EQSchemaMigrator {
    static func migrate(
        from fromVersion: Int,
        to toVersion: Int,
        state: EQPersistedState
    ) -> EQPersistedState
}
```

9-K ships only schema version 1, so the migrator currently only handles `fromVersion == toVersion` as identity; any non-matching `fromVersion` falls through to `EQPersistedState.defaults` rather than risking corruption. Future slices (e.g. per-track EQ, user-adjustable Q) bump the version and add migration steps here.

### 5.8 EQCoordinator

**Location:** `Shared/Models/EQCoordinator.swift`

**Purpose:** `@MainActor` `ObservableObject` that owns all EQ-related observable state for the UI layer. Coordinates between `EQService` (the Application Layer view of HarmoniaCore's EQ control surface) and `EQPersistenceStore`. Slice 9-K. Lives in `Shared/Models/` (not `Services/`) because, like `AppState`, it is a state-bearing observable object rather than a stateless service. AppState holds a single `let eqCoordinator: EQCoordinator`; `EQWindow` reads EQ state via `appState.eqCoordinator.…`, and `PlayerView`'s Equalizer button observes the coordinator directly via `@EnvironmentObject` (`HarmoniaPlayerApp` injects `appState.eqCoordinator` on the main window scene).

```swift
@MainActor
final class EQCoordinator: ObservableObject {

    @Published private(set) var isEnabled: Bool
    @Published private(set) var bandGains: [Float]          // 10 entries, low → high
    @Published private(set) var preamp: Float               // dB, ±12
    @Published private(set) var currentPresetName: String?  // nil = custom state
    @Published private(set) var customPresets: [EQPreset]

    init(service: EQService, store: EQPersistenceStore)

    func setEnabled(_ enabled: Bool)
    func setBand(index: Int, gain: Float)        // clears currentPresetName
    func setPreamp(_ db: Float)                  // clears currentPresetName
    func selectPreset(_ name: String)            // built-in or custom
    func saveAsCustomPreset(name: String) throws // EQCoordinatorError.nameCollidesWithBuiltin
    func deleteCustomPreset(_ name: String)
}

enum EQCoordinatorError: Error {
    case nameCollidesWithBuiltin
}
```

**Clamping:** band gains and preamp are clamped to ±12 dB on assignment, mirroring the downstream clamp in `AVAudioUnitEQAdapter` so coordinator state and service state agree on what was stored.

**Custom-state semantics:** `currentPresetName` is `nil` whenever the live state does not match any saved preset. Both `setBand(index:gain:)` and `setPreamp(_:)` clear it, because `EQPreset` defines a preset as bands + preamp together — any change to either makes the live state diverge from the saved preset.

**Persistence semantics:** only a named preset persists its curve. When `currentPresetName` is `nil` (custom state), `persist()` writes a flat curve and preamp, so an unsaved edit is session-only and does not survive a relaunch. Together with the init resolution above, a nil or no-longer-resolving persisted name lands on the built-in Flat preset — never a phantom picker selection or a stale curve.

**Init side effect:** the constructor resolves the loaded `currentPresetName` against the available presets — a resolvable name derives its curve from that preset (so the picker label always matches the live curve), while a nil or no-longer-resolvable name resolves to the built-in `Flat` preset (`currentPresetName = "Flat"`, flat band gains and preamp), so the picker reads Flat rather than an empty selection; if `Flat` is somehow absent it falls back to a flat custom state (`currentPresetName = nil`). It then pushes the resolved state to the injected `EQService` (`setEnabled`, `setPreamp`, `setBandGains`) so the audio chain matches the coordinator's published state from t=0.

**Mutators side effects:** every public mutator forwards the resulting state to the injected `EQService` (where applicable) and persists via the injected `EQPersistenceStore`. Boundary behaviours: `setBand` is a silent no-op on out-of-bounds indices; `selectPreset` is a silent no-op when no preset matches the given name and otherwise sets `currentPresetName` to that name; `saveAsCustomPreset` replaces any existing custom preset with the same name and sets `currentPresetName` to the saved name; `deleteCustomPreset` silently rejects built-in names and clears `currentPresetName` when it matches the deleted preset.

**Xcode 26 beta workaround:** declared with `nonisolated deinit { }`. With module-level `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` the synthesised deinit on an inferred-MainActor class routes deallocation through `swift_task_deinitOnExecutorImpl`, which crashes in Xcode 26 beta during TaskLocal teardown. Methods stay on MainActor; only deinit drops down to the synchronous ARC path. The same pattern is applied to `HarmoniaEQAdapter`, `AppState`, and the test-side `FakeEQService`.

### 5.9 NowPlayingCoordinator

**Location:** `Shared/Models/NowPlayingCoordinator.swift`

**Purpose:** `@MainActor` class that owns all NowPlaying wiring for the UI / Application boundary with the system Now Playing surface. Slice 9-L. Subscribes to `PlaybackController.currentTrackPublisher` and `playbackStatePublisher`, routes the seven `NowPlayingService` pull-side callbacks to the controller's transport methods, and exposes `notifySeekCompleted(at:)`, which the controller's root-wired `onSeekCompleted` closure calls after a successful seek (seek success is not derivable from the state publisher). Lives in `Shared/Models/` for the same reason `EQCoordinator` does — it is a lifecycle participant rather than a stateless service. Receives all dependencies via constructor closure injection and never holds an `AppState` or `PlaybackController` reference of its own.

```swift
@MainActor
final class NowPlayingCoordinator {

    init(
        service: NowPlayingService,
        currentTrackPublisher: AnyPublisher<Track?, Never>,
        playbackStatePublisher: AnyPublisher<PlaybackState, Never>,
        currentTimeProvider: @escaping @MainActor () -> TimeInterval,
        play: @escaping @MainActor () async -> Void,
        pause: @escaping @MainActor () async -> Void,
        stop: @escaping @MainActor () async -> Void,
        seek: @escaping @MainActor (TimeInterval) async -> Void,
        next: @escaping @MainActor () async -> Void,
        previous: @escaping @MainActor () async -> Void,
        togglePlayPause: @escaping @MainActor () async -> Void
    )

    func notifySeekCompleted(at seconds: TimeInterval)
}
```

**Push semantics:** on `currentTrack` non-nil push `updateCurrentTrack` then `updateElapsedTime(0)`; on nil call `clear()`. On every `playbackState` event push `updatePlaybackState(_:rate:)` (rate 1.0 playing / 0.0 otherwise) then `updateElapsedTime(currentTimeProvider())`; on `.stopped` also `clear()`.

**Pull semantics:** the seven service callbacks (`onPlay`, `onPause`, `onTogglePlayPause`, `onNext`, `onPrevious`, `onStop`, `onSeek`) are assigned in the coordinator's `init`, each wrapped in `Task { @MainActor in await … }` so the synchronous service callback signature can drive the async transport closures.

**AppState ownership:** AppState declares `let nowPlayingCoordinator: NowPlayingCoordinator`. The controller is constructed first, so the seven action closures capture the controller (a local `let`) instead of `[weak self]`, and the coordinator needs no implicitly unwrapped optional. Ownership stays acyclic: AppState → coordinator → controller (strong); the controller reaches the coordinator only through its `onSeekCompleted` closure, which captures the coordinator weakly.

---

### 5.10 PlaylistStore

**Location:** `Shared/Services/PlaylistStore.swift`

**Purpose:** Persists the playlist collection outside UserDefaults. Playlists exceed the UserDefaults single-value size limit once a library grows, so they are stored on disk instead. Slice 9-W. `import Foundation` only; does not import HarmoniaCore.

```swift
protocol PlaylistStore {
    func save(_ playlists: [Playlist]) throws
    func load() throws -> [Playlist]?
}

struct FilePlaylistStore: PlaylistStore {
    init(directory: URL? = nil)
}
```

`FilePlaylistStore` writes a single `playlists.json` (atomic) to the Application Support directory; `directory` is overridable for tests. `load()` returns `nil` when no file exists yet and throws on a corrupt file. `AppState` passes its `playlistStore` init parameter (production default `FilePlaylistStore()`) to the `PlaylistCollection` (see §5.16), which calls `save` from `saveState()` and reads via `load()` in `restoreState()` with a one-shot migration of the legacy `hp.playlists` UserDefaults blob.

---

### 5.11 AlertCenter

**Location:** `Shared/Models/AlertCenter.swift`

**Purpose:** `@MainActor @Observable` store owning the alert, paywall, and File Info request presentation state — the first feature store extracted from AppState under the AppState decomposition program (Slice 13-A). Lives in `Shared/Models/` for the same reason `EQCoordinator` does: a state-bearing observable object, not a stateless service. No persistence, no service dependencies. Views whose body reads alert state observe it via `@Environment(AlertCenter.self)` (injected on the main window scene by `HarmoniaPlayerApp`), with `@Bindable` providing sheet/alert bindings; `HarmoniaPlayerCommands` reaches it via the focused `appState.alertCenter` path because Commands receive no SwiftUI environment.

```swift
@MainActor @Observable
final class AlertCenter {

    // Playback-error surface
    var lastError: PlaybackError?
    var lastErrorDetail: String?
    var failedTrackName: String?
    var showFileNotFoundAlert = false
    var skippedInaccessibleNames: [String] = []

    // Batch-operation surfaces
    var skippedDuplicateURLs: [URL] = []
    var skippedImportURLs: [URL] = []
    var skippedUnsupportedURLs: [URL] = []

    // File Info window request (one-shot; ContentView clears after opening)
    var fileInfoTrack: Track?

    // Paywall
    var showPaywall = false
    var paywallDismissedThisSession = false

    // Root-wired notification
    @ObservationIgnored var onErrorCleared: (() -> Void)?

    func clearLastError()
    func presentFileInfo(_ track: Track)
    func clearFileInfoRequest()
    func presentPaywall()

    nonisolated deinit {}
}
```

**Method semantics:** `clearLastError()` clears the 5-field playback-error surface (`lastError`, `lastErrorDetail`, `failedTrackName`, `showFileNotFoundAlert`, `skippedInaccessibleNames`), deliberately leaves the 3 batch-operation lists untouched — those are cleared by their own alerts' dismiss buttons — and then calls `onErrorCleared`. `presentFileInfo(_:)` / `clearFileInfoRequest()` set and reset the one-shot `fileInfoTrack` request. `presentPaywall()` raises `showPaywall` without touching `paywallDismissedThisSession`.

**Error dismissal:** `ContentView`'s error-alert dismiss actions call `alertCenter.clearLastError()` directly. AppState wires `onErrorCleared` → `playbackController.recoverFromError()` (see §5.14), so dismissing an error alert also returns playback from `.error` to `.stopped`; AlertCenter itself holds no playback state.

**No facade relationship:** AppState keeps no forwarder for the alert surface. `showFileInfo(trackID:)`, whose lookup needs the active playlist, lives on `PlaylistCollection` (see §5.16) and calls `presentFileInfo(_:)`. The paywall tier check lives in `SettingsStore.showPaywallIfNeeded()` (see §5.13), whose request reaches `presentPaywall()` through the `onPaywallRequested` closure wired by AppState — AlertCenter itself holds no tier logic.

**Deliberate looseness:** properties stay plain `var` (not `private(set)`) because `PlaybackController`'s error paths write the playback-error surface directly and `PlaylistCollection`'s load and import paths write the batch-operation lists and `lastError` directly.

**Xcode 26 beta workaround:** `nonisolated deinit {}` — same pattern as `EQCoordinator` / `AppState` (see §5.8).

---

### 5.12 LyricsStore

**Location:** `Shared/Models/LyricsStore.swift`

**Purpose:** `@MainActor @Observable` store owning the lyrics panel visibility, the current track's lyrics resolution, and the lyrics service dependencies — the second feature store extracted from AppState under the AppState decomposition program (Slice 14-A). Lives in `Shared/Models/` for the same reason `AlertCenter` does: a state-bearing observable object, not a stateless service. Views whose body reads lyrics state (`ContentView`'s lyrics-column condition, `PlayerView`'s lyrics button, `LyricsPanel`) observe it via `@Environment(LyricsStore.self)`, injected on the main window scene by `HarmoniaPlayerApp`.

```swift
@MainActor @Observable
final class LyricsStore {

    // Panel visibility
    var showLyrics = false

    // Availability + selected source/language for the caller-supplied track
    var lyricsResolution: LyricsResolution?

    // Drag-and-drop attach surfaces (Slice 15-A)
    struct PendingLyricsAttach: Equatable {
        let sourceURL: URL
        let track: Track
    }
    var pendingAttach: PendingLyricsAttach?
    var attachErrorKey: String?

    // Owned dependencies
    let lyricsService: LyricsService
    let lyricsPreferenceStore: LyricsPreferenceStore

    init(lyricsService: LyricsService,
         lyricsPreferenceStore: LyricsPreferenceStore)

    func toggleLyrics()
    func recheckLyrics(for track: Track?)
    func setLyricsSource(_ source: LyricsSource, for track: Track?)
    func setLyricsLanguage(_ languageCode: String?, for track: Track?)
    func setLyricsEncoding(_ encoding: String, for track: Track?)
    func updateResolution(for track: Track?)

    @discardableResult
    func attachLyricsFile(_ url: URL, for track: Track?) -> Bool
    func confirmPendingAttach()
    func cancelPendingAttach()

    nonisolated deinit {}
}
```

**Track-explicit contract:** the store never reads current-track state — every track-dependent method takes the track explicitly, and callers supply it: the `PlaybackController.onCurrentTrackChanged` closure (wired by AppState) passes the new track to `updateResolution(for:)`, and the views pass `playbackController.currentTrack`.

**Method semantics:** `toggleLyrics()` flips `showLyrics`. `updateResolution(for:)` recomputes `lyricsResolution` from `lyricsService.resolveAvailability(for:)`, applying any persisted `LyricsPreference` whose source is actually available; `nil` clears the resolution. `recheckLyrics(for:)` is the user-intent entry point behind the panel's Recheck button and delegates to `updateResolution(for:)`. `setLyricsSource(_:for:)` switches the active source when available and persists; `setLyricsLanguage(_:for:)` selects a USLT variant when the current source is `.embedded` and persists; `setLyricsEncoding(_:for:)` persists the `.lrc` decoding charset (`"auto"` re-detects). All persistence goes through the owned `lyricsPreferenceStore`.

**Drag-and-drop attach (Slice 15-A):** `attachLyricsFile(_:for:)` is the drop entry point (PlayerView and LyricsPanel forward dropped URLs to it) and returns whether the drop was accepted — a `.lrc` extension with a current track. When the track's resolution already offers a `.lrc` source, the request is staged on `pendingAttach` and ContentView presents a replace-confirmation alert; `confirmPendingAttach()` / `cancelPendingAttach()` resolve it. The install path calls `lyricsService.installSidecar(from:for:)`, persists `LyricsPreference(source: .lrc, encoding: "auto")`, refreshes the resolution, and raises `showLyrics` so the panel opens with the new content. On failure, `attachErrorKey` carries the localized message key for ContentView's failure alert and nothing is persisted.

**No facade relationship:** unlike `AlertCenter`, AppState keeps no forwarders for the lyrics surface — after the Slice 14-A view and test migration the surface has no internal readers, so the facade step of the strangler protocol is skipped and AppState only constructs the store and wires `playbackController.onCurrentTrackChanged` to `lyricsStore.updateResolution(for:)`.

**Xcode 26 beta workaround:** `nonisolated deinit {}` — same pattern as `EQCoordinator` / `AppState` (see §5.8).

---

### 5.13 SettingsStore

**Location:** `Shared/Models/SettingsStore.swift`

**Purpose:** `@MainActor @Observable` store owning the user settings, the Free/Pro tier state, and the UI string bundle — the third feature store extracted from AppState under the AppState decomposition program (Slice 16-A). Owns the `IAPManager` and the settings `UserDefaults` keys. Lives in `Shared/Models/` for the same reason `AlertCenter` does. Views whose body reads settings state (`SettingsView`, `PaywallView`, and the tier / string-bundle reads of `PlaylistView` and `MiniPlayerView`) observe it via `@Environment(SettingsStore.self)` — injected on the main window scene (PaywallView is a sheet there), the Mini Player scene, and the Settings window scene by `HarmoniaPlayerApp` — with `@Bindable` providing the toggle and picker bindings.

```swift
@MainActor @Observable
final class SettingsStore {

    // Persisted settings — each didSet writes its own key
    var allowDuplicateTracks = false          // hp.allowDuplicateTracks
    var selectedLanguage = "system"           // hp.selectedLanguage
    var replayGainMode: ReplayGainMode = .off // hp.replayGainMode; notifies

    // In-memory UI layout preferences (not persisted)
    var viewPreferences: ViewPreferences = .defaultPreferences

    // Tier state derived from the IAP manager
    private(set) var isProUnlocked: Bool
    private(set) var featureFlags: CoreFeatureFlags

    // UI string bundle, fixed at launch from the persisted language
    let languageBundle: Bundle

    // Root-wired notifications
    @ObservationIgnored var onReplayGainModeChanged: ((ReplayGainMode) -> Void)?
    @ObservationIgnored var onPaywallRequested: (() -> Void)?

    init(iapManager: IAPManager, userDefaults: UserDefaults)

    func purchasePro() async throws
    func refreshEntitlements() async

    @discardableResult
    func showPaywallIfNeeded() -> Bool

    nonisolated deinit {}
}
```

**Persistence:** `init` restores `hp.allowDuplicateTracks`, `hp.selectedLanguage`, and `hp.replayGainMode` from the injected `UserDefaults` (an unrecognised ReplayGain raw value keeps `.off`). The restore assignments run while `self` is still being initialised, which the `@Observable` macro routes through the init accessors, so restore neither re-persists nor notifies. Afterwards each property's `didSet` writes its own key at change time; the store has no save method.

**Language bundle:** resolved once in `init` from the persisted `hp.selectedLanguage` — a never-written key resolves `en.lproj`, `"system"` or a missing `.lproj` resolves `Bundle.main`. Not recomputed when `selectedLanguage` changes; the new language applies after relaunch.

**Tier state:** `isProUnlocked` and `featureFlags` are read from the IAP manager at `init`; `purchasePro()` (rethrows `IAPError`) and `refreshEntitlements()` call the IAP manager and then refresh both. A post-launch flag change does not rebuild services.

**Notifications:** `replayGainMode`'s `didSet` calls `onReplayGainModeChanged` with the new mode after persisting, on every assignment. `showPaywallIfNeeded()` calls `onPaywallRequested` and returns `true` on the Free tier, and returns `false` without calling it on the Pro tier. The store references no other store; AppState wires both closures (see §3.1) — `onReplayGainModeChanged` to `playbackController.applyReplayGainVolume(requiresActivePlayback: true)`, `onPaywallRequested` to `alertCenter.presentPaywall()`.

**Facade relationship:** AppState keeps `languageBundle` (get-only) and `showPaywallIfNeeded()` as forwarders (see §3.3); the other members have no AppState surface. `PlaybackController` reads `replayGainMode` and `PlaylistCollection` reads `allowDuplicateTracks` from the store directly.

**Xcode 26 beta workaround:** `nonisolated deinit {}` — same pattern as `EQCoordinator` / `AppState` (see §5.8).

---

### 5.14 PlaybackController

**Location:** `Shared/Models/PlaybackController.swift` (state, init, transport, polling, ReplayGain, error mapping, sleep/wake, persistence), `Shared/Models/PlaybackController+Navigation.swift` (next / previous, natural completion, shuffle queue), and `Shared/Models/PlaybackController+PlaylistReactions.swift` (reactions to playlist mutations)

**Purpose:** `@MainActor @Observable` store owning the playback surface — the fourth and largest feature store extracted from AppState under the AppState decomposition program. Owns the `PlaybackService`, the transport state, the repeat / shuffle modes and shuffle queue, the volume, and the three playback persistence keys. Lives in `Shared/Models/` for the same reason `AlertCenter` does. Views whose body reads playback state (`PlayerView`, `MiniPlayerView`, `ContentView`'s lyrics-column condition and focused playback state, `LyricsPanel`'s `currentTrack`, `PlaylistView`'s playing-track and shuffle-queue reads) observe it via `@Environment(PlaybackController.self)`, injected on the main window and Mini Player scenes by `HarmoniaPlayerApp`; `HarmoniaPlayerCommands` and `AppDelegate` reach it through `appState.playbackController`.

```swift
@MainActor @Observable
final class PlaybackController {

    // Transport state
    var currentTrack: Track?                      // didSet → publisher + onCurrentTrackChanged
    var playbackState: PlaybackState = .idle      // didSet → publisher
    var playingPlaylistID: Playlist.ID?
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0

    // Persisted — hp.volume via saveVolume(); hp.repeatMode / hp.isShuffled in didSet
    var volume: Float = 1.0
    var repeatMode: RepeatMode = .off
    var isShuffled: ShuffleMode = .off

    // Shuffle queue (read by the PlaylistView popover)
    var shuffleQueue: [Track.ID] = []
    var shuffleQueueIndex: Int = 0

    // Not observed
    @ObservationIgnored var pendingSeekTime: TimeInterval = 0
    @ObservationIgnored var lastPlayedTrackID: Track.ID?
    @ObservationIgnored var pollingTask: Task<Void, Never>?
    @ObservationIgnored private(set) var wasPlayingBeforeSleep = false

    // Dependencies
    let playbackService: PlaybackService
    let alertCenter: AlertCenter
    @ObservationIgnored let playlistContext: any PlaylistContext

    // Root-wired notifications
    @ObservationIgnored var onCurrentTrackChanged: ((Track?) -> Void)?
    @ObservationIgnored var onSeekCompleted: ((TimeInterval) -> Void)?

    // Now Playing bridge
    var currentTrackPublisher: AnyPublisher<Track?, Never> { get }
    var playbackStatePublisher: AnyPublisher<PlaybackState, Never> { get }

    init(playbackService: PlaybackService,
         alertCenter: AlertCenter,
         settingsStore: SettingsStore,
         playlistContext: any PlaylistContext,
         userDefaults: UserDefaults)

    // Transport
    func play() async
    func pause() async
    func stop() async
    func seek(to seconds: TimeInterval) async
    func setVolume(_ volume: Float) async
    func play(trackID: Track.ID) async
    func cycleRepeatMode()
    func toggleShuffle()
    func buildShuffleQueue(startingWith startID: Track.ID? = nil)

    // Navigation (PlaybackController+Navigation.swift)
    func playNextTrack() async
    func playPreviousTrack() async
    func trackDidFinishPlaying() async

    // ReplayGain / errors
    func applyReplayGainVolume(for explicitTrack: Track? = nil, requiresActivePlayback: Bool = false) async
    func mapToPlaybackError(_ error: Error) -> PlaybackError
    func makeErrorDetail(code: PlaybackError, track: Track?) -> String
    func recoverFromError()           // .error → .stopped; no-op otherwise

    // Sleep / wake
    func handleSystemWillSleep()
    func handleSystemDidWake() async

    // Playlist reactions (PlaybackController+PlaylistReactions.swift)
    func handleTracksAppended(_ ids: [Track.ID])
    func handleTrackRemoved(_ id: Track.ID)
    func handleTracksRemoved(_ ids: Set<Track.ID>)
    func handlePlaylistCleared()
    func handlePlaylistDeleted(_ id: Playlist.ID)
    func handleTrackQueuedNext(_ id: Track.ID)

    // Persistence
    func saveVolume()                 // writes hp.volume; called by AppState.saveState()

    nonisolated deinit {}
}
```

**Transport semantics:** `play()` resumes the current track, or — when `currentTrack` is `nil` — plays the first selected track in playlist order, else the first track; when the service is stopped after natural completion of the last track with `repeatMode == .off`, it restarts from the first track. `pause()` preserves the position. `stop()` cancels polling, resets `currentTime` and `pendingSeekTime`, and clears `currentTrack` and `playingPlaylistID`. `seek(to:)` updates `currentTime` and calls `onSeekCompleted` only on success; on failure it writes `alertCenter.lastError` / `lastErrorDetail` and leaves `playbackState` unchanged. `setVolume(_:)` clamps to 0.0–1.0. `play(trackID:)` resolves the track across the context's playlists (switching `activePlaylistIndex` to the owning playlist), rejects an inaccessible track before touching `currentTrack` (raising the file-not-found alert and marking the context's track `isAccessible = false`), then loads, applies ReplayGain, plays, records `lastPlayedTrackID` and `playingPlaylistID`, and starts polling; failures map to `PlaybackError`, write the alert surface, and set `.error`.

**Navigation semantics:** `playNextTrack()` / `playPreviousTrack()` walk the active playlist (or the shuffle queue when shuffled); Next always wraps to the first track, Previous at the first track seeks to 0 and replays. `trackDidFinishPlaying()` (called by the polling loop) advances from `lastPlayedTrackID` within the playing playlist according to `repeatMode`, skipping inaccessible tracks and listing them in the file-not-found alert, and stops at the end when `repeatMode == .off`.

**Polling:** `play()` and `play(trackID:)` start a 0.25 s loop that mirrors the service's `currentTime` and reflects a service-side `.stopped` (natural completion → `trackDidFinishPlaying()`), `.paused` (e.g. after system sleep), or `.error` into `playbackState`; `stop()` cancels it.

**ReplayGain:** `applyReplayGainVolume(for:requiresActivePlayback:)` reads `settingsStore.replayGainMode` and applies the track or album gain (with cross-fallback) on top of `volume`, clamped to 1.0, through `playbackService.setVolume`. Called by `play(trackID:)` and, through the root-wired `settingsStore.onReplayGainModeChanged`, on mode changes during active playback.

**Persistence:** `init` restores `hp.volume`, `hp.repeatMode`, and `hp.isShuffled` from the injected `UserDefaults` before its stored properties without defaults are initialised, so the restore assignments go through the `@Observable` init accessors and run neither `didSet` nor the closures (a missing key keeps the default; undecodable repeat data keeps `.off`). `repeatMode` and `isShuffled` persist in `didSet` on every assignment; `volume` is written only by `saveVolume()`, which `AppState.saveState()` calls at terminate.

**Publishers and closures:** every `currentTrack` / `playbackState` assignment feeds a private `CurrentValueSubject` exposed as an `AnyPublisher` for the unchanged `NowPlayingCoordinator.init`; `currentTrack`'s `didSet` also calls `onCurrentTrackChanged`. The controller holds no reference to `LyricsStore`, `NowPlayingCoordinator`, or `EQCoordinator`; AppState wires the closures (see §3.1).

**Playlist context:** `playlistContext` is an init argument held as a `let`; the composition root passes the `PlaylistCollection` (see §5.15 / §5.16). Track resolution, the active-playlist switch in `play(trackID:)`, the `isAccessible` write-back, and the selection fallback in `play()` read and write it.

**Playlist reactions:** the six `handle…` methods are the targets of the `PlaylistCollection` closures AppState wires (see §5.16). `handleTracksAppended(_:)` inserts each new id at a random position after `shuffleQueueIndex` when shuffle is on. `handleTrackRemoved(_:)` — when the id is the current track: if playing, resolves the next track (the queue entry at `shuffleQueueIndex` under shuffle, otherwise the first track of the active playlist), stops the service, and either plays it or shows the stopped state when the playlist is empty or nothing resolved; if not playing, clears `currentTrack`; then, under shuffle, removes the id from the queue and shifts the index back when the removed position was before it. `handleTracksRemoved(_:)` filters the queue and clamps the index under shuffle, and stops with a cleared current track when the current track was among the ids. `handlePlaylistCleared()` clears `currentTrack` only. `handlePlaylistDeleted(_:)` stops when the id is `playingPlaylistID`. `handleTrackQueuedNext(_:)` moves the id to the position after the current one in the queue under shuffle.

**No facade relationship:** AppState keeps no forwarder for the playback surface; `HarmoniaPlayerCommands` and `AppDelegate` use the `appState.playbackController.…` path, and `AppState.switchMiniPlayerPlaylist(to:)` calls `stop()` and `play(trackID:)` directly.

**Xcode 26 beta workaround:** `nonisolated deinit {}` — same pattern as `EQCoordinator` / `AppState` (see §5.8).

---

### 5.15 PlaylistContext

**Location:** `Shared/Models/PlaylistContext.swift`

**Purpose:** The playlist state `PlaybackController` reads and writes — the playlists it resolves tracks in, the index of the playlist the user is looking at, and the current table selection. `PlaylistCollection` conforms (its three same-named members satisfy the protocol with no body), and the composition root passes it to `PlaybackController.init`. The protocol keeps the controller's tests independent of the playlist store.

```swift
@MainActor
protocol PlaylistContext: AnyObject {
    var playlists: [Playlist] { get set }
    var activePlaylistIndex: Int { get set }
    var selectedTrackIDs: Set<Track.ID> { get }
}
```

Test double: `FakePlaylistContext` (`HarmoniaPlayerTests/FakeInfrastructure/`), one empty playlist at index 0 and no selection, passed to the controller's `init` by the `PlaybackController*Tests` fixtures.

---

### 5.16 PlaylistCollection

**Location:** `Shared/Models/PlaylistCollection.swift` (state, statics, init, playlist operations, tabs, undo / redo, File Info request, persistence, metadata refresh) and `Shared/Models/PlaylistCollection+M3U8.swift` (M3U8 import / export)

**Purpose:** `@MainActor @Observable` store owning the playlist surface — the fifth and last feature store extracted from AppState under the AppState decomposition program. Owns the playlists, the active playlist index, the table selection, the blocking-operation flag, the `UndoManager`, the `TagReaderService`, the `FileDropService`, the `PlaylistStore`, and the playlist persistence keys. Lives in `Shared/Models/` for the same reason `AlertCenter` does. Views whose body reads playlist state (`PlaylistView`, `MiniPlayerView`'s picker and track list, the empty-playlist checks in `PlayerView`'s transport row buttons and status row, `FileInfoView`'s track lookup) observe it via `@Environment(PlaylistCollection.self)`, injected on the main window, Mini Player, and File Info scenes by `HarmoniaPlayerApp`, with `@Bindable` providing the Table selection binding; `HarmoniaPlayerCommands` reaches it through `appState.playlistCollection`. The store holds no playback reference: it conforms to `PlaylistContext` (§5.15) for the controller's reads, and its effects on playback leave through the root-wired closures below.

```swift
@MainActor @Observable
final class PlaylistCollection: PlaylistContext {

    // Observed state
    var playlists: [Playlist]                     // never empty
    var activePlaylistIndex: Int = 0
    var playlist: Playlist { get }                // playlists[activePlaylistIndex]
    var selectedTrackIDs = Set<Track.ID>()
    var isPerformingBlockingOperation = false     // true during load / import

    // Format classification
    static let freeFormats: Set<String>           // ["mp3", "aac", "m4a", "wav", "aiff", "alac"]
    static let proOnlyFormats: Set<String>        // ["flac", "dsf", "dff"]
    static var allowedFormats: Set<String> { get } // freeFormats
    static let saveBatchSize: Int                 // 5

    // Dependencies
    let undoManager: UndoManager                  // levelsOfUndo = 10
    let tagReaderService: TagReaderService
    let alertCenter: AlertCenter

    // Root-wired notifications
    @ObservationIgnored var onTracksAppended: (([Track.ID]) -> Void)?
    @ObservationIgnored var onTrackRemoved: ((Track.ID) -> Void)?
    @ObservationIgnored var onTracksRemoved: ((Set<Track.ID>) -> Void)?
    @ObservationIgnored var onPlaylistCleared: (() -> Void)?
    @ObservationIgnored var onPlaylistDeleted: ((Playlist.ID) -> Void)?
    @ObservationIgnored var onTrackQueuedNext: ((Track.ID) -> Void)?

    init(tagReaderService: TagReaderService,
         fileDropService: FileDropService,
         playlistStore: PlaylistStore,
         undoManager: UndoManager,
         alertCenter: AlertCenter,
         settingsStore: SettingsStore,
         userDefaults: UserDefaults)              // ends with restoreState()

    // Playlist operations
    func handleFileDrop(urls: [URL]) async
    func load(urls: [URL]) async
    func clearPlaylist()
    func removeTrack(_ trackID: Track.ID)
    func removeTracks(_ ids: Set<Track.ID>)
    func playNext(_ trackID: Track.ID, afterCurrent currentID: Track.ID?)
    func applySort(_ sorted: [Track], key: PlaylistSortKey, ascending: Bool)
    func restoreInsertionOrder()
    func moveTrack(fromOffsets: IndexSet, toOffset: Int)
    func moveTrack(id draggedID: Track.ID, before targetID: Track.ID?)

    // Tabs
    func switchPlaylist(to index: Int)
    func newPlaylist(name: String)
    func renamePlaylist(at index: Int, name: String)
    func deletePlaylist(at index: Int)

    // Undo / redo
    var canUndo: Bool { get }
    var canRedo: Bool { get }
    func undo()
    func redo()

    // File info
    func showFileInfo(trackID: Track.ID)

    // Persistence
    func saveState()                              // playlists → store; hp.activePlaylistIndex
    func restoreState()
    func refreshMetadataIfNeeded() async

    // M3U8 (PlaylistCollection+M3U8.swift)
    func writeExport(to url: URL, pathStyle: M3U8PathStyle) throws
    func writeExport(playlistAt index: Int, to url: URL, pathStyle: M3U8PathStyle) throws
    func importPlaylist(from url: URL) async

    nonisolated deinit {}
}
```

**Playlist operations:** `handleFileDrop(urls:)` validates through `FileDropService` and calls `load(urls:)`. `load(urls:)` raises the blocking flag for its duration, clears the alert store's `skippedDuplicateURLs` / `skippedUnsupportedURLs`, skips URLs already in the active playlist unless `settingsStore.allowDuplicateTracks`, rejects extensions outside `allowedFormats` into `skippedUnsupportedURLs`, reads metadata per URL under the URL's security-scoped access (a failed read appends a URL-derived `Track` and sets `alertCenter.lastError = .failedToOpenFile`), saves every `saveBatchSize` tracks, extends `insertionOrder`, calls `onTracksAppended` with the added ids when there are any, registers one undo for the batch, and saves. `clearPlaylist()` empties the active playlist, calls `onPlaylistCleared`, clears the selection and the undo stack, and saves. `removeTrack(_:)` removes the track and its `insertionOrder` entry, calls `onTrackRemoved` when a track was found, registers undo (re-insert at the original index), and saves. `removeTracks(_:)` restricts the set to tracks of the active playlist, returns without notification or undo when nothing matches, removes them, calls `onTracksRemoved`, registers one undo for the batch (tracks and `insertionOrder`), and saves. `playNext(_:afterCurrent:)` re-inserts the track right after the caller-supplied current id (at the front when `nil`), syncs `insertionOrder`, calls `onTrackQueuedNext`, and saves. `applySort` / `restoreInsertionOrder` write the sort state into the `Playlist` and save; `moveTrack(fromOffsets:toOffset:)` reorders with undo; `moveTrack(id:before:)` is the drag-to-reorder entry point (no-op while a column sort is active, when dropped onto itself, or for an unknown id).

**Tabs:** `switchPlaylist(to:)` changes the active index, clears the selection and the undo stack; no-op for the same or an out-of-range index. `newPlaylist(name:)` appends (an empty name becomes the next free `"Playlist N"`), activates it, clears the undo stack, and saves. `renamePlaylist(at:name:)` saves. `deletePlaylist(at:)` calls `onPlaylistDeleted` with the playlist's id, inserts an empty `"Playlist 1"` first when deleting the last playlist, removes it, adjusts the active index (decrement when the deleted index was before it, otherwise clamp), clears the selection and the undo stack, and saves.

**Undo / redo:** `canUndo` / `canRedo` / `undo()` / `redo()` forward to the owned `undoManager`; every undo closure targets the store and saves. Undo and redo closures call none of the notifications.

**File info:** `showFileInfo(trackID:)` looks the track up in the active playlist and calls `alertCenter.presentFileInfo(_:)`; no-op when the id is not in the active playlist.

**Persistence:** `saveState()` writes the playlists through `playlistStore.save` and `activePlaylistIndex` to `hp.activePlaylistIndex`; every mutation above calls it, and `AppState.saveState()` calls it at terminate. `restoreState()`, called at the end of `init`, loads the playlists from the store (migrating the legacy `hp.playlists` UserDefaults blob once and deleting the key), clamps the persisted index into range, marks tracks whose `originalPath` is empty, in the Trash, or missing as `isAccessible = false`, and starts `refreshMetadataIfNeeded()` in a background task. `refreshMetadataIfNeeded()` re-reads metadata for accessible tracks whose `metadataVersion` is below `tagReaderService.currentSchemaVersion` or whose `artworkData` is `nil`, merges the extended fields, and saves when anything changed.

**M3U8:** `writeExport(to:pathStyle:)` writes the active playlist, `writeExport(playlistAt:to:pathStyle:)` the playlist at an index (no-op out of range), both through `M3U8Service`. `importPlaylist(from:)` raises the blocking flag, clears `alertCenter.skippedImportURLs`, sets `alertCenter.lastError = .failedToOpenFile` and returns when the file cannot be read, otherwise creates a new tab named after the file, appends the supported, existing files (skipping the rest into `skippedImportURLs`) with batch saves, and saves.

**Notifications:** the six closures are the only path from the collection to playback; AppState wires each to the matching `PlaybackController.handle…` method (see §5.14). The collection never reads playback state — `playNext(_:afterCurrent:)` takes the current track's id from its caller.

**Xcode 26 beta workaround:** `nonisolated deinit {}` — same pattern as `EQCoordinator` / `AppState` (see §5.8).

---

### 5.17 ArtworkImageCache

**Location:** `Shared/Views/ArtworkImageCache.swift`

**Purpose:** Decode-once album art for the player panel's art view. `PlayerView`'s album art row owns one instance in `@State` and asks it for the image on every render, so the embedded artwork is decoded once per track instead of on every re-render or resize. `@MainActor`; lives in `Shared/Views/` as a view-support type, not a store. `import AppKit` only; does not import HarmoniaCore.

```swift
@MainActor
final class ArtworkImageCache {
    func image(for track: Track?) -> NSImage?
}
```

`image(for:)` returns `nil` when `track` is `nil`, has no `artworkData`, or the data is not a decodable image. It returns the same `NSImage` instance while the track's `id` and `artworkData` are unchanged, and decodes again when either changes.

---

## 6. Integration Layer

These files form the Integration Layer. Three of them are the **only** production files allowed to `import HarmoniaCore` (§6.1, §6.2, §6.3). `HarmoniaEQAdapter` (§6.4) is also placed in the Integration Layer but **does not `import HarmoniaCore` by design** — see §6.4. `MPNowPlayingAdapter` (§6.5) is also Integration Layer but imports the `MediaPlayer` framework instead of `HarmoniaCore`, because it bridges to a system-level macOS surface (Control Center widget, lock screen, AirPods, media keys) rather than to the audio core.

### 6.1 HarmoniaCoreProvider

Constructs real HarmoniaCore services with AVFoundation adapters. Caches the
constructed `HarmoniaCore.PlaybackService` in `sharedCore` so
`makePlaybackService(isProUser:)` and `makeEQService()` operate on the same
audio chain.

```swift
final class HarmoniaCoreProvider: CoreServiceProviding {
    private var sharedCore: HarmoniaCore.PlaybackService?

    func makePlaybackService(isProUser: Bool) -> PlaybackService
    func makeTagReaderService() -> TagReaderService
    func makeLyricsService() -> LyricsService    // returns DefaultLyricsService
    func makeEQService() -> EQService            // closure-binds against sharedCore
    func makeNowPlayingService() -> NowPlayingService    // returns MPNowPlayingAdapter
}
```

### 6.2 HarmoniaPlaybackServiceAdapter

Wraps HarmoniaCore `DefaultPlaybackService`. Maps `CoreError` to `PlaybackError`.

```swift
final class HarmoniaPlaybackServiceAdapter: PlaybackService {
    // All PlaybackService protocol methods
    static func mapCoreError(_ error: CoreError) -> PlaybackError
}
```

Error mapping:

| CoreError | PlaybackError |
|-----------|--------------|
| `.notFound` | `.failedToOpenFile` |
| `.unsupported` | `.unsupportedFormat` |
| `.decodeError` | `.failedToDecode` |
| `.ioError` | `.failedToOpenFile` |
| `.invalidState` | `.invalidState` |
| `.invalidArgument` | `.invalidArgument` |

### 6.3 HarmoniaTagReaderAdapter

Wraps HarmoniaCore `TagReaderPort`. Pure `TagBundle` to `Track` mapping. No AVFoundation.

```swift
final class HarmoniaTagReaderAdapter: TagReaderService {
    func readMetadata(for url: URL) async throws -> Track
    var currentSchemaVersion: Int  // forwarded from TagBundle.currentSchemaVersion
}
```

### 6.4 HarmoniaEQAdapter

Bridges the HarmoniaCore PlaybackService EQ control surface
(`setEQEnabled` / `setEQPreamp` / `setEQBandGains`) to `EQService` via three
closure hooks bound at construction time by `HarmoniaCoreProvider`. **Does
not `import HarmoniaCore`** — closures keep the Core type surface confined
to the provider, which lets `EQServiceTests` verify forward semantics
without crossing the module boundary.

```swift
final class HarmoniaEQAdapter: EQService {
    init(
        setEnabled:   @escaping (Bool)    -> Void,
        setPreamp:    @escaping (Float)   -> Void,
        setBandGains: @escaping ([Float]) -> Void
    )
    // EQService methods forward to the closures.
}
```

Closures are stored as plain `(_) -> Void` (not `@Sendable`). They inherit
MainActor isolation from `HarmoniaCoreProvider.makeEQService()` and capture
the non-Sendable `HarmoniaCore.PlaybackService` without crossing an isolation
boundary, so no Sendable warning is raised. The class declares an explicit
`nonisolated deinit { }` to sidestep the Xcode 26 beta
`swift_task_deinitOnExecutorImpl` TaskLocal teardown crash that fires when
the synthesised deinit on an inferred-MainActor class releases captured
closures. The same pattern is applied to `EQCoordinator`, `AppState`, and the
test-side `FakeEQService` — see §5.8 for the full rationale.

### 6.5 MPNowPlayingAdapter

Bridges `NowPlayingService` to `MPNowPlayingInfoCenter.default()` and `MPRemoteCommandCenter.shared()`. Slice 9-L. Sole `import MediaPlayer` site in HarmoniaPlayer. Constructed once at app launch via `HarmoniaCoreProvider.makeNowPlayingService()`; lives the process lifetime so Bluetooth / media-key / Siri commands work at any moment regardless of current playback state.

```swift
final class MPNowPlayingAdapter: NowPlayingService {
    init()
    // NowPlayingService protocol methods drive nowPlayingInfo and playbackState.
    // The seven supported MPRemoteCommand handlers are registered in init and
    // never unregistered.
}
```

**Pushed nowPlayingInfo keys:** `MPMediaItemPropertyTitle`, `MPMediaItemPropertyArtist`, `MPMediaItemPropertyAlbumTitle`, `MPMediaItemPropertyPlaybackDuration`, `MPMediaItemPropertyArtwork`, `MPNowPlayingInfoPropertyMediaType` (`.audio.rawValue`), `MPNowPlayingInfoPropertyPlaybackRate`, `MPNowPlayingInfoPropertyElapsedPlaybackTime`. `MPNowPlayingInfoCenter.playbackState` mirrors `PlaybackState` via a private mapping (`.playing` / `.paused` / `.stopped` / `.unknown` for `.idle` / `.loading` / `.error`).

**Artwork fallback:** `track.artworkData` is decoded to `NSImage` and wrapped in `MPMediaItemArtwork` using `boundsSize` + `requestHandler`. On nil or decode failure, falls back to `NSImage(named: NSImage.applicationIconName)`. If even the application icon cannot be obtained, the artwork key is skipped silently and the system shows a generic icon.

**Registered MPRemoteCommands:** `playCommand`, `pauseCommand`, `togglePlayPauseCommand`, `nextTrackCommand`, `previousTrackCommand`, `stopCommand`, `changePlaybackPositionCommand`. Each handler returns `.success` or `.commandFailed`.

**Disabled MPRemoteCommands** (so the system widget renders only buttons HarmoniaPlayer responds to): `skipForwardCommand`, `skipBackwardCommand`, `seekForwardCommand`, `seekBackwardCommand`, `changePlaybackRateCommand`, `changeRepeatModeCommand`, `changeShuffleModeCommand`, `enableLanguageOptionCommand`, `disableLanguageOptionCommand`, `ratingCommand`, `likeCommand`, `dislikeCommand`, `bookmarkCommand`.

**App-termination cleanup:** observes `NSApplication.willTerminateNotification` and calls `clear()` so the widget does not retain stale info after app close.

---

## 7. Notification Names

```swift
extension Notification.Name {
    static let openFilePicker         // "harmoniaPlayer.openFilePicker"
    static let renameActivePlaylist   // "harmoniaPlayer.renameActivePlaylist"
    static let bringMainWindowToFront // "harmoniaPlayer.bringMainWindowToFront"
}
```

---

## 8. Persistence

Playlists are persisted as a `playlists.json` file in the app's Application
Support directory, written by `PlaylistCollection.saveState()` through
`FilePlaylistStore` (see `PlaylistStore.swift`). Everything else is
persisted via `UserDefaults` with `hp.` prefix keys.

| Key | Type | Persisted by |
|-----|------|-------------|
| `hp.playlists` | `[Playlist]` (JSON) | **Legacy** — no longer written; `PlaylistCollection.restoreState()` reads it once to migrate into `playlists.json`, then deletes the key |
| `hp.activePlaylistIndex` | `Int` | `PlaylistCollection.saveState()` (every playlist mutation and the terminate-time save-all) |
| `hp.allowDuplicateTracks` | `Bool` | `SettingsStore` (didSet) |
| `hp.volume` | `Float` | `PlaybackController.saveVolume()`, called by `AppState.saveState()` at terminate |
| `hp.selectedLanguage` | `String` | `SettingsStore` (didSet); also written by `HarmoniaPlayerApp.init` on first launch (`"en"`) |
| `hp.repeatMode` | `RepeatMode` (JSON) | `PlaybackController` (didSet) |
| `hp.isShuffled` | `Bool` | `PlaybackController` (didSet) |
| `hp.replayGainMode` | `String` | `SettingsStore` (didSet) |
| `hp.isProUnlocked` | `Bool` | `StoreKitIAPManager` (didSet) |
| `hp.eq.schemaVersion` | `Int` | `EQPersistenceStore.save(_:)` |
| `hp.eq.enabled` | `Bool` | `EQPersistenceStore.save(_:)` |
| `hp.eq.preamp` | `Float` | `EQPersistenceStore.save(_:)` |
| `hp.eq.bands` | `Data` (JSON `[Float]`, 10 elements) | `EQPersistenceStore.save(_:)` |
| `hp.eq.currentPresetName` | `String?` | `EQPersistenceStore.save(_:)` |
| `hp.eq.customPresets` | `Data` (JSON `[EQPreset]`) | `EQPersistenceStore.save(_:)` |
| `hp.lyrics.prefs.<absolute-file-path>[#track=<n>]` | `Data` (JSON `LyricsPreference`) | `DefaultLyricsPreferenceStore.save(_:for:)` |
| `hp.hiddenColumns` | `String` (comma-joined column ids) | `@AppStorage` (`PlaylistView`) |
| `hp.marqueeSpeed` | `Double` (pt/s, default 40) | `@AppStorage` (`SettingsView` / `MarqueeText`) |
| `hp.marqueePause` | `Double` (seconds, default 1.0) | `@AppStorage` (`SettingsView` / `MarqueeText`) |
| `hp.miniPlayerAlwaysOnTop` | `Bool` (default `true`) | `@AppStorage` (`SettingsView` / `MiniPlayerView`) |
| `hp.utilityRowCollapseDelay` | `Double` (seconds, default 3.0; above 10 = never) | `@AppStorage` (`SettingsView` / `PlayerView`) |

**EQ schema versioning (Slice 9-K).** The `hp.eq.*` keys are managed by `EQPersistenceStore` (see §5.6), independent of `AppState.saveState()`. Current schema version is `1`. On `load()`, an absent `hp.eq.schemaVersion` indicates a fresh install — the store stamps version 1 and returns `EQPersistedState.defaults`. A present version is decoded and lifted to the current version via `EQSchemaMigrator.migrate(...)` (see §5.7). Future slices (per-track EQ, user-adjustable Q) bump the version; older builds reading a newer version fall back to defaults rather than corrupting state.

**Lyrics preferences (Slice 9-J).** The `hp.lyrics.prefs.*` keys are managed by `DefaultLyricsPreferenceStore` (see §4.6), independent of `AppState.saveState()`. The key prefix is `hp.lyrics.prefs.` followed by the track's absolute file path, with an optional `#track=<n>` suffix for CUE virtual tracks. The CUE suffix branch is **latent in 9-J** — `Track` does not yet carry a `cueTrackNumber` field, so the key generator currently emits the non-CUE form only; the suffix is activated when CUE-sheet support lands. Preferences are keyed by file path (and CUE track number when applicable), so the same file appearing in playlist A and playlist B uses identical preference. Failures during save (encoder errors) are silently ignored — preferences are best-effort and must not break playback.

**Settings keys (Slice 16-A).** `hp.allowDuplicateTracks`, `hp.selectedLanguage`, and `hp.replayGainMode` are owned by `SettingsStore` (see §5.13), independent of `AppState.saveState()`: restored in the store's `init`, written by each property's `didSet` at change time.

**Playback keys.** `hp.volume`, `hp.repeatMode`, and `hp.isShuffled` are owned by `PlaybackController` (see §5.14): restored in the store's `init`; `hp.repeatMode` and `hp.isShuffled` are written by their properties' `didSet` at change time, while `hp.volume` is written by `saveVolume()`, which `AppState.saveState()` calls at terminate.

**Playlist keys.** The playlists (`playlists.json`) and `hp.activePlaylistIndex` are owned by `PlaylistCollection` (see §5.16): restored in the store's `init` through `restoreState()`, written by `saveState()` on every playlist mutation and at terminate. A tab switch alone does not write the index.

Not persisted: `isPerformingBlockingOperation`, `showPaywall`, `paywallDismissedThisSession`, `shuffleQueue`, `currentTrack`, `playbackState`, `viewPreferences`.

---

## 9. Module Boundaries Summary

```
Views -> AppState (languageBundle, eqCoordinator) + feature stores (AlertCenter, LyricsStore, SettingsStore, PlaybackController, PlaylistCollection)
AppState -> CoreFactory (protocol); constructs the stores and coordinators and wires their closures
PlaylistCollection -> TagReaderService (protocol), FileDropService, PlaylistStore (protocol), UndoManager, AlertCenter, SettingsStore, UserDefaults; conforms to PlaylistContext
PlaybackController -> PlaybackService (protocol), AlertCenter, SettingsStore, PlaylistContext, UserDefaults
LyricsStore -> LyricsService, LyricsPreferenceStore (protocols)
SettingsStore -> IAPManager (protocol), UserDefaults
CoreFactory -> CoreServiceProviding -> HarmoniaCore (via Integration Layer)
Integration Layer -> HarmoniaCore ports + adapters (import HarmoniaCore)
```

`import HarmoniaCore` restricted to: `HarmoniaCoreProvider.swift`, `HarmoniaPlaybackServiceAdapter.swift`, `HarmoniaTagReaderAdapter.swift`.

`import MediaPlayer` restricted to: `MPNowPlayingAdapter.swift` (Slice 9-L).

See [Module Boundaries](module_boundary.md) for complete rules.

---

## 10. Cross-References

- [Architecture](architecture.md)
- [Module Boundaries](module_boundary.md)
- [Implementation Guide (Swift)](implementation_guide_swift.md)
- [Development Guide](development_guide.md)
- [HarmoniaCore Architecture](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/01_architecture.md)
- [HarmoniaCore Services](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/04_services.md)
- [HarmoniaCore Models](https://github.com/OneOfWolvesBilly/HarmoniaCore/blob/main/docs/specs/05_models.md)