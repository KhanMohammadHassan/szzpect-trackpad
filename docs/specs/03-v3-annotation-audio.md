# szzpect trackpad — v0.3 Spec (Precision Top Buttons, Annotation Pad & Writing Sound)

## Summary of Changes
1. **Top Button Tap Reliability (No Double-Fire / No Mute-Unmute Bounce)**:
   - Expand top button band to `y >= 0.74` (top 26% of trackpad) spanning full width `x in [0, 1]` divided into 4 equal tiles, so edge/corner upper taps never leak into the drawing pad.
   - Strict zone locking: any touch starting at `y >= 0.74` is locked to `.topButton` and can never initiate drawing even if the finger shifts downward.
   - Fire **once on clean finger lift** (not both down & up) with a per-action **320ms debounce cooldown** (prevents `toggleMute` / `playPause` bounce from finger jitter or hover-recontact).
   - Reject brief hover re-entry within 120ms of lift (`state == 1`/`2` hover ignored; require solid contact `state >= 3 && state <= 5`).
2. **Removed Bottom Media Scrub & Legacy Shape Recognizer**:
   - Completely removed `bottomScrubBar`, scrub key events, and `GestureRecognizer` (`○`, `→`, `←`, `↑`, `↓`, `∨`, `∧`, `Z`, `L`).
   - Reclaimed the full lower/center area (`y < 0.74`, between left brightness and right volume sliders) as the drawing canvas.
3. **New Useful Drawing Feature: Live On-Screen Annotation & Laser Canvas**:
   - Drawing in the center canvas draws smoothly directly across your **active Mac display** over any app (Zoom, browser, PDF, video, slides, code editor) via a click-through full-screen transparent `NSPanel`.
   - 3 Drawing Modes:
     - **Laser Pointer (default)**: Glowing tapered stroke that fades smoothly ~2.0s after lift (perfect for pointing/explaining without clutter).
     - **Permanent Ink**: Crisp anti-aliased Bézier strokes that persist until cleared.
     - **Highlighter**: Wide translucent marker strokes for emphasizing text/regions.
   - 5 Ink Colors: Cyan, Amber, Coral, Mint, White.
   - Supports Undo Last Stroke and Clear Screen (via Menu Bar, optional top button actions, or Settings).
4. **Realistic Procedural Writing / Paper-Friction Sound (`WritingSoundEngine`)**:
   - Real-time `AVAudioEngine` + `AVAudioSourceNode` procedural synthesizer (zero external audio files, zero latency, click-free envelope).
   - Driven continuously by finger velocity (`speed`) and contact area (`zTotal`):
     - **Graphite Pencil**: Crisp matte-paper band-pass friction noise with micro-grain modulation (1.6–4.6 kHz).
     - **Felt Marker**: Warm lower-mid swoosh (650–1.9 kHz).
     - **Soft Stylus**: Silky airy glide (2.2–3.8 kHz).
     - **Off**: Silent.
   - Paired with subtle speed-aware Force Touch micro-grain ticks while drawing.
