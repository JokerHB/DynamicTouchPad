import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private lazy var settings = Settings()
    private var item: NSStatusItem?
    private lazy var window: NSWindow = {
        let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: settings)))
        w.title = "DynamicTouchPad"
        w.styleMask = [.titled, .closable]
        w.isReleasedWhenClosed = false
        w.center()
        return w
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let atLogin = LoginItem.isLoginLaunch(NSAppleEventManager.shared().currentAppleEvent)
        settings.updateIcon = { [weak self] in self?.refreshMenu() }
        settings.connect()
        NotificationCenter.default.addObserver(settings, selector: #selector(Settings.displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(settings, selector: #selector(Settings.connect),
            name: NSWorkspace.didWakeNotification, object: nil)
        if !atLogin { show() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        show()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) { Trackpad.shared.stop() }

    private func refreshMenu() {
        guard settings.icon else {
            if let item { NSStatusBar.system.removeStatusItem(item) }
            item = nil
            return
        }
        if item == nil { item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength) }
        item?.button?.image = NSImage(systemSymbolName: "rectangle.and.hand.point.up.left",
                                      accessibilityDescription: "DynamicTouchPad")
            ?? NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "DynamicTouchPad")
        item?.button?.appearsDisabled = !settings.enabled
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(show), keyEquivalent: ",").target = self
        menu.addItem(withTitle: settings.enabled ? "Pause Gestures" : "Resume Gestures",
                     action: #selector(toggle), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit DynamicTouchPad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item?.menu = menu
    }

    @objc private func toggle() { settings.enabled.toggle() }

    @objc private func show() {
        settings.loginItem.refresh()
        settings.checkLevels()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
