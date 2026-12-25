import AppKit
import Foundation
import os.lock

enum HapticPattern {
    case activation
    case release
    case zoneEnter
    case sliderTick
    case sliderBoundary
    case buttonPress
    case paperGrain
    case shapeConfirm
}

final class HapticEngine {
    static let shared = HapticEngine()

    private typealias MTDeviceGetDeviceIDFn = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32
    private typealias MTActuatorCreateFromDeviceIDFn = @convention(c) (UInt64) -> UnsafeMutableRawPointer?
    private typealias MTActuatorOpenFn = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias MTActuatorCloseFn = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias MTActuatorActuateFn = @convention(c) (UnsafeMutableRawPointer, Int32, UInt32, Float, Float) -> Int32
    private typealias MTActuatorIsOpenFn = @convention(c) (UnsafeMutableRawPointer) -> Bool

    private var handle: UnsafeMutableRawPointer?
    private var getDeviceIDFn: MTDeviceGetDeviceIDFn?
    private var createActuatorFn: MTActuatorCreateFromDeviceIDFn?
    private var openFn: MTActuatorOpenFn?
    private var closeFn: MTActuatorCloseFn?
    private var actuateFn: MTActuatorActuateFn?
    private var isOpenFn: MTActuatorIsOpenFn?

    private var actuatorLock = os_unfair_lock_s()
    private var actuators: [UnsafeMutableRawPointer] = []
    private var currentDeviceIDs: Set<UInt64> = []
    private(set) var isHardwareActuatorReady = false

    private let hapticQueue = DispatchQueue(label: "com.szzpect.trackpad.haptics", qos: .userInteractive)
    private var lastTickTime: CFTimeInterval = 0

    private init() {
        loadSymbols()
    }

    deinit {
        closeAll()
    }

    private func loadSymbols() {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let lib = dlopen(path, RTLD_LAZY) else { return }
        handle = lib

        if let s = dlsym(lib, "MTDeviceGetDeviceID") {
            getDeviceIDFn = unsafeBitCast(s, to: MTDeviceGetDeviceIDFn.self)
        }
        if let s = dlsym(lib, "MTActuatorCreateFromDeviceID") {
            createActuatorFn = unsafeBitCast(s, to: MTActuatorCreateFromDeviceIDFn.self)
        }
        if let s = dlsym(lib, "MTActuatorOpen") {
            openFn = unsafeBitCast(s, to: MTActuatorOpenFn.self)
        }
        if let s = dlsym(lib, "MTActuatorClose") {
            closeFn = unsafeBitCast(s, to: MTActuatorCloseFn.self)
        }
        if let s = dlsym(lib, "MTActuatorActuate") {
            actuateFn = unsafeBitCast(s, to: MTActuatorActuateFn.self)
        }
        if let s = dlsym(lib, "MTActuatorIsOpen") {
            isOpenFn = unsafeBitCast(s, to: MTActuatorIsOpenFn.self)
        }
    }

    func attachDevices(_ devices: [UnsafeMutableRawPointer]) {
        guard let getID = getDeviceIDFn,
              let create = createActuatorFn,
              let open = openFn else {
            return
        }

        var discoveredIDs = Set<UInt64>()
        for dev in devices {
            var deviceID: UInt64 = 0
            if getID(dev, &deviceID) == 0 && deviceID != 0 {
                discoveredIDs.insert(deviceID)
            }
        }

        if discoveredIDs == currentDeviceIDs && !actuators.isEmpty {
            return
        }

        closeAll()
        currentDeviceIDs = discoveredIDs

        // MTActuatorCreateFromDeviceID returns a +1 retained CFTypeRef (TypeID: MTActuator, verified via CFGetRetainCount).
        // Store the owned reference once and release it strictly once inside closeAll() under actuatorLock
        // so background haptic dispatches never race closeAll().
        var opened: [UnsafeMutableRawPointer] = []
        for id in discoveredIDs {
            guard let act = create(id) else { continue }
            let result = open(act)
            if result == 0 || (isOpenFn?(act) == true) {
                opened.append(act)
            } else {
                Unmanaged<AnyObject>.fromOpaque(act).release()
            }
        }
        os_unfair_lock_lock(&actuatorLock)
        actuators = opened
        isHardwareActuatorReady = !opened.isEmpty
        os_unfair_lock_unlock(&actuatorLock)
    }

    func closeAll() {
        os_unfair_lock_lock(&actuatorLock)
        let toClose = actuators
        actuators.removeAll()
        currentDeviceIDs.removeAll()
        isHardwareActuatorReady = false
        os_unfair_lock_unlock(&actuatorLock)
        for act in toClose {
            if isOpenFn?(act) == true {
                _ = closeFn?(act)
            }
            Unmanaged<AnyObject>.fromOpaque(act).release()
        }
    }

    func play(_ pattern: HapticPattern, settings: AppSettings, force: Bool = false) {
        let strength = settings.hapticStrength
        guard strength != .off || force else { return }

        if !force {
            switch pattern {
            case .activation, .release:
                guard settings.hapticsOnActivation else { return }
            case .sliderTick, .sliderBoundary:
                guard settings.hapticsOnSliders else { return }
            case .buttonPress, .zoneEnter:
                guard settings.hapticsOnButtons else { return }
            case .paperGrain, .shapeConfirm:
                guard settings.hapticsOnWriting else { return }
            }
        }

        // Throttle high-frequency slider/writing ticks so feedback stays crisp and natural
        let now = CACurrentMediaTime()
        if pattern == .sliderTick {
            guard now - lastTickTime >= 0.032 else { return }
            lastTickTime = now
        } else if pattern == .paperGrain {
            guard now - lastTickTime >= 0.026 else { return }
            lastTickTime = now
        }

        let effectiveStrength: HapticStrength = (strength == .off && force) ? .crisp : strength
        hapticQueue.async { [weak self] in
            self?.dispatch(pattern, strength: effectiveStrength)
        }
    }

    private func dispatch(_ pattern: HapticPattern, strength: HapticStrength) {
        // Common macOS Taptic Engine actuation IDs:
        //  1 = soft light tick, 2 = light crisp, 3 = medium click,
        //  4 = firm click, 5 = strong detent, 6 = deep solid click
        let (actuationID, fallbackType): (Int32, NSHapticFeedbackManager.FeedbackPattern)
        switch (pattern, strength) {
        case (.activation, .subtle): (actuationID, fallbackType) = (1, .alignment)
        case (.activation, .crisp):  (actuationID, fallbackType) = (3, .levelChange)
        case (.activation, .strong): (actuationID, fallbackType) = (6, .generic)

        case (.release, .subtle):    (actuationID, fallbackType) = (1, .alignment)
        case (.release, .crisp):     (actuationID, fallbackType) = (1, .alignment)
        case (.release, .strong):    (actuationID, fallbackType) = (2, .levelChange)

        case (.zoneEnter, .subtle):  (actuationID, fallbackType) = (1, .alignment)
        case (.zoneEnter, .crisp):   (actuationID, fallbackType) = (1, .alignment)
        case (.zoneEnter, .strong):  (actuationID, fallbackType) = (3, .levelChange)

        case (.sliderTick, .subtle): (actuationID, fallbackType) = (1, .alignment)
        case (.sliderTick, .crisp):  (actuationID, fallbackType) = (2, .levelChange)
        case (.sliderTick, .strong): (actuationID, fallbackType) = (3, .levelChange)

        case (.sliderBoundary, .subtle): (actuationID, fallbackType) = (3, .generic)
        case (.sliderBoundary, .crisp):  (actuationID, fallbackType) = (4, .generic)
        case (.sliderBoundary, .strong): (actuationID, fallbackType) = (6, .generic)

        case (.buttonPress, .subtle): (actuationID, fallbackType) = (2, .generic)
        case (.buttonPress, .crisp):  (actuationID, fallbackType) = (4, .generic)
        case (.buttonPress, .strong): (actuationID, fallbackType) = (6, .generic)

        case (.paperGrain, .subtle):  (actuationID, fallbackType) = (1, .alignment)
        case (.paperGrain, .crisp):   (actuationID, fallbackType) = (1, .alignment)
        case (.paperGrain, .strong):  (actuationID, fallbackType) = (2, .alignment)

        case (.shapeConfirm, .subtle): (actuationID, fallbackType) = (2, .generic)
        case (.shapeConfirm, .crisp):  (actuationID, fallbackType) = (4, .generic)
        case (.shapeConfirm, .strong): (actuationID, fallbackType) = (6, .generic)

        case (_, .off): return
        }

        if pattern == .sliderBoundary || pattern == .shapeConfirm {
            let firstID: Int32 = pattern == .shapeConfirm ? max(1, actuationID - 2) : actuationID
            fireRaw(id: firstID, fallback: fallbackType)
            let gap: TimeInterval = pattern == .shapeConfirm ? 0.056 : 0.045
            hapticQueue.asyncAfter(deadline: .now() + gap) { [weak self] in
                self?.fireRaw(id: actuationID, fallback: fallbackType)
            }
        } else {
            fireRaw(id: actuationID, fallback: fallbackType)
        }
    }

    private func fireRaw(id: Int32, fallback: NSHapticFeedbackManager.FeedbackPattern) {
        if let actuate = actuateFn {
            os_unfair_lock_lock(&actuatorLock)
            let snapshot = actuators
            var fired = false
            for act in snapshot {
                if let isOpen = isOpenFn, !isOpen(act) {
                    _ = openFn?(act)
                }
                if actuate(act, id, 0, 0.0, 0.0) == 0 {
                    fired = true
                }
            }
            os_unfair_lock_unlock(&actuatorLock)
            if fired { return }
        }

        // Public AppKit fallback for devices without accessible actuator handle
        DispatchQueue.main.async {
            NSHapticFeedbackManager.defaultPerformer.perform(fallback, performanceTime: .now)
        }
    }
}
