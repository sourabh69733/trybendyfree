import XCTest
@testable import BendyFree

@MainActor
final class StartAngleTests: XCTestCase {
    private var overlay: BendOverlayWindow!
    private var sensor: LidSensor!
    private var controller: MenuBarController!
    private var defaults: UserDefaults!
    private var forwarder: Forwarder!

    override func setUp() async throws {
        _ = NSApplication.shared
        let name = "BendyFreeTests-StartAngle" // fixed, as each suite leaves a file behind
        let suite = try XCTUnwrap(UserDefaults(suiteName: name))
        suite.removePersistentDomain(forName: name)
        addTeardownBlock { suite.removePersistentDomain(forName: name) }
        defaults = suite
        launch()
    }

    override func tearDown() async throws {
        sensor.close()
        overlay.dismissEffect()
    }

    // MARK: Default

    // The exact problem reported: a lid at an ordinary working angle was blurred, and
    // Escape was taken from every other app.
    func testWorkingAnglesGetNoOverlayAndNoEscapeHotKey() {
        XCTAssertEqual(overlay.startAngle, .late)
        for angle in [80.0, 85, 90, 100, 110] {
            overlay.updateAngle(angle)
            XCTAssertFalse(overlay.isVisible, "overlay at \(angle)")
            XCTAssertFalse(overlay.isEscapeHotKeyRegistered, "Escape hotkey at \(angle)")
        }
        XCTAssertEqual(overlay.status, "Ready - close the lid below 80°")
        XCTAssertEqual(checkedTitles(), ["80° (Default)"])
        XCTAssertNil(defaults.object(forKey: "startAngle"), "the default is not written back")
    }

    // MARK: Presets

    func testEachPresetSetsWhereTheFoldStartsAndKeepsTheCurve() throws {
        XCTAssertEqual(StartAngle.allCases.map(\.rawValue), [110, 95, 80])
        for start in StartAngle.allCases {
            var session = FoldSession()
            session.startAngle = start.degrees
            XCTAssertNil(session.progress(angle: start.degrees, now: 0))
            XCTAssertEqual(try XCTUnwrap(session.progress(angle: start.degrees - 0.5, now: 0)), 0, accuracy: 0.001)
            XCTAssertEqual(session.progress(angle: (start.degrees + 30) / 2, now: 0), 0.5)
            XCTAssertEqual(session.progress(angle: 30, now: 0), 1)
        }
    }

    func testReopeningPastEachPresetArmsTheNextFold() {
        for start in StartAngle.allCases {
            var session = FoldSession()
            session.startAngle = start.degrees
            session.dismiss()
            XCTAssertNil(session.progress(angle: start.degrees - 1, now: 0))
            XCTAssertTrue(session.isSuppressed)
            XCTAssertNil(session.progress(angle: start.degrees, now: 1))
            XCTAssertNotNil(session.progress(angle: start.degrees - 1, now: 2))
        }
    }

    func testEachPresetAppearsInTheMessagesAndMenu() throws {
        for start in StartAngle.allCases {
            try choose(start)
            XCTAssertEqual(overlay.status, "Ready - close the lid below \(start.rawValue)°")
            XCTAssertEqual(checkedTitles().first?.hasPrefix("\(start.rawValue)°"), true)
            XCTAssertEqual(checkedTitles().count, 1)

            overlay.dismissEffect()
            XCTAssertEqual(overlay.status, "Dismissed - reopen past \(start.rawValue)° to resume")
            overlay.updateAngle(120)
        }
    }

    func testPollingSpeedsUpTheSameDistanceAboveEachPreset() {
        for start in StartAngle.allCases {
            func interval(_ angle: Double) -> TimeInterval {
                AngleFilter.pollInterval(for: angle, startAngle: start.degrees, active: 0.05)
            }
            XCTAssertEqual(interval(start.degrees + 20), AngleFilter.idleInterval)
            XCTAssertEqual(interval(start.degrees + 19), 0.05)
        }
    }

    func testChoosingAPresetReachesTheSensorAndTheSlider() throws {
        for start in StartAngle.allCases {
            try choose(start)
            XCTAssertEqual(sensor.startAngle, start)
            XCTAssertEqual(controller.slider?.maxValue, start.degrees + 10)
            XCTAssertEqual(controller.slider?.doubleValue, start.degrees + 10, "resting at the open end")
        }
    }

    // 120 is used as "the lid is open" to hide the overlay and arm the next fold.
    func testTheOpenLidAngleIsAboveEveryPreset() {
        XCTAssertTrue(StartAngle.allCases.allSatisfy { $0.degrees < 120 })
    }

    // MARK: Saving

    func testChosenStartAngleIsRestoredOnNextLaunch() throws {
        for start in StartAngle.allCases {
            try choose(start)
            launch()
            XCTAssertEqual(overlay.startAngle, start)
            XCTAssertEqual(sensor.startAngle, start)
            XCTAssertEqual(controller.slider?.maxValue, start.degrees + 10)
            XCTAssertEqual(checkedTitles().first?.hasPrefix("\(start.rawValue)°"), true)
            XCTAssertEqual(overlay.status, "Ready - close the lid below \(start.rawValue)°")
        }
    }

    func testInvalidSavedValuesFallBackToTheDefault() {
        let invalid: [Any] = [0, -95, 100, 95.5, 1000, Double.infinity, true, "95", "early", [95], Data()]
        for value in invalid {
            defaults.set(value, forKey: "startAngle")
            launch()
            XCTAssertEqual(overlay.startAngle, .late, "\(value)")
            XCTAssertEqual(sensor.startAngle, .late, "\(value)")
            XCTAssertEqual(checkedTitles(), ["80° (Default)"], "\(value)")
        }
    }

    // MARK: Changing it while in use

    func testLoweringItBelowTheLidHidesTheOverlayAtOnce() throws {
        try choose(.early)
        sensor.simulateAngle(90)
        try requireOverlay()
        XCTAssertTrue(overlay.isEscapeHotKeyRegistered)

        try choose(.late) // no new reading arrives
        XCTAssertFalse(overlay.isVisible)
        XCTAssertFalse(overlay.isEscapeHotKeyRegistered)
        XCTAssertEqual(overlay.status, "Ready - close the lid below 80°")

        sensor.simulateAngle(60)
        XCTAssertTrue(overlay.isVisible, "the next fold is armed")
    }

    func testOverlayStaysWhenTheLidIsStillBelowTheNewAngle() throws {
        sensor.simulateAngle(60)
        try requireOverlay()
        for start in StartAngle.allCases {
            try choose(start)
            XCTAssertTrue(overlay.isVisible)
            XCTAssertEqual(overlay.status, "Fold effect active")
        }
    }

    func testRaisingItAboveTheLidStartsTheEffectAtOnce() throws {
        sensor.simulateAngle(90)
        XCTAssertFalse(overlay.isVisible)
        try choose(.early)
        try requireOverlay()
    }

    func testLoweringItBelowTheLidClearsADismissal() throws {
        try choose(.early)
        sensor.simulateAngle(90)
        overlay.dismissEffect()
        try choose(.late)
        XCTAssertEqual(overlay.status, "Ready - close the lid below 80°")
        sensor.simulateAngle(60)
        try requireOverlay()
    }

    func testADismissalStillHoldsWhenTheLidIsBelowTheNewAngle() throws {
        sensor.simulateAngle(60)
        overlay.dismissEffect()
        try choose(.early)
        XCTAssertFalse(overlay.isVisible)
        XCTAssertEqual(overlay.status, "Dismissed - reopen past 110° to resume")
    }

    func testChangingItWhileDisabledNeverShowsTheOverlay() throws {
        controller.perform(Selector(("toggleEnabled:")), with: NSMenuItem())
        sensor.simulateAngle(90)
        try choose(.early)
        XCTAssertFalse(overlay.isVisible)

        controller.perform(Selector(("toggleEnabled:")), with: NSMenuItem())
        try requireOverlay()
    }

    func testChangingItWithoutASensorKeepsTheUnavailableMessage() throws {
        overlay.dismissEffect(reason: "Lid sensor unavailable")
        try choose(.early)
        XCTAssertEqual(overlay.status, "Lid sensor unavailable")
    }

    // MARK: Helpers

    /// Builds the app's objects from the saved settings, as a launch does.
    private func launch() {
        sensor?.close()
        overlay?.dismissEffect()
        sensor = LidSensor(reader: NoLid())
        overlay = BendOverlayWindow()
        controller = MenuBarController(sensor: sensor, overlayWindow: overlay, defaults: defaults, loginItem: FakeLoginItem())
        forwarder = Forwarder(controller: controller)
        sensor.delegate = forwarder
    }

    private var startAngleItems: [NSMenuItem] {
        controller.resumeItem?.menu?.item(withTitle: "Start Angle")?.submenu?.items ?? []
    }

    private func checkedTitles() -> [String] { startAngleItems.filter { $0.state == .on }.map(\.title) }

    /// Clicks the real menu item.
    private func choose(_ start: StartAngle) throws {
        let item = try XCTUnwrap(startAngleItems.first { $0.representedObject as? StartAngle == start })
        let index = try XCTUnwrap(item.menu?.index(of: item))
        item.menu?.performActionForItem(at: index)
    }

    private func requireOverlay() throws {
        try XCTSkipUnless(overlay.status != "Built-in display unavailable", "needs a built-in display")
        XCTAssertTrue(overlay.isVisible)
    }
}

/// Stands in for AppDelegate's forwarding of sensor readings to the menu.
@MainActor
private final class Forwarder: LidSensorDelegate {
    let controller: MenuBarController
    init(controller: MenuBarController) { self.controller = controller }
    func lidSensor(_ sensor: LidSensor, didUpdateAngle angle: Double) { controller.updateAngleDisplay(angle) }
}

private final class NoLid: AngleReader, @unchecked Sendable {
    func readAngle() -> Double? { nil }
    func close() {}
}
