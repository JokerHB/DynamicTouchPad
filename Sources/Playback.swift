import Foundation

struct Playback {
    let id: String
    let seconds: Double
    let duration: Double

    init?(id: String, seconds: Double, duration: Double, playing: Bool) {
        guard playing, seconds.isFinite, duration.isFinite, duration > 0,
              duration < 1e9, seconds >= 0, seconds <= duration else { return nil }
        self.id = id
        self.seconds = seconds
        self.duration = duration
    }

    func positioned(at seconds: Double) -> Playback {
        Playback(id: id, seconds: min(duration, max(0, seconds)), duration: duration, playing: true)!
    }

    func shifted(by delta: Double) -> Playback {
        positioned(at: seconds + delta)
    }

    var label: String {
        func time(_ value: Double) -> String {
            let s = Int(value)
            return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
                             : String(format: "%d:%02d", s / 60, s % 60)
        }
        return time(seconds) + " / " + time(duration)
    }
}

protocol MediaPlayer {
    func current() -> Playback?
    func seek(to seconds: Double)
}

// Resolve the optional system player interface at runtime. This path never
// sends keys or polls while idle. Foreground shortcuts live in PlayerShortcuts.
final class NowPlaying: MediaPlayer {
    private typealias Seek = @convention(c) (Double) -> Void
    private let seekTime: Seek?
    private let request: NSObject.Type?

    init() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY),
              let setter = dlsym(handle, "MRMediaRemoteSetElapsedTime") else {
            seekTime = nil
            request = nil
            return
        }
        seekTime = unsafeBitCast(setter, to: Seek.self)
        request = NSClassFromString("MRNowPlayingRequest") as? NSObject.Type
    }

    func current() -> Playback? {
        let itemSelector = NSSelectorFromString("localNowPlayingItem")
        let playSelector = NSSelectorFromString("localIsPlaying")
        guard let request, request.responds(to: itemSelector),
              let check = class_getClassMethod(request, playSelector) else { return nil }
        typealias IsPlaying = @convention(c) (AnyClass, Selector) -> Bool
        let playing = unsafeBitCast(method_getImplementation(check), to: IsPlaying.self)
        guard playing(request, playSelector),
              let item = request.perform(itemSelector)?.takeUnretainedValue() as? NSObject else { return nil }
        func read(_ object: NSObject, _ key: String) -> Any? {
            guard object.responds(to: NSSelectorFromString(key)) else { return nil }
            return object.value(forKey: key)
        }
        guard let data = read(item, "metadata") as? NSObject,
              (read(data, "isLiveStream") as? NSNumber)?.boolValue != true,
              (read(data, "hasElapsedTime") as? NSNumber)?.boolValue != false,
              let duration = read(data, "duration") as? NSNumber,
              let position = (read(data, "calculatedPlaybackPosition") ?? read(data, "elapsedTime")) as? NSNumber else { return nil }
        let id = (read(item, "identifier") ?? read(data, "contentIdentifier")) as? String ?? ""
        return Playback(id: id, seconds: position.doubleValue, duration: duration.doubleValue, playing: true)
    }

    func seek(to seconds: Double) { seekTime?(seconds) }
}

// One session per swipe. Keep the target locally because players can keep
// reporting the old position until a seek finishes buffering.
final class ScrubSession {
    private let player: MediaPlayer
    private var target: Playback?
    private var pending: DispatchWorkItem?
    private var lastWrite: TimeInterval?
    private let interval = 0.075

    init(player: MediaPlayer) {
        self.player = player
        target = player.current()
    }

    var available: Bool { target != nil }

    func move(_ seconds: Int) -> Playback? {
        guard let previous = target else { return nil }
        return advance(previous.shifted(by: Double(seconds)))
    }

    func move(toProgress progress: Double) -> Playback? {
        guard let previous = target, progress.isFinite else { return nil }
        let fraction = min(1, max(0, progress))
        return advance(previous.positioned(at: fraction * previous.duration))
    }

    func move(_ change: Change) -> Playback? {
        if let progress = change.progress { return move(toProgress: progress) }
        return move(change.steps)
    }

    private func advance(_ next: Playback) -> Playback? {
        guard let previous = target, next.seconds != previous.seconds else { return nil }
        target = next
        if let lastWrite {
            if pending == nil {
                let delay = max(0, interval - (ProcessInfo.processInfo.systemUptime - lastWrite))
                let work = DispatchWorkItem { [weak self] in self?.flush() }
                pending = work
                DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            }
        } else {
            send(next)
        }
        return next
    }

    // Flush the final few steps on lift. Dropping the session cancels them
    // on a drag, multi-touch, device disconnect or settings change.
    func flush() {
        guard let pending, let target else { return }
        pending.cancel()
        self.pending = nil
        guard let current = player.current(), current.id == target.id,
              abs(current.duration - target.duration) < 0.5 else {
            self.target = nil
            return
        }
        send(target)
    }

    private func send(_ position: Playback) {
        player.seek(to: position.seconds)
        lastWrite = ProcessInfo.processInfo.systemUptime
    }

    deinit { pending?.cancel() }
}
