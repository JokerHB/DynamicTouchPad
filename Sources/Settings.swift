import SwiftUI

final class Settings: ObservableObject {
    let loginItem = LoginItem()
    @Published var accessibility = AXIsProcessTrusted()
    private var loading = true
    private let defaults: UserDefaults

    func requestAccessibility() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        accessibility = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        if !accessibility, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    @Published var enabled = true { didSet { guard !loading else { return }; save(); connect() } }
    @Published var map = Mapping() {
        didSet {
            guard !loading else { return }
            save()
            gestures.removeAll()
            sessions.removeAll()
            if map.left != .brightness && map.right != .brightness { Dimming.shared.reset() }
        }
    }
    @Published var haptics = true { didSet { guard !loading else { return }; save() } }
    @Published var icon = true { didSet { guard !loading else { return }; save(); updateIcon?() } }
    @Published var overlay = true { didSet { guard !loading else { return }; save() } }
    @Published private(set) var connected = false
    @Published private(set) var feedback: String?
    @Published private(set) var unavailable = Set<Action>()
    func checkLevels() {
        unavailable = Set([Action.brightness, .volume].filter { Levels.apply($0) == nil })
    }
    var updateIcon: (() -> Void)?
    private lazy var player = NowPlaying()
    private enum SeekSession {
        case timeline(ScrubSession)
        case shortcut(ShortcutSession)
        case unavailable
    }
    private var sessions = [UInt: SeekSession]()
    private var gestures = [UInt: Gesture]()
    @Published private(set) var testResult: String?

    func testExternal() {
        guard enabled, haptics else { return }
        let keys = Trackpad.shared.externalKeys
        let sent = keys.map { Trackpad.shared.tick($0, enabled: haptics) }
        testResult = !sent.isEmpty && sent.allSatisfy { $0 } ? "Pulse sent" : "Retry connection"
    }
    private var clear: DispatchWorkItem?
    private let hud = HUD()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let d = defaults
        d.register(defaults: ["enabled": true, "haptics": true, "icon": true, "overlay": true,
                              "top": true, "bottom": true, "dragTimeline": true,
                              "width": 0.08, "sensitivity": 1.25])
        enabled = d.bool(forKey: "enabled")
        haptics = d.bool(forKey: "haptics")
        icon = d.bool(forKey: "icon")
        overlay = d.bool(forKey: "overlay")
        map = Mapping(left: Action.vertical.first { $0.rawValue == d.string(forKey: "left") } ?? .brightness,
                      right: Action.vertical.first { $0.rawValue == d.string(forKey: "right") } ?? .volume,
                      width: min(0.15, max(0.04, d.double(forKey: "width"))),
                      sensitivity: min(2, max(0.5, d.double(forKey: "sensitivity"))),
                      inverted: d.bool(forKey: "inverted"),
                      top: d.bool(forKey: "top"), bottom: d.bool(forKey: "bottom"),
                      dragTimeline: d.bool(forKey: "dragTimeline"))
        Trackpad.shared.internalFallback = {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        Trackpad.shared.onFrame = { [weak self] in self?.handle($0, $1, $2) }
        loading = false
    }

    private func save() {
        let d = defaults
        d.set(enabled, forKey: "enabled")
        d.set(haptics, forKey: "haptics")
        d.set(icon, forKey: "icon")
        d.set(overlay, forKey: "overlay")
        d.set(map.left.rawValue, forKey: "left")
        d.set(map.right.rawValue, forKey: "right")
        d.set(map.top, forKey: "top")
        d.set(map.bottom, forKey: "bottom")
        d.set(map.dragTimeline, forKey: "dragTimeline")
        d.set(map.width, forKey: "width")
        d.set(map.sensitivity, forKey: "sensitivity")
        d.set(map.inverted, forKey: "inverted")
    }

    @objc func displayChanged() {
        Dimming.shared.reset()
        checkLevels()
    }

    @objc func connect() {
        testResult = nil
        Dimming.shared.reset()
        gestures.removeAll()
        sessions.removeAll()
        if enabled { connected = Trackpad.shared.start() }
        else { Trackpad.shared.stop(); connected = false }
        checkLevels()
        updateIcon?()
    }

    private func handle(_ key: UInt, _ frame: Frame, _ time: TimeInterval) {
        guard enabled && connected else { return }
        let dragging = NSEvent.pressedMouseButtons != 0
        if case .lifted = frame {
            if !dragging, case let .timeline(session) = sessions[key] { session.flush() }
            sessions[key] = nil
            gestures[key] = nil
            return
        }
        let change = gestures[key, default: Gesture()].feed(dragging ? .multiple : frame, map, now: time)
        guard let change else {
            if gestures[key]?.seeking != true { sessions[key] = nil }
            return
        }
        let level: Float?
        let message: String
        if change.action == .seek {
            if sessions[key] == nil {
                if let target = ShortcutTarget.current() {
                    sessions[key] = .shortcut(ShortcutSession(target: target))
                } else {
                    let session = ScrubSession(player: player)
                    if session.available {
                        sessions[key] = .timeline(session)
                    } else {
                        sessions[key] = .unavailable
                        let bundle = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
                        let supported = PlayerShortcut.browsers.contains(bundle) || bundle == PlayerShortcut.qqID
                        let hint = supported && !AXIsProcessTrusted() ? "Allow Accessibility" : "No seek target"
                        show(.seek, nil, hint)
                        return
                    }
                }
            }
            switch sessions[key] {
            case let .timeline(session):
                guard let position = session.move(change) else { return }
                level = Float(position.seconds / position.duration)
                message = position.label
            case let .shortcut(session):
                guard let command = session.move(change.steps, now: time) else { return }
                level = nil
                message = command
            case .unavailable, nil:
                return
            }
        } else {
            let dim = change.action == .brightness && unavailable.contains(.brightness)
            level = dim ? Dimming.shared.adjust(steps: change.steps) : Levels.apply(change.action, steps: change.steps)
            message = (dim ? "Software brightness" : change.action.rawValue) + (level.map { " \(Int(($0 * 100).rounded()))%" } ?? " unavailable")
        }
        show(change.action, level, message)
        if level != nil || change.action == .seek {
            Trackpad.shared.tick(key, enabled: haptics, speed: gestures[key]?.speed ?? 0)
        }
    }

    private func show(_ action: Action, _ level: Float?, _ message: String) {
        feedback = message
        if overlay { hud.show(action, level, message) }
        clear?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.feedback = nil
            self?.hud.hide()
        }
        clear = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }
}

private final class HUD {
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: NSMakeRect(0, 0, 238, 56), styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.backgroundColor = .clear
        p.isOpaque = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        return p
    }()

    func show(_ action: Action, _ level: Float?, _ message: String) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let view = HStack(spacing: 12) {
            Image(systemName: action.symbol).foregroundStyle(action.tint)
            if action == .seek, let level {
                VStack(spacing: 3) {
                    Text(message).monospacedDigit()
                    ProgressView(value: level).tint(action.tint)
                }.frame(width: 166)
            } else if let level {
                ProgressView(value: level).tint(action.tint).frame(width: 108)
                Text("\(Int((level * 100).rounded()))%").monospacedDigit()
            } else { Text(message) }
        }.font(.headline).frame(width: 238, height: 56).background(.regularMaterial, in: Capsule())
        if let host = panel.contentView as? NSHostingView<AnyView> { host.rootView = AnyView(view) }
        else { panel.contentView = NSHostingView(rootView: AnyView(view)) }
        panel.setFrameOrigin(NSPoint(x: screen.midX - 119, y: screen.minY + 60))
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }
}

extension Action {
    var tint: Color {
        switch self {
        case .brightness: return .orange
        case .volume: return .teal
        case .seek: return .indigo
        case .off: return .secondary
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: Settings
    var onAbout: () -> Void = {}
    private var status: String {
        if !model.enabled { return "Gestures paused" }
        return model.connected ? Trackpad.shared.names.joined(separator: " + ") : "No trackpad connected"
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Edge gestures").font(.title.bold())
                    HStack(spacing: 6) {
                        Circle().fill(model.connected ? Color.green : .secondary).frame(width: 7, height: 7)
                        Text(model.feedback ?? status).foregroundStyle(.secondary)
                        if model.enabled {
                            Button { model.connect() } label: { Image(systemName: "arrow.clockwise") }
                                .buttonStyle(.plain).help("Reconnect trackpads")
                        }
                    }
                }
                Spacer()
                Toggle("Enable gestures", isOn: $model.enabled).labelsHidden().toggleStyle(.switch)
            }
            HStack(spacing: 16) {
                edge("Left edge", $model.map.left)
                ZStack {
                    RoundedRectangle(cornerRadius: 13).fill(.primary.opacity(0.045))
                    VStack(spacing: 0) {
                        timeline(model.map.top)
                        Spacer()
                        timeline(model.map.bottom)
                    }
                    HStack(spacing: 0) {
                        strip(model.map.left)
                        Spacer()
                        Image(systemName: "hand.point.up.left").font(.system(size: 25)).foregroundStyle(.secondary)
                        Spacer()
                        strip(model.map.right)
                    }
                }.frame(width: 178, height: 112).clipShape(RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(.primary.opacity(0.16)))
                edge("Right edge", $model.map.right)
            }
            VStack(spacing: 10) {
                HStack {
                    Label("Seek playback", systemImage: "arrow.left.and.right").foregroundStyle(Action.seek.tint)
                    Spacer()
                    Toggle("Top edge", isOn: $model.map.top)
                    Toggle("Bottom edge", isOn: $model.map.bottom)
                }.toggleStyle(.checkbox)
                if model.map.top || model.map.bottom {
                    HStack {
                        Text(model.accessibility ? "QQ Music and Bilibili use step shortcuts. Other supported players use the system timeline."
                             : "QQ Music and Bilibili use step shortcuts; allow Accessibility to enable them.")
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        if !model.accessibility {
                            Button("Accessibility…", action: model.requestAccessibility)
                        }
                    }
                    .onAppear { model.accessibility = AXIsProcessTrusted() }
                    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                        model.accessibility = AXIsProcessTrusted()
                    }
                    HStack {
                        Toggle("Drag timeline", isOn: $model.map.dragTimeline)
                            .toggleStyle(.checkbox)
                            .help("Slide along the top or bottom edge to pick a position in the playback timeline. QQ Music and Bilibili keep their step shortcuts.")
                        Spacer()
                    }
                    Text(model.map.dragTimeline
                         ? "Slide to a point on the system timeline: left is the start, right is the end."
                         : "Slide left or right to seek in steps; sensitivity controls how far a swipe moves.")
                        .font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                slider("Edge width", $model.map.width, 0.04...0.15, 0.01, String(format: "%.0f%%", model.map.width * 100))
                slider("Sensitivity", $model.map.sensitivity, 0.5...2, 0.05, String(format: "%.2f×", model.map.sensitivity))
                Divider()
                Toggle("Reverse vertical swipes", isOn: $model.map.inverted)
                Toggle("Haptic feedback", isOn: $model.haptics)
                    .help("Faster swipes produce more frequent ticks.")
                if model.connected && !Trackpad.shared.externalKeys.isEmpty && model.haptics {
                    HStack {
                        Button("Test Magic Trackpad") { model.testExternal() }
                        if let result = model.testResult { Text(result).foregroundStyle(.secondary) }
                        Spacer()
                    }
                }
                Toggle("Show level on screen", isOn: $model.overlay)
                Toggle("Show menu bar icon", isOn: $model.icon)
                LoginItemRow(item: model.loginItem)
            }.toggleStyle(RowSwitch()).controlSize(.small).padding(16)
                .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
            HStack {
                Text("Reopen DynamicTouchPad to return to settings.").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("About") { onAbout() }
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
                Button("Done") { NSApp.keyWindow?.close() }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width: 520).fixedSize(horizontal: false, vertical: true)
    }

    private func timeline(_ enabled: Bool) -> some View {
        let color = enabled ? Action.seek.tint : .secondary
        return color.opacity(0.18)
            .frame(width: 178 - 2 * (178 * model.map.width + 5), height: 112 * model.map.width + 6)
            .overlay(Image(systemName: "arrow.left.and.right").foregroundStyle(color))
    }

    private func strip(_ action: Action) -> some View {
        action.tint.opacity(0.22).frame(width: 178 * model.map.width + 5)
            .overlay(Image(systemName: "arrow.up.and.down").foregroundStyle(action.tint))
    }

    private func edge(_ title: String, _ binding: Binding<Action>) -> some View {
        VStack(spacing: 8) {
            Image(systemName: binding.wrappedValue.symbol).font(.title2).foregroundStyle(binding.wrappedValue.tint)
            Text(title).fontWeight(.medium)
            Picker(title, selection: binding) {
                ForEach(Action.vertical, id: \.self) { Text($0.rawValue) }
            }.labelsHidden()
            if model.unavailable.contains(binding.wrappedValue) {
                Text(binding.wrappedValue == .brightness ? "Software dimming" : "Unavailable").font(.caption).foregroundStyle(.secondary)
            } else { Text(" ").font(.caption) }
        }.frame(width: 124)
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                        _ step: Double, _ label: String) -> some View {
        HStack {
            Text(title).frame(width: 95, alignment: .leading)
            Slider(value: value, in: range, step: step).accessibilityLabel(title)
            Text(label).monospacedDigit().frame(width: 56, alignment: .trailing)
        }
    }
}


private struct LoginItemRow: View {
    @ObservedObject var item: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Launch at login", isOn: Binding(get: { item.requested }, set: item.setRequested))
                .help("Start in the background when you sign in to this Mac.")
            if item.status == .requiresApproval || item.errorMessage != nil {
                HStack {
                    Text(item.errorMessage ?? "Allow DynamicTouchPad in System Settings to finish setup.")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Login Items…", action: item.openSettings)
                }
            }
        }
        .onAppear { item.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            item.refresh()
        }
    }
}

private struct RowSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            Toggle(isOn: configuration.$isOn) { configuration.label }.labelsHidden().toggleStyle(.switch)
        }
    }
}
