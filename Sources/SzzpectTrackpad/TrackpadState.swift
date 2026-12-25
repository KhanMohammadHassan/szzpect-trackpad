import Foundation
import CoreGraphics
import SwiftUI

enum ActiveZone: Equatable {
    case none
    case brightness
    case volume
    case topButton(TopButton)
    case drawCanvas
}

final class TrackpadState: ObservableObject {
    @Published var isOverlayVisible = false
    @Published var isTriggerHeld = false
    @Published var isPreviewMode = false

    @Published var brightness: Float = SystemController.shared.getBrightness()
    @Published var volume: Float = SystemController.shared.getVolume()
    @Published var isMuted: Bool = SystemController.shared.isMuted()

    @Published var activeZone: ActiveZone = .none
    @Published var currentTouch: CGPoint? = nil
    @Published var highlightedButton: TopButton? = nil

    // Live full-screen annotation & HUD mirrored sketch state
    @Published var screenStrokes: [ScreenStroke] = []
    @Published var activeCanvasStroke: [CGPoint] = [] // Normalized [0, 1] x [0, 1] in full screen space
    @Published var activeCanvasCursor: CGPoint? = nil
    @Published var isDrawingOnScreen = false
    @Published var liveShapePreview: DrawnShape? = nil

    @Published var toastText: String? = nil
    @Published var toastSymbol: String? = nil
    @Published var miniToastVisible = false

    @Published var accessibilityGranted: Bool = false
    @Published var multitouchAvailable: Bool = false
    @Published var actuatorReady: Bool = false
    @Published var activeTouchCount: Int = 0
    @Published var lastEventDebug: String = "Waiting for key..."
    @Published var lastTouchDebug: String = "Waiting for touch..."
    @Published var showDiagnostics: Bool = false
    @Published var selectedSettingsTab: Int = 0

    private var lockedTouchID: Int32? = nil
    private var lastTouchReleaseTime: CFTimeInterval = 0
    private var lastButtonFireTimes: [TrackpadAction: CFTimeInterval] = [:]

    private var sliderAnchorY: CGFloat? = nil
    private var sliderAnchorValue: Float = 0.5
    private var lastBrightnessPip: Int = -1
    private var lastVolumePip: Int = -1
    private var lastHitBoundaryBrightness = false
    private var lastHitBoundaryVolume = false

    // Stroke velocity tracking for realistic writing sound & haptics
    private var lastCanvasRawPos: CGPoint? = nil
    private var lastCanvasTimestamp: CFTimeInterval = 0
    private var lastGrainDistance: CGFloat = 0

    private var toastClearWorkItem: DispatchWorkItem? = nil
    private var fadeTimer: Timer? = nil

    private let system = SystemController.shared
    private let haptics = HapticEngine.shared
    private let sound = WritingSoundEngine.shared
    var settings: AppSettings

    init(settings: AppSettings) {
        self.settings = settings
    }

    func refreshSystemReadings() {
        brightness = system.getBrightness()
        volume = system.getVolume()
        isMuted = system.isMuted()
        lastBrightnessPip = Int(round(brightness * 16))
        lastVolumePip = Int(round(volume * 16))
    }

    func setTriggerActive(_ active: Bool) {
        guard active != isTriggerHeld else { return }
        isTriggerHeld = active
        if active {
            refreshSystemReadings()
            haptics.play(.activation, settings: settings)
            if settings.showOverlayOnTrigger || isPreviewMode {
                isOverlayVisible = true
            }
        } else {
            finishCurrentInteraction()
            sound.silence()
            haptics.play(.release, settings: settings)
            if !isPreviewMode {
                isOverlayVisible = false
            }
        }
    }

    func setPreviewMode(_ preview: Bool) {
        isPreviewMode = preview
        if preview {
            refreshSystemReadings()
            isOverlayVisible = true
        } else {
            finishCurrentInteraction()
            sound.silence()
            if !isTriggerHeld || !settings.showOverlayOnTrigger {
                isOverlayVisible = false
            }
        }
    }

    func syncOverlayVisibilityWithSetting() {
        if isPreviewMode {
            isOverlayVisible = true
        } else if isTriggerHeld && settings.showOverlayOnTrigger {
            isOverlayVisible = true
        } else {
            isOverlayVisible = false
        }
    }

    func clearScreenDrawings() {
        fadeTimer?.invalidate()
        fadeTimer = nil
        screenStrokes.removeAll()
        activeCanvasStroke.removeAll()
        isDrawingOnScreen = false
        activeCanvasCursor = nil
        showToast("Cleared Canvas", symbol: "trash")
    }

    func undoLastStroke() {
        guard !screenStrokes.isEmpty else { return }
        _ = screenStrokes.removeLast()
        if screenStrokes.isEmpty {
            fadeTimer?.invalidate()
            fadeTimer = nil
        }
        showToast("Undid Stroke", symbol: "arrow.uturn.backward")
    }

    func handleDrawOnScreenChanged() {
        if !settings.drawOnScreen {
            fadeTimer?.invalidate()
            fadeTimer = nil
            screenStrokes.removeAll()
        }
    }

    func handlePersistSettingChanged() {
        if settings.persistMarks {
            fadeTimer?.invalidate()
            fadeTimer = nil
            for i in screenStrokes.indices {
                screenStrokes[i].opacity = 1.0
            }
        } else if !screenStrokes.isEmpty {
            // Reset age so existing marks fade smoothly and cleanly right away
            let now = Date()
            for i in screenStrokes.indices {
                screenStrokes[i].createdAt = now
            }
            ensureFadeTimerRunning()
        }
    }

    private func ensureFadeTimerRunning() {
        guard !settings.persistMarks, fadeTimer == nil else { return }
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            if self.settings.persistMarks {
                timer.invalidate()
                self.fadeTimer = nil
                return
            }
            let now = Date()
            let duration = max(0.18, self.settings.strokeFadeDuration)
            let holdPortion = duration * 0.35
            let fadePortion = max(0.10, duration - holdPortion)

            var updated: [ScreenStroke] = []
            updated.reserveCapacity(self.screenStrokes.count)
            for var s in self.screenStrokes {
                let age = now.timeIntervalSince(s.createdAt)
                if age >= duration {
                    continue // Hard delete — can NEVER stay stuck on screen
                }
                if age <= holdPortion {
                    s.opacity = 1.0
                } else {
                    let t = min(1.0, (age - holdPortion) / fadePortion)
                    // Smooth cubic ease-out
                    s.opacity = Double(pow(1.0 - t, 2.2))
                }
                updated.append(s)
            }
            self.screenStrokes = updated
            if updated.isEmpty {
                timer.invalidate()
                self.fadeTimer = nil
            }
        }
    }

    func handleTouches(_ touches: [TrackpadTouch]) {
        let interactive = (isTriggerHeld || isPreviewMode) && settings.isEnabled
        guard interactive else {
            if lockedTouchID != nil {
                finishCurrentInteraction()
            }
            if showDiagnostics {
                if activeTouchCount != touches.count { activeTouchCount = touches.count }
                if let first = touches.first {
                    let msg = String(format: "x=%.2f y=%.2f (s=%d)", first.position.x, first.position.y, first.state)
                    if msg != lastTouchDebug { lastTouchDebug = msg }
                }
            } else if activeTouchCount != 0 {
                activeTouchCount = 0
            }
            return
        }

        if activeTouchCount != touches.count {
            activeTouchCount = touches.count
        }
        if showDiagnostics, let first = touches.first {
            let msg = String(format: "x=%.2f y=%.2f (s=%d)", first.position.x, first.position.y, first.state)
            if msg != lastTouchDebug { lastTouchDebug = msg }
        }

        let activeTouch: TrackpadTouch?
        if let lockedID = lockedTouchID {
            activeTouch = touches.first(where: { $0.id == lockedID })
        } else {
            // Brief dead-time after lifting prevents micro-bounce from firing a phantom second tap
            if CACurrentMediaTime() - lastTouchReleaseTime < 0.085 {
                return
            }
            activeTouch = touches.count == 1 ? touches.first : nil
        }

        guard let touch = activeTouch else {
            if lockedTouchID != nil {
                finishCurrentInteraction()
            }
            return
        }

        let pos = touch.position
        currentTouch = pos

        if lockedTouchID == nil {
            lockedTouchID = touch.id
            let zone = classifyZone(pos)
            activeZone = zone
            beginInteraction(in: zone, at: pos, touch: touch)
        } else {
            continueInteraction(in: activeZone, at: pos, touch: touch)
        }
    }

    /// Top 26% (y >= 0.74) across the ENTIRE width is strictly reserved for tap buttons.
    /// Left/Right edges below that control Brightness/Volume; everything else is the live canvas.
    private func classifyZone(_ pos: CGPoint) -> ActiveZone {
        if pos.y >= settings.topEdgeMinY {
            return .topButton(topButtonIndex(forX: pos.x))
        }
        if pos.x < settings.leftEdgeMaxX {
            return .brightness
        }
        if pos.x > settings.rightEdgeMinX {
            return .volume
        }
        return .drawCanvas
    }

    private func topButtonIndex(forX x: CGFloat) -> TopButton {
        let clamped = max(0.0, min(0.999, x))
        let index = Int(clamped * CGFloat(TopButton.allCases.count))
        return TopButton(rawValue: index) ?? .slot1
    }

    private func mapCanvasPoint(_ pos: CGPoint) -> CGPoint {
        let leftMax = settings.leftEdgeMaxX
        let spanX = max(0.08, settings.rightEdgeMinX - leftMax)
        let spanY = max(0.08, settings.topEdgeMinY)
        let nx = max(0, min(1, (pos.x - leftMax) / spanX))
        let ny = max(0, min(1, pos.y / spanY))
        return CGPoint(x: nx, y: ny)
    }

    private func beginInteraction(in zone: ActiveZone, at pos: CGPoint, touch: TrackpadTouch) {
        switch zone {
        case .brightness:
            refreshSystemReadings()
            sliderAnchorY = pos.y
            sliderAnchorValue = brightness
            lastHitBoundaryBrightness = false
            haptics.play(.zoneEnter, settings: settings)
            if settings.sliderMode == .absolute {
                applyBrightness(fromY: pos.y)
            }
        case .volume:
            refreshSystemReadings()
            sliderAnchorY = pos.y
            sliderAnchorValue = volume
            lastHitBoundaryVolume = false
            haptics.play(.zoneEnter, settings: settings)
            if settings.sliderMode == .absolute {
                applyVolume(fromY: pos.y)
            }
        case .topButton(let button):
            // Highlight only on press; commit strictly ONCE on clean lift to eliminate double-fire bounce!
            highlightedButton = button
            haptics.play(.zoneEnter, settings: settings)
        case .drawCanvas:
            let mapped = mapCanvasPoint(pos)
            isDrawingOnScreen = settings.drawOnScreen
            activeCanvasCursor = mapped
            activeCanvasStroke = [mapped]
            liveShapePreview = nil
            lastCanvasRawPos = pos
            lastCanvasTimestamp = CACurrentMediaTime()
            lastGrainDistance = 0
            sound.triggerNibTouch(
                style: settings.writingSoundStyle,
                volume: settings.writingSoundVolume,
                normalizedX: pos.x
            )
        case .none:
            break
        }
    }

    private func continueInteraction(in zone: ActiveZone, at pos: CGPoint, touch: TrackpadTouch) {
        switch zone {
        case .brightness:
            if settings.sliderMode == .relative, let anchorY = sliderAnchorY {
                let delta = Float(pos.y - anchorY) * Float(settings.sliderSensitivity)
                setBrightnessWithHaptics(sliderAnchorValue + delta)
            } else {
                applyBrightness(fromY: pos.y)
            }
        case .volume:
            if settings.sliderMode == .relative, let anchorY = sliderAnchorY {
                let delta = Float(pos.y - anchorY) * Float(settings.sliderSensitivity)
                setVolumeWithHaptics(sliderAnchorValue + delta)
            } else {
                applyVolume(fromY: pos.y)
            }
        case .topButton:
            // Stay locked inside .topButton (never draw even if finger dips slightly downward!)
            let current = topButtonIndex(forX: pos.x)
            if current != highlightedButton {
                highlightedButton = current
                haptics.play(.zoneEnter, settings: settings)
            }
        case .drawCanvas:
            let now = CACurrentMediaTime()
            let mapped = mapCanvasPoint(pos)
            activeCanvasCursor = mapped

            if let prevRaw = lastCanvasRawPos {
                let dt = max(0.004, now - lastCanvasTimestamp)
                let dist = hypot(pos.x - prevRaw.x, pos.y - prevRaw.y)
                let speed = dist / CGFloat(dt)

                // Drive realistic velocity-coupled + stereo-panned pencil/marker/stylus sound
                sound.updateStroke(
                    speed: speed,
                    contactSize: touch.size,
                    normalizedX: pos.x,
                    style: settings.writingSoundStyle,
                    volume: settings.writingSoundVolume
                )

                // Subtle paper-grain haptic tick proportional to writing movement
                lastGrainDistance += dist
                if lastGrainDistance >= 0.022 && speed > 0.06 {
                    lastGrainDistance = 0
                    haptics.play(.paperGrain, settings: settings)
                }

                if dist >= 0.004 {
                    activeCanvasStroke.append(mapped)
                    lastCanvasRawPos = pos
                    lastCanvasTimestamp = now
                    // Live shape preview while drawing (updates every few points for smoothness)
                    if settings.enableShapeActions && activeCanvasStroke.count >= 8 && activeCanvasStroke.count % 3 == 0 {
                        liveShapePreview = ShapeRecognizer.recognize(activeCanvasStroke)
                    }
                }
            } else {
                lastCanvasRawPos = pos
                lastCanvasTimestamp = now
            }
        case .none:
            break
        }
    }

    private func finishCurrentInteraction() {
        switch activeZone {
        case .topButton:
            // Commit EXACTLY ONCE on clean release, with strict 320ms cooldown per action
            if let button = highlightedButton {
                let action = settings.action(for: button)
                fireTopButtonWithDebounce(action)
            }
        case .drawCanvas:
            sound.silence()
            if !activeCanvasStroke.isEmpty {
                let strokePoints = activeCanvasStroke
                activeCanvasStroke.removeAll()

                // Only record visible on-screen strokes when "Draw on screen" is enabled
                if settings.drawOnScreen && strokePoints.count >= 3 {
                    let finished = ScreenStroke(
                        points: strokePoints,
                        color: settings.inkColor,
                        mode: settings.inkMode,
                        opacity: 1.0,
                        createdAt: Date()
                    )
                    screenStrokes.append(finished)
                    if screenStrokes.count > 80 {
                        screenStrokes.removeFirst(screenStrokes.count - 80)
                    }
                    if !settings.persistMarks {
                        ensureFadeTimerRunning()
                    }
                }

                // Trigger customizable shape action if enabled & clearly matched
                if settings.enableShapeActions,
                   let shape = ShapeRecognizer.recognize(strokePoints) {
                    let action = settings.action(for: shape)
                    if action != .none {
                        performCanvasOrSystemAction(action, badgePrefix: "\(shape.glyph)  ")
                        haptics.play(.shapeConfirm, settings: settings)
                    }
                }
            }
            isDrawingOnScreen = false
            activeCanvasCursor = nil
            liveShapePreview = nil
            lastCanvasRawPos = nil
            lastGrainDistance = 0
        default:
            break
        }

        if lockedTouchID != nil {
            lastTouchReleaseTime = CACurrentMediaTime()
        }
        lockedTouchID = nil
        activeZone = .none
        currentTouch = nil
        highlightedButton = nil
        sliderAnchorY = nil
    }

    private func fireTopButtonWithDebounce(_ action: TrackpadAction) {
        guard action != .none else { return }
        let now = CACurrentMediaTime()
        if let lastTime = lastButtonFireTimes[action], now - lastTime < 0.32 {
            return
        }
        lastButtonFireTimes[action] = now
        performCanvasOrSystemAction(action, badgePrefix: "")
        haptics.play(.buttonPress, settings: settings)
    }

    private func performCanvasOrSystemAction(_ action: TrackpadAction, badgePrefix: String) {
        switch action {
        case .clearDrawing:
            clearScreenDrawings()
        case .undoDrawing:
            undoLastStroke()
        case .cycleInkMode:
            settings.cycleInkMode()
            showToast("\(badgePrefix)Ink: \(settings.inkMode.shortName)", symbol: settings.inkMode.symbolName)
        case .cycleInkColor:
            settings.cycleInkColor()
            showToast("\(badgePrefix)Color: \(settings.inkColor.displayName)", symbol: "paintpalette.fill")
        case .toggleOnScreenInk:
            settings.drawOnScreen.toggle()
            handleDrawOnScreenChanged()
            showToast("\(badgePrefix)Screen Writing: \(settings.drawOnScreen ? "ON" : "OFF")", symbol: "scribble.variable")
        default:
            let ok = system.perform(action)
            if action == .toggleMute {
                isMuted = system.isMuted()
            }
            if !ok && action == .toggleDarkMode {
                showToast("Enable Automation in System Settings", symbol: "exclamationmark.triangle.fill")
            } else {
                showToast("\(badgePrefix)\(action.fullName)", symbol: action.symbolName)
            }
        }
    }

    private func applyBrightness(fromY y: CGFloat) {
        let normalized = Float(y / max(0.05, settings.topEdgeMinY))
        setBrightnessWithHaptics(normalized)
    }

    private func setBrightnessWithHaptics(_ rawValue: Float) {
        let clamped = max(0, min(1, rawValue))
        brightness = clamped
        system.setBrightness(clamped)

        let pip = Int(round(clamped * 16))
        if pip != lastBrightnessPip {
            lastBrightnessPip = pip
            if pip == 0 || pip == 16 {
                if !lastHitBoundaryBrightness {
                    lastHitBoundaryBrightness = true
                    haptics.play(.sliderBoundary, settings: settings)
                }
            } else {
                lastHitBoundaryBrightness = false
                haptics.play(.sliderTick, settings: settings)
            }
        }
        if !isOverlayVisible && settings.showMiniToastWhenHidden {
            showToast("Brightness \(Int(round(clamped * 100)))%", symbol: "sun.max.fill")
        }
    }

    private func applyVolume(fromY y: CGFloat) {
        let normalized = Float(y / max(0.05, settings.topEdgeMinY))
        setVolumeWithHaptics(normalized)
    }

    private func setVolumeWithHaptics(_ rawValue: Float) {
        let clamped = max(0, min(1, rawValue))
        volume = clamped
        system.setVolume(clamped)
        isMuted = system.isMuted()

        let pip = Int(round(clamped * 16))
        if pip != lastVolumePip {
            lastVolumePip = pip
            if pip == 0 || pip == 16 {
                if !lastHitBoundaryVolume {
                    lastHitBoundaryVolume = true
                    haptics.play(.sliderBoundary, settings: settings)
                }
            } else {
                lastHitBoundaryVolume = false
                haptics.play(.sliderTick, settings: settings)
            }
        }
        if !isOverlayVisible && settings.showMiniToastWhenHidden {
            showToast("Volume \(Int(round(clamped * 100)))%", symbol: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
        }
    }

    func showToast(_ text: String, symbol: String) {
        toastClearWorkItem?.cancel()
        toastText = text
        toastSymbol = symbol
        if !isOverlayVisible && settings.showMiniToastWhenHidden {
            miniToastVisible = true
        }
        let item = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.22)) {
                self?.toastText = nil
                self?.toastSymbol = nil
                self?.miniToastVisible = false
            }
        }
        toastClearWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: item)
    }
}
