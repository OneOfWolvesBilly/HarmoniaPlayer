# HarmoniaPlayer User Guide

Complete guide for using HarmoniaPlayer on macOS.

---

## Table of Contents

1. [Installation](#installation)
2. [Getting Started](#getting-started)
3. [Adding Music](#adding-music)
4. [Playback Control](#playback-control)
5. [Playlists](#playlists)
6. [File Info](#file-info)
7. [Lyrics](#lyrics)
8. [Mini Player](#mini-player)
9. [Settings](#settings)
10. [Keyboard Shortcuts](#keyboard-shortcuts)
11. [Troubleshooting](#troubleshooting)
12. [FAQ](#faq)
13. [Getting Help](#getting-help)

---

## Installation

### Requirements

- macOS 15.6 or later
- ~100 MB free disk space

### Install

Harmonia Player (Free) is available on the
[Mac App Store](https://apps.apple.com/tw/app/harmonia-player/id6781963866?mt=12).
To build from source instead, see
[README.md](../README.md#build-from-source).

---

## Getting Started

### First Launch

1. Open HarmoniaPlayer
2. If you see a security warning:
   - Open **System Settings → Privacy & Security**
   - Click **"Open Anyway"** next to HarmoniaPlayer

### Main Window

```
┌─────────────────────────────────────────────────────────────┐
│ File   Edit   Playback   Window   Help                      │
├─────────────────────────────────────────────────────────────┤
│  Playlist 1  │  Playlist 2  │  +                            │  ← playlist tabs
├─────────────────────────────────────────────────────────────┤
│  [Album Art]   Track Title — Artist                         │
│                Album Name                                    │
│                ━━━━━●━━━━━━━━━━━━ 1:23 / 3:45                │
│                [⏮] [▶] [⏹] [⏭]   🔀  🔁   🔊 ─────●────      │
├─────────────────────────────────────────────────────────────┤
│  #  Title          Artist        Album       Duration  ...  │
│  1  Song A         Artist X      Album Y     3:45           │
│  2  Song B         Artist Z      Album W     2:58           │
│     ...                                                      │
└─────────────────────────────────────────────────────────────┘
```

### Interface overview

- **Playlist tabs (top):** switch between playlists; click `+` to create a new one
- **Now Playing area:** a more button (…) above the artwork that expands to lyrics, Equalizer, and Mini Player buttons and folds back up a few seconds after the pointer leaves it (adjustable in Settings → Now Playing); album artwork, track info, progress bar, transport controls with repeat on the left and shuffle on the right, volume
- **Playlist table (bottom):** your tracks with customisable columns; drag rows to reorder, click column headers to sort

---

## Adding Music

### Drag and drop

Drag files or entire folders from Finder into the playlist area. Directories
are scanned recursively — all supported audio files inside are added.

### File menu / shortcut

- **File → Add Files…** or press **`⌘O`**
- Select one or more files, click **Open**

### Supported formats (v1.0.0 Free)

HarmoniaPlayer v1.0.0 supports these audio formats:

- **MP3** — MPEG-1/2 Layer 3
- **AAC / M4A** — Advanced Audio Coding
- **ALAC** — Apple Lossless
- **WAV** — Waveform Audio
- **AIFF** — Audio Interchange File Format

Files in other formats (including FLAC, DSF, DFF) are skipped at import time
and listed in the "Unsupported Format" alert. Support for FLAC and DSD is
planned for v2.0.0 (Pro).

### Duplicate handling

By default, dropping a file that is already in the current playlist shows an
"Already in Playlist" alert listing the skipped files. You can allow
duplicates in **Settings → Playlist** if you prefer.

---

## Playback Control

### Playing a track

- **Double-click** any track in the playlist, or
- Select a track and press **`Space`** / click **Play**

### Transport controls

| Control | Action | Shortcut |
|---------|--------|----------|
| ⏮ | Previous track | `⌘←` |
| ▶ / ⏸ | Play / Pause | `Space` |
| ⏹ | Stop | `⌘.` |
| ⏭ | Next track | `⌘→` |
| — | Seek forward 5 s | `⌥⌘→` |
| — | Seek backward 5 s | `⌥⌘←` |

When a track ends, behaviour depends on the current repeat mode.

### Repeat & Shuffle

- **Repeat** (`⌘R`) cycles through three modes:
  - **Off:** advance to next track; stop after the last track
  - **Repeat All:** advance; loop from last to first
  - **Repeat One:** replay the current track indefinitely
- **Shuffle** (`⌘S`) toggles random-order playback within the active playlist

The repeat button sits at the left end of the transport controls and the
shuffle button at the right end; each is highlighted while its mode is on.

### Progress bar

Click or drag the progress bar to seek. The time on the left is the current
position; the time on the right is the total duration.

### Volume

Use the volume slider in the Now Playing area (or drag it) to adjust output
level. A percentage label appears while you drag. Volume is saved across
app launches.

### ReplayGain

If your files have ReplayGain tags embedded, HarmoniaPlayer can apply them
to normalise loudness between tracks or albums. Choose the mode in
**Settings → ReplayGain:**

- **Off** — no adjustment (default)
- **Track** — apply per-track gain
- **Album** — apply album-level gain for consistent album playback

### Sleep and wake

If music is playing when your Mac goes to sleep (for example when you close
the lid), playback resumes automatically from where it was interrupted as
soon as the Mac wakes and you log back in. The main window, the Mini
Player, and Control Center all stay in sync with the resumed playback. If
playback was paused or stopped before sleep, it stays that way after wake.

---

## Playlists

HarmoniaPlayer supports **multiple playlists** shown as tabs at the top
of the window. All playlists are saved automatically as you change them
and restored on next launch.

### Create, rename, delete

- **New playlist:** **File → New Playlist**, or right-click the tab bar's empty area → New Playlist
- **Rename:** double-click the tab name, or **File → Rename Playlist**
- **Delete:** right-click the tab → Delete, or **File → Delete Playlist**

### Playlist tab context menu

Right-click a playlist tab for:

- **Rename** — start inline rename of the tab name
- **Export Playlist…** — save this playlist as an M3U8 file; a checkbox
  offers relative paths (useful for sharing or USB drives)
- **Delete** — remove this playlist
- **New Playlist** — create a new playlist and immediately start renaming it
- **Import Playlist…** — open an M3U8 file as a new playlist tab

Right-clicking a non-active tab still targets that tab — for example,
Export Playlist… exports the tab you clicked, not the currently active one.

### Tab bar empty-area context menu

Right-click the empty area of the tab bar (beyond the last tab) for:

- **New Playlist** — create a new playlist and immediately start renaming it
- **Import Playlist…** — open an M3U8 file as a new playlist tab

### Track operations

Right-click a track for the context menu:

- **Play** — start playback from this track
- **Play Next** — move this track to play right after the current one
- **Get Info** — open the File Info panel (⌘I)
- **Remove from Playlist** — delete the track from this playlist

Or use the mouse:

- **Drag** rows to reorder

### Sorting columns

Click a column header to sort. Click again to reverse. A "Restore order"
button in the toolbar returns the playlist to the order you added files.

Available columns: Title, Artist, Album, Album Artist, Year, Track #,
Disc #, Genre, Composer, BPM, Comment, Bitrate, Sample Rate, Channels,
File Size, File Format, Duration.

Columns can be shown/hidden and reordered via the column header menu.

### Undo / Redo

Playlist operations (add, remove, move) support undo:

- **`⌘Z`** — undo
- **`⌘⇧Z`** — redo

Up to the most recent 10 operations are remembered.

### M3U8 import / export

- **File → Export Playlist…** saves the active playlist as an `.m3u8` file.
  You can choose between absolute or relative paths when exporting.
- **File → Import Playlist…** loads an `.m3u8` file as a new playlist tab.
  Files that no longer exist at the referenced path are skipped with a
  warning alert.

---

## File Info

Select a track and press **`⌘I`** (or right-click → Get Info) to open the
File Info window, showing:

- **Artwork:** embedded album artwork, with pixel dimensions
- **Tags:** Title, Artist, Album, Album Artist, Composer, Genre, Year,
  Track / Disc numbers, BPM, Comment, ReplayGain values
- **Technical info:** bitrate, sample rate, channel count, file size,
  file format
- **Source URLs:** files downloaded from the web have their
  `kMDItemWhereFroms` source URLs shown, each in full on its own row
  (read-only, selectable for copying)

File Info is a standalone window: it is resizable, draggable, and does
not block the main window, so you can keep playing music and continue
using the app while it is open. You can also open multiple File Info
windows at once (one per track) to compare tracks side by side. Close
each window with **`⌘W`** or the window's close button.

---

## Lyrics

Click the **more button (…)** above the album artwork, then the
**speech-bubble button** that appears, to open the Lyrics panel (it slides
in as a third column). The speech-bubble button is disabled when no track
is loaded.

### Where lyrics come from

- **Embedded lyrics** — USLT tags inside the audio file (read
  automatically)
- **Sidecar `.lrc` file** — a file next to the audio file named after it
  (e.g. `song.lrc` for `song.mp3`; a `Lyrics/` subfolder also works)

When both are available, the panel shows a **Source** switch. For
embedded lyrics with multiple language variants, a **Language** menu
appears. For `.lrc` files, an **Encoding** menu lets you pick the
character encoding manually if the automatic detection guesses wrong
(Auto, UTF-8, GB18030, Big5, Shift-JIS).

LRC timestamps like `[01:23.45]` are stripped — lyrics are shown as
plain full text.

### Adding lyrics by drag and drop

Drag a `.lrc` file from Finder onto the Now Playing area (or onto the
open Lyrics panel) to attach it to the current track:

- The file is **copied** next to the audio file as `<track name>.lrc`,
  so it stays with your music and survives relaunch.
- The lyrics panel opens immediately with the new content — playback is
  never interrupted.
- If the track already has an `.lrc` lyrics file, HarmoniaPlayer asks
  before replacing it.
- Only `.lrc` files are accepted, and a track must be loaded.

If the audio file's folder is not writable (for example a read-only
volume), an alert explains that the lyrics file could not be copied.

### No lyrics showing?

The panel shows "No lyrics available" with a **Recheck** button. If you
just placed a `.lrc` file next to the audio file yourself, click
**Recheck** to pick it up without re-loading the track — or simply drag
the file onto the app as described above.

---

## Mini Player

Open a compact floating player window via **Window → Mini Player**
(**`⇧⌘M`** — press again to switch back to the main window) or the Mini
Player button in the Now Playing area's expanded more row. The Mini Player:

- Shows the current track title and artist with a marquee scroll for long names
- Provides repeat, previous, play / pause, next, and shuffle controls in the
  same left-to-right order as the main window, followed by a track list button
- Can be set to float above other windows (**Settings → Mini Player → Always on Top**)
- Has adjustable scroll speed and pause length for the marquee text

Close the Mini Player to return focus to the main window.

---

## Settings

Open via **Harmonia Player → Settings…** or **`⌘,`**. The window opens
showing every section and can be resized freely; it remembers its size
and position.

### Playlist

- **Allow duplicate tracks** — by default, dropping a file already in the
  playlist is skipped. Enable to allow duplicates.

### Now Playing

- **Collapse more controls after** — how long the expanded more row stays
  open once the pointer leaves it (1–10 s, default 3 s; drag to the far
  right for Never). **Reset to Defaults** restores 3 s.

### Mini Player

- **Always on top** — floating window stays above other apps
- **Marquee speed / pause** — adjust how fast the track title scrolls
  when it's too long to fit

### ReplayGain

- Choose **Off / Track / Album** (see [Playback Control](#playback-control))

### Language

Choose the UI language: **System (follow macOS)**, **English**, **繁體中文**,
or **日本語**. Changing the language requires a restart.

---

## Keyboard Shortcuts

### Playback

| Shortcut | Action |
|----------|--------|
| `Space` | Play / Pause |
| `⌘.` | Stop |
| `⌘→` | Next track |
| `⌘←` | Previous track |
| `⌥⌘→` | Seek forward 5 s |
| `⌥⌘←` | Seek backward 5 s |
| `⌘R` | Cycle repeat mode |
| `⌘S` | Toggle shuffle |

### Playlist & File

| Shortcut | Action |
|----------|--------|
| `⌘O` | Add files |
| `⌘I` | Show File Info for selected track |
| `⌘Z` | Undo |
| `⌘⇧Z` | Redo |

### Window

| Shortcut | Action |
|----------|--------|
| `⌘M` | Minimize |
| `⇧⌘M` | Switch between main window and Mini Player |
| `⌥⌘E` | Open Equalizer |
| `⌘,` | Open Settings |
| `⌘Q` | Quit |

The **Window → Main Window** menu item reopens the main window if it has been closed.

---

## Troubleshooting

### "File not found" alert at launch

A file in your saved playlist has been moved, renamed, or deleted since it
was added. The inaccessible track stays in the playlist but is marked as
unavailable — remove it, or put the file back at its original location.

### "Unsupported Format" alert when adding files

The file's format is not supported in v1.0.0. Free formats are MP3, AAC,
ALAC, WAV, AIFF. Formats like FLAC and DSD are planned for v2.0.0 (Pro).
Convert the file to a supported format, or wait for Pro.

### "Already in Playlist" alert

The dropped file is already in the current playlist. Either:
- Accept the skip (default behaviour), or
- Enable **Settings → Playlist → Allow duplicate tracks** if you want the
  file added again

### No sound

Check in order:

1. **System volume** — click the speaker in the menu bar; make sure it's
   not muted
2. **Output device** — System Settings → Sound → Output; select the correct
   device
3. **HarmoniaPlayer volume** — the slider in the Now Playing area might be
   at zero
4. **Try a different file** — if only one file is silent, that file may be
   corrupted

### Playback stutters or cracks

1. **High CPU load** — close other apps; check Activity Monitor
2. **Very high sample rate** — 192 kHz files may struggle on older Macs;
   try 44.1 or 48 kHz files
3. **External drive** — slow drives can cause dropouts; try copying the
   file to the internal drive

### App won't open due to macOS security

If you see *"HarmoniaPlayer cannot be opened because it is from an
unidentified developer"*:

1. Open **System Settings → Privacy & Security**
2. Scroll to the **Security** section
3. Click **"Open Anyway"** next to the HarmoniaPlayer message
4. Confirm **Open** in the dialog

### Playlists didn't restore

Playlists, the volume, the selected playlist tab, and settings are saved
as you change them, so they are kept even if the app was force-quit or
crashed. Tracks are stored via macOS bookmarks, so a playlist survives
relaunch even if the files move — as long as macOS can still resolve the
bookmark.

### The app quit unexpectedly

If an internal error occurs, HarmoniaPlayer quits immediately instead of
continuing in a broken state (one with no windows, unresponsive menus, or
a ⌘Q that does nothing). macOS shows an "unexpectedly quit" dialog and
writes a crash report, which you can find in **Console → Crash Reports**
or in `~/Library/Logs/DiagnosticReports`. Your playlists, the volume, the
selected playlist tab, repeat and shuffle modes, and settings are saved
as you change them, so they are restored at the next launch.
Relaunch the app and, if it happens again, please
[report a bug](#report-a-bug) with the crash report attached.

---

## FAQ

**Is HarmoniaPlayer free?**
Yes. v1.0.0 (Free tier) is free and open source (MIT). v2.0.0 will add a Pro
tier via a one-time in-app purchase for additional formats and features.

**What's the difference between Free and Pro?**
- **Free (v1.0.0):** MP3, AAC, ALAC, WAV, AIFF + all playback, playlist,
  metadata-reading, static lyrics display (from embedded USLT tags or
  sidecar `.lrc` files, shown as full text), and UI features
- **Pro (v2.0.0, planned):** adds FLAC and DSD playback, tag editing,
  time-synchronised (line-by-line) lyrics, gapless playback

**Is my music uploaded anywhere?**
No. HarmoniaPlayer is completely offline. All music stays on your Mac.
The app does not make any network calls for audio content.

**Can I edit tags?**
Not in v1.0.0 — tags are read-only. Tag editing is planned for v2.0.0.

**Does it support lyrics?**
Yes — static lyrics from embedded USLT tags or a sidecar `.lrc` file next
to the audio file are shown in the Lyrics panel as full text, and you can
attach an `.lrc` by dragging it onto the Now Playing area (see
[Lyrics](#lyrics)). Time-synchronised (line-by-line) lyrics are planned
for v2.0.0 (Pro).

**Does it support gapless playback?**
Not in v1.0.0. Gapless playback is planned for v2.0.0 (Pro).

**Does it support streaming services?**
No. HarmoniaPlayer plays local files only.

**Where does HarmoniaPlayer store my data?**
Playlists are stored as a `playlists.json` file in the app's Application
Support directory. Settings, language, volume, and similar preferences are
stored in macOS UserDefaults (standard app preferences storage). Audio files
themselves stay wherever you put them — HarmoniaPlayer just remembers
where they are via macOS security-scoped bookmarks.

**What macOS version do I need?**
macOS 15.6 or later.

---

## Getting Help

### Report a bug

1. Visit [GitHub Issues](https://github.com/OneOfWolvesBilly/HarmoniaPlayer/issues)
2. Click **New Issue**
3. Include:
   - What you did
   - What happened vs what you expected
   - macOS version
   - HarmoniaPlayer version
   - The crash report, if the app quit unexpectedly (Console → Crash
     Reports, or `~/Library/Logs/DiagnosticReports`)

### Request a feature

1. Visit [GitHub Discussions](https://github.com/OneOfWolvesBilly/HarmoniaPlayer/discussions)
2. Click **New Discussion** → **Ideas**
3. Describe what you'd like

### Contact

- **Email:** [harmonia.audio.project@gmail.com](mailto:harmonia.audio.project@gmail.com)
- **GitHub:** [@OneOfWolvesBilly](https://github.com/OneOfWolvesBilly)
- **Repository:** [HarmoniaPlayer](https://github.com/OneOfWolvesBilly/HarmoniaPlayer)