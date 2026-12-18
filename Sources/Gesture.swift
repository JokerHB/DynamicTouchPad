import Foundation

enum Action: String {
    case brightness = "Brightness", volume = "Volume", off = "Off", seek = "Playback"
    static let vertical: [Action] = [.brightness, .volume, .off]

    var symbol: String {
        switch self {
        case .brightness: return "sun.max.fill"
        case .volume: return "speaker.wave.2.fill"
        case .seek: return "play.fill"
        case .off: return "minus"
        }
    }

    func adjusted(_ current: Float, by steps: Int) -> Float {
        let floor: Float = self == .brightness ? 0.05 : 0
        let value = min(1, max(0, current + Float(steps) / 32))
        // Never raise a very dim screen when swiping down.
        return max(min(current, floor), value)
    }
}

struct Mapping {
    var left = Action.brightness
    var right = Action.volume
    var width = 0.08
    var sensitivity = 1.25
    var inverted = false
    var top = true
    var bottom = true
    var dragTimeline = true
}

enum Frame {
    case lifted, multiple
    case finger(Int32, Double, Double)
}

struct Change: Equatable {
    let action: Action
    let steps: Int
    // Absolute timeline position (0...1) for a direct timeline drag.
    let progress: Double?

    init(action: Action, steps: Int, progress: Double? = nil) {
        self.action = action
        self.steps = steps
        self.progress = progress
    }
}

struct Gesture {
    private struct Stroke {
        let id: Int32
        let x: Double
        let y: Double
        let vertical: Action
        let horizontal: Bool
        var action: Action?
        var anchor = 0.0
        var lastPosition = 0.0
        var lastTime: TimeInterval
        var lastProgress: Double?
        var lastProgressX: Double?
    }
    private var stroke: Stroke?
    private var blocked = false
    private(set) var speed = 0.0
    var seeking: Bool { stroke?.action == .seek }

    mutating func cancel() {
        stroke = nil
        blocked = true
    }

    mutating func feed(_ frame: Frame, _ map: Mapping,
                       now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Change? {
        switch frame {
        case .lifted:
            self = Gesture()
            return nil
        case .multiple:
            cancel()
            return nil
        case let .finger(id, x, y):
            guard !blocked, (0...1).contains(x), (0...1).contains(y) else {
                cancel()
                return nil
            }
            guard var s = stroke else {
                let side = x <= map.width ? map.left : (1 - x <= map.width ? map.right : .off)
                let horizontal = (map.bottom && y <= map.width) || (map.top && 1 - y <= map.width)
                guard side != .off || horizontal else { cancel(); return nil }
                stroke = Stroke(id: id, x: x, y: y, vertical: side, horizontal: horizontal, lastTime: now)
                return nil
            }
            guard id == s.id else { cancel(); return nil }
            if s.action == nil {
                // At corners either edge can win. Lock once, until the finger lifts.
                let dx = abs(x - s.x), dy = abs(y - s.y)
                if (dx > 0.025 && dx > dy && !s.horizontal) ||
                   (dy > 0.025 && dy > dx && s.vertical == .off) {
                    cancel()
                    return nil
                }
                guard max(dx, dy) >= 0.035 else { return nil }
                guard max(dx, dy) > 1.5 * min(dx, dy) else { cancel(); return nil }
                s.action = dx > dy ? .seek : s.vertical
                s.anchor = dx > dy ? s.x : s.y
                s.lastPosition = s.anchor
            }
            guard let action = s.action else { return nil }
            let horizontal = action == .seek
            let position = horizontal ? x : y
            let distance = horizontal ? (s.y < 0.5 ? y : 1 - y) : (s.x < 0.5 ? x : 1 - x)
            let delta = position - s.anchor
            let direct = horizontal && map.dragTimeline
            guard distance <= map.width + 0.025,
                  direct || abs(delta) < 0.25 else { cancel(); return nil }
            // At the default sensitivity a full-width swipe spans 60 seconds.
            let scale = (horizontal ? 48.0 : 32.0) * min(2, max(0.5, map.sensitivity))
            let steps = Int(delta * scale + (delta > 0 ? 1e-6 : -1e-6))
            let progress: Double? = direct ? (position * 1000).rounded() / 1000 : nil
            let progressChanged: Bool
            if let progress {
                // A small dead band stops a resting finger from sending seeks.
                let moved = s.lastProgressX.map { abs(position - $0) >= 0.0015 } ?? true
                let rounded = s.lastProgress.map { abs(progress - $0) >= 0.0005 } ?? true
                progressChanged = moved && rounded
            } else {
                progressChanged = false
            }
            guard steps != 0 || progressChanged else { stroke = s; return nil }
            speed = abs(position - s.lastPosition) / max(0.001, now - s.lastTime)
            s.lastPosition = position
            s.lastTime = now
            s.anchor += Double(steps) / scale
            if let progress {
                s.lastProgress = progress
                s.lastProgressX = position
            }
            stroke = s
            return Change(action: action, steps: !horizontal && map.inverted ? -steps : steps, progress: progress)
        }
    }
}
