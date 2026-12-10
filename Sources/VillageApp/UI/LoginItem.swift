import ServiceManagement

/// Starting by itself when the user logs in.
@MainActor
final class LoginItem: ObservableObject {
    @Published private(set) var isOn: Bool
    /// Registered, but macOS will not start the app until the user allows it.
    @Published private(set) var needsApproval = false
    @Published private(set) var failed = false

    private let live: Bool
    /// What the user last asked for, while it has not worked.
    private var wanted: Bool?

    /// When not `live`, macOS is never asked or told anything.
    init(live: Bool, isOn: Bool = false) {
        self.live = live
        self.isOn = isOn
        refresh()
    }

    func refresh() {
        guard live else { return }
        let status = SMAppService.mainApp.status
        needsApproval = status == .requiresApproval
        isOn = needsApproval || status == .enabled
        if isOn == wanted { wanted = nil }
        failed = wanted != nil
    }

    func set(_ on: Bool) {
        guard live else { return isOn = on }
        // What counts is the status afterwards: registering also throws when only approval is missing.
        if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        wanted = on
        refresh()
    }

    func openSystemSettings() {
        guard live else { return }
        SMAppService.openSystemSettingsLoginItems()
    }
}
