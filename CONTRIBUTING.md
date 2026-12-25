# Contributing to szzpect trackpad

Thanks for checking out **szzpect trackpad**! This is an open-source student systems-programming project built in native Swift for macOS (Apple Silicon). Contributions, bug reports, and ideas are welcome.

## Development Workflow

1. Fork this repository and clone your fork:
   ```bash
   git clone https://github.com/<your-username>/szzpect-trackpad.git
   cd szzpect-trackpad
   ```
2. Make your changes inside `Sources/SzzpectTrackpad/`.
3. Build, package, and verify locally:
   ```bash
   ./build_app.sh
   codesign --verify --deep --strict "dist/szzpect trackpad.app"
   ```
4. Test both **with Accessibility granted** (cursor lock, global shortcuts) and **without** (fallback monitor, menu bar preview).
5. Open a Pull Request describing:
   - What subsystem you modified
   - How you verified it on your Mac / macOS version
   - Any idle CPU or haptic behavior impacts

## Code & Design Principles

- **Zero external dependencies:** Pure Swift, AppKit, SwiftUI, CoreAudio, AVFoundation, CoreGraphics, and ApplicationServices.
- **No proprietary assets or copied code:** Keep all implementations clean-room and original.
- **Battery-first:** Never publish SwiftUI state or run audio DSP continuously while idle (`0.0%` idle CPU target).
- **Safety boundaries:** Never ask users to disable SIP, and always ensure hardware cursor association (`CGAssociateMouseAndMouseCursorPosition(1)`) is restored on release, sleep, or exit.
- **Accessibility-friendly:** Keep `swift build` clean using only Xcode Command Line Tools (no mandatory `.xcodeproj`).
