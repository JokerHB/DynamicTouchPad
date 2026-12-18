import AppKit
import ApplicationServices

// Each shortcut goes only to a recognized foreground player. Never use
// the pasteboard, the window title or a global keyboard event.
enum PlayerShortcut: Equatable {
    case qqMusic
    case bilibili

    static let qqID = "com.tencent.QQMusicMac"
    static let browsers: Set<String> = [
        "com.microsoft.edgemac", "com.google.Chrome", "com.apple.Safari"
    ]

    static func matches(_ url: URL) -> Bool {
        guard url.scheme == "https", let host = url.host?.lowercased(),
              host == "www.bilibili.com" || host == "bilibili.com" else { return false }
        let parts = url.pathComponents
        if parts.count >= 3, parts[1] == "video" {
            return parts[2].hasPrefix("BV") || parts[2].hasPrefix("av")
        }
        return parts.count >= 4 && parts[1] == "bangumi" && parts[2] == "play"
    }

    var flags: CGEventFlags { self == .qqMusic ? [.maskShift, .maskCommand] : [] }
    var name: String { self == .qqMusic ? "QQ Music" : "Bilibili" }
    // QQ Music ignores closely spaced seeks. Never queue a burst after lift.
    var delay: TimeInterval { self == .qqMusic ? 0.55 : 0.12 }

    static func resolve(bundle: String, role: String, page: URL?, editable: Bool) -> PlayerShortcut? {
        guard !editable else { return nil }
        if bundle == qqID {
            return ["AXWindow", "AXGroup", "AXWebArea", "AXButton", "AXTable", "AXRow",
                    "AXOutline", "AXScrollArea", "AXStaticText"].contains(role) ? .qqMusic : nil
        }
        guard browsers.contains(bundle), let page, matches(page),
              ["AXWebArea", "AXVideo", "AXGroup", "AXButton", "AXStaticText"].contains(role)
        else { return nil }
        return .bilibili
    }
}

struct ShortcutTarget: Equatable {
    let player: PlayerShortcut
    let pid: pid_t
    let page: URL?

    static func current() -> ShortcutTarget? {
        guard let app = NSWorkspace.shared.frontmostApplication, let bundle = app.bundleIdentifier,
              bundle == PlayerShortcut.qqID || PlayerShortcut.browsers.contains(bundle),
              AXIsProcessTrusted() else { return nil }
        let pid = app.processIdentifier
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.08)
        guard let focus = root.element(kAXFocusedUIElementAttribute),
              let role = focus.attribute(kAXRoleAttribute) as? String else { return nil }
        let editable = focus.attribute("AXEditable") as? Bool == true ||
            (focus.attribute("AXIsEditable") as? Bool == true) ||
            (role == "AXGroup" && focus.attribute(kAXSelectedTextRangeAttribute) != nil)
        var page: URL?
        if bundle != PlayerShortcut.qqID {
            // Follow only the current focus chain. Never enumerate other tabs,
            // read text fields or infer the site from user-controlled titles.
            var node = focus
            for _ in 0..<20 {
                let kind = node.attribute(kAXRoleAttribute) as? String
                if kind == "AXWebArea" {
                    page = node.attribute(kAXURLAttribute) as? URL
                    break
                }
                guard let parent = node.element(kAXParentAttribute) else { break }
                node = parent
            }
        }
        guard let player = PlayerShortcut.resolve(bundle: bundle, role: role, page: page, editable: editable)
        else { return nil }
        return ShortcutTarget(player: player, pid: pid, page: page)
    }

    func post(forward: Bool) -> Bool {
        let key: CGKeyCode = forward ? 124 : 123
        guard CGPreflightPostEventAccess(),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return false }
        down.flags = player.flags
        up.flags = player.flags
        down.postToPid(pid)
        up.postToPid(pid)
        return true
    }
}

private extension AXUIElement {
    func attribute(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success else { return nil }
        return value
    }

    func element(_ name: String) -> AXUIElement? {
        guard let value = attribute(name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }
}

// A short intentional swipe sends one player step. Longer swipes repeat
// with distance, subject to each player's minimum interval.
final class ShortcutSession {
    let target: ShortcutTarget
    private var lastSent: TimeInterval?
    private var remainder = 0
    private var stopped = false
    private let current: () -> ShortcutTarget?
    private let send: (Bool) -> Bool

    init(target: ShortcutTarget, current: @escaping () -> ShortcutTarget? = ShortcutTarget.current,
         send: ((Bool) -> Bool)? = nil) {
        self.target = target
        self.current = current
        self.send = send ?? target.post
    }

    func move(_ delta: Int, now: TimeInterval) -> String? {
        guard !stopped, delta != 0 else { return nil }
        if remainder.signum() != delta.signum() { remainder = 0 }
        remainder += delta
        if let lastSent, abs(remainder) < 5 || now - lastSent < target.player.delay { return nil }
        guard current() == target, send(delta > 0) else {
            stopped = true
            return nil
        }
        lastSent = now
        remainder = 0
        return target.player.name + (delta > 0 ? "  Forward" : "  Rewind")
    }
}
