import Foundation

private typealias Device = UnsafeRawPointer
private typealias Callback = @convention(c) (Device, UnsafeRawPointer?, Int32, Double, Int32) -> Int32
private typealias Register = @convention(c) (Device, Callback) -> Void

// MultitouchSupport owns the buffer. Copy just the first contact's prefix
// while the callback is running. Never assume a stride for additional fingers.
func decode(_ data: UnsafeRawPointer?, count: Int32) -> Frame {
    guard count != 0 else { return .lifted }
    guard count == 1, let data else { return .multiple }
    let state = data.load(fromByteOffset: 20, as: Int32.self)
    guard state == 3 || state == 4 else { return .lifted }
    let id = data.load(fromByteOffset: 16, as: Int32.self)
    let x = data.load(fromByteOffset: 32, as: Float.self)
    let y = data.load(fromByteOffset: 36, as: Float.self)
    return .finger(id, Double(x), Double(y))
}

private let receive: Callback = { device, data, count, _, _ in
    let time = ProcessInfo.processInfo.systemUptime
    let frame = decode(data, count: count)
    let key = UInt(bitPattern: device)
    DispatchQueue.main.async {
        let pad = Trackpad.shared
        if pad.active.contains(key) { pad.onFrame?(key, frame, time) }
    }
    return 0
}

// Each callback carries the source device pointer. Use it only as a session
// key, and resolve the actual hardware ID before opening a haptic actuator.
struct HapticRouter {
    private var sinks = [UInt: () -> Bool]()
    private var lastTick = [UInt: TimeInterval]()

    mutating func register(_ key: UInt, pulse: @escaping () -> Bool) {
        sinks[key] = pulse
        lastTick[key] = nil
    }

    @discardableResult
    mutating func tick(_ key: UInt, enabled: Bool, now: TimeInterval, speed: Double = 0) -> Bool {
        guard enabled, let pulse = sinks[key] else { return false }
        // Speed is measured in trackpad lengths per second. Keep pulses distinct.
        let interval = max(0.025, 0.105 / (1 + 1.6 * speed))
        if let last = lastTick[key], now - last < interval { return false }
        lastTick[key] = now
        return pulse()
    }
}

private final class Actuator {
    typealias Control = @convention(c) (Device) -> Int32
    typealias Pulse = @convention(c) (Device, Int32, UInt32, Float, Float) -> Int32
    private let ref: CFTypeRef
    private let close: Control
    private let actuate: Pulse

    init?(pad: Device, api: Trackpad) {
        guard let getID: @convention(c) (Device, UnsafeMutablePointer<UInt64>) -> Int32 = api.symbol("MTDeviceGetDeviceID"),
              let create: @convention(c) (UInt64) -> Unmanaged<CFTypeRef>? = api.symbol("MTActuatorCreateFromDeviceID"),
              let open: Control = api.symbol("MTActuatorOpen"),
              let close: Control = api.symbol("MTActuatorClose"),
              let actuate: Pulse = api.symbol("MTActuatorActuate") else { return nil }
        var id: UInt64 = 0
        guard getID(pad, &id) == 0, id != 0, let ref = create(id)?.takeRetainedValue(),
              open(Unmanaged.passUnretained(ref).toOpaque()) == 0 else { return nil }
        self.ref = ref
        self.close = close
        self.actuate = actuate
    }

    func pulse() -> Bool {
        actuate(Unmanaged.passUnretained(ref).toOpaque(), 6, 0, 0, 0) == 0
    }

    deinit { _ = close(Unmanaged.passUnretained(ref).toOpaque()) }
}

final class Trackpad {
    static let shared = Trackpad()
    var onFrame: ((UInt, Frame, TimeInterval) -> Void)?
    fileprivate var active = Set<UInt>()
    private(set) var names = [String]()
    private var haptics = HapticRouter()
    private(set) var externalKeys = [UInt]()
    var internalFallback: (() -> Void)?

    @discardableResult
    func tick(_ key: UInt, enabled: Bool, speed: Double = 0) -> Bool {
        haptics.tick(key, enabled: enabled, now: ProcessInfo.processInfo.systemUptime, speed: speed)
    }

    private var devices: CFArray?
    private let handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    fileprivate func symbol<T>(_ name: String) -> T? {
        guard let handle, let address = dlsym(handle, name) else { return nil }
        return unsafeBitCast(address, to: T.self)
    }

    func start() -> Bool {
        stop()
        guard let list: @convention(c) () -> Unmanaged<CFArray>? = symbol("MTDeviceCreateList"),
              let builtIn: @convention(c) (Device) -> Bool = symbol("MTDeviceIsBuiltIn"),
              let family: @convention(c) (Device, UnsafeMutablePointer<Int32>) -> Int32 = symbol("MTDeviceGetFamilyID"),
              let register: Register = symbol("MTRegisterContactFrameCallback"),
              let _: Register = symbol("MTUnregisterContactFrameCallback"),
              let start: @convention(c) (Device, Int32) -> Void = symbol("MTDeviceStart"),
              let running: @convention(c) (Device) -> Bool = symbol("MTDeviceIsRunning"),
              let _: @convention(c) (Device) -> Void = symbol("MTDeviceStop"),
              let all = list()?.takeRetainedValue() else { return false }
        devices = all
        for i in 0..<CFArrayGetCount(all) {
            guard let pad = CFArrayGetValueAtIndex(all, i) else { continue }
            var kind: Int32 = -1
            _ = family(pad, &kind)
            let internalPad = builtIn(pad)
            guard internalPad || (128...130).contains(kind) else { continue }
            register(pad, receive)
            start(pad, 0)
            if running(pad) {
                let key = UInt(bitPattern: pad)
                active.insert(key)
                if !internalPad { externalKeys.append(key) }
                let actuator = Actuator(pad: pad, api: self)
                haptics.register(key) { [weak self] in
                    if actuator?.pulse() == true { return true }
                    // Never fall back to the laptop for an external swipe.
                    if internalPad { self?.internalFallback?() }
                    return false
                }
                names.append(internalPad ? "Built-in trackpad" : "Magic Trackpad")
            } else { disconnect(pad) }
        }
        return !active.isEmpty
    }

    func stop() {
        haptics = HapticRouter()
        externalKeys.removeAll()
        for key in active {
            if let pad = Device(bitPattern: key) { disconnect(pad) }
        }
        active.removeAll()
        names.removeAll()
        devices = nil
    }

    private func disconnect(_ pad: Device) {
        let unregister: Register? = symbol("MTUnregisterContactFrameCallback")
        let stop: (@convention(c) (Device) -> Void)? = symbol("MTDeviceStop")
        unregister?(pad, receive)
        stop?(pad)
    }
}
