import AppKit

// For monitors without macOS backlight control. Never modify calibration
// tables or persist a dimmed state across launches.
final class Dimming {
    static let shared = Dimming()
    private var panel: NSPanel?
    private var level: Float = 1

    func reset() {
        panel?.orderOut(nil)
        panel = nil
        level = 1
    }

    func adjust(steps: Int) -> Float? {
        guard let screen = NSScreen.screens.first else { return nil }
        level = max(0.25, Action.brightness.adjusted(level, by: steps))
        if level == 1 {
            reset()
            return level
        }
        if panel == nil {
            let shade = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            shade.backgroundColor = .black
            shade.isOpaque = false
            shade.hasShadow = false
            shade.ignoresMouseEvents = true
            shade.hidesOnDeactivate = false
            shade.level = .floating
            shade.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            panel = shade
        }
        panel?.setFrame(screen.frame, display: true)
        panel?.alphaValue = CGFloat(1 - level)
        panel?.orderFrontRegardless()
        return level
    }
}
