import XCTest
@testable import BendyFree

/// What happens to the real sensor, the slider and the Resume item when a Test Fold ends.
@MainActor
final class TestFoldTests: XCTestCase {
    private var reader: FakeLid!
    private var sensor: LidSensor!
    private var overlay: BendOverlayWindow!
    private var controller: MenuBarController!
    private var forwarder: Forwarder!

    override func setUp() async throws {
        _ = NSApplication.shared
        reader = FakeLid()
        sensor = LidSensor(reader: reader)
        overlay = BendOverlayWindow()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "BendyFreeTests-\(UUID().uuidString)"))
        controller = MenuBarController(sensor: sensor, overlayWindow: overlay, defaults: defaults, loginItem: FakeLoginItem())
        forwarder = Forwarder(controller: controller)
        sensor.delegate = forwarder
    }

    override func tearDown() async throws {
        sensor.close()
        overlay.dismissEffect()
    }

    // MARK: Closing the menu

    func testClosingTheMenuEndsTheTestAndTheNextRealFoldWorks() async throws {
        try await startSensor(at: 125)

        dragSlider(to: 60)
        try requireOverlay()
        dragSlider(to: 40)
        XCTAssertTrue(overlay.isVisible, "the preview stays up while dragging")
        XCTAssertTrue(sensor.isSimulating)
        XCTAssertEqual(controller.resumeItem?.isEnabled, true)

        closeMenu()
        XCTAssertFalse(overlay.isVisible)
        assertTestHasEnded()

        await wait { self.sensor.isSensorAvailable }
        XCTAssertTrue(sensor.isSensorAvailable, "hardware readings are back")
        XCTAssertFalse(overlay.isVisible, "the lid is open, so no effect")

        reader.angle = 60
        await wait { self.overlay.isVisible }
        XCTAssertTrue(overlay.isVisible, "a real fold works without clicking Resume")
    }

    func testClosingTheMenuWithoutTestingLeavesARealFoldAlone() async throws {
        try await startSensor(at: 60)
        try requireOverlay()
        closeMenu()
        XCTAssertTrue(overlay.isVisible)
        XCTAssertTrue(sensor.isSensorAvailable, "the sensor was not restarted")
    }

    // MARK: Dismiss Effect

    func testDismissEndsTheTest() async throws {
        try await startSensor(at: 125)
        dragSlider(to: 40)
        click("dismissEffectNow")
        XCTAssertFalse(overlay.isVisible)
        assertTestHasEnded()

        await wait { self.overlay.status.hasPrefix("Ready") }
        reader.angle = 60
        await wait { self.overlay.isVisible }
        XCTAssertEqual(overlay.status, "Fold effect active")
    }

    // AppKit does not document whether an item's action runs before or after the
    // menu reports closing, so a dismissal has to hold either way.
    func testDismissStillHoldsForARealFoldInEitherOrder() async throws {
        for closesFirst in [true, false] {
            try await startSensor(at: 60)
            dragSlider(to: 40)
            if closesFirst { closeMenu() }
            click("dismissEffectNow")
            if !closesFirst { closeMenu() }
            assertTestHasEnded()

            await wait { self.sensor.isSensorAvailable }
            XCTAssertTrue(sensor.isSensorAvailable)
            XCTAssertFalse(overlay.isVisible, "closesFirst: \(closesFirst)")
            XCTAssertTrue(overlay.status.hasPrefix("Dismissed"), "closesFirst: \(closesFirst)")
        }
    }

    // MARK: Other ways a test ends

    func testWakingEndsTheTestInTheMenuToo() {
        dragSlider(to: 40)
        sensor.stopMonitoring() // what AppDelegate does on sleep, then on wake
        sensor.startMonitoring()
        assertTestHasEnded()
    }

    func testResumeItemStillEndsTheTest() {
        dragSlider(to: 40)
        click("resumeHardware")
        XCTAssertFalse(overlay.isVisible)
        assertTestHasEnded()
    }

    func testReenablingAfterATestDoesNotReplayTheSimulatedAngle() {
        dragSlider(to: 40)
        closeMenu()
        controller.perform(Selector(("toggleEnabled:")), with: NSMenuItem())
        controller.perform(Selector(("toggleEnabled:")), with: NSMenuItem())
        XCTAssertFalse(overlay.isVisible, "40 degrees was only ever simulated")
    }

    // MARK: Helpers

    private func startSensor(at angle: Double) async throws {
        reader.angle = angle
        sensor.startMonitoring(interval: 0.02)
        await wait { self.sensor.isSensorAvailable }
        XCTAssertTrue(sensor.isSensorAvailable)
    }

    private func requireOverlay() throws {
        try XCTSkipUnless(overlay.status != "Built-in display unavailable", "needs a built-in display")
        XCTAssertTrue(overlay.isVisible)
    }

    private func dragSlider(to angle: Double) {
        controller.slider?.doubleValue = angle
        controller.perform(Selector(("sliderMoved:")), with: controller.slider)
    }

    private func click(_ action: String) { controller.perform(Selector((action))) }

    /// Calls the delegate the way AppKit does when the menu goes away.
    private func closeMenu() {
        guard let menu = controller.resumeItem?.menu else { return XCTFail("no menu") }
        menu.delegate?.menuDidClose?(menu)
    }

    private func assertTestHasEnded(line: UInt = #line) {
        XCTAssertFalse(sensor.isSimulating, "still simulating", line: line)
        XCTAssertEqual(controller.slider?.doubleValue, 90, "slider", line: line)
        XCTAssertEqual(controller.resumeItem?.isEnabled, false, "resume item", line: line)
    }

    private func wait(until condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(2)
        while !condition(), Date() < deadline { try? await Task.sleep(nanoseconds: 10_000_000) }
    }
}

/// Stands in for AppDelegate's forwarding of sensor readings to the menu.
@MainActor
private final class Forwarder: LidSensorDelegate {
    let controller: MenuBarController
    init(controller: MenuBarController) { self.controller = controller }
    func lidSensor(_ sensor: LidSensor, didUpdateAngle angle: Double) { controller.updateAngleDisplay(angle) }
}

/// A hinge whose angle the test can change at any time.
private final class FakeLid: AngleReader, @unchecked Sendable {
    private let lock = NSLock()
    private var value = 125.0
    var angle: Double {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
    func readAngle() -> Double? { angle }
    func close() {}
}
