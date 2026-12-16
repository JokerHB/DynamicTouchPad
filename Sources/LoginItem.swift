import AppKit
import Combine
import ServiceManagement

// Keep macOS as the single source of truth, including changes made in System Settings.
protocol LoginService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginService {}

final class LoginItem: ObservableObject {
    private let service: LoginService
    @Published private(set) var status: SMAppService.Status
    @Published private(set) var errorMessage: String?

    init(service: LoginService = SMAppService.mainApp) {
        self.service = service
        status = service.status
    }

    var requested: Bool { status == .enabled || status == .requiresApproval }

    func refresh() {
        status = service.status
        errorMessage = nil
    }

    func setRequested(_ value: Bool) {
        refresh()
        guard value != requested else { return }
        do {
            if value { try service.register() }
            else { try service.unregister() }
            status = service.status
            if requested != value {
                errorMessage = "Check DynamicTouchPad in Login Items."
            }
        } catch {
            status = service.status
            errorMessage = error.localizedDescription
        }
    }

    func openSettings() { SMAppService.openSystemSettingsLoginItems() }

    static func isLoginLaunch(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
            || event.paramDescriptor(forKeyword: keyAELaunchedAsLogInItem) != nil
    }
}
