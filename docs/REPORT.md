# Technical Project Report: szzpect trackpad

**Author:** Mohammad Hassan Khan ([github.com/KhanMohammadHassan](https://github.com/KhanMohammadHassan))  
**Project Type:** Open-Source Student Systems Engineering Project  
**Platform:** macOS 14+ (Apple Silicon `arm64`, tested on macOS 27.2.1 / Swift 6.4.2)  
**Repository:** `szzpect-trackpad`  
**License:** MIT  
**Date:** December 2026  

---

## 1. Abstract

Modern laptop trackpads provide high-resolution capacitive multitouch sensing and programmable Force Touch haptic actuators, yet macOS exposes them mainly for pointer control and a fixed set of multi-finger gestures. **szzpect trackpad** is a lightweight, dependency-free native macOS menu bar application built from scratch in Swift that temporarily transforms the physical trackpad into a multi-zone control surface whenever a user holds a modifier key, restoring standard pointer behavior instantaneously upon release.

The system integrates five low-level macOS subsystems: (1) dynamic `MultitouchSupport.framework` contact capture, (2) a `CGEventTap` and hardware cursor-lock manager (`CGAssociateMouseAndMouseCursorPosition`) with an anti-freeze safety watchdog, (3) direct Force Touch actuation via `MTActuator*` APIs, (4) a zero-asset real-time stereo procedural audio synthesizer using `AVAudioEngine` and `AVAudioSourceNode`, and (5) a click-through, multi-display SwiftUI annotation canvas paired with a 32-point equidistant resampled single-stroke shape recognizer. Through profiling and iterative refinement (v0.1 → v0.5.1), idle CPU utilization was reduced from **46.3%** to **0.0%** while eliminating tap bounce, ghost strokes, and accidental cursor drift.

---

## 2. Aim, Problem Statement & Objectives

### 2.1 Problem Statement
Frequent desktop interactions—adjusting volume and brightness smoothly, pausing media, switching Spaces, annotating a screen during explanations, or launching everyday shortcuts—often force users to leave the home row, reach for function keys, or rely on subscription-based utilities that run heavy background processes.

### 2.2 Project Aim
Design, implement, profile, and document a clean-room, open-source macOS utility that turns a MacBook trackpad into a **momentary, tactile, eyes-free control pad** while preserving normal trackpad ergonomics when the trigger key is not held.

### 2.3 Engineering Objectives
1. **Zero-Interference Transient Mode:** Activate instantaneously on modifier hold, freeze the hardware cursor reliably, and guarantee safe restoration on release, sleep, disable, or exit.
2. **Physical Zone Accuracy:** Read raw normalized `(x, y)` coordinates directly from the physical trackpad rather than relying on cursor position.
3. **Tactile & Auditory Realism:** Provide low-latency Taptic Engine feedback and velocity-coupled writing sound that remain crisp even with the visual HUD disabled.
4. **User Customizability:** Offer 30 useful macOS actions across 4 press-only top buttons and 10 single-stroke shapes, alongside toggles to disable the HUD or on-screen ink independently.
5. **Minimal Footprint:** Ship zero external dependencies, compile with Swift Package Manager + Command Line Tools alone, and maintain `~0%` idle CPU usage.

---

## 3. Clean-Room Methodology & Iterative Specifications

All features were designed from first principles based on publicly described interaction concepts (hold-to-activate trackpad edge controls). No proprietary binaries, source code, or visual assets were inspected, copied, or reused.

Development followed a specification-first, iterative workflow recorded in `docs/specs/`:

| Iteration | Focus | Key Engineering Outcome |
|-----------|-------|-------------------------|
| **v0.1** | Clean-room MVP | `MultitouchSupport` capture, CoreAudio/DisplayServices sliders, floating HUD, menu bar popover |
| **v0.2** | Haptics & Controls | Hardware `MTActuator*` engine, relative slider drag, 3-tab Settings window, overlay-off toggle |
| **v0.3** | Tap Accuracy & Ink | Full-width 26% press-only top bar, lift-commit + 320ms debounce, bottom scrub removed, live annotation + `AVAudioSourceNode` pencil audio |
| **v0.4** | Fade & Shapes | Deterministic 30Hz timestamp-based stroke expiry, `Keep marks on screen` mode, 10 customizable shapes, `Esc` clear |
| **v0.5** | Controls & Lock | Prominent `Draw on screen` toggle, `CGAssociateMouseAndMouseCursorPosition(0)` cursor lock + 0.12s watchdog, stereo panning, 32-pt shape resampler, 30 actions, multi-display support |
| **v0.5.1** | Performance | Eliminated empty idle touch-frame churn & auto-paused `AVAudioEngine` after silence (**46.3% → 0.0% idle CPU**) |

---

## 4. System Architecture

The application runs as an `LSUIElement` menu bar agent (`NSApplication.ActivationPolicy.accessory`) orchestrated by `AppDelegate`:

```mermaid
flowchart TB
    subgraph Input["Input & Security Layer"]
        ET["EventTapManager<br/>flagsChanged / keyDown / Pointer Tap"]
        MT["MultitouchManager<br/>MTDeviceCreateList / Contact Callback"]
    end

    subgraph Core["State & Recognition Layer"]
        CFG["AppSettings<br/>UserDefaults + SMAppService"]
        ST["TrackpadState<br/>Zone Lock, Debounce & 30Hz Fade Timer"]
        SR["ShapeRecognizer<br/>32-pt Resampled Classifier"]
    end

    subgraph Output["Feedback & Action Layer"]
        SC["SystemController<br/>CoreAudio / DisplayServices / CGEvent"]
        HE["HapticEngine<br/>MTActuator* + NSHapticFeedbackManager"]
        WS["WritingSoundEngine<br/>AVAudioSourceNode Stereo DSP"]
    end

    subgraph UI["Presentation Layer (Multi-Display)"]
        HUD["OverlayWindow / OverlayView"]
        ANN["ScreenAnnotationWindow / View"]
        TOAST["MiniToastWindow"]
        MB["MenuBarView & SettingsView"]
    end

    ET --> ST
    MT --> ST
    CFG <--> ST
    ST --> SR
    ST --> SC
    ST --> HE
    ST --> WS
    ST --> HUD
    ST --> ANN
    ST --> TOAST
    CFG <--> MB
    ST <--> MB
```

### Module Inventory (15 Swift Files)
- **`main.swift` & `AppDelegate.swift`:** Bootstraps the accessory app, wires Combine pipelines between state/settings and floating windows, restarts multitouch on `NSWorkspace.didWakeNotification`, unlocks the cursor on `willSleepNotification`, and polls Accessibility trust every `2.0s`.
- **`AppConfig.swift`:** Defines `TriggerKey`, `HapticStrength`, `HUDPosition`, `SliderMode`, `InkMode`, `InkColor`, `WritingSoundStyle`, `TopButton`, and 30 `TrackpadAction` cases persisted in `UserDefaults`.
- **`MultitouchManager.swift`:** Dynamically loads `/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport`, retains the returned `CFArray` device list for the lifetime of callbacks, filters palm contacts (`zTotal <= 2.4`), rejects hover jitter (`state` restricted to `3...5`), and suppresses redundant empty idle frames.
- **`EventTapManager.swift`:** Evaluates modifier flags plus hardware key codes (`61` Right Option, `54` Right Command), installs a `CGEventTap` when Accessibility is granted (or falls back to `NSEvent` monitors), intercepts `Esc` (`keyCode 53`) while held to clear ink, and manages hardware cursor locking.
- **`TrackpadState.swift`:** Single source of truth for zone classification, top-button lift-commit debouncing, relative slider math, 1/16 pip haptic detents, live shape preview, deterministic 30Hz stroke fading, and idle short-circuiting.
- **`ShapeRecognizer.swift`:** Resamples and classifies 10 single-stroke shapes (`○`, `□`, `→`, `←`, `↑`, `↓`, `∨`, `∧`, `Z`, `L`).
- **`SystemController.swift`:** Executes CoreAudio volume/mute, `DisplayServices` brightness (with `NX_KEYTYPE_BRIGHTNESS_*` fallback), media keys, hotkey combinations, dark-mode toggle via `NSAppleScript`, and folder opening.
- **`HapticEngine.swift`:** Background `userInteractive` queue driving `MTActuatorActuate` with waveform IDs `1–6` and multi-pulse patterns, falling back gracefully to `NSHapticFeedbackManager`.
- **`WritingSoundEngine.swift`:** Real-time stereo procedural friction synthesizer (`AVAudioEngine` + `AVAudioSourceNode`) with lock-protected parameter updates (`os_unfair_lock_s`) and automatic idle pause.
- **`ScreenAnnotationOverlay.swift`, `OverlayWindow.swift`, `OverlayView.swift`:** Non-activating, click-through `NSPanel` windows targeting whichever screen contains `NSEvent.mouseLocation`.
- **`MenuBarView.swift` & `SettingsView.swift`:** Compact popover and 5-tab native macOS Preferences (`General`, `Draw & Sound`, `Haptics`, `Top Buttons`, `Shapes`).

---

## 5. Key Engineering Deep-Dives

### 5.1 Multitouch ABI & Device Lifetime Management
`MultitouchSupport.framework` lives inside the macOS dyld shared cache on Apple Silicon. Rather than statically linking a private stub, `MultitouchManager` resolves symbols dynamically with `dlopen` / `dlsym`. Each `MTTouch` struct occupies **96 bytes** on `arm64` (verified via `MemoryLayout<MTTouch>`):
- `frame` at offset `0` (`Int32`)
- `timestamp` at offset `8` (`Double`)
- `pathIndex` at offset `16` (`Int32`)
- `state` at offset `20` (`UInt32`: `3` making, `4` touching, `5` breaking)
- `fingerID` at offset `24` (`Int32`)
- `normalizedVector` at offset `32` (`MTPoint` position + velocity in `[0, 1] × [0, 1]`)
- `zTotal` at offset `48` (`Float` contact area/pressure proxy)

An early defect caused touches to stop registering because the `CFArray` returned by `MTDeviceCreateList()` was released as soon as `discoverDevices()` returned. Retaining `retainedDeviceList: CFArray?` for the active lifecycle resolved the issue immediately.

### 5.2 Eliminating Top-Button Double-Fire & Drawing Bleed
During real-world testing, tapping **Mute** occasionally muted and immediately unmuted, and upper taps sometimes initiated drawing. Three combined fixes eliminated both classes of failure:
1. **Strict Zone Reservation:** The upper **26%** (`y >= 0.74`) across the **entire width** `[0, 1]` maps unconditionally to `.topButton`. Once `activeZone` locks to `.topButton`, downward finger drift during a tap can never enter `.drawCanvas`.
2. **Solid-Contact Filtering:** Ignoring hover states (`1` and `2`) prevents light finger approach from producing phantom bounce events.
3. **Lift-Commit + Cooldown + Dead-Time:** Pressing down only highlights the tile with a soft tick; the action executes **exactly once** on finger lift, gated by a **320ms per-action debounce** and an **85ms post-lift dead-time**.

### 5.3 True Hardware Cursor Lock & Anti-Freeze Watchdog
Returning `nil` from a `CGEventTap` stops click/drag delivery to apps, but WindowServer may still animate the cursor arrow visually. Pairing event suppression with **`CGAssociateMouseAndMouseCursorPosition(0)`** freezes the hardware pointer immediately with zero drift.

To guarantee the user can never be left with a frozen pointer (e.g., if macOS swallows a modifier-up event during Mission Control or a Space transition), `EventTapManager` starts a `0.12s` safety watchdog **only while locked** that polls `CGEventSource.flagsState(.hidSystemState)`. If the trigger key is physically up, it immediately restores `CGAssociateMouseAndMouseCursorPosition(1)`. Unlocking also runs on `willSleepNotification`, `applicationWillTerminate`, and whenever `isEnabled` or `lockCursorWhenActive` turns off.

### 5.4 Relative Slider Control & 1/16 Pip Haptics
Mapping touch height directly to volume (`0%–100%`) can jump audio abruptly when a finger lands halfway up the right edge. **Relative mode** (default) anchors the slider to the system's current value on touch-down:

$$v_{\text{new}} = \text{clamp}_{[0,1]}\!\left(v_{\text{anchor}} + (y - y_{\text{anchor}}) \cdot s\right)$$

where $s$ is the user-configurable sensitivity multiplier (default `1.25`). Quantizing into **16 discrete pips** (`round(v * 16)`) aligns haptic clicks with native macOS volume/brightness steps, emitting a light click on interior notches and a **double-pulse bounce** at `0%` and `100%`.

### 5.5 Deterministic Stroke Expiry (Zero Stuck Marks)
The initial v0.3 fade implementation chained nested `DispatchQueue.main.asyncAfter` calls (~2.25s total) with SwiftUI `withAnimation`, which felt sluggish and occasionally left strokes stranded when multiple strokes overlapped or mutated array indices. v0.4 replaced that with a **30Hz timestamp sweep** computing exact elapsed age `age = now - stroke.createdAt`:
- `age <= 0.35 * D`: `opacity = 1.0`
- `0.35 * D < age < D`: cubic ease-out `opacity = (1 - t)^2.2`
- `age >= D`: unconditionally removed from `screenStrokes`

When `persistMarks` is enabled, the timer stops and marks remain until cleared via **Clear Ink**, **Undo**, a mapped button, or pressing `Esc` while holding the trigger key.

### 5.6 Real-Time Stereo Procedural Writing Audio
Rather than bundling static audio loops that sound repetitive, `WritingSoundEngine` synthesizes physical nib-on-surface friction inside an `AVAudioSourceNode` render callback at the output device's sample rate:
1. **Noise Source:** Fast lock-free `xorshift64` PRNG white noise.
2. **Spectral Shaping:** One-pole high-pass filter (removes low rumble) cascaded into a two-pole low-pass filter whose cutoff frequency tracks instantaneous finger speed $v$ and contact area $z$.
3. **Paper Grain Modulation:** Low-frequency sinusoidal + stochastic micro-envelope replicating matte paper fiber drag (`Pencil`: 1.75–5.05 kHz, high grain; `Marker`: 0.68–2.03 kHz, warm swoosh; `Stylus`: 2.15–3.95 kHz, silky low grain).
4. **Nib-Touch Transient:** A 420-sample (~8.7ms at 48 kHz) filtered impulse at stroke start grounds physical contact.
5. **Stereo Spatial Panning:** Maps normalized trackpad `x` subtly to left/right gain (`pan ∈ [-0.31, +0.31]`).
6. **Zero-Click Safety & Idle Pause:** Per-sample gain smoothing eliminates pops; after `1.0s` of silence, the timer stops and `AVAudioEngine.pause()` suspends the audio thread.

### 5.7 32-Point Resampled Shape Recognition
To equalize fast flicks and slow careful drawings, `ShapeRecognizer` applies `simplify` → `smooth` → **equidistant resampling to 32 points** before evaluating geometric invariants:
- **Closed loops (`startToEnd < 0.44 * diag`, `|winding| ≥ 240°`):** Distinguished into **Square (`□`)** (high bounding-box edge proximity) vs **Circle (`○`)** (low radial standard-deviation ratio).
- **Multi-segment strokes:** `Z` (top-right then bottom-left inflections), `L` (vertical down leg + horizontal right leg), `∨` (valley then climb right), `∧` (peak then descent right).
- **Directional lines:** Straightness ratio `≥ 0.76` and direct displacement `≥ 0.16` classified into `→`, `←`, `↑`, `↓`.

---

## 6. Performance Case Study: 46.3% → 0.0% Idle CPU

During live process inspection of v0.5 (`ps aux`), an unexpected idle load was discovered:

| Version | Idle CPU (`%CPU`) | Accumulated Time | Root Cause / Fix |
|---------|-------------------|------------------|------------------|
| **v0.5** | **46.3%** | `0:28.17` | (1) `MultitouchManager` dispatched empty frames at sensor rate to main thread; (2) `TrackpadState` updated `@Published` fields every frame even while idle, triggering SwiftUI re-renders; (3) `AVAudioEngine` stayed running continuously after the first stroke |
| **v0.5.1** | **`0.0%`** | `0:00.19` | Suppressed repeated empty frames in `MultitouchManager`; short-circuited `handleTouches` before touching `@Published` state when inactive; auto-paused `AVAudioEngine` after `1.0s` of silence |

This profiling pass illustrates a critical lesson in macOS menu bar app engineering: **combining high-frequency sensor callbacks with SwiftUI `@Published` properties without idle gating can silently burn nearly half a CPU core.**

---

## 7. Security, Privacy & macOS Safety Boundaries

- **SIP Remains Enabled:** No kernel extensions, no disabling System Integrity Protection, and no system file modifications are ever required.
- **No Network Activity:** 100% local processing; zero telemetry, analytics, or outbound connections.
- **Least Privilege Transparency:** Accessibility permission is used strictly to install the `CGEventTap` (pointer suppression + keyboard shortcuts). The app remains inspectable via **Preview** mode even without Accessibility.
- **Clean Distribution:** Built as an ad-hoc signed `arm64` Mach-O executable (`codesign --force --deep --sign -`). Note that macOS TCC ties Accessibility grants to ad-hoc CDHashes, so each rebuild requires one re-enablement in System Settings until signed with a persistent Developer ID certificate.

---

## 8. Testing & Verification Matrix

| Test Case | Expected Behavior | Status |
|-----------|-------------------|--------|
| Release compilation (`swift build -c release`) | Builds cleanly on macOS 27.2.1 / Swift 6.4.2 (`arm64`) | Verified |
| Code signature (`codesign --verify --deep --strict`) | Valid Mach-O `arm64` ad-hoc signature | Verified |
| Idle CPU measurement (`ps aux`) | `0.0%` CPU while inactive | Verified (`PID 49110`) |
| Multitouch & Actuator symbol resolution | `MTDeviceCreateList`, `MTActuator*`, `DisplayServices*` all load cleanly | Verified (1 MT device) |
| Upper tap accuracy (Mute / Play / Prev / Next) | Single fire on lift, zero mute-unmute bounce, never draws | Verified by user |
| Edge sliders (Brightness & Volume) | Smooth relative adjustment with 1/16 pip ticks and 0/100% bounce | Verified by user |
| Overlay disable toggle | Hides HUD completely while controls & haptics keep working | Implemented & build-verified |
| Fast stroke auto-fade & Persist toggle | Deterministic fade at `0.45s` default; persistent mode holds until Clear/`Esc` | Implemented & build-verified |
| Disable on-screen writing toggle | Clears ink and suppresses `ScreenAnnotationWindow` while allowing shape actions | Implemented & build-verified |
| Hardware cursor lock + anti-freeze watchdog | Pointer freezes on hold and unlocks on release, quit, sleep, or `0.12s` poll | Implemented & build-verified |

---

## 9. Limitations & Future Work

1. **Private Framework Dependency:** `MultitouchSupport.framework` and `DisplayServices.framework` are undocumented Apple private frameworks; although loaded dynamically with graceful fallbacks, macOS updates could alter ABI details such as `MTTouch` field offsets or `MTActuator` waveform IDs.
2. **External Monitor Brightness:** Non-Apple external monitors typically require DDC/CI communication over IOKit/CGDisplayServices rather than `DisplayServicesSetBrightness`.
3. **Ad-Hoc Signing UX:** Signing with a self-signed local certificate or Apple Developer ID would eliminate TCC Accessibility resets across rebuilds.
4. **Planned Enhancements:**
   - Automated unit tests for `ShapeRecognizer` using synthetic stroke fixtures.
   - Multi-stroke shapes (`X`, `✓` variants) and custom user-recorded gestures.
   - Per-app profiles (e.g., Zoom/Keynote presentation preset vs Finder/browser preset).
   - Export/save annotated desktop overlays as PNG images.
   - GitHub Actions CI workflow running `swift build` on macOS runners.

---

## 10. References

1. Apple Inc. — *CoreGraphics Event Taps & Quartz Event Services Documentation* (`CGEvent.tapCreate`, `CGAssociateMouseAndMouseCursorPosition`).
2. Apple Inc. — *CoreAudio Hardware Services Reference* (`kAudioHardwareServiceDeviceProperty_VirtualMainVolume`, `kAudioDevicePropertyMute`).
3. Apple Inc. — *AVFoundation Real-Time Audio Programming (`AVAudioEngine`, `AVAudioSourceNode`)*.
4. Apple Inc. — *ServiceManagement (`SMAppService.mainApp`)* for Launch at Login on macOS 13+.
5. Wobbrock, J. O., Wilson, A. D., & Li, Y. (2007). *Gestures without libraries, toolkits or training: a $1 recognizer for user interface prototypes.* ACM UIST 2007 (inspiration for equidistant resampling).
6. Community documentation of macOS `MultitouchSupport.framework` C ABI (`MTDeviceCreateList`, `MTRegisterContactFrameCallback`, `MTActuator*`).
