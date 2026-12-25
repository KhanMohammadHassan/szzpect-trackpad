import AppKit
import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

final class SystemController {
    static let shared = SystemController()

    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private var displayServicesHandle: UnsafeMutableRawPointer?
    private var getBrightnessFn: GetBrightnessFn?
    private var setBrightnessFn: SetBrightnessFn?

    // NX_KEYTYPE values from IOKit/hidsystem/ev_keymap.h
    private enum MediaKey: Int32 {
        case soundUp = 0
        case soundDown = 1
        case brightnessUp = 2
        case brightnessDown = 3
        case mute = 7
        case play = 16
        case next = 17
        case previous = 18
    }

    private init() {
        loadDisplayServices()
    }

    private func loadDisplayServices() {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let handle = dlopen(path, RTLD_LAZY) else { return }
        displayServicesHandle = handle

        if let sym = dlsym(handle, "DisplayServicesGetBrightness") {
            getBrightnessFn = unsafeBitCast(sym, to: GetBrightnessFn.self)
        }
        if let sym = dlsym(handle, "DisplayServicesSetBrightness") {
            setBrightnessFn = unsafeBitCast(sym, to: SetBrightnessFn.self)
        }
    }

    // MARK: - Volume (CoreAudio)

    func getVolume() -> Float {
        guard let deviceID = defaultOutputDevice() else { return 0.5 }
        var volume: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
        return status == noErr ? max(0, min(1, volume)) : 0.5
    }

    func setVolume(_ value: Float) {
        guard let deviceID = defaultOutputDevice() else { return }
        var clamped = max(0.0, min(1.0, value))
        let size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &address) {
            AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &clamped)
            if clamped > 0.01 && isMuted() {
                setMuted(false)
            }
        }
    }

    func isMuted() -> Bool {
        guard let deviceID = defaultOutputDevice() else { return false }
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted)
        return status == noErr && muted != 0
    }

    func setMuted(_ muted: Bool) {
        guard let deviceID = defaultOutputDevice() else { return }
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &address) {
            AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value)
        }
    }

    func toggleMute() {
        setMuted(!isMuted())
    }

    private func defaultOutputDevice() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        return status == noErr && deviceID != 0 ? deviceID : nil
    }

    // MARK: - Brightness (DisplayServices targeting cursor display, with media key fallback)

    private func cursorDisplayID() -> CGDirectDisplayID {
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main,
           let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return CGDirectDisplayID(num.uint32Value)
        }
        return CGMainDisplayID()
    }

    func getBrightness() -> Float {
        let target = cursorDisplayID()
        var brightness: Float = 0.75
        if let getFn = getBrightnessFn {
            if getFn(target, &brightness) == 0 {
                return max(0, min(1, brightness))
            }
            if target != CGMainDisplayID() && getFn(CGMainDisplayID(), &brightness) == 0 {
                return max(0, min(1, brightness))
            }
        }
        return brightness
    }

    func setBrightness(_ value: Float) {
        let clamped = max(0.0, min(1.0, value))
        let target = cursorDisplayID()
        if let setFn = setBrightnessFn {
            if setFn(target, clamped) != 0 && target != CGMainDisplayID() {
                _ = setFn(CGMainDisplayID(), clamped)
            }
        } else {
            let current = getBrightness()
            if clamped > current + 0.03 {
                postMediaKey(.brightnessUp)
            } else if clamped < current - 0.03 {
                postMediaKey(.brightnessDown)
            }
        }
    }

    // MARK: - Actions

    /// Returns false if macOS blocked the AppleScript (e.g., Automation permission denied).
    @discardableResult
    func perform(_ action: TrackpadAction) -> Bool {
        switch action {
        case .none, .clearDrawing, .undoDrawing, .cycleInkMode, .cycleInkColor, .toggleOnScreenInk:
            return true
        case .previousTrack:
            postMediaKey(.previous)
        case .playPause:
            postMediaKey(.play)
        case .nextTrack:
            postMediaKey(.next)
        case .toggleMute:
            toggleMute()
        case .volumeUp:
            setVolume(getVolume() + 0.0625)
        case .volumeDown:
            setVolume(getVolume() - 0.0625)
        case .missionControl:
            postKeyCombo(keyCode: 126, flags: .maskControl) // Ctrl + Up
        case .appExpose:
            postKeyCombo(keyCode: 125, flags: .maskControl) // Ctrl + Down
        case .showDesktop:
            postKeyCombo(keyCode: 103, flags: []) // F11
        case .nextSpace:
            postKeyCombo(keyCode: 124, flags: .maskControl) // Ctrl + Right
        case .previousSpace:
            postKeyCombo(keyCode: 123, flags: .maskControl) // Ctrl + Left
        case .switchApp:
            postKeyCombo(keyCode: 48, flags: .maskCommand) // Cmd + Tab
        case .spotlight:
            postKeyCombo(keyCode: 49, flags: .maskCommand) // Cmd + Space
        case .screenshotSelection:
            postKeyCombo(keyCode: 21, flags: [.maskCommand, .maskShift]) // Cmd + Shift + 4
        case .lockScreen:
            postKeyCombo(keyCode: 12, flags: [.maskControl, .maskCommand]) // Ctrl + Cmd + Q
        case .browserBack:
            postKeyCombo(keyCode: 33, flags: .maskCommand) // Cmd + [
        case .browserForward:
            postKeyCombo(keyCode: 30, flags: .maskCommand) // Cmd + ]
        case .newTab:
            postKeyCombo(keyCode: 17, flags: .maskCommand) // Cmd + T
        case .reopenTab:
            postKeyCombo(keyCode: 17, flags: [.maskCommand, .maskShift]) // Cmd + Shift + T
        case .closeTab:
            postKeyCombo(keyCode: 13, flags: .maskCommand) // Cmd + W
        case .copySelection:
            postKeyCombo(keyCode: 8, flags: .maskCommand) // Cmd + C
        case .pasteSelection:
            postKeyCombo(keyCode: 9, flags: .maskCommand) // Cmd + V
        case .undoApp:
            postKeyCombo(keyCode: 6, flags: .maskCommand) // Cmd + Z
        case .toggleDarkMode:
            return toggleSystemDarkMode()
        case .openDownloads:
            if let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                NSWorkspace.shared.open(downloads)
            }
        }
        return true
    }

    private func toggleSystemDarkMode() -> Bool {
        let script = "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode"
        if let appleScript = NSAppleScript(source: script) {
            var error: NSDictionary?
            appleScript.executeAndReturnError(&error)
            return error == nil
        }
        return false
    }

    // MARK: - Low-level Event Posting

    private func postMediaKey(_ key: MediaKey) {
        func send(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = Int((key.rawValue << 16) | ((down ? 0xa : 0xb) << 8))
            guard let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ) else { return }
            event.cgEvent?.post(tap: .cghidEventTap)
        }
        send(down: true)
        send(down: false)
    }

    private func postKeyCombo(keyCode: CGKeyCode, flags: CGEventFlags) {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
