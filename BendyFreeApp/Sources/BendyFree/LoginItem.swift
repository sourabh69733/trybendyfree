import ServiceManagement

/// The parts of `SMAppService` the menu uses, so tests never touch the real login items.
protocol LoginItem {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
    func openSettings()
}

extension SMAppService: LoginItem {
    func openSettings() { Self.openSystemSettingsLoginItems() }
}
