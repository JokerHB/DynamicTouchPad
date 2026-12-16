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
    let frame = decode(data, count: count)
    let key = UInt(bitPattern: device)
    DispatchQueue.main.async {
        let pad = Trackpad.shared
        if pad.active.contains(key) { pad.onFrame?(key, frame) }
    }
    return 0
}

final class Trackpad {
    static let shared = Trackpad()
    var onFrame: ((UInt, Frame) -> Void)?
    fileprivate var active = Set<UInt>()
    private(set) var names = [String]()
    private var devices: CFArray?
    private let handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    private func symbol<T>(_ name: String) -> T? {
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
                active.insert(UInt(bitPattern: pad))
                names.append(internalPad ? "Built-in trackpad" : "Magic Trackpad")
            } else { disconnect(pad) }
        }
        return !active.isEmpty
    }

    func stop() {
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
