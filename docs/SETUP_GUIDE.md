# Setup, Build & Troubleshooting Guide

This guide walks through building, installing, configuring, and troubleshooting **szzpect trackpad** on Apple Silicon Macs.

---

## 1. Prerequisites

- **Hardware:** Mac with a built-in Force Touch trackpad or Apple Magic Trackpad (Apple Silicon `arm64` recommended).
- **OS:** macOS 14.0 Sonoma or newer.
- **Tools:** Xcode Command Line Tools (full Xcode is **not** required):
  ```bash
  xcode-select --install
  ```
  Verify:
  ```bash
  swift --version
  codesign --version
  ```

---

## 2. Build from Source

```bash
git clone https://github.com/KhanMohammadHassan/szzpect-trackpad.git
cd szzpect-trackpad
chmod +x build_app.sh
./build_app.sh
```

What `build_app.sh` does:
1. Runs `swift build -c release` (compiles all 15 Swift files with optimizations).
2. Assembles `dist/szzpect trackpad.app/Contents/{MacOS,Resources}/` with `Info.plist`.
3. Ad-hoc signs the bundle for Apple Silicon (`codesign --force --deep --sign -`).

Verify the output binary and signature:
```bash
file "dist/szzpect trackpad.app/Contents/MacOS/SzzpectTrackpad"
codesign --verify --deep --strict "dist/szzpect trackpad.app"
```

Expected: `Mach-O 64-bit executable arm64` with zero signature errors.

---

## 3. Install to `/Applications`

Installing to a permanent location keeps Accessibility permissions tidy and lets you launch via Spotlight:

```bash
killall SzzpectTrackpad 2>/dev/null || true
rm -rf "/Applications/szzpect trackpad.app"
cp -R "dist/szzpect trackpad.app" "/Applications/szzpect trackpad.app"
open "/Applications/szzpect trackpad.app"
```

---

## 4. Grant Accessibility Permission

macOS protects global keyboard/mouse event taps behind Accessibility permission:

1. Open **System Settings → Privacy & Security → Accessibility** (or click **Open Accessibility Settings** inside the app's menu bar popover).
2. Drag **`/Applications/szzpect trackpad.app`** into the list (or click **`+`** and choose it from **Applications**).
3. Flip its toggle **On**.
4. Within 2 seconds, the app detects the permission automatically and switches **Accessibility** to green (**Granted**).

### Why do I need to re-toggle Accessibility after rebuilding?
Ad-hoc signatures (`--sign -`) generate a new binary hash (CDHash) every time you rebuild. macOS TCC binds Accessibility permission to that hash. Whenever you rebuild and reinstall, reset the stale entry cleanly first:

```bash
tccutil reset Accessibility com.szzpect.trackpad
open "/Applications/szzpect trackpad.app"
```

Then toggle it **On** once in System Settings.

---

## 5. Recommended First-Time Walkthrough

1. Click the trackpad icon in the top-right **menu bar**.
2. Click **Preview** to inspect the glass HUD layout and test touching your trackpad right away.
3. Click **Settings...** to explore all 5 tabs:
   - **General:** Choose your trigger key, toggle **Show overlay on key press**, toggle **Lock cursor & scrolling while held**, switch **Relative vs Absolute** sliders, adjust edge width/sensitivity, or enable **Launch at Login**.
   - **Draw & Sound:** Toggle **Draw directly on screen**, toggle **Keep marks on screen**, tune **Fade out time** (`0.20s–2.00s`), choose ink mode/color, and preview **Pencil / Marker / Stylus** sounds.
   - **Haptics:** Select `Off / Subtle / Crisp / Strong`, toggle individual feedback events, and click the 6 live test buttons (`Activation`, `Tick`, `Boundary`, `Button`, `Grain`, `Shape`).
   - **Top Buttons & Shapes:** Remap any of the **4 upper buttons** or **10 single-stroke shapes** across all **30 built-in actions**.
4. Hold **Option (`⌥`)** and try:
   - Sliding up/down the **left edge** (brightness) and **right edge** (volume)
   - Tapping the **top row** (Prev, Play/Pause, Next, Mute)
   - Drawing a **circle (`○`)** in the center for Mission Control, or **`Z`** to toggle Mute
   - Pressing **`Esc`** while holding **Option (`⌥`)** to clear persistent ink immediately.

---

## 6. Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| Cursor still moves while holding trigger key | Accessibility permission not granted or stale CDHash after rebuild | Run `tccutil reset Accessibility com.szzpect.trackpad`, re-add `/Applications/szzpect trackpad.app` in Accessibility, toggle **On** |
| Overlay pops up but touches don't respond | Multitouch device disconnected or Mac woke from sleep | Toggle the app off/on or restart it; check **Diagnostics** in the menu bar popover for `Touch (count): x=... y=...` |
| Right Option key isn't triggering | Some keyboards differ on device-specific modifier bits | Switch **Trigger Key** to `Either Option (⌥)` (default) |
| Brightness slider doesn't change external monitor | `DisplayServices` controls built-in / Apple displays | Expected on third-party external monitors without DDC/CI |
| No writing sound heard | Volume muted or sound set to `Off` | Check macOS output volume and **Settings → Draw & Sound → Sound volume** + click **Preview Writing Sound** |
| `@State` macro error when modifying SwiftUI views | Command Line Tools lacks `SwiftUIMacros` plugin | Store UI state as `@Published` properties on `TrackpadState` or `AppSettings` instead of `@State` |

---

## 7. Uninstall

```bash
killall SzzpectTrackpad 2>/dev/null || true
rm -rf "/Applications/szzpect trackpad.app"
defaults delete com.szzpect.trackpad 2>/dev/null || true
tccutil reset Accessibility com.szzpect.trackpad 2>/dev/null || true
```
