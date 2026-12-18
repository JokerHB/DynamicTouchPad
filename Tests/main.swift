import Foundation
import AppKit
import ServiceManagement

var checks = 0
func expect(_ ok: Bool, line: Int = #line) {
    if !ok { fatalError("Failed at line \(line)") }
    checks += 1
}

func swipe(_ frames: [Frame], _ map: Mapping = Mapping()) -> [Change] {
    var recognizer = Gesture()
    return frames.compactMap { recognizer.feed($0, map) }
}

let left = Frame.finger(1, 0.03, 0.5)
let up = Frame.finger(1, 0.04, 0.6)
let right = Frame.finger(2, 0.97, 0.5)
let down = Frame.finger(2, 0.96, 0.4)
let center = Frame.finger(1, 0.5, 0.45)
let increase = Change(action: .brightness, steps: 4)
expect(swipe([left, up]) == [increase])
expect(swipe([right, down]).first?.action == .volume)
expect(swipe([right, down]).first!.steps < 0)
expect(swipe([left, up, left]).last!.steps < 0)
expect(swipe([center, left, up]).isEmpty)
expect(swipe([left, .multiple, left, up]).isEmpty)
expect(swipe([left, .multiple, .lifted, left, up]) == [increase])
expect(swipe([left, right, down]).isEmpty)
expect(swipe([left, .finger(1, 0.035, 0.525)]).isEmpty)
expect(swipe([left, .finger(1, 0.07, 0.51), up]).isEmpty)
expect(swipe([left, .finger(1, 0.15, 0.6), up]).isEmpty)
expect(swipe([left, .finger(3, 0.03, 0.6)]).isEmpty)
expect(swipe([left, .finger(1, 0.03, .nan)]).isEmpty)
expect(swipe([left, .finger(1, 0.03, 0.98)]).isEmpty)
expect(swipe([left, up], Mapping(left: .off)).isEmpty)
expect(swipe([right, down], Mapping(right: .brightness)).first?.action == .brightness)
expect(swipe([left, up], Mapping(inverted: true)).first!.steps < 0)
expect(swipe([left, up], Mapping(sensitivity: 2)).first!.steps > increase.steps)
expect(swipe([.finger(1, 0.12, 0.5), .finger(1, 0.12, 0.6)], Mapping(width: 0.15)).count == 1)
expect(Action.brightness.adjusted(0.1, by: -10) == 0.05)
expect(Action.brightness.adjusted(0.01, by: -1) == 0.01)
expect(Action.volume.adjusted(0.1, by: -10) == 0)
expect(Action.volume.adjusted(0.99, by: 3) == 1)
let raw = UnsafeMutableRawPointer.allocate(byteCount: 40, alignment: 8)
defer { raw.deallocate() }
raw.storeBytes(of: Int32(7), toByteOffset: 16, as: Int32.self)
raw.storeBytes(of: Int32(4), toByteOffset: 20, as: Int32.self)
raw.storeBytes(of: Float(0.96), toByteOffset: 32, as: Float.self)
raw.storeBytes(of: Float(0.55), toByteOffset: 36, as: Float.self)
let first = decode(raw, count: 1)
raw.storeBytes(of: Float(0.65), toByteOffset: 36, as: Float.self)
expect(swipe([first, decode(raw, count: 1)]).first?.action == .volume)
expect(swipe([first, decode(raw, count: 2), decode(raw, count: 1)]).isEmpty)
raw.storeBytes(of: Int32(5), toByteOffset: 20, as: Int32.self)
expect(swipe([center, decode(raw, count: 1), left, up]) == [increase])
var router = HapticRouter()
var pulses = [String]()
router.register(1) { pulses.append("internal"); return true }
router.register(2) { pulses.append("external"); return true }
expect(router.tick(2, enabled: true, now: 1))
expect(pulses == ["external"])
expect(router.tick(1, enabled: true, now: 1.01))
expect(!router.tick(2, enabled: true, now: 1.02))
expect(!router.tick(2, enabled: false, now: 2))
expect(!router.tick(3, enabled: true, now: 2))
expect(router.tick(2, enabled: true, now: 2))
expect(pulses == ["external", "internal", "external"])
router = HapticRouter()
expect(!router.tick(2, enabled: true, now: 3))
router.register(2) { false }
expect(!router.tick(2, enabled: true, now: 4))
expect(pulses.count == 3)
// Exercise login registration without modifying the developer's login items.
final class FakeLoginService: LoginService {
    var status = SMAppService.Status.notRegistered
    var requests = [Bool]()
    var fail = false
    func register() throws {
        requests.append(true)
        if fail { throw CocoaError(.fileWriteNoPermission) }
        status = .enabled
    }
    func unregister() throws {
        requests.append(false)
        if fail { throw CocoaError(.fileWriteNoPermission) }
        status = .notRegistered
    }
}

let service = FakeLoginService()
let login = LoginItem(service: service)
expect(!login.requested && service.requests.isEmpty)
login.setRequested(true)
login.setRequested(true)
expect(login.requested && service.requests == [true])
service.status = .requiresApproval
login.refresh()
expect(login.status == .requiresApproval && login.requested)
login.setRequested(false)
expect(!login.requested && service.requests == [true, false])
service.fail = true
login.setRequested(true)
expect(!login.requested && login.errorMessage != nil)
service.status = .enabled
login.refresh()
expect(login.requested && login.errorMessage == nil)
login.setRequested(false)
expect(login.requested && login.errorMessage != nil)
service.status = .notRegistered
login.refresh()
expect(!login.requested && login.errorMessage == nil)

let openEvent = NSAppleEventDescriptor(eventClass: kCoreEventClass, eventID: kAEOpenApplication,
    targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
expect(!LoginItem.isLoginLaunch(nil))
expect(!LoginItem.isLoginLaunch(openEvent))
openEvent.setParam(NSAppleEventDescriptor(enumCode: keyAELaunchedAsLogInItem), forKeyword: keyAEPropData)
expect(LoginItem.isLoginLaunch(openEvent))

// Version ordering and validation, without contacting GitHub.
expect(AppVersion("v0.3.0")?.description == "0.3.0")
expect(AppVersion("v0.3.0") == AppVersion("0.3"))
expect(AppVersion("0.10.0")! > AppVersion("0.9.9")!)
expect(AppVersion("1.0.0")! > AppVersion("0.99.99")!)
expect(AppVersion("") == nil)
expect(AppVersion("v0.3.0-beta") == nil)
expect(AppVersion("1.2.3.4") == nil)

let newerURL = URL(string: "https://github.com/JokerHB/DynamicTouchPad/releases/tag/v0.3.1")!
let newerRelease = try? UpdateChecker.release(from: newerURL)
expect(newerRelease?.version == AppVersion("0.3.1"))
expect(newerRelease?.pageURL == newerURL)
if let newer = newerRelease {
    expect((try? UpdateChecker.outcome(currentVersion: "0.3.0", release: newer)) == .available(newer))
    expect((try? UpdateChecker.outcome(currentVersion: "0.3.1", release: newer)) == .upToDate)
    expect((try? UpdateChecker.outcome(currentVersion: "0.4.0", release: newer)) == .upToDate)
    expect((try? UpdateChecker.outcome(currentVersion: "dev", release: newer)) == nil)
    var versionError: UpdateError?
    do {
        _ = try UpdateChecker.outcome(currentVersion: "dev", release: newer)
    } catch {
        versionError = error as? UpdateError
    }
    expect(versionError == .invalidVersion)
}
let badUpdateURLs = [
    "http://github.com/JokerHB/DynamicTouchPad/releases/tag/v0.3.1",
    "https://example.com/JokerHB/DynamicTouchPad/releases/tag/v0.3.1",
    "https://github.com/SomeoneElse/DynamicTouchPad/releases/tag/v0.3.1",
    "https://github.com/JokerHB/DynamicTouchPad/releases/tag/latest",
    "https://github.com/JokerHB/DynamicTouchPad/releases/tag/v0.3.1/files"
]
for bad in badUpdateURLs {
    expect((try? UpdateChecker.release(from: URL(string: bad)!)) == nil)
}
let noReleasePage = URL(string: "https://github.com/JokerHB/DynamicTouchPad/releases")!
var noReleaseError: UpdateError?
do {
    _ = try UpdateChecker.release(from: noReleasePage)
} catch {
    noReleaseError = error as? UpdateError
}
expect(noReleaseError == .noRelease)
let updateRequest = UpdateChecker.request(currentVersion: "0.3.0")
expect(updateRequest.url == UpdateChecker.latestReleasePage)
expect(updateRequest.httpMethod == "HEAD")
expect(!updateRequest.httpShouldHandleCookies)
expect(updateRequest.value(forHTTPHeaderField: "User-Agent") == "DynamicTouchPad/0.3.0")
expect(UpdateChecker.session.configuration.httpCookieStorage == nil)
expect(!UpdateChecker.session.configuration.httpShouldSetCookies)

// Exercise the About window's update states without contacting GitHub.
var updateCompletion: ((Result<UpdateOutcome, UpdateError>) -> Void)?
var updateChecks = 0
let about = AboutModel(version: "0.3.0", build: "6") { _, completion in
    updateChecks += 1
    updateCompletion = completion
    return nil
}
expect(about.version == "0.3.0" && about.build == "6" && about.state == .idle)
about.checkForUpdates()
about.checkForUpdates()
expect(updateChecks == 1 && about.state == .checking)
updateCompletion?(.success(.upToDate))
expect(about.state == .upToDate)
about.checkForUpdates()
about.checkForUpdates()
expect(updateChecks == 2 && about.state == .checking)
updateCompletion?(.failure(.network))
expect(about.state == .failed(message: UpdateError.network.message))
about.checkForUpdates()
expect(updateChecks == 3 && about.state == .checking)
updateCompletion?(.success(.available(newerRelease!)))
expect(about.state == .available(version: "0.3.1", pageURL: newerURL))

// Preferences must survive initialization and a restart, including existing
// users whose stored values predate the Drag timeline setting.
let settingsSuiteName = "DynamicTouchPad.tests.\(UUID().uuidString)"
let settingsDefaults = UserDefaults(suiteName: settingsSuiteName)!
settingsDefaults.removePersistentDomain(forName: settingsSuiteName)
settingsDefaults.set(false, forKey: "enabled")
settingsDefaults.set("Volume", forKey: "left")
settingsDefaults.set("Brightness", forKey: "right")
settingsDefaults.set(false, forKey: "top")
settingsDefaults.set(true, forKey: "bottom")
settingsDefaults.set(0.12, forKey: "width")
settingsDefaults.set(1.7, forKey: "sensitivity")
settingsDefaults.set(true, forKey: "inverted")
settingsDefaults.set(false, forKey: "haptics")
settingsDefaults.set(false, forKey: "icon")
settingsDefaults.set(false, forKey: "overlay")
settingsDefaults.removeObject(forKey: "dragTimeline")
let loadedSettings = Settings(defaults: settingsDefaults)
expect(!loadedSettings.enabled)
expect(loadedSettings.map.left == .volume && loadedSettings.map.right == .brightness)
expect(!loadedSettings.map.top && loadedSettings.map.bottom)
expect(loadedSettings.map.width == 0.12 && loadedSettings.map.sensitivity == 1.7)
expect(loadedSettings.map.inverted && loadedSettings.map.dragTimeline)
expect(!loadedSettings.haptics && !loadedSettings.icon && !loadedSettings.overlay)
expect(!loadedSettings.connected)
expect(settingsDefaults.persistentDomain(forName: settingsSuiteName)?["dragTimeline"] == nil)
loadedSettings.map.dragTimeline = false
loadedSettings.map.width = 0.14
expect(settingsDefaults.persistentDomain(forName: settingsSuiteName)?["dragTimeline"] as? Bool == false)
let reloadedSettings = Settings(defaults: settingsDefaults)
expect(!reloadedSettings.map.dragTimeline && reloadedSettings.map.width == 0.14)
expect(reloadedSettings.map.left == .volume && reloadedSettings.map.right == .brightness)
expect(!reloadedSettings.map.top && reloadedSettings.map.bottom)
expect(reloadedSettings.map.inverted && reloadedSettings.map.sensitivity == 1.7)
expect(!reloadedSettings.enabled && !reloadedSettings.haptics && !reloadedSettings.icon && !reloadedSettings.overlay)
expect(!reloadedSettings.connected)
settingsDefaults.removePersistentDomain(forName: settingsSuiteName)

// The vertical direction preference must never invert a playback timeline.
let top = Frame.finger(4, 0.45, 0.96)
let forward = Frame.finger(4, 0.55, 0.96)
let bottom = Frame.finger(4, 0.55, 0.04)
let back = Frame.finger(4, 0.45, 0.04)
let seek = Change(action: .seek, steps: 6, progress: 0.55)
let rewind = Change(action: .seek, steps: -6, progress: 0.45)
let relativeSeek = Change(action: .seek, steps: 6)
expect(Mapping().dragTimeline)
expect(swipe([top, forward, top]) == [seek, rewind])
expect(swipe([bottom, back, bottom]) == [rewind, seek])
expect(swipe([top, forward], Mapping(inverted: true, bottom: false)) == [seek])
expect(swipe([top, forward], Mapping(dragTimeline: false)) == [relativeSeek])
expect(swipe([top, forward], Mapping(top: false)).isEmpty)
expect(swipe([bottom, back], Mapping(bottom: false)).isEmpty)
expect(swipe([bottom, .multiple, back]).isEmpty)
expect(swipe([top, .finger(4, 0.55, 0.75), forward]).isEmpty)
let largeJump = swipe([top, .finger(4, 0.95, 0.97)])
expect(largeJump.count == 1 && largeJump.first?.progress == 0.95)
expect(swipe([top, .finger(4, 0.95, 0.97)], Mapping(dragTimeline: false)).isEmpty)
expect(swipe([top, .finger(4, 0.47, 0.96)]).isEmpty)
expect(swipe([top, .finger(4, 0.55, 0.96), .finger(4, 0.56, 0.96),
              .finger(4, 0.57, 0.96)]) == [
    seek, Change(action: .seek, steps: 0, progress: 0.56),
    Change(action: .seek, steps: 1, progress: 0.57)
])
let corner = Frame.finger(4, 0.02, 0.02)
let across = Frame.finger(4, 0.12, 0.02)
let upward = Frame.finger(4, 0.02, 0.12)
let cornerSeek = Change(action: .seek, steps: 6, progress: 0.12)
expect(swipe([corner, across, upward]) == [cornerSeek])
expect(swipe([corner, upward, across]) == [increase])
expect(swipe([corner, across], Mapping(left: .off)) == [cornerSeek])
expect(swipe([corner, .finger(4, 0.06, 0.06), across]).isEmpty)
let cornerToEnd = swipe([
    Frame.finger(9, 0.02, 0.02), Frame.finger(9, 0.30, 0.02),
    Frame.finger(9, 0.60, 0.02), Frame.finger(9, 1.0, 0.02)
])
expect(cornerToEnd.map(\.progress) == [0.3, 0.6, 1.0])

// Direct drag maps the finger's position along the edge to the timeline.
let directChanges = swipe([
    Frame.finger(5, 0.20, 0.96), Frame.finger(5, 0.40, 0.96),
    Frame.finger(5, 0.60, 0.96), Frame.finger(5, 0.80, 0.96)
])
expect(directChanges.map(\.progress) == [0.4, 0.6, 0.8])
expect(directChanges.map(\.steps) == [12, 12, 12])
expect(directChanges.allSatisfy { $0.action == .seek })
let fastDrag = swipe([Frame.finger(8, 0.20, 0.96), Frame.finger(8, 0.80, 0.96)])
expect(fastDrag.map(\.progress) == [0.8])
let backwards = swipe([
    Frame.finger(6, 0.80, 0.04), Frame.finger(6, 0.60, 0.04),
    Frame.finger(6, 0.40, 0.04), Frame.finger(6, 0.20, 0.04)
])
expect(backwards.map(\.progress) == [0.6, 0.4, 0.2])
let lowSensitivity = swipe([Frame.finger(7, 0.45, 0.96), Frame.finger(7, 0.55, 0.96)],
                            Mapping(sensitivity: 0.5))
let highSensitivity = swipe([Frame.finger(7, 0.45, 0.96), Frame.finger(7, 0.55, 0.96)],
                             Mapping(sensitivity: 2))
expect(lowSensitivity.first?.progress == 0.55 && highSensitivity.first?.progress == 0.55)
expect(lowSensitivity.first?.steps == 2 && highSensitivity.first?.steps == 9)
let lowSensitivityJump = swipe([Frame.finger(10, 0.20, 0.96), Frame.finger(10, 0.80, 0.96)],
                               Mapping(sensitivity: 0.5))
expect(lowSensitivityJump.map(\.progress) == [0.8])
var jitter = Gesture()
let jitterChanges = [
    Frame.finger(11, 0.50, 0.96), Frame.finger(11, 0.54, 0.96),
    Frame.finger(11, 0.5388, 0.96), Frame.finger(11, 0.5412, 0.96),
    Frame.finger(11, 0.5388, 0.96), Frame.finger(11, 0.543, 0.96)
].compactMap { jitter.feed($0, Mapping()) }
expect(jitterChanges.map(\.progress) == [0.54, 0.543])

var slow = Gesture(), fast = Gesture()
_ = slow.feed(top, Mapping(), now: 1)
_ = fast.feed(top, Mapping(), now: 1)
expect(slow.feed(forward, Mapping(), now: 1.5) == seek)
expect(fast.feed(forward, Mapping(), now: 1.04) == seek)
expect(fast.speed > slow.speed)
router.register(1) { true }
router.register(2) { true }
expect(router.tick(1, enabled: true, now: 1, speed: slow.speed))
expect(router.tick(2, enabled: true, now: 1, speed: fast.speed))
expect(!router.tick(2, enabled: true, now: 1.015, speed: fast.speed))
expect(!router.tick(1, enabled: true, now: 1.04, speed: slow.speed))
expect(router.tick(2, enabled: true, now: 1.04, speed: fast.speed))
expect(router.tick(1, enabled: true, now: 1.11, speed: slow.speed))
expect(!router.tick(2, enabled: false, now: 1.11, speed: fast.speed))

final class TestPlayer: MediaPlayer {
    var item: Playback?
    var commands = [Double]()
    func current() -> Playback? { item }
    func seek(to seconds: Double) { commands.append(seconds) }
}
let player = TestPlayer()
expect(Playback(id: "a", seconds: 10, duration: 50, playing: false) == nil)
expect(Playback(id: "a", seconds: 0, duration: 0, playing: true) == nil)
expect(Playback(id: "a", seconds: .nan, duration: 50, playing: true) == nil)
expect(Playback(id: "a", seconds: 0, duration: .infinity, playing: true) == nil)
expect(ScrubSession(player: player).move(3) == nil && player.commands.isEmpty)
player.item = Playback(id: "a", seconds: 5, duration: 3661, playing: true)
let session = ScrubSession(player: player)
expect(session.move(-10)?.label == "0:00 / 1:01:01")
expect(session.move(-1) == nil)
expect(session.move(6)?.seconds == 6)
expect(session.move(2)?.seconds == 8)
expect(player.commands == [0])
session.flush()
session.flush()
expect(player.commands == [0, 8])
expect(session.move(4000)?.seconds == 3661)
player.item = Playback(id: "b", seconds: 1, duration: 3661, playing: true)
session.flush()
expect(player.commands == [0, 8] && session.move(1) == nil)
let paused = ScrubSession(player: player)
_ = paused.move(10)
_ = paused.move(5)
player.item = nil
paused.flush()
expect(player.commands == [0, 8, 11])

let directPlayer = TestPlayer()
directPlayer.item = Playback(id: "d", seconds: 10, duration: 100, playing: true)
let directSession = ScrubSession(player: directPlayer)
expect(directSession.move(Change(action: .seek, steps: 999, progress: 0.75))?.seconds == 75)
directSession.flush()
expect(directPlayer.commands == [75])
expect(directSession.move(Change(action: .seek, steps: 10))?.seconds == 85)
directSession.flush()
expect(directPlayer.commands == [75, 85])
let clampPlayer = TestPlayer()
clampPlayer.item = Playback(id: "c", seconds: 20, duration: 100, playing: true)
let clampSession = ScrubSession(player: clampPlayer)
expect(clampSession.move(toProgress: -1)?.seconds == 0)
let highPlayer = TestPlayer()
highPlayer.item = Playback(id: "h", seconds: 20, duration: 100, playing: true)
let highSession = ScrubSession(player: highPlayer)
expect(highSession.move(toProgress: 1.5)?.seconds == 100)
let integratedPlayer = TestPlayer()
integratedPlayer.item = Playback(id: "i", seconds: 0, duration: 100, playing: true)
let integratedSession = ScrubSession(player: integratedPlayer)
for change in directChanges { _ = integratedSession.move(change) }
integratedSession.flush()
expect(integratedPlayer.commands == [40, 80])
let invalidPlayer = TestPlayer()
invalidPlayer.item = Playback(id: "n", seconds: 10, duration: 100, playing: true)
let invalidSession = ScrubSession(player: invalidPlayer)
expect(invalidSession.move(toProgress: .nan) == nil && invalidSession.move(toProgress: .infinity) == nil)
expect(invalidPlayer.commands.isEmpty)

// Real players can be active while macOS reports no current item. Exercise
// the same device frames as a gesture without posting any keyboard events.
let videoURL = URL(string: "https://www.bilibili.com/video/BV1mD421M7b7/?p=2")!
let qqID = "com.tencent.QQMusicMac"
let edgeID = "com.microsoft.edgemac"
func route(_ bundle: String, _ role: String, _ url: URL? = nil, editable: Bool = false) -> PlayerShortcut? {
    PlayerShortcut.resolve(bundle: bundle, role: role, page: url, editable: editable)
}
expect(route(qqID, "AXWindow") == .qqMusic)
expect(route(qqID, "AXWebArea") == .qqMusic)
expect(route(qqID, "AXTextField") == nil)
expect(route(qqID, "AXGroup", editable: true) == nil)
expect(route("com.tencent.qq", "AXWindow") == nil)
expect(route(edgeID, "AXWebArea", videoURL) == .bilibili)
expect(route("com.google.Chrome", "AXButton", videoURL) == .bilibili)
expect(route("com.apple.Safari", "AXGroup", URL(string: "https://www.bilibili.com/bangumi/play/ep123")) == .bilibili)
expect(route(edgeID, "AXTextArea", videoURL) == nil)
expect(route(edgeID, "AXTextField", videoURL) == nil)
expect(route(edgeID, "AXWebArea", videoURL, editable: true) == nil)
expect(route(edgeID, "AXWebArea") == nil)
expect(route("org.other", "AXWebArea", videoURL) == nil)
for url in ["https://www.bilibili.com/", "https://www.bilibili.com/video/",
            "https://live.bilibili.com/123", "https://www.bilibili.com.example.org/video/BV111",
            "https://www.bilibili.com@other.org/video/BV111", "https://example.com/?url=bilibili.com/video/BV111",
            "http://www.bilibili.com/video/BV111"] {
    expect(route(edgeID, "AXWebArea", URL(string: url)) == nil)
}
expect(PlayerShortcut.qqMusic.flags == [.maskCommand, .maskShift])
expect(PlayerShortcut.bilibili.flags.isEmpty)
let qq = ShortcutTarget(player: .qqMusic, pid: 3, page: nil)
let bili = ShortcutTarget(player: .bilibili, pid: 4, page: videoURL)
for target in [qq, bili] {
    var focus: ShortcutTarget? = target
    var commands = [Bool]()
    let native = ShortcutSession(target: target, current: { focus }, send: { commands.append($0); return true })
    let steps = swipe([top, forward, top, .lifted, bottom, back])
    expect(native.move(steps[0].steps, now: 1) != nil)
    expect(native.move(steps[1].steps, now: 1.01) == nil)
    expect(native.move(steps[2].steps, now: 2) != nil)
    expect(commands == [true, false])
    focus = nil
    expect(native.move(8, now: 3) == nil)
    focus = target
    expect(native.move(8, now: 4) == nil)
    expect(commands == [true, false])
}
let changedTab = ShortcutTarget(player: .bilibili, pid: 4, page: URL(string: "https://www.bilibili.com/video/BV2"))
let switched = ShortcutSession(target: bili, current: { changedTab }, send: { _ in fatalError("Wrong tab") })
expect(switched.move(5, now: 1) == nil)
let denied = ShortcutSession(target: qq, current: { qq }, send: { _ in false })
expect(denied.move(5, now: 1) == nil)
print("\(checks) checks passed")
