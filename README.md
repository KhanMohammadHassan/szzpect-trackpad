<p align="center">
  <img src="docs/screenshots/app-icon.png" width="112" height="112" alt="szzpect trackpad icon" />
</p>

<h1 align="center">szzpect trackpad</h1>

<p align="center">
  <strong>Hold Option (⌥) to turn your MacBook Force Touch trackpad into an instant Control Surface &amp; Screen Annotator — release to return to normal.</strong>
</p>

<p align="center">
  <a href="https://github.com/KhanMohammadHassan/szzpect-trackpad/releases/latest">
    <img src="https://img.shields.io/badge/Download_DMG-v0.6.0-007AFF?style=for-the-badge&logo=apple&logoColor=white" alt="Download DMG" />
  </a>
  &nbsp;
  <img src="https://img.shields.io/badge/macOS-14%2B_(Apple_Silicon_arm64)-black?style=for-the-badge" alt="macOS 14+ Apple Silicon" />
  &nbsp;
  <img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT License" />
</p>

<p align="center">
  <img src="docs/demo/szzpect-demo.gif" width="760" alt="szzpect trackpad 18-second demo" />
</p>
<p align="center">
  <sub>18-second sequence rendered directly from the app's real SwiftUI HUD views · <a href="docs/demo/szzpect-demo-1080p.mp4">Watch 1080p MP4</a></sub>
</p>

- **Zero-interference transient mode:** Hardware cursor locks while you hold `⌥`; releasing instantly restores normal trackpad behavior.
- **Tactile & eyes-free:** Real Taptic Engine Force Touch feedback (`MTActuator*`), stereo procedural writing sound, and `0.0%` idle CPU.
- **100% free, open-source, zero dependencies:** Native Swift/AppKit/SwiftUI (`macOS 14+`, Apple Silicon `arm64`, MIT License).

---

## Installation & Security (Unsigned Open-Source Build)

Because **szzpect trackpad** is a free student open-source project without a \$99/yr Apple Developer ID certificate yet, macOS Gatekeeper warns on first launch of downloaded binaries. **You are encouraged to inspect or compile the Swift source yourself** before running.

### Option 1 — Drag-and-Drop DMG (Fastest)
1. Download **`szzpect-trackpad.dmg`** from the **[Latest Release](https://github.com/KhanMohammadHassan/szzpect-trackpad/releases/latest)**.
2. Drag **`szzpect trackpad`** into **`Applications`**.
3. Open it via **Right-click → Open → Open**, or clear the Gatekeeper quarantine flag in Terminal:
   ```bash
   xattr -cr "/Applications/szzpect trackpad.app" && open "/Applications/szzpect trackpad.app"
   ```
4. Follow the automatic **Welcome & Accessibility Setup** window (no restart required).

### Option 2 — One-Line Terminal Installer
```bash
curl -fsSL https://raw.githubusercontent.com/KhanMohammadHassan/szzpect-trackpad/main/install.sh | bash
```

### Option 3 — Build from Source (Command Line Tools Only)
```bash
git clone https://github.com/KhanMohammadHassan/szzpect-trackpad.git
cd szzpect-trackpad && chmod +x build_app.sh && ./build_app.sh
```

> **Supported systems:** macOS 14 Sonoma or later · Apple Silicon (`arm64`) · Built-in Force Touch trackpad or Magic Trackpad.

---

## Screenshots

| Control Surface HUD (Hold `⌥`) | Shape Preview (`○ → Spaces`) |
| :---: | :---: |
| ![Default HUD](docs/screenshots/01-hud-default.png) | ![Shape Preview](docs/screenshots/02-hud-shape-circle.png) |

| Full-Screen Live Annotation | Minimal Menu Bar Popover |
| :---: | :---: |
| ![Live Annotation](docs/screenshots/06-screen-annotation.png) | ![Menu Bar](docs/screenshots/07-menubar-popover.png) |

| Onboarding & Permission Setup | Settings Window (`General`) |
| :---: | :---: |
| ![Onboarding](docs/screenshots/10-onboarding.png) | ![Settings](docs/screenshots/08-settings-window.png) |

> See the complete walkthrough in **[docs/DEMO_WALKTHROUGH.md](docs/DEMO_WALKTHROUGH.md)**, engineering report in **[docs/REPORT.md](docs/REPORT.md)**, and troubleshooting guide in **[docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md)**.

---

## Trackpad Zone Layout

While holding the trigger key (default: **Option `⌥`**):

```text
┌──────────────────────────────────────────────────────────┐
│   [ Button 1 ]   [ Button 2 ]   [ Button 3 ]   [ Button 4 ]  │  Top 26% — Press Only
│      Prev            Play           Next          Mute   │  (single-fire on lift + debounce)
├────────┬────────────────────────────────────────┬────────┤
│        │                                        │        │
│   ☀️    │        Live Canvas & Shape Pad         │   🔊    │
│ Bright │  • Draw on screen (Laser/Pen/Marker)   │ Volume │
│  ness  │  • Optional toggle to disable ink      │        │
│        │  • Fast auto-fade or Persist mode      │        │
│ Relative│ • 10 customizable shape actions       │ Relative│
│ 16-pip │  • Stereo pencil/marker/stylus sound   │ 16-pip │
│        │                                        │        │
└────────┴────────────────────────────────────────┴────────┘
```

---

## Key Features

- **Hold-to-Activate + Hardware Cursor Lock**
  - Configurable trigger: `Either Option (⌥)`, `Right Option (⌥)`, `Control (⌃)`, `Right Command (⌘)`, or `Fn / Globe`.
  - Freezes the physical cursor with `CGAssociateMouseAndMouseCursorPosition(0)` while suppressing clicks, drags, and scrolling.
  - Protected by a **0.12s anti-freeze safety watchdog** plus guaranteed unlock on release, disable, sleep, or app quit.
- **Reliable Press-Only Top Buttons**
  - Full-width upper **26%** band strictly locked against accidental drawing.
  - Highlights on press, fires **once on clean lift** with a **320ms debounce cooldown** and **85ms post-lift dead-time** (eliminates mute/unmute bounce).
  - Live-state visuals (Mute lights up coral when muted; Ink Mode and Color tiles display current selections).
- **Relative Edge Sliders (Brightness & Volume)**
  - Left edge adjusts display brightness (`DisplayServices` with media-key fallback).
  - Right edge adjusts system volume smoothly via CoreAudio (`VirtualMainVolume`).
  - Defaults to **Relative (Smooth)** drag so touching halfway up never blasts your ears (switchable to Absolute, with adjustable edge width & sensitivity).
- **Live Screen Annotation & Shape Actions**
  - **On-screen writing** directly over any app, video, PDF, or presentation (`Laser`, `Pen`, `Highlighter`; 5 colors; **Undo / Clear**; `Esc` clears while holding trigger).
  - **Prominent toggles** to turn **Draw on screen** off (Shapes Only mode) or turn **Show overlay on key press** off (silent eyes-free mode).
  - **Deterministic 30Hz auto-fade** (`0.20s–2.00s`, default `0.45s`) so marks never linger or get stuck — plus a **Keep marks on screen** persist toggle.
  - **10 customizable single-stroke shapes** (`○`, `□`, `→`, `←`, `↑`, `↓`, `∨`, `∧`, `Z`, `L`) resampled to 32 equidistant points with a **live preview badge** while drawing.
- **30 Remappable macOS Actions**
  - Media (`Prev`, `Play/Pause`, `Next`, `Mute`, `Vol ±`), Spaces/Windows (`Mission Control`, `App Exposé`, `Show Desktop`, `Next/Prev Space`, `Switch App`), Productivity (`Spotlight`, `Screenshot Selection`, `Lock Screen`, `Copy`, `Paste`, `Undo`, `New/Reopen/Close Tab`, `Back/Forward`, `Toggle Dark Mode`, `Open Downloads`), and Ink controls (`Clear`, `Undo Ink`, `Cycle Mode`, `Cycle Color`, `Toggle On-Screen Ink`).
- **Real Force Touch Haptics (`HapticEngine`)**
  - Drives the hardware Taptic Engine (`MTActuator*` with `NSHapticFeedbackManager` fallback) for crisp background clicks even with the overlay hidden.
  - Strength levels (`Off`, `Subtle`, `Crisp`, `Strong`) and distinct patterns: activation/release, zone ticks, **1/16 slider detents**, **0%/100% double-pulse bounce**, button press, paper-grain writing ticks, and shape-confirm double-pulse.
- **Procedural Stereo Writing Sound (`WritingSoundEngine`)**
  - Zero external audio files — synthesized in real time via `AVAudioEngine` + `AVAudioSourceNode`.
  - Velocity- and pressure-coupled band-pass noise with subtle **stereo L/R panning** tied to your finger's X position and a **nib-touch transient**.
  - 3 textures: **Pencil on Paper**, **Felt Marker**, **Soft Stylus** (plus **Off**). Auto-pauses after `1.0s` of silence for `0.0%` idle CPU.
- **Multi-Display Aware & Zero Dependencies**
  - HUD, mini toast pill, and annotation canvas follow whichever monitor contains your mouse cursor.
  - Builds cleanly with **Swift Package Manager** and Xcode Command Line Tools alone — no `.xcodeproj` or third-party packages required.

---

## Architecture Overview

```mermaid
flowchart LR
    K["Keyboard Modifier Flags"] --> ET["EventTapManager<br/>(CGEventTap + Cursor Lock)"]
    T["Trackpad Surface"] --> MT["MultitouchManager<br/>(MultitouchSupport.framework)"]
    ET --> ST["TrackpadState<br/>(Zone Router & Timers)"]
    MT --> ST
    ST --> SR["ShapeRecognizer<br/>(32-pt Resampler)"]
    ST --> SC["SystemController<br/>(CoreAudio / DisplayServices / CGEvent)"]
    ST --> HE["HapticEngine<br/>(MTActuator Taptic)"]
    ST --> WS["WritingSoundEngine<br/>(AVAudioSourceNode Stereo DSP)"]
    ST --> UI["OverlayWindow &<br/>ScreenAnnotationWindow"]
    ST --> MB["MenuBarView &<br/>SettingsView"]
```

---

## Easy Installation (Beginners — No Coding Needed)

### Option A — Drag-and-Drop Installer (Recommended)
1. Download **`szzpect-trackpad.dmg`** from the **[Latest Release](https://github.com/KhanMohammadHassan/szzpect-trackpad/releases/latest)**.
2. Open the DMG and drag **`szzpect trackpad`** into **`Applications`**.
3. Open **`szzpect trackpad`** from Applications (if macOS shows an *"unverified developer"* warning because it's an unsigned open-source app, **right-click → Open → Open**, or run Option B).
4. On first launch, the **Setup Window automatically pops up**, explains why Accessibility is needed, and guides you through enabling it in 1 click!

### Option B — One-Line Terminal Installer
Paste this single command into **Terminal** (downloads the pre-built release — falls back to building from source automatically if needed):

```bash
curl -fsSL https://raw.githubusercontent.com/KhanMohammadHassan/szzpect-trackpad/main/install.sh | bash
```

### Option C — Build from Source

#### Prerequisites
- macOS 14 Sonoma or later (tested on Apple Silicon `arm64`, macOS 27.2.1)
- Xcode Command Line Tools (`xcode-select --install`)

#### Build, Package & Run

```bash
git clone https://github.com/KhanMohammadHassan/szzpect-trackpad.git
cd szzpect-trackpad
chmod +x build_app.sh
./build_app.sh
cp -R "dist/szzpect trackpad.app" "/Applications/szzpect trackpad.app"
open "/Applications/szzpect trackpad.app"
```

### First-Launch Automatic Permission Setup
The app **automatically opens its Welcome & Setup window** whenever Accessibility permission isn't granted yet and prompts macOS directly:
1. Click **Grant Accessibility Permission** (opens **System Settings → Privacy & Security → Accessibility**).
2. Flip **szzpect trackpad** **On** (drag it in from Finder via **Show in Finder** if needed).
3. The setup checklist turns green automatically within 2 seconds — zero restart required!

> For detailed troubleshooting (including why ad-hoc rebuilds reset TCC entries), see [docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md).

---

## Project Structure

```text
szzpect-trackpad/
├── Package.swift                       # SwiftPM manifest (macOS 14+, zero external deps)
├── build_app.sh                        # Release builder, .app bundler & ad-hoc signer
├── Resources/Info.plist                # LSUIElement menu bar app metadata
├── Sources/SzzpectTrackpad/
│   ├── main.swift                      # NSApplication entry point
│   ├── AppDelegate.swift               # Lifecycle, popover, windows, wake/sleep hooks
│   ├── AppConfig.swift                 # Settings persistence, zones, 30 actions
│   ├── EventTapManager.swift           # Trigger detection, CGEventTap, cursor lock watchdog
│   ├── MultitouchManager.swift         # Dynamic MultitouchSupport loader & idle-safe filter
│   ├── TrackpadState.swift             # Zone state machine, debounce, 30Hz stroke fade sweep
│   ├── ShapeRecognizer.swift           # 32-pt resampled single-stroke shape classifier
│   ├── SystemController.swift          # CoreAudio, DisplayServices, media & hotkey dispatch
│   ├── HapticEngine.swift              # Hardware MTActuator Force Touch waveform engine
│   ├── WritingSoundEngine.swift        # Real-time stereo procedural friction synthesizer
│   ├── ScreenAnnotationOverlay.swift   # Full-screen click-through Bézier ink canvas
│   ├── OverlayWindow.swift             # Floating HUD & mini toast panels (multi-display)
│   ├── OverlayView.swift               # Dark-glass trackpad HUD & live state tiles
│   ├── MenuBarView.swift               # Compact popover controls & collapsible diagnostics
│   └── SettingsView.swift              # 5-tab Preferences (General/Draw/Haptics/Buttons/Shapes)
├── docs/
│   ├── REPORT.md                       # Full student engineering project report
│   ├── SETUP_GUIDE.md                  # Build, install, permissions & troubleshooting guide
│   └── specs/                          # Iterative v0.1 → v0.5 functional specs
├── CONTRIBUTING.md
└── LICENSE
```

---

## Limitations & Roadmap

- **Ad-hoc code signing:** Without an Apple Developer ID certificate, rebuilding changes the binary CDHash and requires re-toggling Accessibility once.
- **External displays:** `DisplayServices` adjusts built-in and Apple displays; DDC/CI external monitor support is planned future work.
- **Private framework coupling:** `MultitouchSupport` and `DisplayServices` are dynamically loaded via `dlopen`/`dlsym` with graceful fallbacks (`NSHapticFeedbackManager` and media key events). They may change in future macOS releases.
- **Future ideas:** Custom global hotkey strings, per-app profiles, saved PNG export of persistent annotations, and optional Homebrew cask distribution.

---

## Author

**Mohammad Hassan Khan** — [@KhanMohammadHassan](https://github.com/KhanMohammadHassan)

Licensed under the [MIT License](LICENSE).
