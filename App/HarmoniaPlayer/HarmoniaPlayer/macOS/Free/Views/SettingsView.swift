//
//  SettingsView.swift
//  HarmoniaPlayer / macOS / Free / Views
//
//  SPDX-License-Identifier: MIT
//

import SwiftUI
import AppKit

/// Settings window content view (⌘,).
///
/// Binds to `SettingsStore` via `@Environment(SettingsStore.self)` and
/// `@Bindable`; the store persists each setting when it changes.
/// No `import HarmoniaCore`.
/// All UI strings use `NSLocalizedString(bundle: settingsStore.languageBundle)`.
struct SettingsView: View {
    
    @Environment(SettingsStore.self) private var settingsStore

    @AppStorage("hp.marqueeSpeed") private var marqueeSpeed: Double = 40.0
    @AppStorage("hp.marqueePause") private var marqueePause: Double = 1.0
    @AppStorage("hp.miniPlayerAlwaysOnTop") private var alwaysOnTop: Bool = true
    @AppStorage("hp.utilityRowCollapseDelay") private var utilityRowCollapseDelay: Double = 3.0

    // MARK: - Localization helper
    
    private func L(_ key: String) -> String {
        NSLocalizedString(key, bundle: settingsStore.languageBundle, comment: "")
    }
    
    // MARK: - Available languages (implemented language packs)
    
    /// Language options available in the picker.
    /// Each entry is (BCP-47 tag or "system", display name in its own script).
    private let languageOptions: [(id: String, name: String)] = [
        ("en",       "English"),
        ("zh-Hant",  "繁體中文"),
        ("ja",       "日本語"),
    ]
    
    var body: some View {
        @Bindable var settingsStore = settingsStore

        Form {
            Section {
                Toggle(isOn: $settingsStore.allowDuplicateTracks) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("settings_allow_duplicates"))
                        Text(L("settings_allow_duplicates_desc"))
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                }
                .accessibilityIdentifier("allow-duplicates-toggle")
                .accessibilityElement(children: .contain)
            } header: {
                Text(L("settings_section_playlist"))
            }

            Section {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L("settings_utility_row_collapse_delay"))
                        Spacer()
                        Text(utilityRowCollapseDelay > 10
                             ? L("settings_utility_row_collapse_never")
                             : String(format: "%.1f s", utilityRowCollapseDelay))
                            .monospacedDigit()
                            .foregroundStyle(Color.secondary)
                    }
                    Slider(value: $utilityRowCollapseDelay, in: 1...10.5, step: 0.5)
                        .accessibilityIdentifier("utility-row-collapse-delay-slider")
                }

                HStack {
                    Spacer()
                    Button(L("settings_marquee_reset")) {
                        utilityRowCollapseDelay = 3.0
                    }
                    .accessibilityIdentifier("utility-row-collapse-reset-button")
                }
            } header: {
                Text(L("settings_section_player"))
            }

            Section {
                Toggle(isOn: $alwaysOnTop) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("settings_mini_player_always_on_top"))
                        Text(L("settings_mini_player_always_on_top_desc"))
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                }
                .accessibilityIdentifier("always-on-top-toggle")

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L("settings_marquee_speed"))
                        Spacer()
                        Text("\(Int(marqueeSpeed)) pt/s")
                            .monospacedDigit()
                            .foregroundStyle(Color.secondary)
                    }
                    Slider(value: $marqueeSpeed, in: 10...120, step: 5)
                        .accessibilityIdentifier("marquee-speed-slider")
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(L("settings_marquee_pause"))
                        Spacer()
                        Text(String(format: "%.1f s", marqueePause))
                            .monospacedDigit()
                            .foregroundStyle(Color.secondary)
                    }
                    Slider(value: $marqueePause, in: 0...5, step: 0.5)
                        .accessibilityIdentifier("marquee-pause-slider")
                }

                HStack {
                    Spacer()
                    Button(L("settings_marquee_reset")) {
                        marqueeSpeed = 40.0
                        marqueePause = 1.0
                    }
                    .accessibilityIdentifier("marquee-reset-button")
                }
            } header: {
                Text(L("settings_section_mini_player"))
            }

            Section {
                Picker(L("settings_replay_gain_mode"), selection: $settingsStore.replayGainMode) {
                    Text("Off").tag(ReplayGainMode.off)
                    Text("Track").tag(ReplayGainMode.track)
                    Text("Album").tag(ReplayGainMode.album)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("replay-gain-picker")
            } header: {
                Text("ReplayGain")
            }

            Section {
                Picker(L("settings_section_language"), selection: $settingsStore.selectedLanguage) {
                    ForEach(languageOptions, id: \.id) { option in
                        // "System Default" label is intentionally not localized —
                        // it always shows in English so the user can find it after
                        // accidentally switching to an unfamiliar language.
                        if option.id == "system" {
                            Text(L("settings_language_system")).tag(option.id)
                        } else {
                            Text(option.name).tag(option.id)
                        }
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("language-picker")
                .onChange(of: settingsStore.selectedLanguage) {
                    applyLanguageAndRestart(settingsStore.selectedLanguage)
                }
            } header: {
                Text(L("settings_section_language"))
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 420, minHeight: 320)
        .navigationTitle(L("nav_title_settings"))
    }
    
    // MARK: - Private
    
    private func applyLanguageAndRestart(_ lang: String) {
        // Write AppleLanguages so the system menus also switch language.
        if lang == "system" {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([lang], forKey: "AppleLanguages")
        }
        UserDefaults.standard.synchronize()
        
        // Prompt user to restart so the new language takes full effect.
        let alert = NSAlert()
        alert.messageText = "Restart Required"
        alert.informativeText = "HarmoniaPlayer needs to restart to apply the language change."
        alert.addButton(withTitle: "Restart Now")
        alert.addButton(withTitle: "Later")
        
        if alert.runModal() == .alertFirstButtonReturn {
            let url = Bundle.main.bundleURL
            let task = Process()
            task.launchPath = "/usr/bin/open"
            task.arguments = [url.path]
            task.launch()
            NSApplication.shared.terminate(nil)
        }
    }
}
