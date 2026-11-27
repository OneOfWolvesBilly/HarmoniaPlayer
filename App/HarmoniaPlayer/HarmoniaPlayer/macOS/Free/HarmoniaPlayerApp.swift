//
//  HarmoniaPlayerApp.swift
//  HarmoniaPlayer / macOS Free
//
//  SPDX-License-Identifier: MIT
//
//  Application entry point for macOS Free version.
//


import SwiftUI

@main
struct HarmoniaPlayerApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    init() {
        // Crash-on-exception policy. By default AppKit catches an exception
        // raised on the main thread inside the run loop and keeps running;
        // Cocoa is not exception-safe, so what survives is a corrupted
        // process that can be neither used nor quit. With this default
        // registered, such an exception terminates the process and macOS
        // writes a crash report. AppKit reads the value from user defaults
        // when the exception occurs; an Info.plist entry has no effect.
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

        // Close any MiniPlayer window restored by State Restoration.
        // MiniPlayer must only be opened explicitly by the user (⌘M or menu),
        // never auto-restored on launch.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didFinishLaunchingNotification,
            object: nil,
            queue: .main
        ) { _ in
            NSApp.windows
                .first { windowMatchesScene($0, id: "mini-player") }?
                .close()
        }

        // Exclusivity, enforced at the window level in both directions: the
        // main window and the Mini Player are two modes of one player
        // surface, so whichever of the two becomes key closes the other.
        // Entry points (Window menu, player toolbar ⋯ menu, Dock) therefore
        // only ever open a window — the closing rule lives here, once, and
        // every current or future entry point obeys it automatically.
        //
        // Duplicate Window-menu entries are removed declaratively by
        // .commandsRemoved() on each Window scene (build time), not here, so
        // the menu never renders them and there is no flicker.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let window = notification.object as? NSWindow else { return }

            if windowMatchesScene(window, id: "main") {
                NSApp.windows
                    .filter { windowMatchesScene($0, id: "mini-player") }
                    .forEach { $0.close() }
            } else if windowMatchesScene(window, id: "mini-player") {
                NSApp.windows
                    .filter { windowMatchesScene($0, id: "main") }
                    .forEach { $0.close() }
            }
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
                // and PlaylistView (`@Environment(AlertCenter.self)` crashes
                // at first read if nothing is injected). The other scenes'
                // subtrees do not read alert state and take no injection.
                .environment(appState.alertCenter)
                // Lyrics store — required by ContentView, PlayerView, and
                // LyricsPanel. The other scenes' subtrees do not read lyrics
                // state and take no injection.
                .environment(appState.lyricsStore)
                // Settings store — required by PaywallView (presented as a
                // sheet from ContentView) and PlaylistView. The Equalizer and
                // File Info subtrees read the string bundle only through
                // AppState's forwarder and take no injection.
                .environment(appState.settingsStore)
                // Playback controller — required by ContentView, PlayerView,
                // LyricsPanel, and PlaylistView.
                .environment(appState.playbackController)
                // Playlist collection — required by PlaylistView and PlayerView.
                .environment(appState.playlistCollection)
                // EQ coordinator — required by PlayerView's EQ toolbar button,
                // which reads `isEnabled` directly.
                .environmentObject(appState.eqCoordinator)
                .frame(minWidth: 620, minHeight: 480)
                .focusedSceneObject(appState)
                .ignoresSafeArea()
                // Hand the open-window action and the state container to
                // the app delegate. openWindow lets a Dock click recreate
                // the main window after it has been closed; appState
                // receives the system sleep/wake notifications the
                // delegate observes. Captured here because SwiftUI does
                // not populate @Environment values during App.init.
                .onAppear {
                    appDelegate.openWindow = openWindow
                    appDelegate.appState = appState
                }
                // v0.1 frozen: Pro UI hidden. Re-enable in v0.2.
                // .task {
                //     await appState.refreshEntitlements()
                // }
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
        // Opened via Window → Mini Player (⌘M).
        Window("Mini Player", id: "mini-player") {
            MiniPlayerView()
                .environmentObject(appState)
                .environment(appState.playbackController)
                // Playlist collection and settings store — the picker, the
                // track list, the tier check, and the string bundle.
                .environment(appState.playlistCollection)
                .environment(appState.settingsStore)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.topTrailing)
        .windowStyle(.hiddenTitleBar)
        .defaultLaunchBehavior(.suppressed)
        .commandsRemoved()

        // Equalizer — single-instance floating utility window
        // (Slice 9-K). Opened via Window → Equalizer (⌘⌥E).
        // Singleton: same `id` reused on each open call.
        // `.defaultLaunchBehavior(.suppressed)` mirrors Mini Player
        // and File Info so the window is never auto-restored at
        // launch — only opens in response to an explicit user action.
        Window("Equalizer", id: "equalizer-window") {
            EQWindow()
                .environmentObject(appState)
        }
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
        .commandsRemoved()

        // File Info — independent, non-modal window identified by Track.ID.
        // Opened via ContentView's .onChange(of: alertCenter.fileInfoTrack).
        // Multiple File Info windows can coexist; each is keyed by its track's ID.
        // `.defaultLaunchBehavior(.suppressed)` mirrors Mini Player: File Info
        // windows are never auto-restored on launch; they only open in response
        // to an explicit user action (⌘I or right-click → Get Info).
        WindowGroup(for: Track.ID.self) { $trackID in
            if let trackID {
                FileInfoView(trackID: trackID)
                    .environmentObject(appState)
                    // Playlist collection — the track lookup by id.
                    .environment(appState.playlistCollection)
            } else {
                EmptyView()
            }
        }
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)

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

/// SwiftUI derives the AppKit window identifier from the scene id as
/// "{id}-AppWindow-{n}", so scene-window matching must accept both the bare
/// id and the derived form.
private func windowMatchesScene(_ window: NSWindow, id: String) -> Bool {
    guard let raw = window.identifier?.rawValue else { return false }
    return raw == id || raw.hasPrefix(id + "-")
}
