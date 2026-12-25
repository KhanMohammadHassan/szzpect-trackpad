# szzpect trackpad — v0.5 Spec (Disable On-Screen Writing & Full Functionality Polish)

## Key Additions
1. **Prominent "Draw on Screen" Toggle (`drawOnScreen`)**:
   - Directly toggleable in the **Menu Bar Popover** and **Settings → Draw & Sound**.
   - When disabled: immediately clears active/stored desktop ink, keeps the full-screen annotation overlay hidden, and lets the center pad operate cleanly as a **Shapes Only** surface (with optional HUD trail preview & pencil sound/haptics).
2. **Spatial Stereo Writing Sound (`WritingSoundEngine`)**:
   - Adds subtle stereo panning (`x in [0, 1] -> pan in [-0.30, +0.30]`) so pencil/marker sound tracks your finger across left/right speakers/headphones.
   - Adds a gentle 10ms nib-contact micro-transient on stroke start for realistic tactile grounding.
3. **Resampled Shape Recognizer + Live Shape Preview (`ShapeRecognizer`)**:
   - Resamples candidate strokes to 32 equidistant points so fast flicks and slow drawings match with equal accuracy.
   - Computes live shape match preview (`previewShape`) while drawing so the HUD displays what action will trigger before lifting your finger.
4. **30 Total Actions (`TrackpadAction`)**:
   - Added `volumeUp`, `volumeDown`, `newTab`, `reopenTab`, `copySelection`, `pasteSelection`, `undoApp`, `switchApp`, `toggleDarkMode`, `openDownloads`.
5. **Multi-Display Awareness**:
   - `OverlayWindow`, `MiniToastWindow`, and `ScreenAnnotationWindow` follow the screen containing the active mouse cursor.
6. **Live-State Top Buttons & Smooth HUD**:
   - Mute button highlights coral when muted; Ink Mode / Color buttons reflect live selections.
   - Subtle pop-in scale animation on HUD show, cleaner menu bar organization with quick color dots and conditional drawing controls.
