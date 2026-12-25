# Live Step-by-Step Usage Demo — szzpect trackpad

A visual, step-by-step walkthrough showing every real mode and control of **szzpect trackpad** in action.

> *All screenshots below are rendered directly from the app's native SwiftUI views (`OverlayView`, `ScreenAnnotationView`, `MiniToastView`, `MenuBarView`, and `SettingsView`).*

---

## Step 1 — Hold Option (`⌥`) to Transform Your Trackpad

Press and hold **Option (`⌥`)** (configurable to Right Option, Control, Right Command, or Fn/Globe). The cursor locks in place immediately, the dark-glass HUD fades in on the monitor under your cursor, and you feel a crisp Force Touch activation pulse.

![Default Floating HUD Overlay](screenshots/01-hud-default.png)

- **Top 26% (4 buttons):** Strictly press-only (`Prev`, `Play`, `Next`, `Mute`). Highlights on touch-down and executes **once on clean lift** with a `320ms` debounce so taps never double-fire.
- **Left Edge (`☀️`):** Smooth **relative** display brightness slider with 16 native-style pips.
- **Right Edge (`🔊`):** Smooth **relative** system volume slider with 16 pips and double-pulse bounce at `0%` / `100%`.
- **Center Pad:** Live screen annotation surface + 10 single-stroke shape actions (`○ □ → ← ↑ ↓ ∨ ∧ Z L`).

---

## Step 2 — Tap Mute or Slide Volume & Brightness

Tapping **Mute** lights the button coral so you always see audio status at a glance. Sliding along the right edge smoothly raises/lowers volume with tactile 1/16 pip clicks — and unmutes automatically when sliding up.

![Mute Active and Volume Slider](screenshots/03-hud-mute-slider.png)

---

## Step 3 — Draw Shapes to Trigger Instant Actions

Draw cleanly in the center pad while holding **Option (`⌥`)**. A **live preview pill** appears right below your stroke (here `○ Spaces`) *before* you lift your finger. On release, the assigned action executes with a crisp double-pulse haptic confirmation and the stroke fades out swiftly (`0.45s` default).

![Live Circle Shape Gesture with Preview Pill](screenshots/02-hud-shape-circle.png)

---

## Step 4 — Annotate Directly Over Slides, PDFs, or Code

With **Draw on screen** enabled, write or circle anything directly over your live desktop in **Laser** (glowing beam), **Pen** (crisp ink), or **Highlighter** (translucent marker) mode — accompanied by real-time stereo **Pencil / Marker / Stylus** friction sound.

- Default: marks fade out fast (`0.45s`, adjustable `0.20s–2.00s`).
- Toggle **Keep marks on screen** when you want notes to persist; press **`Esc`** while holding Option (or click **Clear Ink**) to wipe instantly.

![Full-Screen Live Annotation Overlay](screenshots/06-screen-annotation.png)

---

## Step 5 — Disable On-Screen Writing (Shapes Only Mode)

Turn **Draw on screen** **Off** right from the menu bar popover whenever you want to trigger shape actions silently without leaving ink anywhere on your desktop.

![Shapes Only Mode with Screen Ink Off](screenshots/04-hud-shapes-only.png)

---

## Step 6 — Eyes-Free Mode (Disable Full Overlay on Key Press)

Prefer zero popup window? Toggle **Show overlay on key press** **Off** in the menu bar popover. Every slider, button, haptic pulse, and shape keeps working invisibly — with an optional compact **mini confirmation pill** at the bottom of your active screen.

![Mini Confirmation Toast Pill](screenshots/05-mini-toast.png)

---

## Step 7 — Control Everything from the Menu Bar Popover

Click the trackpad icon in your top-right menu bar to access every live toggle in one place: trigger key, **Show overlay on key press**, **Lock cursor while active**, **Draw on screen**, ink mode & color dots, **Keep marks on screen** & fade slider, **Shape actions**, writing sound texture, haptic strength, Accessibility/Multitouch status, and collapsible **Diagnostics**.

![Menu Bar Popover](screenshots/07-menubar-popover.png)

---

## Step 8 — Customize Settings, Haptics, Buttons & Shapes

Open **Settings...** from the menu bar popover to tune every detail across 5 tabs (`General`, `Draw & Sound`, `Haptics`, `Buttons`, `Shapes`):

### General Settings
![Settings Window — General Tab](screenshots/08-settings-window.png)

### Shape Actions Customization (10 Shapes × 30 Actions)
![Settings Window — Shapes Tab](screenshots/09-settings-shapes.png)
