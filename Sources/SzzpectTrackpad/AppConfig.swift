import Foundation
import CoreGraphics
import ServiceManagement
import SwiftUI

enum TriggerKey: String, CaseIterable, Identifiable {
    case option = "option"
    case rightOption = "rightOption"
    case control = "control"
    case rightCommand = "rightCommand"
    case functionKey = "functionKey"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .option: return "Either Option (⌥)"
        case .rightOption: return "Right Option (⌥)"
        case .control: return "Control (⌃)"
        case .rightCommand: return "Right Command (⌘)"
        case .functionKey: return "Fn / Globe"
        }
    }

    var shortBadge: String {
        switch self {
        case .option: return "⌥"
        case .rightOption: return "R⌥"
        case .control: return "⌃"
        case .rightCommand: return "R⌘"
        case .functionKey: return "Fn"
        }
    }

    func isHeld(in flags: CGEventFlags, keyCode: UInt16? = nil) -> Bool {
        let raw = flags.rawValue
        let nxRightOptionMask: UInt64 = 0x00000040
        let nxRightCommandMask: UInt64 = 0x00000010

        switch self {
        case .option:
            return flags.contains(.maskAlternate)
        case .rightOption:
            return (flags.contains(.maskAlternate) && (raw & nxRightOptionMask != 0))
                || (keyCode == 61 && flags.contains(.maskAlternate))
        case .control:
            return flags.contains(.maskControl)
        case .rightCommand:
            return (flags.contains(.maskCommand) && (raw & nxRightCommandMask != 0))
                || (keyCode == 54 && flags.contains(.maskCommand))
        case .functionKey:
            return flags.contains(.maskSecondaryFn)
        }
    }
}

enum HapticStrength: String, CaseIterable, Identifiable {
    case off = "off"
    case subtle = "subtle"
    case crisp = "crisp"
    case strong = "strong"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .off: return "Off"
        case .subtle: return "Subtle"
        case .crisp: return "Crisp"
        case .strong: return "Strong"
        }
    }
}

enum HUDPosition: String, CaseIterable, Identifiable {
    case bottomCenter = "bottomCenter"
    case center = "center"
    case topCenter = "topCenter"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bottomCenter: return "Bottom Center"
        case .center: return "Screen Center"
        case .topCenter: return "Top Center"
        }
    }
}

enum SliderMode: String, CaseIterable, Identifiable {
    case relative = "relative"
    case absolute = "absolute"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .relative: return "Relative (Smooth)"
        case .absolute: return "Absolute Position"
        }
    }
}

enum InkMode: String, CaseIterable, Identifiable {
    case laser = "laser"
    case pen = "pen"
    case highlighter = "highlighter"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .laser: return "Laser (Fades)"
        case .pen: return "Pen (Stays)"
        case .highlighter: return "Highlighter"
        }
    }

    var shortName: String {
        switch self {
        case .laser: return "Laser"
        case .pen: return "Pen"
        case .highlighter: return "Marker"
        }
    }

    var symbolName: String {
        switch self {
        case .laser: return "rays"
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        }
    }
}

enum InkColor: String, CaseIterable, Identifiable {
    case cyan = "cyan"
    case amber = "amber"
    case coral = "coral"
    case mint = "mint"
    case white = "white"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cyan: return "Cyan"
        case .amber: return "Amber"
        case .coral: return "Coral"
        case .mint: return "Mint"
        case .white: return "White"
        }
    }

    var color: Color {
        switch self {
        case .cyan: return Color(red: 0.18, green: 0.86, blue: 1.0)
        case .amber: return Color(red: 1.0, green: 0.80, blue: 0.18)
        case .coral: return Color(red: 1.0, green: 0.36, blue: 0.42)
        case .mint: return Color(red: 0.28, green: 0.94, blue: 0.65)
        case .white: return Color.white
        }
    }
}

enum WritingSoundStyle: String, CaseIterable, Identifiable {
    case pencil = "pencil"
    case marker = "marker"
    case stylus = "stylus"
    case off = "off"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pencil: return "Pencil on Paper"
        case .marker: return "Felt Marker"
        case .stylus: return "Soft Stylus"
        case .off: return "Off"
        }
    }
}

enum TrackpadAction: String, CaseIterable, Identifiable {
    case none = "none"
    case previousTrack = "previousTrack"
    case playPause = "playPause"
    case nextTrack = "nextTrack"
    case toggleMute = "toggleMute"
    case volumeUp = "volumeUp"
    case volumeDown = "volumeDown"
    case clearDrawing = "clearDrawing"
    case undoDrawing = "undoDrawing"
    case cycleInkMode = "cycleInkMode"
    case cycleInkColor = "cycleInkColor"
    case toggleOnScreenInk = "toggleOnScreenInk"
    case missionControl = "missionControl"
    case appExpose = "appExpose"
    case showDesktop = "showDesktop"
    case nextSpace = "nextSpace"
    case previousSpace = "previousSpace"
    case switchApp = "switchApp"
    case spotlight = "spotlight"
    case screenshotSelection = "screenshotSelection"
    case lockScreen = "lockScreen"
    case browserBack = "browserBack"
    case browserForward = "browserForward"
    case newTab = "newTab"
    case reopenTab = "reopenTab"
    case closeTab = "closeTab"
    case copySelection = "copySelection"
    case pasteSelection = "pasteSelection"
    case undoApp = "undoApp"
    case toggleDarkMode = "toggleDarkMode"
    case openDownloads = "openDownloads"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "None"
        case .previousTrack: return "Prev"
        case .playPause: return "Play"
        case .nextTrack: return "Next"
        case .toggleMute: return "Mute"
        case .volumeUp: return "Vol +"
        case .volumeDown: return "Vol −"
        case .clearDrawing: return "Clear"
        case .undoDrawing: return "Undo Ink"
        case .cycleInkMode: return "Ink Mode"
        case .cycleInkColor: return "Color"
        case .toggleOnScreenInk: return "Ink On/Off"
        case .missionControl: return "Spaces"
        case .appExpose: return "Exposé"
        case .showDesktop: return "Desktop"
        case .nextSpace: return "Space →"
        case .previousSpace: return "← Space"
        case .switchApp: return "Last App"
        case .spotlight: return "Search"
        case .screenshotSelection: return "Snap"
        case .lockScreen: return "Lock"
        case .browserBack: return "Back"
        case .browserForward: return "Forward"
        case .newTab: return "New Tab"
        case .reopenTab: return "Reopen"
        case .closeTab: return "Close Tab"
        case .copySelection: return "Copy"
        case .pasteSelection: return "Paste"
        case .undoApp: return "Undo"
        case .toggleDarkMode: return "Theme"
        case .openDownloads: return "Downloads"
        }
    }

    var fullName: String {
        switch self {
        case .none: return "None"
        case .previousTrack: return "Previous Track"
        case .playPause: return "Play / Pause"
        case .nextTrack: return "Next Track"
        case .toggleMute: return "Toggle Mute"
        case .volumeUp: return "Volume Up (+6%)"
        case .volumeDown: return "Volume Down (−6%)"
        case .clearDrawing: return "Clear Screen Ink"
        case .undoDrawing: return "Undo Last Ink Stroke"
        case .cycleInkMode: return "Cycle Ink Mode (Laser/Pen/Marker)"
        case .cycleInkColor: return "Cycle Ink Color"
        case .toggleOnScreenInk: return "Toggle On-Screen Writing"
        case .missionControl: return "Mission Control"
        case .appExpose: return "App Exposé"
        case .showDesktop: return "Show Desktop"
        case .nextSpace: return "Next Space"
        case .previousSpace: return "Previous Space"
        case .switchApp: return "Switch to Previous App (⌘Tab)"
        case .spotlight: return "Spotlight Search (⌘Space)"
        case .screenshotSelection: return "Screenshot Selection (⇧⌘4)"
        case .lockScreen: return "Lock Screen (⌃⌘Q)"
        case .browserBack: return "Back (⌘[)"
        case .browserForward: return "Forward (⌘])"
        case .newTab: return "New Tab (⌘T)"
        case .reopenTab: return "Reopen Closed Tab (⇧⌘T)"
        case .closeTab: return "Close Tab (⌘W)"
        case .copySelection: return "Copy (⌘C)"
        case .pasteSelection: return "Paste (⌘V)"
        case .undoApp: return "Undo (⌘Z)"
        case .toggleDarkMode: return "Toggle Dark / Light Mode"
        case .openDownloads: return "Open Downloads Folder"
        }
    }

    var symbolName: String {
        switch self {
        case .none: return "circle.slash"
        case .previousTrack: return "backward.fill"
        case .playPause: return "playpause.fill"
        case .nextTrack: return "forward.fill"
        case .toggleMute: return "speaker.slash.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .clearDrawing: return "trash"
        case .undoDrawing: return "arrow.uturn.backward"
        case .cycleInkMode: return "pencil.and.outline"
        case .cycleInkColor: return "paintpalette.fill"
        case .toggleOnScreenInk: return "scribble.variable"
        case .missionControl: return "rectangle.3.group"
        case .appExpose: return "rectangle.stack"
        case .showDesktop: return "macwindow.on.rectangle"
        case .nextSpace: return "arrow.right.square"
        case .previousSpace: return "arrow.left.square"
        case .switchApp: return "arrow.left.arrow.right"
        case .spotlight: return "magnifyingglass"
        case .screenshotSelection: return "camera.viewfinder"
        case .lockScreen: return "lock.fill"
        case .browserBack: return "chevron.left"
        case .browserForward: return "chevron.right"
        case .newTab: return "plus.square"
        case .reopenTab: return "arrow.counterclockwise.circle"
        case .closeTab: return "xmark.square"
        case .copySelection: return "doc.on.doc"
        case .pasteSelection: return "doc.on.clipboard"
        case .undoApp: return "arrow.uturn.left"
        case .toggleDarkMode: return "circle.lefthalf.filled"
        case .openDownloads: return "arrow.down.circle"
        }
    }
}

enum TopButton: Int, CaseIterable, Identifiable {
    case slot0 = 0
    case slot1 = 1
    case slot2 = 2
    case slot3 = 3

    var id: Int { rawValue }

    var defaultAction: TrackpadAction {
        switch self {
        case .slot0: return .previousTrack
        case .slot1: return .playPause
        case .slot2: return .nextTrack
        case .slot3: return .toggleMute
        }
    }
}

final class AppSettings: ObservableObject {
    private enum Keys {
        static let enabled = "szzpect.enabled"
        static let triggerKey = "szzpect.triggerKey"
        static let lockCursor = "szzpect.lockCursor"
        static let showOverlayOnTrigger = "szzpect.showOverlayOnTrigger"
        static let showMiniToastWhenHidden = "szzpect.showMiniToastWhenHidden"
        static let overlayOpacity = "szzpect.overlayOpacity"
        static let hudPosition = "szzpect.hudPosition"
        static let sliderMode = "szzpect.sliderMode"
        static let edgeWidth = "szzpect.edgeWidth"
        static let sliderSensitivity = "szzpect.sliderSensitivity"
        static let inkMode = "szzpect.inkMode"
        static let inkColor = "szzpect.inkColor"
        static let drawOnScreen = "szzpect.drawOnScreen"
        static let writingSoundStyle = "szzpect.writingSoundStyle"
        static let writingSoundVolume = "szzpect.writingSoundVolume"
        static let persistMarks = "szzpect.persistMarks"
        static let strokeFadeDuration = "szzpect.strokeFadeDuration"
        static let enableShapeActions = "szzpect.enableShapeActions"
        static let hapticStrength = "szzpect.hapticStrength"
        static let hapticsOnActivation = "szzpect.hapticsOnActivation"
        static let hapticsOnSliders = "szzpect.hapticsOnSliders"
        static let hapticsOnButtons = "szzpect.hapticsOnButtons"
        static let hapticsOnWriting = "szzpect.hapticsOnWriting"
        static let topButtonPrefix = "szzpect.topButton."
        static let shapeActionPrefix = "szzpect.shapeAction."
        static let hasCompletedOnboarding = "szzpect.hasCompletedOnboarding"
    }

    // Core
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Keys.enabled) }
    }
    @Published var triggerKey: TriggerKey {
        didSet { UserDefaults.standard.set(triggerKey.rawValue, forKey: Keys.triggerKey) }
    }
    @Published var lockCursorWhenActive: Bool {
        didSet { UserDefaults.standard.set(lockCursorWhenActive, forKey: Keys.lockCursor) }
    }

    // Overlay
    @Published var showOverlayOnTrigger: Bool {
        didSet { UserDefaults.standard.set(showOverlayOnTrigger, forKey: Keys.showOverlayOnTrigger) }
    }
    @Published var showMiniToastWhenHidden: Bool {
        didSet { UserDefaults.standard.set(showMiniToastWhenHidden, forKey: Keys.showMiniToastWhenHidden) }
    }
    @Published var overlayOpacity: Double {
        didSet { UserDefaults.standard.set(overlayOpacity, forKey: Keys.overlayOpacity) }
    }
    @Published var hudPosition: HUDPosition {
        didSet { UserDefaults.standard.set(hudPosition.rawValue, forKey: Keys.hudPosition) }
    }

    // Zones & Sliders
    @Published var sliderMode: SliderMode {
        didSet { UserDefaults.standard.set(sliderMode.rawValue, forKey: Keys.sliderMode) }
    }
    @Published var edgeWidth: Double {
        didSet { UserDefaults.standard.set(edgeWidth, forKey: Keys.edgeWidth) }
    }
    @Published var sliderSensitivity: Double {
        didSet { UserDefaults.standard.set(sliderSensitivity, forKey: Keys.sliderSensitivity) }
    }

    // Screen Annotation & Writing Sound
    @Published var drawOnScreen: Bool {
        didSet { UserDefaults.standard.set(drawOnScreen, forKey: Keys.drawOnScreen) }
    }
    @Published var inkMode: InkMode {
        didSet { UserDefaults.standard.set(inkMode.rawValue, forKey: Keys.inkMode) }
    }
    @Published var inkColor: InkColor {
        didSet { UserDefaults.standard.set(inkColor.rawValue, forKey: Keys.inkColor) }
    }
    @Published var writingSoundStyle: WritingSoundStyle {
        didSet { UserDefaults.standard.set(writingSoundStyle.rawValue, forKey: Keys.writingSoundStyle) }
    }
    @Published var writingSoundVolume: Double {
        didSet { UserDefaults.standard.set(writingSoundVolume, forKey: Keys.writingSoundVolume) }
    }
    /// When false (default), marks fade out swiftly after lifting; when true, marks stay on screen until cleared.
    @Published var persistMarks: Bool {
        didSet { UserDefaults.standard.set(persistMarks, forKey: Keys.persistMarks) }
    }
    /// Duration in seconds before a fading mark vanishes completely (default 0.45s).
    @Published var strokeFadeDuration: Double {
        didSet { UserDefaults.standard.set(strokeFadeDuration, forKey: Keys.strokeFadeDuration) }
    }
    @Published var enableShapeActions: Bool {
        didSet { UserDefaults.standard.set(enableShapeActions, forKey: Keys.enableShapeActions) }
    }
    @Published var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    // Haptics
    @Published var hapticStrength: HapticStrength {
        didSet { UserDefaults.standard.set(hapticStrength.rawValue, forKey: Keys.hapticStrength) }
    }
    @Published var hapticsOnActivation: Bool {
        didSet { UserDefaults.standard.set(hapticsOnActivation, forKey: Keys.hapticsOnActivation) }
    }
    @Published var hapticsOnSliders: Bool {
        didSet { UserDefaults.standard.set(hapticsOnSliders, forKey: Keys.hapticsOnSliders) }
    }
    @Published var hapticsOnButtons: Bool {
        didSet { UserDefaults.standard.set(hapticsOnButtons, forKey: Keys.hapticsOnButtons) }
    }
    @Published var hapticsOnWriting: Bool {
        didSet { UserDefaults.standard.set(hapticsOnWriting, forKey: Keys.hapticsOnWriting) }
    }

    // Mappings
    @Published var topButtonActions: [Int: TrackpadAction]
    @Published var shapeActions: [DrawnShape: TrackpadAction]

    // Zone bounds: generous top 26% strictly reserved for buttons; bottom edge fully reclaimed for canvas
    var leftEdgeMaxX: CGFloat { CGFloat(max(0.10, min(0.22, edgeWidth))) }
    var rightEdgeMinX: CGFloat { 1.0 - leftEdgeMaxX }
    let topEdgeMinY: CGFloat = 0.74

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                objectWillChange.send()
            } catch {}
        }
    }

    init() {
        let d = UserDefaults.standard

        isEnabled = d.object(forKey: Keys.enabled) == nil ? true : d.bool(forKey: Keys.enabled)
        triggerKey = d.string(forKey: Keys.triggerKey).flatMap(TriggerKey.init(rawValue:)) ?? .option
        lockCursorWhenActive = d.object(forKey: Keys.lockCursor) == nil ? true : d.bool(forKey: Keys.lockCursor)

        showOverlayOnTrigger = d.object(forKey: Keys.showOverlayOnTrigger) == nil ? true : d.bool(forKey: Keys.showOverlayOnTrigger)
        showMiniToastWhenHidden = d.object(forKey: Keys.showMiniToastWhenHidden) == nil ? true : d.bool(forKey: Keys.showMiniToastWhenHidden)
        let savedOpacity = d.object(forKey: Keys.overlayOpacity) == nil ? 0.94 : d.double(forKey: Keys.overlayOpacity)
        overlayOpacity = max(0.35, min(1.0, savedOpacity))
        hudPosition = d.string(forKey: Keys.hudPosition).flatMap(HUDPosition.init(rawValue:)) ?? .bottomCenter

        sliderMode = d.string(forKey: Keys.sliderMode).flatMap(SliderMode.init(rawValue:)) ?? .relative
        let savedEdge = d.object(forKey: Keys.edgeWidth) == nil ? 0.14 : d.double(forKey: Keys.edgeWidth)
        edgeWidth = max(0.10, min(0.22, savedEdge))
        let savedSens = d.object(forKey: Keys.sliderSensitivity) == nil ? 1.25 : d.double(forKey: Keys.sliderSensitivity)
        sliderSensitivity = max(0.6, min(2.4, savedSens))

        drawOnScreen = d.object(forKey: Keys.drawOnScreen) == nil ? true : d.bool(forKey: Keys.drawOnScreen)
        inkMode = d.string(forKey: Keys.inkMode).flatMap(InkMode.init(rawValue:)) ?? .laser
        inkColor = d.string(forKey: Keys.inkColor).flatMap(InkColor.init(rawValue:)) ?? .cyan
        writingSoundStyle = d.string(forKey: Keys.writingSoundStyle).flatMap(WritingSoundStyle.init(rawValue:)) ?? .pencil
        let savedSoundVol = d.object(forKey: Keys.writingSoundVolume) == nil ? 0.60 : d.double(forKey: Keys.writingSoundVolume)
        writingSoundVolume = max(0.0, min(1.0, savedSoundVol))
        persistMarks = d.object(forKey: Keys.persistMarks) == nil ? false : d.bool(forKey: Keys.persistMarks)
        let savedFade = d.object(forKey: Keys.strokeFadeDuration) == nil ? 0.45 : d.double(forKey: Keys.strokeFadeDuration)
        strokeFadeDuration = max(0.20, min(2.0, savedFade))
        enableShapeActions = d.object(forKey: Keys.enableShapeActions) == nil ? true : d.bool(forKey: Keys.enableShapeActions)
        hasCompletedOnboarding = d.bool(forKey: Keys.hasCompletedOnboarding)

        hapticStrength = d.string(forKey: Keys.hapticStrength).flatMap(HapticStrength.init(rawValue:)) ?? .crisp
        hapticsOnActivation = d.object(forKey: Keys.hapticsOnActivation) == nil ? true : d.bool(forKey: Keys.hapticsOnActivation)
        hapticsOnSliders = d.object(forKey: Keys.hapticsOnSliders) == nil ? true : d.bool(forKey: Keys.hapticsOnSliders)
        hapticsOnButtons = d.object(forKey: Keys.hapticsOnButtons) == nil ? true : d.bool(forKey: Keys.hapticsOnButtons)
        hapticsOnWriting = d.object(forKey: Keys.hapticsOnWriting) == nil ? true : d.bool(forKey: Keys.hapticsOnWriting)

        var btns: [Int: TrackpadAction] = [:]
        for slot in TopButton.allCases {
            if let raw = d.string(forKey: Keys.topButtonPrefix + "\(slot.rawValue)"),
               let action = TrackpadAction(rawValue: raw) {
                btns[slot.rawValue] = action
            } else {
                btns[slot.rawValue] = slot.defaultAction
            }
        }
        topButtonActions = btns

        var shapes: [DrawnShape: TrackpadAction] = [:]
        for shape in DrawnShape.allCases {
            if let raw = d.string(forKey: Keys.shapeActionPrefix + shape.rawValue),
               let action = TrackpadAction(rawValue: raw) {
                shapes[shape] = action
            } else {
                shapes[shape] = shape.defaultAction
            }
        }
        shapeActions = shapes
    }

    func action(for button: TopButton) -> TrackpadAction {
        topButtonActions[button.rawValue] ?? button.defaultAction
    }

    func setAction(_ action: TrackpadAction, for button: TopButton) {
        topButtonActions[button.rawValue] = action
        UserDefaults.standard.set(action.rawValue, forKey: Keys.topButtonPrefix + "\(button.rawValue)")
    }

    func action(for shape: DrawnShape) -> TrackpadAction {
        shapeActions[shape] ?? shape.defaultAction
    }

    func setAction(_ action: TrackpadAction, for shape: DrawnShape) {
        shapeActions[shape] = action
        UserDefaults.standard.set(action.rawValue, forKey: Keys.shapeActionPrefix + shape.rawValue)
    }

    func cycleInkMode() {
        let all = InkMode.allCases
        let next = ((all.firstIndex(of: inkMode) ?? 0) + 1) % all.count
        inkMode = all[next]
    }

    func cycleInkColor() {
        let all = InkColor.allCases
        let next = ((all.firstIndex(of: inkColor) ?? 0) + 1) % all.count
        inkColor = all[next]
    }

    func resetMappingsToDefaults() {
        for slot in TopButton.allCases {
            setAction(slot.defaultAction, for: slot)
        }
        for shape in DrawnShape.allCases {
            setAction(shape.defaultAction, for: shape)
        }
    }
}
