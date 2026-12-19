import Foundation

enum Action: String {
    case brightness = "Brightness", volume = "Volume", off = "Off"
    static let vertical: [Action] = [.brightness, .volume, .off]

    var symbol: String {
        switch self {
        case .brightness: return "sun.max.fill"
        case .volume: return "speaker.wave.2.fill"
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
}

enum Frame {
    case lifted, multiple
    case finger(Int32, Double, Double)
}

struct Change: Equatable {
    let action: Action
    let steps: Int
}

struct Gesture {
    private struct Stroke {
        let id: Int32
        let left: Bool
        let startX: Double
        var anchor: Double
        var started = false
        var lastPosition: Double
        var lastTime: TimeInterval
    }
    private var stroke: Stroke?
    private var blocked = false
    private(set) var speed = 0.0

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
                let left = x <= map.width
                let right = 1 - x <= map.width
                guard left || right else { cancel(); return nil }
                let action = left ? map.left : map.right
                guard action != .off else { cancel(); return nil }
                stroke = Stroke(id: id, left: left, startX: x, anchor: y,
                                lastPosition: y, lastTime: now)
                return nil
            }
            guard id == s.id else { cancel(); return nil }
            let distance = s.left ? x : 1 - x
            guard distance <= map.width + 0.025 else { cancel(); return nil }
            let action = s.left ? map.left : map.right
            guard action != .off else { cancel(); return nil }
            let dy = y - s.anchor
            guard abs(dy) < 0.25 else { cancel(); return nil }
            if !s.started {
                let dx = abs(x - s.startX)
                if dx > 0.025 && dx > abs(dy) { cancel(); return nil }
                guard abs(dy) >= 0.035, abs(dy) > dx * 1.5 else { return nil }
                s.started = true
            }
            let scale = 32 * min(2, max(0.5, map.sensitivity))
            let steps = Int(dy * scale + (dy > 0 ? 1e-6 : -1e-6))
            guard steps != 0 else { stroke = s; return nil }
            speed = abs(y - s.lastPosition) / max(0.001, now - s.lastTime)
            s.lastPosition = y
            s.lastTime = now
            s.anchor += Double(steps) / scale
            stroke = s
            return Change(action: action, steps: map.inverted ? -steps : steps)
        }
    }
}
