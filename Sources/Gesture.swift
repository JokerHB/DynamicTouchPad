enum Action: String, CaseIterable {
    case brightness = "Brightness", volume = "Volume", off = "Off"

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
    let left: Bool
}

struct Gesture {
    private struct Stroke {
        let id: Int32
        let left: Bool
        let startX: Double
        var anchor: Double
        var started = false
    }
    private var stroke: Stroke?
    private var blocked = false

    mutating func cancel() {
        stroke = nil
        blocked = true
    }

    mutating func feed(_ frame: Frame, _ map: Mapping) -> Change? {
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
            let left = x < 0.5
            let action = left ? map.left : map.right
            let distance = left ? x : 1 - x
            guard var s = stroke else {
                if distance <= map.width && action != .off {
                    stroke = Stroke(id: id, left: left, startX: x, anchor: y)
                } else {
                    cancel()
                }
                return nil
            }
            let dy = y - s.anchor
            guard id == s.id, left == s.left, distance <= map.width + 0.025,
                  action != .off, abs(dy) < 0.25 else {
                cancel()
                return nil
            }
            if !s.started {
                let dx = abs(x - s.startX)
                if dx > 0.025 && dx > abs(dy) { cancel(); return nil }
                guard abs(dy) >= 0.035, abs(dy) > dx * 1.5 else { return nil }
                s.started = true
            }
            let scale = 32 * min(2, max(0.5, map.sensitivity))
            let steps = Int(dy * scale + (dy > 0 ? 1e-6 : -1e-6))
            guard steps != 0 else { return nil }
            s.anchor += Double(steps) / scale
            stroke = s
            return Change(action: action, steps: map.inverted ? -steps : steps, left: left)
        }
    }
}
