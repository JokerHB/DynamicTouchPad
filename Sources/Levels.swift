import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

enum Levels {
    private static let display = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)

    // A zero step is a read-only availability check.
    static func apply(_ action: Action, steps: Int = 0) -> Float? {
        switch action {
        case .brightness: return brightness(steps)
        case .volume: return volume(steps)
        case .off, .seek: return nil
        }
    }

    private static func brightness(_ steps: Int) -> Float? {
        typealias Get = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
        typealias Set = @convention(c) (UInt32, Float) -> Int32
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard let display, let get = dlsym(display, "DisplayServicesGetBrightness"),
              let set = dlsym(display, "DisplayServicesSetBrightness"),
              CGGetActiveDisplayList(UInt32(ids.count), &ids, &count) == .success else { return nil }
        let active = ids.prefix(Int(count))
        guard let preferred = active.first(where: { CGDisplayIsBuiltin($0) != 0 }) ?? active.first else { return nil }
        var level: Float = 0
        guard unsafeBitCast(get, to: Get.self)(preferred, &level) == 0, (0...1).contains(level) else { return nil }
        let next = Action.brightness.adjusted(level, by: steps)
        guard next == level || unsafeBitCast(set, to: Set.self)(preferred, next) == 0 else { return nil }
        return next
    }

    private static func volume(_ steps: Int) -> Float? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
              0, nil, &size, &device) == noErr, device != 0 else { return nil }
        address.mScope = kAudioDevicePropertyScopeOutput
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyVolumeScalar] {
            address.mSelector = selector
            var writable = DarwinBoolean(false)
            var level: Float = 0
            size = UInt32(MemoryLayout<Float>.size)
            guard AudioObjectIsPropertySettable(device, &address, &writable) == noErr, writable.boolValue,
                  AudioObjectGetPropertyData(device, &address, 0, nil, &size, &level) == noErr,
                  (0...1).contains(level) else { continue }
            var next = Action.volume.adjusted(level, by: steps)
            if next == level || AudioObjectSetPropertyData(device, &address, 0, nil, size, &next) == noErr {
                return next
            }
        }
        return nil
    }
}
