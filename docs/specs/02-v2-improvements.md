# szzpect trackpad — v0.2 Improvements Specification

## Goals
1. **Disable Overlay on Trigger**: Allow users to hold the trigger key and use all trackpad controls silently without popping up the full HUD overlay (`showOverlayOnTrigger`), plus an optional lightweight mini-toast confirmation.
2. **True Force Touch Haptics (`HapticEngine`)**: Replace single generic `NSHapticFeedbackManager` calls with a dedicated hardware Force Touch engine using `MTActuatorCreateFromDeviceID` / `MTActuatorOpen` / `MTActuatorActuate` from `MultitouchSupport.framework` (with `NSHapticFeedbackManager` fallback), supporting:
   - Intensity profiles: `Off`, `Subtle`, `Crisp`, `Strong`
   - Contextual waveforms & multi-pulse patterns:
     - Trigger activation pulse & soft release pulse
     - Zone entry / top-button crossing tick
     - Slider 1/16 pip detents + distinct 0% / 100% boundary bounce
     - Media scrub step ticks
     - Top button tap click
     - Recognized gesture double-pulse confirmation (and soft reject pulse)
3. **Precision Relative Sliders**: Default edge sliders to **Relative Drag** (starting from current volume/brightness instead of jumping abruptly on touch), with a toggle for **Absolute** positioning.
4. **Expanded & Smarter Gestures**: Support 9 smoothed shapes (`○`, `→`, `←`, `↑`, `↓`, `∨`, `∧`, `Z`, `L`) with stroke fade-out animation and full user remapping.
5. **Customizable Controls & Settings Window**: Add a 3-tab Preferences window (`General`, `Haptics`, `Controls & Gestures`) supporting:
   - Trigger key, Show overlay toggle, Overlay opacity, HUD position (`Bottom Center`, `Center`, `Top Center`), Zone width, Relative vs Absolute sliders, Lock cursor, Launch at Login (`SMAppService.mainApp`)
   - Haptic strength, per-event toggles, live haptic test buttons
   - Full action remapping for all 4 top buttons and all 9 gestures.
6. **Polished HUD**: 16-pip slider rails, dynamic button icons/labels matching custom actions, fading stroke trail, cleaner glass aesthetics, and optional mini toast pill when the main overlay is disabled.
