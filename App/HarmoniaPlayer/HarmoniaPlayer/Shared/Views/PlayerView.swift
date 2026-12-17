//
//  PlayerView.swift
//  HarmoniaPlayer / Shared / Views
//
//  SPDX-License-Identifier: MIT
//
//  PURPOSE
//  -------
//  Right panel of the main window. Displays now-playing information and
//  all transport controls available via click.
//
//  DESIGN NOTES
//  ------------
//  - Each row of the column is its own view that reads only the values it
//    displays, so a position update re-renders the seek row alone, a volume
//    change the volume row alone, and a track change the art, labels, and
//    seek row.
//  - Playback state and transport actions come from `PlaybackController`,
//    observed via `@Environment(PlaybackController.self)` (injected by
//    `HarmoniaPlayerApp`); the empty-playlist checks read
//    `PlaylistCollection` via `@Environment(PlaylistCollection.self)`; the
//    EQ button reads `EQCoordinator` via `@EnvironmentObject`. `AppState` is
//    read only for `languageBundle`.
//  - Album art is decoded from `currentTrack.artworkData` once per track by
//    `ArtworkImageCache` and kept across re-renders and resizes; otherwise a
//    grey rounded-rectangle placeholder with a music note icon is shown.
//  - The utility controls form the column's first row above the album
//    art; only the more button is shown until it is clicked, and the row
//    collapses by itself once the pointer has been off it for
//    `hp.utilityRowCollapseDelay` seconds.
//  - The seek slider in `SeekBarView` uses a local `isSeeking` flag to
//    freeze the displayed position while the user is dragging. On drag end
//    (`editing == false`), `playbackController.seek(to:)` is called with the
//    final slider value. This prevents the slider from jumping back to
//    `currentTime` mid-drag.
//  - Repeat icon changes to `repeat.1` when `repeatMode == .one` to match
//    macOS Music.app convention.
//  - Shuffle button tint changes to `accentColor` when shuffle is active,
//    matching the repeat button convention.
//  - All transport actions are dispatched via
//    `Task { await playbackController.method() }` to satisfy Swift 6
//    concurrency requirements.
//  - No `import HarmoniaCore` — all state access goes through the stores.
//  - All UI strings use `String(localized:bundle:appState.languageBundle)`
//    for runtime language switching support.
//

import SwiftUI
import AppKit

/// Right-panel now-playing and transport controls view.
///
/// Displays:
/// - Utility row: more button, expanding to lyrics, Equalizer, Mini Player
/// - Album art (from metadata) or a placeholder
/// - Track title and artist
/// - Seek slider with current position and total duration
/// - Transport row: Repeat, Previous, Play/Pause, Stop, Next, Shuffle
/// - Playback status label
struct PlayerView: View {

    @Environment(PlaybackController.self) private var playbackController
    @Environment(LyricsStore.self) private var lyricsStore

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
        // Drag-and-drop lyrics attach: a `.lrc` file dropped anywhere on
        // the player panel attaches to the current track. Acceptance is
        // decided by the store (`.lrc` extension + a current track).
        .dropDestination(for: URL.self) { urls, _ in
            var accepted = false
            for url in urls
            where lyricsStore.attachLyricsFile(url, for: playbackController.currentTrack) {
                accepted = true
            }
            return accepted
        }
    }
}

// MARK: - Album Art

/// Album art decoded once per track from `artworkData`, or a grey placeholder.
private struct AlbumArtView: View {

    @Environment(PlaybackController.self) private var playbackController

    /// Keeps the decoded image across re-renders and resizes.
    @State private var cache = ArtworkImageCache()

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
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.secondary.opacity(0.2))
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.25))
                            .foregroundStyle(Color.secondary)
                    }
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: max(8, size * 0.05)))
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityIdentifier("album-art")
    }
}

// MARK: - Metadata

/// Track title and artist labels.
private struct TrackLabelsView: View {

    @EnvironmentObject private var appState: AppState
    @Environment(PlaybackController.self) private var playbackController

    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: appState.languageBundle, comment: "")
    }

    var body: some View {
        VStack(spacing: 4) {
            Text(playbackController.currentTrack?.title ?? L("no_track_playing"))
                .font(.title3)
                .fontWeight(.semibold)
                .lineLimit(1)
                .accessibilityIdentifier("now-playing-title")

            Text(playbackController.currentTrack?.artist ?? "")
                .font(.callout)
                .foregroundStyle(Color.secondary)
                .lineLimit(1)
                .accessibilityIdentifier("now-playing-artist")
        }
    }
}

// MARK: - Seek Slider

/// Progress slider showing current position over total duration.
///
/// Dragging freezes the displayed position via `isSeeking`. On release,
/// seeks to the final drag position.
private struct SeekBarView: View {

    @Environment(PlaybackController.self) private var playbackController

    /// `true` while the user is dragging the seek slider.
    /// Freezes slider position to prevent mid-drag jumps from polling updates.
    @State private var isSeeking = false

    /// The slider value captured at drag-start; updated as the user scrubs.
    @State private var seekValue: Double = 0

    var body: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { isSeeking ? seekValue : playbackController.currentTime },
                    set: { newValue in seekValue = newValue }
                ),
                in: 0...max(playbackController.duration, 1)
            ) { editing in
                if editing {
                    // Drag started — freeze display at current position
                    isSeeking = true
                    seekValue = playbackController.currentTime
                } else {
                    // Drag ended — send final position to AppState
                    isSeeking = false
                    Task { await playbackController.seek(to: seekValue) }
                }
            }
            .accessibilityIdentifier("progress-slider")
            .disabled(playbackController.duration <= 0)

            HStack {
                Text(formatTime(playbackController.currentTime))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
                Spacer()
                Text(formatTime(playbackController.duration))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.secondary)
            }
        }
    }

    /// Formats a `TimeInterval` as `m:ss` (e.g. `3:45`).
    private func formatTime(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }
}

// MARK: - Transport Controls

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

/// Previous, Play/Pause, Stop, Next buttons.
private struct TransportControlsView: View {

    @EnvironmentObject private var appState: AppState
    @Environment(PlaybackController.self) private var playbackController
    @Environment(PlaylistCollection.self) private var playlistCollection

    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: appState.languageBundle, comment: "")
    }

    var body: some View {
        HStack(spacing: 24) {
            Button {
                Task { await playbackController.playPreviousTrack() }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title2)
            }
            .accessibilityIdentifier("previous-button")
            .help(L("help_previous_track"))

            Button {
                Task {
                    if playbackController.playbackState == .playing {
                        await playbackController.pause()
                    } else {
                        await playbackController.play()
                    }
                }
            } label: {
                Image(systemName: playbackController.playbackState == .playing ? "pause.fill" : "play.fill")
                    .font(.title)
            }
            .accessibilityIdentifier("play-pause-button")
            .help(playbackController.playbackState == .playing ? L("help_pause") : L("help_play"))

            Button {
                Task { await playbackController.stop() }
            } label: {
                Image(systemName: "stop.fill")
                    .font(.title2)
            }
            .accessibilityIdentifier("stop-button")
            .help(L("help_stop"))

            Button {
                Task { await playbackController.playNextTrack() }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
            }
            .accessibilityIdentifier("next-button")
            .help(L("help_next_track"))
        }
        .buttonStyle(.plain)
        .disabled(playlistCollection.playlist.tracks.isEmpty)
    }
}

/// Repeat toggle button.
private struct RepeatButtonView: View {

    @EnvironmentObject private var appState: AppState
    @Environment(PlaybackController.self) private var playbackController
    @Environment(PlaylistCollection.self) private var playlistCollection

    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: appState.languageBundle, comment: "")
    }

    var body: some View {
        // Repeat cycles: off → all → one → off
        Button {
            playbackController.cycleRepeatMode()
        } label: {
            Image(systemName: repeatIcon)
                .foregroundStyle(playbackController.repeatMode == .off
                    ? Color.secondary
                    : Color.accentColor)
        }
        .accessibilityIdentifier("repeat-button")
        .help(repeatHelpText)
        .buttonStyle(.plain)
        .disabled(playlistCollection.playlist.tracks.isEmpty)
    }

    /// SF Symbol name for the current repeat mode.
    private var repeatIcon: String {
        switch playbackController.repeatMode {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    /// Tooltip text for the repeat button.
    private var repeatHelpText: String {
        switch playbackController.repeatMode {
        case .off: return L("repeat_off")
        case .all: return L("repeat_all")
        case .one: return L("repeat_one")
        }
    }
}

/// Shuffle toggle button.
private struct ShuffleButtonView: View {

    @EnvironmentObject private var appState: AppState
    @Environment(PlaybackController.self) private var playbackController
    @Environment(PlaylistCollection.self) private var playlistCollection

    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: appState.languageBundle, comment: "")
    }

    var body: some View {
        // Shuffle toggles on/off
        Button {
            playbackController.toggleShuffle()
        } label: {
            Image(systemName: "shuffle")
                .foregroundStyle(playbackController.isShuffled
                    ? Color.accentColor
                    : Color.secondary)
        }
        .accessibilityIdentifier("shuffle-button")
        .help(playbackController.isShuffled ? L("shuffle_on") : L("shuffle_off"))
        .buttonStyle(.plain)
        .disabled(playlistCollection.playlist.tracks.isEmpty)
    }
}

// MARK: - Volume Slider

/// Volume control slider (0.0 – 1.0) with a floating percentage label
/// that appears above the thumb while dragging and fades out after release.
///
/// Label position tracks the thumb: centered on `volume × usable slider width`.
/// Value is snapped to 1 decimal place (e.g. 0.732 → 0.730 = "73.0%").
private struct VolumeSliderView: View {

    @Environment(PlaybackController.self) private var playbackController

    /// Opacity of the volume label bubble. 1.0 while dragging, fades to 0 after release.
    @State private var volumeLabelOpacity: Double = 0

    /// Task that delays hiding the volume label after drag ends.
    @State private var volumeLabelHideTask: Task<Void, Never>? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill")
                .font(.caption)
                .foregroundStyle(Color.secondary)

            // GeometryReader measures the slider's available width so the
            // label can be positioned directly above the current thumb position.
            GeometryReader { geo in
                let thumbEdge: CGFloat = 11   // macOS slider thumb edge inset (~half thumb width)
                let usable = geo.size.width - thumbEdge * 2
                let thumbX = thumbEdge + CGFloat(playbackController.volume) * usable

                ZStack(alignment: .top) {
                    // Volume label bubble — floats above thumb, center-aligned to thumb x
                    Text(volumePercentLabel)
                        .font(.caption2)
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.regularMaterial,
                                    in: RoundedRectangle(cornerRadius: 5))
                        .frame(minHeight: 22)
                        .opacity(volumeLabelOpacity)
                        .position(x: thumbX, y: 0)
                        .animation(.easeOut(duration: 0.15), value: playbackController.volume)

                    // Slider sits below the label
                    Slider(
                        value: Binding(
                            get: { Double(playbackController.volume) },
                            set: { newValue in
                                // Snap to 0.1% steps (0.001 in 0.0–1.0 range)
                                let snapped = Float((newValue * 1000).rounded() / 1000)
                                Task { await playbackController.setVolume(snapped) }
                            }
                        ),
                        in: 0.0...1.0
                    ) { editing in
                        if editing {
                            // Cancel any pending hide and show immediately
                            volumeLabelHideTask?.cancel()
                            withAnimation(.easeIn(duration: 0.1)) {
                                volumeLabelOpacity = 1
                            }
                        } else {
                            // Delay fade-out by 1.5 s after drag ends
                            volumeLabelHideTask = Task {
                                try? await Task.sleep(nanoseconds: 1_500_000_000)
                                guard !Task.isCancelled else { return }
                                await MainActor.run {
                                    withAnimation(.easeOut(duration: 0.4)) {
                                        volumeLabelOpacity = 0
                                    }
                                }
                            }
                        }
                    }
                    .accessibilityIdentifier("volume-slider")
                    .padding(.top, 20) // make room for the label above
                }
            }
            .frame(height: 44) // label height (22) + slider height (~22)

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption)
                .foregroundStyle(Color.secondary)
        }
    }

    /// Volume as a 1-decimal-place percentage string (e.g. "73.0%").
    private var volumePercentLabel: String {
        String(format: "%.1f%%", playbackController.volume * 100)
    }
}

// MARK: - Status Label

/// Current playback state as human-readable text.
private struct StatusLabelView: View {

    @EnvironmentObject private var appState: AppState
    @Environment(PlaybackController.self) private var playbackController
    @Environment(PlaylistCollection.self) private var playlistCollection

    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: appState.languageBundle, comment: "")
    }

    var body: some View {
        Text(statusText)
            .font(.caption)
            .foregroundStyle(Color.secondary)
            .accessibilityIdentifier("playback-status-label")
    }

    /// Human-readable description of `playbackController.playbackState`.
    private var statusText: String {
        // No text when playlist is empty
        guard !playlistCollection.playlist.tracks.isEmpty else { return "" }
        switch playbackController.playbackState {
        case .idle:         return ""
        case .stopped:      return L("status_stopped")
        case .loading:      return L("status_loading")
        case .playing:      return L("status_playing")
        case .paused:       return L("status_paused")
        case .error:        return L("status_stopped")
        }
    }
}

// MARK: - Utility Row

/// First row of the player column: a "more" button at the trailing edge
/// that expands the row leftwards to the lyrics toggle, the Equalizer
/// button, and the Mini Player button, and collapses it again.
///
/// Holds its own expand, hover, and countdown state so that toggling the
/// row re-renders this view alone; `PlayerView` and the album art below it
/// are not re-evaluated.
private struct UtilityRowView: View {

    @EnvironmentObject private var appState: AppState
    @Environment(PlaybackController.self) private var playbackController
    @EnvironmentObject private var eqCoordinator: EQCoordinator
    @Environment(LyricsStore.self) private var lyricsStore
    @Environment(\.openWindow) private var openWindow

    /// `true` while the row shows the lyrics, Equalizer, and Mini Player
    /// buttons; toggled by the "more" button.
    @State private var isExpanded = false

    /// Seconds the pointer must stay off the expanded row before it
    /// collapses on its own; above 10 means never. Set in Settings.
    @AppStorage("hp.utilityRowCollapseDelay") private var collapseDelay: Double = 3.0

    /// `true` while the pointer is over the row; no countdown runs while it is.
    @State private var isHovered = false

    /// Countdown that collapses the row; cancelled whenever the pointer
    /// returns to the row or the row is collapsed by hand.
    @State private var collapseTask: Task<Void, Never>? = nil

    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: appState.languageBundle, comment: "")
    }

    var body: some View {
        HStack(spacing: 8) {
            if isExpanded {
                Group {
                    // Lyrics toggle — disabled when no track is loaded. The
                    // panel handles the no-lyrics empty state with a Recheck
                    // button so users can drop in a sidecar .lrc and refresh
                    // without re-loading the track.
                    Button {
                        lyricsStore.toggleLyrics()
                    } label: {
                        Image(systemName: lyricsStore.showLyrics
                              ? "text.bubble.fill"
                              : "text.bubble")
                            .font(.system(size: 16))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(L("lyrics_toggle"))
                    .accessibilityIdentifier("lyrics-toggle")
                    .disabled(playbackController.currentTrack == nil)

                    // Equalizer — opens the EQ window.
                    // Icon tint reflects EQ enabled state so users see at a
                    // glance whether the EQ chain is active.
                    // Mirrors lyrics-toggle plain-button + .help() pattern.
                    Button {
                        openWindow(id: "equalizer-window")
                    } label: {
                        Image(systemName: "slider.vertical.3")
                            .font(.system(size: 16))
                            .foregroundStyle(eqCoordinator.isEnabled
                                             ? Color.accentColor
                                             : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(L("menu_equalizer"))
                    .accessibilityIdentifier("equalizer-button")

                    // Mini Player — opens the Mini Player window.
                    Button {
                        openWindow(id: "mini-player")
                    } label: {
                        Image(systemName: "rectangle.compress.vertical")
                            .font(.system(size: 16))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(L("menu_mini_player"))
                    .accessibilityIdentifier("mini-player-button")
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // More — expands or collapses the row.
            Button {
                collapseTask?.cancel()
                withAnimation(.easeOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
                if isExpanded && !isHovered {
                    scheduleCollapse()
                }
            } label: {
                Image(systemName: isExpanded
                      ? "ellipsis.circle.fill"
                      : "ellipsis.circle")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more-button")
        }
        // Fixed height: the four 16 pt symbols differ in glyph height
        // (18-22 pt), so without it the row grows on expand and pushes
        // the album art down.
        .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22, alignment: .trailing)
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                collapseTask?.cancel()
            } else if isExpanded {
                scheduleCollapse()
            }
        }
        .onDisappear { collapseTask?.cancel() }
    }

    /// Starts the pointer-away countdown; collapses the row when it ends.
    /// Does nothing when the delay is set to "Never" (above 10 s).
    private func scheduleCollapse() {
        collapseTask?.cancel()
        guard collapseDelay <= 10 else { return }
        collapseTask = Task {
            try? await Task.sleep(for: .seconds(collapseDelay))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                isExpanded = false
            }
        }
    }
}
