import ServiceManagement
import XCTest
@testable import BendyFree

@MainActor
final class LoginItemTests: XCTestCase {
    private var login: FakeLoginItem!
    private var sensor: LidSensor!
    private var controller: MenuBarController!
    private var alerts: [NSAlert] = []
    private var answer = NSApplication.ModalResponse.alertSecondButtonReturn

    private let needsApprovalTitle = "Launch at Login (Needs Approval...)"

    override func setUp() async throws {
        _ = NSApplication.shared
        login = FakeLoginItem()
        sensor = LidSensor()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "BendyFreeTests-\(UUID().uuidString)"))
        controller = MenuBarController(sensor: sensor, overlayWindow: BendOverlayWindow(), defaults: defaults, loginItem: login)
        controller.runAlert = { [unowned self] in
            alerts.append($0)
            return answer
        }
    }

    override func tearDown() async throws { sensor.close() }

    // MARK: What the menu shows

    func testTickFollowsTheRealStatusEachTimeTheMenuOpens() {
        let steps: [(SMAppService.Status, NSControl.StateValue, String)] = [
            (.notRegistered, .off, "Launch at Login"),
            (.enabled, .on, "Launch at Login"),
            (.requiresApproval, .off, needsApprovalTitle),
            (.enabled, .on, "Launch at Login"),
            (.notFound, .off, "Launch at Login")
        ]
        for (status, state, title) in steps {
            login.status = status
            openMenu()
            XCTAssertEqual(controller.loginMenuItem?.state, state, "\(status)")
            XCTAssertEqual(controller.loginMenuItem?.title, title)
            XCTAssertEqual(controller.loginMenuItem?.isEnabled, true)
        }
        XCTAssertEqual(login.calls, [], "looking must not change anything")
    }

    // MARK: Clicking

    func testClickTurnsItOnAndOffWithoutAlerts() {
        click()
        XCTAssertEqual(controller.loginMenuItem?.state, .on)
        click()
        XCTAssertEqual(controller.loginMenuItem?.state, .off)
        XCTAssertEqual(login.calls, ["register", "unregister"])
        XCTAssertTrue(alerts.isEmpty)
    }

    // register() may either return or throw when macOS holds the item for approval.
    func testRegisteringThatNeedsApprovalTellsTheUser() {
        for error in [nil, LoginFailure()] {
            login = resetLogin()
            login.statusAfterRegister = .requiresApproval
            login.error = error
            click()
            XCTAssertEqual(alerts.map(\.messageText), ["macOS needs your approval"])
            XCTAssertEqual(alerts.first?.buttons.map(\.title), ["Open Login Items", "Not Now"])
            XCTAssertEqual(controller.loginMenuItem?.title, needsApprovalTitle)
            XCTAssertEqual(controller.loginMenuItem?.state, .off)
            XCTAssertEqual(login.calls, ["register"], "Not Now leaves System Settings closed")
        }
    }

    func testApprovalAlertCanOpenLoginItems() {
        login.statusAfterRegister = .requiresApproval
        answer = .alertFirstButtonReturn
        click()
        XCTAssertEqual(login.calls, ["register", "openSettings"])
    }

    func testClickingWhileApprovalIsPendingOpensLoginItems() {
        login.status = .requiresApproval
        openMenu()
        click()
        click()
        XCTAssertEqual(login.calls, ["openSettings", "openSettings"])
        XCTAssertTrue(alerts.isEmpty, "the item's title already says why")
    }

    func testRegisterErrorIsShown() {
        login.error = LoginFailure()
        click()
        XCTAssertEqual(alerts.map(\.messageText), ["Couldn't turn on Launch at Login"])
        XCTAssertEqual(alerts.first?.informativeText, "The disk is on fire.")
        XCTAssertEqual(controller.loginMenuItem?.state, .off)
    }

    func testUnregisterErrorIsShown() {
        login.status = .enabled
        login.error = LoginFailure()
        click()
        XCTAssertEqual(alerts.map(\.messageText), ["Couldn't turn off Launch at Login"])
        XCTAssertEqual(alerts.first?.informativeText, "The disk is on fire.")
        XCTAssertEqual(controller.loginMenuItem?.state, .on, "it is still on")
    }

    // A modal alert could hold up the menu's close callback, leaving the preview over it.
    func testTestFoldEndsBeforeAnAlertIsShown() {
        login.error = LoginFailure()
        controller.slider?.doubleValue = 40
        controller.perform(Selector(("sliderMoved:")), with: controller.slider)
        XCTAssertTrue(sensor.isSimulating)

        var simulatingDuringAlert: Bool?
        controller.runAlert = { [unowned self] _ in
            simulatingDuringAlert = sensor.isSimulating
            return .alertFirstButtonReturn
        }
        click()
        XCTAssertEqual(simulatingDuringAlert, false)
    }

    // MARK: Helpers

    private func resetLogin() -> FakeLoginItem {
        login.status = .notRegistered
        login.calls = []
        alerts = []
        return login
    }

    private func openMenu() {
        guard let menu = controller.loginMenuItem?.menu else { return XCTFail("no menu") }
        menu.delegate?.menuWillOpen?(menu)
    }

    private func click() { controller.perform(Selector(("toggleLaunchAtLogin"))) }
}

private struct LoginFailure: LocalizedError {
    var errorDescription: String? { "The disk is on fire." }
}

final class FakeLoginItem: LoginItem {
    var status = SMAppService.Status.notRegistered
    var statusAfterRegister = SMAppService.Status.enabled
    var error: Error?
    var calls: [String] = []

    func register() throws {
        calls.append("register")
        // Needing approval is recorded by macOS even when register() throws.
        if error == nil || statusAfterRegister == .requiresApproval { status = statusAfterRegister }
        if let error { throw error }
    }

    func unregister() throws {
        calls.append("unregister")
        if let error { throw error }
        status = .notRegistered
    }

    func openSettings() { calls.append("openSettings") }
}
