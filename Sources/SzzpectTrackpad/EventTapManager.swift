import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

final class EventTapManager {
    private let settings: AppSettings
    private let state: TrackpadState

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var rightOptionHeld = false
    private var rightCommandHeld = false
    private var isCursorCurrentlyLocked = false
    private var unlockWatchdog: Timer?

    var onTriggerChanged: ((Bool) -> Void)?

    init(settings: AppSettings, state: TrackpadState) {
        self.settings = settings
        self.state = state
    }

    deinit {
        stop()
    }

    static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func start() {
        stop()
        let trusted = Self.isAccessibilityTrusted(prompt: false)
        state.accessibilityGranted = trusted

        if trusted {
            installCGEventTap()
        }
        if eventTap == nil {
            installFallbackNSEventMonitors()
        }
    }

    func stop() {
        unlockCursor()
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            self.runLoopSource = nil
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            self.eventTap = nil
        }
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        rightOptionHeld = false
        rightCommandHeld = false
    }

    /// True hardware-level cursor lock via CGAssociateMouseAndMouseCursorPosition(0).
    /// Guaranteed safe: unlocked immediately on key release, toggle off, sleep, or app quit.
    func updateCursorLock(shouldLock: Bool) {
        if shouldLock && !isCursorCurrentlyLocked {
            CGAssociateMouseAndMouseCursorPosition(0)
            isCursorCurrentlyLocked = true
            startUnlockWatchdog()
        } else if !shouldLock && isCursorCurrentlyLocked {
            unlockCursor()
        }
    }

    func unlockCursor() {
        unlockWatchdog?.invalidate()
        unlockWatchdog = nil
        CGAssociateMouseAndMouseCursorPosition(1)
        isCursorCurrentlyLocked = false
    }

    /// Safety watchdog: polls physical hardware modifier state while locked so the cursor
    /// can never get stuck frozen if macOS swallows a key-up event (e.g. during Mission Control / Space switch).
    private func startUnlockWatchdog() {
        unlockWatchdog?.invalidate()
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isCursorCurrentlyLocked else { return }
            self.unlockWatchdog = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
                guard let self else { return }
                let flags = CGEventSource.flagsState(.hidSystemState)
                let stillHeld = self.settings.isEnabled && self.settings.lockCursorWhenActive && self.settings.triggerKey.isHeld(in: flags)
                if !stillHeld {
                    self.unlockCursor()
                    if self.state.isTriggerHeld {
                        self.onTriggerChanged?(false)
                    }
                }
            }
        }
    }

    private func evaluateTrigger(flags: CGEventFlags, keyCode: UInt16) -> Bool {
        if keyCode == 61 {
            rightOptionHeld = flags.contains(.maskAlternate)
        } else if !flags.contains(.maskAlternate) {
            rightOptionHeld = false
        }

        if keyCode == 54 {
            rightCommandHeld = flags.contains(.maskCommand)
        } else if !flags.contains(.maskCommand) {
            rightCommandHeld = false
        }

        guard settings.isEnabled else { return false }

        switch settings.triggerKey {
        case .option:
            return flags.contains(.maskAlternate)
        case .rightOption:
            return rightOptionHeld || settings.triggerKey.isHeld(in: flags, keyCode: keyCode)
        case .control:
            return flags.contains(.maskControl)
        case .rightCommand:
            return rightCommandHeld || settings.triggerKey.isHeld(in: flags, keyCode: keyCode)
        case .functionKey:
            return flags.contains(.maskSecondaryFn)
        }
    }

    private func installCGEventTap() {
        let mask: CGEventMask =
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.mouseMoved.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.leftMouseUp.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.rightMouseUp.rawValue) |
            (1 << CGEventType.rightMouseDragged.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue) |
            (1 << CGEventType.otherMouseDragged.rawValue) |
            (1 << CGEventType.scrollWheel.rawValue)

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let manager = Unmanaged<EventTapManager>.fromOpaque(refcon).takeUnretainedValue()
                return manager.handleCGEvent(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            return
        }

        self.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func handleCGEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        if type == .keyDown && state.isTriggerHeld {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            if keyCode == 53 && (!state.screenStrokes.isEmpty || !state.activeCanvasStroke.isEmpty) {
                DispatchQueue.main.async { [weak self] in
                    self?.state.clearScreenDrawings()
                }
                return nil
            }
        }

        if type == .flagsChanged {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            let held = evaluateTrigger(flags: event.flags, keyCode: keyCode)
            // Lock or unlock the hardware cursor immediately in-line for zero-lag response
            updateCursorLock(shouldLock: held && settings.lockCursorWhenActive)
            let debug = "tap key=\(keyCode) flags=0x\(String(event.flags.rawValue, radix: 16))"
            DispatchQueue.main.async { [weak self] in
                self?.state.lastEventDebug = debug
                self?.onTriggerChanged?(held)
            }
            return Unmanaged.passUnretained(event)
        }

        // Suppress all pointer clicks, drags, movement, and scrolls while the trigger key is held
        if settings.isEnabled && settings.lockCursorWhenActive && state.isTriggerHeld {
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func installFallbackNSEventMonitors() {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let self else { return }
            let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            let held = self.evaluateTrigger(flags: cgFlags, keyCode: event.keyCode)
            self.updateCursorLock(shouldLock: held && self.settings.lockCursorWhenActive)
            self.state.lastEventDebug = "global key=\(event.keyCode) flags=0x\(String(cgFlags.rawValue, radix: 16))"
            self.onTriggerChanged?(held)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let self else { return event }
            let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            let held = self.evaluateTrigger(flags: cgFlags, keyCode: event.keyCode)
            self.updateCursorLock(shouldLock: held && self.settings.lockCursorWhenActive)
            self.state.lastEventDebug = "local key=\(event.keyCode) flags=0x\(String(cgFlags.rawValue, radix: 16))"
            self.onTriggerChanged?(held)
            return event
        }
    }
}
