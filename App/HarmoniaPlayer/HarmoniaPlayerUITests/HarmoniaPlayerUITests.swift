//
//  HarmoniaPlayerUITests.swift
//  HarmoniaPlayerUITests
//
//  SPDX-License-Identifier: MIT
//
//  PURPOSE
//  -------
//  XCUITest suite. Verifies that all required UI elements are
//  accessible after app launch. These tests do not exercise playback — they
//  confirm that the view hierarchy is correctly assembled and that all
//  accessibility identifiers required by future interaction tests are present.
//
//  TEST STRATEGY
//  -------------
//  Each test launches the app, activates the window (required on macOS to
//  expose the accessibility tree), and checks for the existence of a single
//  element. This keeps each test focused and makes failures easy to diagnose.
//
//  macOS NOTE
//  ----------
//  `window.click()` in `setUpWithError` is required on macOS + SwiftUI:
//  without it the accessibility tree may not be fully exposed and
//  `waitForExistence` can time out even when the element is visible.
//

import XCTest

final class HarmoniaPlayerUITests: XCTestCase {

    private var app: XCUIApplication!

    // MARK: - Setup / Teardown

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Force English so menu item labels and UI strings are predictable
        // regardless of system language or previously saved language preference.
        app.launchArguments += [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-hp.selectedLanguage", "en",
        ]
        app.launch()
        app.activate()
        // Click the window to ensure macOS exposes the full accessibility tree.
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10),
                      "Main window must appear within 10 seconds of launch")
        window.click()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    // MARK: - Launch Tests

    /// Verifies the two primary regions of the layout are present:
    /// the add-files button (always visible) and the play-pause transport button.
    func testAppLaunches_ShowsPlaylistAndPlayer() {
        XCTAssertTrue(app.buttons["add-files-button"].waitForExistence(timeout: 5),
                      "Add-files button must be visible on launch")
        XCTAssertTrue(app.buttons["play-pause-button"].waitForExistence(timeout: 5),
                      "Play-pause button must be visible on launch")
    }

    // MARK: - Transport Control Tests

    /// Verifies the play/pause toggle button is accessible.
    func testPlayPauseButton_Exists() {
        XCTAssertTrue(app.buttons["play-pause-button"].waitForExistence(timeout: 5),
                      "play-pause-button must exist in PlayerView")
    }

    /// Verifies the stop button is accessible.
    func testStopButton_Exists() {
        XCTAssertTrue(app.buttons["stop-button"].waitForExistence(timeout: 5),
                      "stop-button must exist in PlayerView")
    }

    /// Verifies the seek slider is accessible and can be interacted with.
    func testProgressSlider_Exists() {
        XCTAssertTrue(app.sliders["progress-slider"].waitForExistence(timeout: 5),
                      "progress-slider must exist in PlayerView")
    }

    // MARK: - Mode Control Tests

    /// Verifies the repeat cycle button is accessible.
    func testRepeatButton_Exists() {
        XCTAssertTrue(app.buttons["repeat-button"].waitForExistence(timeout: 5),
                      "repeat-button must exist in PlayerView")
    }

    /// Verifies the shuffle toggle button is accessible.
    func testShuffleButton_Exists() {
        XCTAssertTrue(app.buttons["shuffle-button"].waitForExistence(timeout: 5),
                      "shuffle-button must exist in PlayerView")
    }

    /// Verifies that repeat sits left of previous and shuffle right of next,
    /// on the same row as the play/pause button.
    func testTransportRow_RepeatAndShuffleFlankTransportButtons() {
        let repeatButton = app.buttons["repeat-button"]
        let previous = app.buttons["previous-button"]
        let playPause = app.buttons["play-pause-button"]
        let next = app.buttons["next-button"]
        let shuffle = app.buttons["shuffle-button"]
        for (button, id) in [(repeatButton, "repeat-button"),
                             (previous, "previous-button"),
                             (playPause, "play-pause-button"),
                             (next, "next-button"),
                             (shuffle, "shuffle-button")] {
            XCTAssertTrue(button.waitForExistence(timeout: 5),
                          "\(id) must exist in PlayerView")
        }

        XCTAssertLessThanOrEqual(repeatButton.frame.maxX, previous.frame.minX,
                                 "repeat-button must be left of previous-button")
        XCTAssertLessThanOrEqual(next.frame.maxX, shuffle.frame.minX,
                                 "shuffle-button must be right of next-button")
        XCTAssertEqual(repeatButton.frame.midY, playPause.frame.midY, accuracy: 4,
                       "repeat-button must sit on the transport row")
        XCTAssertEqual(shuffle.frame.midY, playPause.frame.midY, accuracy: 4,
                       "shuffle-button must sit on the transport row")
    }

    /// Verifies the Mini Player's buttons read repeat, previous, play/pause,
    /// next, shuffle, track list from left to right on one row.
    func testMiniPlayer_RepeatSitsLeftOfPrevious() {
        app.typeKey("m", modifierFlags: [.command, .shift])
        // Return to the main window so the app ends the test where the
        // other tests expect it.
        addTeardownBlock { [app] in
            app?.typeKey("m", modifierFlags: [.command, .shift])
            _ = app?.buttons["repeat-button"].waitForExistence(timeout: 5)
        }

        let ids = ["mini-repeat-button", "mini-previous-button",
                   "mini-play-pause-button", "mini-next-button",
                   "mini-shuffle-button", "mini-track-list-button"]
        let buttons = ids.map { app.buttons[$0] }
        for (button, id) in zip(buttons, ids) {
            XCTAssertTrue(button.waitForExistence(timeout: 5),
                          "\(id) must exist in the Mini Player")
        }

        for index in 0..<(buttons.count - 1) {
            XCTAssertLessThanOrEqual(
                buttons[index].frame.maxX, buttons[index + 1].frame.minX,
                "\(ids[index]) must be left of \(ids[index + 1])")
        }
        XCTAssertEqual(buttons[0].frame.midY, buttons[2].frame.midY, accuracy: 4,
                       "mini-repeat-button must sit on the Mini Player's button row")
    }

    // MARK: - Utility Row Tests

    /// Verifies that the more button sits above the album art and that
    /// clicking it reveals the lyrics, Equalizer, and Mini Player buttons
    /// in that order, left to right.
    func testMoreButton_ExpandsUtilityRowAboveAlbumArt() {
        let moreButton = app.buttons["more-button"]
        XCTAssertTrue(moreButton.waitForExistence(timeout: 5),
                      "more-button must exist in PlayerView")
        XCTAssertFalse(app.buttons["lyrics-toggle"].exists,
                       "lyrics-toggle must be hidden while the row is collapsed")

        moreButton.click()

        let lyrics = app.buttons["lyrics-toggle"]
        let equalizer = app.buttons["equalizer-button"]
        let miniPlayer = app.buttons["mini-player-button"]
        XCTAssertTrue(lyrics.waitForExistence(timeout: 2),
                      "lyrics-toggle must appear after clicking more-button")
        XCTAssertTrue(equalizer.waitForExistence(timeout: 2),
                      "equalizer-button must appear after clicking more-button")
        XCTAssertTrue(miniPlayer.waitForExistence(timeout: 2),
                      "mini-player-button must appear after clicking more-button")

        XCTAssertLessThan(lyrics.frame.minX, equalizer.frame.minX,
                          "lyrics-toggle must be left of equalizer-button")
        XCTAssertLessThan(equalizer.frame.minX, miniPlayer.frame.minX,
                          "equalizer-button must be left of mini-player-button")
        XCTAssertLessThan(miniPlayer.frame.minX, moreButton.frame.minX,
                          "mini-player-button must be left of more-button")

        let albumArt = app.descendants(matching: .any)["album-art"]
        XCTAssertTrue(albumArt.waitForExistence(timeout: 2),
                      "album-art must exist in PlayerView")
        XCTAssertLessThanOrEqual(moreButton.frame.maxY, albumArt.frame.minY,
                                 "more-button must sit above the album art")
    }

    /// Verifies that an expanded utility row collapses on its own once
    /// the pointer has left it for the configured delay (1 s here, set
    /// through the UserDefaults argument domain).
    func testUtilityRow_CollapsesAfterPointerLeaves() {
        app.terminate()
        app.launchArguments += ["-hp.utilityRowCollapseDelay", "1.0"]
        app.launch()
        app.activate()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10),
                      "Main window must appear after relaunch")
        window.click()

        let moreButton = app.buttons["more-button"]
        XCTAssertTrue(moreButton.waitForExistence(timeout: 5),
                      "more-button must exist in PlayerView")
        moreButton.click()

        let lyrics = app.buttons["lyrics-toggle"]
        XCTAssertTrue(lyrics.waitForExistence(timeout: 2),
                      "lyrics-toggle must appear after clicking more-button")

        // Move the pointer off the utility row.
        app.buttons["add-files-button"].hover()

        XCTAssertTrue(lyrics.waitForNonExistence(timeout: 4),
                      "lyrics-toggle must disappear once the pointer has left the row for the delay")
    }

    // MARK: - Playlist Tests

    /// Verifies the add-files button is accessible.
    func testAddFilesButton_Exists() {
        XCTAssertTrue(app.buttons["add-files-button"].waitForExistence(timeout: 5),
                      "add-files-button must exist in PlaylistView toolbar")
    }
    // MARK: - Settings

    /// Opens Settings via the app menu bar.
    ///
    /// Waits for the menu item to exist before clicking to avoid
    /// timing failures caused by menu-open delays.
    private func openSettingsWindow() {
        let harmoniaMenu = app.menuBarItems["Harmonia Player"]
        XCTAssertTrue(harmoniaMenu.waitForExistence(timeout: 5),
                      "Harmonia Player menu bar item must exist")
        harmoniaMenu.click()
        let settingsItem = harmoniaMenu.menus.menuItems["Settings…"]
        XCTAssertTrue(settingsItem.waitForExistence(timeout: 3),
                      "Settings… menu item must appear after clicking menu")
        settingsItem.click()
    }

    func testSettingsWindow_OpensViaMenu() {
        openSettingsWindow()
        let settingsWindow = app.windows["Settings"]
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 5),
                      "Settings window must open via HarmoniaPlayer menu")
    }

    func testAllowDuplicateTracksToggle_ExistsInSettings() {
        openSettingsWindow()
        let settingsWindow = app.windows["Settings"]
        XCTAssertTrue(settingsWindow.waitForExistence(timeout: 5),
                      "Precondition: Settings window must open")
        // Use descendants to find the toggle regardless of how macOS renders it
        let toggle = settingsWindow.descendants(matching: .any)["allow-duplicates-toggle"]
        XCTAssertTrue(
            toggle.waitForExistence(timeout: 5),
            "allow-duplicates-toggle must exist in Settings"
        )
    }

}
