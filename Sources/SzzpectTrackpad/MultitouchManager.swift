import Foundation
import CoreGraphics

struct TrackpadTouch: Equatable {
    let id: Int32
    /// Normalized coordinate in [0, 1] x [0, 1], origin at bottom-left.
    let position: CGPoint
    let state: Int32
    let size: Float
}

// MARK: - MultitouchSupport.framework ABI

private struct MTPoint {
    var x: Float
    var y: Float
}

private struct MTVector {
    var position: MTPoint
    var velocity: MTPoint
}

private struct MTTouch {
    var frame: Int32
    var timestamp: Double
    var pathIndex: Int32
    var state: UInt32
    var fingerID: Int32
    var handID: Int32
    var normalizedVector: MTVector
    var zTotal: Float
    var field9: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absoluteVector: MTVector
    var field14: Int32
    var field15: Int32
    var zDensity: Float
}

private typealias MTDeviceRef = UnsafeMutableRawPointer
private typealias MTContactCallback = @convention(c) (
    MTDeviceRef?,
    UnsafeMutableRawPointer?,
    Int32,
    Double,
    Int32
) -> Int32

private typealias MTDeviceCreateListFn = @convention(c) () -> Unmanaged<CFArray>?
private typealias MTDeviceCreateDefaultFn = @convention(c) () -> MTDeviceRef?
private typealias MTRegisterCallbackFn = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
private typealias MTUnregisterCallbackFn = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
private typealias MTDeviceStartFn = @convention(c) (MTDeviceRef, Int32) -> Void
private typealias MTDeviceStopFn = @convention(c) (MTDeviceRef) -> Void

private weak var globalMultitouchOwner: MultitouchManager?

private func multitouchFrameCallback(
    device: MTDeviceRef?,
    touchesRaw: UnsafeMutableRawPointer?,
    count: Int32,
    timestamp: Double,
    frame: Int32
) -> Int32 {
    guard let owner = globalMultitouchOwner else { return 0 }
    var parsed: [TrackpadTouch] = []
    if let touchesRaw, count > 0 {
        let touchesPtr = touchesRaw.assumingMemoryBound(to: MTTouch.self)
        parsed.reserveCapacity(Int(count))
        for i in 0..<Int(count) {
            let t = touchesPtr[i]
            let x = CGFloat(max(0, min(1, t.normalizedVector.position.x)))
            let y = CGFloat(max(0, min(1, t.normalizedVector.position.y)))
            // Require solid finger contact (3=making, 4=touching, 5=breaking) to prevent hover bounce
            if t.state >= 3 && t.state <= 5 && x.isFinite && y.isFinite {
                // Skip very heavy palm blobs (> ~2.2 typical contact size)
                if t.zTotal <= 2.4 {
                    parsed.append(
                        TrackpadTouch(
                            id: t.fingerID,
                            position: CGPoint(x: x, y: y),
                            state: Int32(t.state),
                            size: t.zTotal
                        )
                    )
                }
            }
        }
    }
    owner.deliver(touches: parsed)
    return 0
}

final class MultitouchManager {
    var onTouches: (([TrackpadTouch]) -> Void)?
    private(set) var isAvailable = false
    private(set) var isRunning = false
    private(set) var connectedDeviceCount = 0

    private var handle: UnsafeMutableRawPointer?
    private var retainedDeviceList: CFArray?
    private var devices: [MTDeviceRef] = []
    fileprivate var lastFrameHadTouches = false

    private var createListFn: MTDeviceCreateListFn?
    private var createDefaultFn: MTDeviceCreateDefaultFn?
    private var registerCallbackFn: MTRegisterCallbackFn?
    private var unregisterCallbackFn: MTUnregisterCallbackFn?
    private var startFn: MTDeviceStartFn?
    private var stopFn: MTDeviceStopFn?

    init() {
        loadFramework()
    }

    deinit {
        stop()
    }

    private func loadFramework() {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let lib = dlopen(path, RTLD_LAZY) else {
            isAvailable = false
            return
        }
        handle = lib

        if let sym = dlsym(lib, "MTDeviceCreateList") {
            createListFn = unsafeBitCast(sym, to: MTDeviceCreateListFn.self)
        }
        if let sym = dlsym(lib, "MTDeviceCreateDefault") {
            createDefaultFn = unsafeBitCast(sym, to: MTDeviceCreateDefaultFn.self)
        }
        if let sym = dlsym(lib, "MTRegisterContactFrameCallback") {
            registerCallbackFn = unsafeBitCast(sym, to: MTRegisterCallbackFn.self)
        }
        if let sym = dlsym(lib, "MTUnregisterContactFrameCallback") {
            unregisterCallbackFn = unsafeBitCast(sym, to: MTUnregisterCallbackFn.self)
        }
        if let sym = dlsym(lib, "MTDeviceStart") {
            startFn = unsafeBitCast(sym, to: MTDeviceStartFn.self)
        }
        if let sym = dlsym(lib, "MTDeviceStop") {
            stopFn = unsafeBitCast(sym, to: MTDeviceStopFn.self)
        }

        isAvailable = registerCallbackFn != nil && startFn != nil && stopFn != nil
    }

    func start() {
        guard isAvailable else { return }
        if isRunning { stop() }

        globalMultitouchOwner = self
        devices = discoverDevices()
        connectedDeviceCount = devices.count
        guard let register = registerCallbackFn, let startDevice = startFn else { return }

        for device in devices {
            register(device, multitouchFrameCallback)
            startDevice(device, 0)
        }
        HapticEngine.shared.attachDevices(devices)
        isRunning = !devices.isEmpty
    }

    func stop() {
        guard isRunning || !devices.isEmpty else { return }
        HapticEngine.shared.closeAll()
        for device in devices {
            unregisterCallbackFn?(device, multitouchFrameCallback)
            stopFn?(device)
        }
        devices.removeAll()
        retainedDeviceList = nil
        connectedDeviceCount = 0
        isRunning = false
    }

    fileprivate func deliver(touches: [TrackpadTouch]) {
        // Avoid flooding the main thread with empty idle frames
        if touches.isEmpty && !lastFrameHadTouches {
            return
        }
        lastFrameHadTouches = !touches.isEmpty
        DispatchQueue.main.async { [weak self] in
            self?.onTouches?(touches)
        }
    }

    private func discoverDevices() -> [MTDeviceRef] {
        var found: [MTDeviceRef] = []
        if let createList = createListFn, let unmanagedArray = createList() {
            let array = unmanagedArray.takeRetainedValue()
            // Keep CFArray alive for the entire lifetime of active callbacks
            retainedDeviceList = array
            let count = CFArrayGetCount(array)
            for i in 0..<count {
                if let ptr = CFArrayGetValueAtIndex(array, i) {
                    found.append(UnsafeMutableRawPointer(mutating: ptr))
                }
            }
        }
        if found.isEmpty, let createDefault = createDefaultFn, let def = createDefault() {
            found.append(def)
        }
        return found
    }
}
