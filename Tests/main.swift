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

// The vertical direction preference must never invert a playback timeline.
let top = Frame.finger(4, 0.45, 0.96)
let forward = Frame.finger(4, 0.55, 0.96)
let bottom = Frame.finger(4, 0.55, 0.04)
let back = Frame.finger(4, 0.45, 0.04)
let seek = Change(action: .seek, steps: 6)
let rewind = Change(action: .seek, steps: -6)
expect(swipe([top, forward, top]) == [seek, rewind])
expect(swipe([bottom, back, bottom]) == [rewind, seek])
expect(swipe([top, forward], Mapping(inverted: true, bottom: false)) == [seek])
expect(swipe([top, forward], Mapping(top: false)).isEmpty)
expect(swipe([bottom, back], Mapping(bottom: false)).isEmpty)
expect(swipe([bottom, .multiple, back]).isEmpty)
expect(swipe([top, .finger(4, 0.55, 0.75), forward]).isEmpty)
expect(swipe([top, .finger(4, 0.95, 0.97)]).isEmpty)
expect(swipe([top, .finger(4, 0.47, 0.96)]).isEmpty)
expect(swipe([top, .finger(4, 0.55, 0.96), .finger(4, 0.56, 0.96),
              .finger(4, 0.57, 0.96)]) == [seek, Change(action: .seek, steps: 1)])
let corner = Frame.finger(4, 0.02, 0.02)
let across = Frame.finger(4, 0.12, 0.02)
let upward = Frame.finger(4, 0.02, 0.12)
expect(swipe([corner, across, upward]) == [seek])
expect(swipe([corner, upward, across]) == [increase])
expect(swipe([corner, across], Mapping(left: .off)) == [seek])
expect(swipe([corner, .finger(4, 0.06, 0.06), across]).isEmpty)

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
print("\(checks) checks passed")
