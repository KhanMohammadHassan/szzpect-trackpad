# szzpect trackpad — Clean-Room Architecture Specification

## Overview
**szzpect trackpad** is a native macOS utility built from scratch in Swift (AppKit + SwiftUI) for Apple Silicon. It temporarily transforms a Mac trackpad into a multi-zone control pad while a user-selected trigger modifier key is held down, and immediately restores normal trackpad behavior when released.

## Origin & Clean-Room Boundary
- Inspired solely by the publicly described feature concept of hold-to-activate trackpad control surfaces (edge sliders, top tap buttons, middle shape gestures, translucent on-screen HUD).
- No proprietary binary, assets, source code, or reverse-engineered output is used or referenced.

## Subsystems

### 1. Trigger & Event Suppression (`EventTapManager`)
- Monitors keyboard modifier flags (`flagsChanged`) to detect press/release of the configured trigger key:
  - `Right Option (⌥)` (default)
  - `Option (⌥)`
  - `Control (⌃)`
  - `Right Command (⌘)`
  - `Fn / Globe`
- While active and Accessibility permission is granted, uses a `CGEvent.tapCreate` (`cghidEventTap`, `.defaultTap`) to suppress normal pointer movement, clicks, and scrolling so edge sliding and drawing do not interact with background windows.
- Falls back to `NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged)` if Accessibility permission is not yet granted so the overlay remains inspectable.

### 2. Raw Trackpad Input (`MultitouchManager`)
- Dynamically loads `/System/Library/PrivateFrameworks/MultitouchSupport.framework` via `dlopen`/`dlsym`.
- Registers a contact frame callback (`MTRegisterContactFrameCallback`) across connected multitouch devices (`MTDeviceCreateList`).
- Emits normalized coordinates `(x, y)` in `[0.0, 1.0]` with origin at the bottom-left corner of the physical trackpad, along with touch phase and finger identifier.
- Provides clean lifecycle management (`start()` / `stop()`).

### 3. Zone Router & Gesture State Machine (`TrackpadState`)
Zones on the normalized `[0, 1] × [0, 1]` surface:
| Zone | Bounds | Interaction | Action |
|------|--------|-------------|--------|
| **Left Edge** | `x < 0.14`, `0.18 <= y <= 0.80` | Vertical drag slider | Screen brightness |
| **Right Edge** | `x > 0.86`, `0.18 <= y <= 0.80` | Vertical drag slider | System volume |
| **Bottom Edge** | `y < 0.18`, `0.14 <= x <= 0.86` | Horizontal drag slider | Media/timeline scrub (`←`/`→`) |
| **Top Edge** | `y > 0.80`, `0.14 <= x <= 0.86` | Tap (4 equal segments) | Prev, Play/Pause, Next, Mute |
| **Middle Pad** | `0.14 <= x <= 0.86`, `0.18 <= y <= 0.80` | Draw stroke + lift | Shape gesture command |

### 4. Shape Gesture Recognizer (`GestureRecognizer`)
Pure-Swift geometric classifier for single-finger strokes drawn in the middle pad:
- **Circle (`○`)**: Closed loop (start-to-end distance < 0.35 × bounding diagonal, total angular winding ≥ 260°) -> **Mission Control**
- **Line Right (`→`)**: Predominantly horizontal positive displacement -> **Next Space (`⌃→`)**
- **Line Left (`←`)**: Predominantly horizontal negative displacement -> **Previous Space (`⌃←`)**
- **Line Up (`↑`)**: Predominantly vertical positive displacement -> **Mission Control**
- **Line Down (`↓`)**: Predominantly vertical negative displacement -> **App Exposé (`⌃↓`)**
- **Check / V (`∨`)**: Down-then-up inflection -> **Play / Pause**

### 5. System Actions (`SystemController`)
- **Volume & Mute**: CoreAudio (`AudioObjectGetPropertyData` / `AudioObjectSetPropertyData` using `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` and `kAudioDevicePropertyMute`).
- **Brightness**: Dynamically loads `DisplayServicesGetBrightness` / `DisplayServicesSetBrightness` from `DisplayServices.framework`, falling back to `NX_KEYTYPE_BRIGHTNESS_UP` / `DOWN` media key events.
- **Media Controls**: `NX_KEYTYPE_PREVIOUS`, `NX_KEYTYPE_PLAY`, `NX_KEYTYPE_NEXT` via `NSEvent.otherEvent(with: .systemDefined, ...)`.
- **Media Scrub**: Throttled Left/Right arrow `CGEvent` key events while dragging along the bottom edge.
- **Spaces / Mission Control**: `CGEvent` key shortcuts (`⌃↑`, `⌃↓`, `⌃←`, `⌃→`) or `NSWorkspace` launch of Mission Control.
- **Haptics**: `NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)` on button taps and recognized gestures.

### 6. Floating Visual HUD (`OverlayWindow` + `OverlayView`)
- Borderless, non-activating `NSPanel` floating over all Spaces and full-screen apps, `ignoresMouseEvents = true`.
- Translucent dark glass trackpad representation showing:
  - Left brightness bar & percentage readout
  - Right volume bar & percentage readout
  - Bottom scrub rail with directional indicator
  - Top 4 tactile button tiles with active press highlights
  - Middle drawing canvas with live glowing stroke trail, finger cursor dot, and recognized gesture toast.

### 7. Menu Bar Controller (`MenuBarView` + `AppDelegate`)
- `LSUIElement = true` (menu bar app, no Dock icon).
- Status item icon opens a compact SwiftUI popover allowing:
  - Enable/disable toggle
  - Trigger key selection
  - Option to lock cursor while active
  - Accessibility permission status + shortcut to System Settings
  - Preview Overlay button (for quick visual testing without holding a key)
  - Quit button.
