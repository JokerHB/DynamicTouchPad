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
let increase = Change(action: .brightness, steps: 4, left: true)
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
print("\(checks) checks passed")
