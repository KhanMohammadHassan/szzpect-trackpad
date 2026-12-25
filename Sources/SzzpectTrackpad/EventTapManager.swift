import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import os.lock

final class EventTapManager {
    private let settings: AppSettings
    private let state: TrackpadState

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var unlockWatchdog: Timer?

    // Thread-safe synchronous snapshot read inside CGEventTap callback (eliminates 1-frame async lag)
    private var syncLock = os_unfair_lock_s()
    private var isTriggerHeldSync = false
    private var lockCursorEnabledSync = true
    private var appEnabledSync = true
    private var triggerKeySync: TriggerKey = .option
    private var hasActiveStrokesSync = false
    private var rightOptionHeld = false
    private var rightCommandHeld = false
    private var isCursorCurrentlyLocked = false

    var onTriggerChanged: ((Bool) -> Void)?

    init(settings: AppSettings, state: TrackpadState) {
        self.settings = settings
        self.state = state
        syncSettingsSnapshot()
    }

    deinit {
        stop()
    }

    static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func syncSettingsSnapshot() {
        os_unfair_lock_lock(&syncLock)
        lockCursorEnabledSync = settings.lockCursorWhenActive
        appEnabledSync = settings.isEnabled
        triggerKeySync = settings.triggerKey
        os_unfair_lock_unlock(&syncLock)
    }

    func setHasActiveStrokes(_ hasStrokes: Bool) {
        os_unfair_lock_lock(&syncLock)
        hasActiveStrokesSync = hasStrokes
        os_unfair_lock_unlock(&syncLock)
    }

    func start() {
        stop()
        syncSettingsSnapshot()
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
            CFMachPortInvalidate(eventTap)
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
        os_unfair_lock_lock(&syncLock)
        isTriggerHeldSync = false
        rightOptionHeld = false
        rightCommandHeld = false
        os_unfair_lock_unlock(&syncLock)
    }

    /// True hardware-level cursor lock via CGAssociateMouseAndMouseCursorPosition(0).
    /// Guaranteed safe: unlocked immediately on key release, toggle off, sleep, or app quit.
    func updateCursorLock(shouldLock: Bool) {
        os_unfair_lock_lock(&syncLock)
        let alreadyLocked = isCursorCurrentlyLocked
        if shouldLock && !alreadyLocked {
            isCursorCurrentlyLocked = true
            os_unfair_lock_unlock(&syncLock)
            CGAssociateMouseAndMouseCursorPosition(0)
            startUnlockWatchdog()
        } else if !shouldLock && alreadyLocked {
            isCursorCurrentlyLocked = false
            os_unfair_lock_unlock(&syncLock)
            stopUnlockWatchdog()
            CGAssociateMouseAndMouseCursorPosition(1)
        } else {
            os_unfair_lock_unlock(&syncLock)
        }
    }

    func unlockCursor() {
        stopUnlockWatchdog()
        os_unfair_lock_lock(&syncLock)
        isCursorCurrentlyLocked = false
        isTriggerHeldSync = false
        os_unfair_lock_unlock(&syncLock)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    private func stopUnlockWatchdog() {
        DispatchQueue.main.async { [weak self] in
            self?.unlockWatchdog?.invalidate()
            self?.unlockWatchdog = nil
        }
    }

    /// Safety watchdog: polls physical hardware key state via CGEventSource.keyState (exact keyCodes
    /// for Right Option 61 / Right Command 54) so cursor lock never false-unlocks mid-hold or sticks on Space switch.
    private func startUnlockWatchdog() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.unlockWatchdog?.invalidate()
            self.unlockWatchdog = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
                guard let self else { return }
                os_unfair_lock_lock(&self.syncLock)
                let active = self.appEnabledSync && self.lockCursorEnabledSync && self.isCursorCurrentlyLocked
                let trigger = self.triggerKeySync
                os_unfair_lock_unlock(&self.syncLock)

                guard active else {
                    self.stopUnlockWatchdog()
                    return
                }

                let stillHeld = self.isTriggerPhysicallyDown(trigger)
                if !stillHeld {
                    self.unlockCursor()
                    self.onTriggerChanged?(false)
                }
            }
        }
    }

    private func isTriggerPhysicallyDown(_ trigger: TriggerKey) -> Bool {
        let flags = CGEventSource.flagsState(.hidSystemState)
        switch trigger {
        case .option:
            return flags.contains(.maskAlternate)
                || CGEventSource.keyState(.hidSystemState, key: 58)
                || CGEventSource.keyState(.hidSystemState, key: 61)
        case .rightOption:
            return CGEventSource.keyState(.hidSystemState, key: 61)
                || (flags.contains(.maskAlternate) && (flags.rawValue & 0x00000040 != 0))
        case .control:
            return flags.contains(.maskControl)
                || CGEventSource.keyState(.hidSystemState, key: 59)
                || CGEventSource.keyState(.hidSystemState, key: 62)
        case .rightCommand:
            return CGEventSource.keyState(.hidSystemState, key: 54)
                || (flags.contains(.maskCommand) && (flags.rawValue & 0x00000010 != 0))
        case .functionKey:
            return flags.contains(.maskSecondaryFn)
                || CGEventSource.keyState(.hidSystemState, key: 63)
        }
    }

    private func evaluateTrigger(flags: CGEventFlags, keyCode: UInt16) -> Bool {
        os_unfair_lock_lock(&syncLock)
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

        let enabled = appEnabledSync
        let trigger = triggerKeySync
        let rOpt = rightOptionHeld
        let rCmd = rightCommandHeld
        let held: Bool
        if !enabled {
            held = false
        } else {
            switch trigger {
            case .option:
                held = flags.contains(.maskAlternate)
            case .rightOption:
                held = rOpt || trigger.isHeld(in: flags, keyCode: keyCode)
            case .control:
                held = flags.contains(.maskControl)
            case .rightCommand:
                held = rCmd || trigger.isHeld(in: flags, keyCode: keyCode)
            case .functionKey:
                held = flags.contains(.maskSecondaryFn)
            }
        }
        isTriggerHeldSync = held
        os_unfair_lock_unlock(&syncLock)
        return held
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

        if type == .flagsChanged {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            let held = evaluateTrigger(flags: event.flags, keyCode: keyCode)
            os_unfair_lock_lock(&syncLock)
            let shouldLock = held && lockCursorEnabledSync && appEnabledSync
            os_unfair_lock_unlock(&syncLock)
            updateCursorLock(shouldLock: shouldLock)
            let debug = "tap key=\(keyCode) flags=0x\(String(event.flags.rawValue, radix: 16))"
            DispatchQueue.main.async { [weak self] in
                self?.state.lastEventDebug = debug
                self?.onTriggerChanged?(held)
            }
            return Unmanaged.passUnretained(event)
        }

        // Thread-safe synchronous check — zero 1-frame async leak
        os_unfair_lock_lock(&syncLock)
        let held = isTriggerHeldSync
        let enabled = appEnabledSync
        let lockEnabled = lockCursorEnabledSync
        let hasStrokes = hasActiveStrokesSync
        os_unfair_lock_unlock(&syncLock)

        if type == .keyDown && held {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            if keyCode == 53 && hasStrokes {
                DispatchQueue.main.async { [weak self] in
                    self?.state.clearScreenDrawings()
                }
                return nil
            }
        }

        if enabled && lockEnabled && held {
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func installFallbackNSEventMonitors() {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let self else { return }
            let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            let held = self.evaluateTrigger(flags: cgFlags, keyCode: event.keyCode)
            os_unfair_lock_lock(&self.syncLock)
            let shouldLock = held && self.lockCursorEnabledSync && self.appEnabledSync
            os_unfair_lock_unlock(&self.syncLock)
            self.updateCursorLock(shouldLock: shouldLock)
            self.state.lastEventDebug = "global key=\(event.keyCode) flags=0x\(String(cgFlags.rawValue, radix: 16))"
            self.onTriggerChanged?(held)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let self else { return event }
            let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
            let held = self.evaluateTrigger(flags: cgFlags, keyCode: event.keyCode)
            os_unfair_lock_lock(&self.syncLock)
            let shouldLock = held && self.lockCursorEnabledSync && self.appEnabledSync
            os_unfair_lock_unlock(&self.syncLock)
            self.updateCursorLock(shouldLock: shouldLock)
            self.state.lastEventDebug = "local key=\(event.keyCode) flags=0x\(String(cgFlags.rawValue, radix: 16))"
            self.onTriggerChanged?(held)
            return event
        }
    }
}
