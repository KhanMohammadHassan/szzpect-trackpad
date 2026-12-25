# szzpect trackpad — v0.4 Spec (Fast Auto-Fade, Persist Mode & Customizable Shape Actions)

## Changes
1. **Reliable Fast Stroke Auto-Fade (`fadeTimer`)**:
   - Replace nested `DispatchQueue.main.asyncAfter` fade calls with a deterministic 30Hz timestamp-based expiry sweep comparing `Date().timeIntervalSince(stroke.createdAt)` against `strokeFadeDuration`.
   - Default `persistMarks = false` and `strokeFadeDuration = 0.45s` (fade starts immediately at 40% of duration, completely deleted at 100% — never gets stuck on screen).
   - Unconditionally clears `activeCanvasStroke` and stops sound on trigger release.
2. **Persist Marks Option (`Keep marks on screen`)**:
   - Toggle available in both Menu Bar Popover and Settings → Draw & Sound.
   - When ON, strokes remain on screen across key releases until cleared via **Clear Ink**, **Undo**, a mapped top button, or pressing **Esc** while holding the trigger key.
3. **Customizable Single-Stroke Shape Actions (`ShapeRecognizer`)**:
   - High-confidence single-stroke classifier for 10 shapes (`○`, `□`, `→`, `←`, `↑`, `↓`, `∨`, `∧`, `Z`, `L`) running cleanly alongside live screen drawing and realistic writing sound.
   - Toggleable globally (`enableShapeActions`) and customizable per shape across all 20 `TrackpadAction` options in **Settings → Shapes**.
   - Shows a crisp badge + plays a distinct double-pulse Force Touch confirmation haptic on match; never interferes with the top 26% button bar.
4. **Extra Polish**:
   - Pressing `Esc` while holding the trigger key clears all screen ink immediately.
   - Live stroke fade animation matches the exact ink style (Laser glow, Pen, Highlighter).
