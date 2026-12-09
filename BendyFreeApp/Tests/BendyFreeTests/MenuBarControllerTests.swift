import XCTest
@testable import BendyFree

@MainActor
final class MenuBarControllerTests: XCTestCase {
    private func makeController() -> (MenuBarController, LidSensor) {
        let sensor = LidSensor()
        let overlay = BendOverlayWindow()
        let controller = MenuBarController(sensor: sensor, overlayWindow: overlay)
        return (controller, sensor)
    }

    func testResumeItemStartsDisabledWithNothingToResume() {
        let (controller, _) = makeController()
        XCTAssertFalse(controller.resumeItem?.isEnabled ?? true)
    }

    func testMovingTheSliderEnablesResume() {
        let (controller, sensor) = makeController()
        controller.slider?.doubleValue = 40
        controller.perform(Selector(("sliderMoved:")), with: controller.slider)
        XCTAssertTrue(sensor.isSimulating)
        XCTAssertTrue(controller.resumeItem?.isEnabled ?? false)
    }

    // The exact bug reported: after testing at some angle, "Resume Hardware
    // Sensor" must put the slider back to 120 and disable itself again -
    // otherwise the slider is left showing a stale, misleading position.
    func testResumeHardwarePutsSliderBackAndDisablesItself() {
        let (controller, sensor) = makeController()
        controller.slider?.doubleValue = 40
        controller.perform(Selector(("sliderMoved:")), with: controller.slider)

        controller.perform(Selector(("resumeHardware")))

        XCTAssertFalse(sensor.isSimulating)
        XCTAssertEqual(controller.slider?.doubleValue, 120)
        XCTAssertFalse(controller.resumeItem?.isEnabled ?? true)
    }
}

extension MenuBarControllerTests {
    private func freshDefaults() -> UserDefaults {
        let name = "BendyFreeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testChosenStyleIsRestoredOnNextLaunch() {
        let defaults = freshDefaults()
        let first = MenuBarController(sensor: LidSensor(), overlayWindow: BendOverlayWindow(), defaults: defaults)
        let shadeItem = NSMenuItem(title: "Shade", action: nil, keyEquivalent: "")
        shadeItem.representedObject = BendStyle.shade
        first.perform(Selector(("selectStyle:")), with: shadeItem)

        let overlay = BendOverlayWindow()
        _ = MenuBarController(sensor: LidSensor(), overlayWindow: overlay, defaults: defaults)
        XCTAssertEqual(overlay.currentStyle, .shade)
    }

    func testDisabledEffectStaysDisabledOnNextLaunch() {
        let defaults = freshDefaults()
        let first = MenuBarController(sensor: LidSensor(), overlayWindow: BendOverlayWindow(), defaults: defaults)
        first.perform(Selector(("toggleEnabled:")), with: NSMenuItem())

        let overlay = BendOverlayWindow()
        let second = MenuBarController(sensor: LidSensor(), overlayWindow: overlay, defaults: defaults)
        second.updateAngleDisplay(60)
        XCTAssertFalse(overlay.isVisible, "a disabled effect must not show after relaunch")
    }

    func testNothingSavedMeansEnabledSilk() {
        let overlay = BendOverlayWindow()
        _ = MenuBarController(sensor: LidSensor(), overlayWindow: overlay, defaults: freshDefaults())
        XCTAssertEqual(overlay.currentStyle, .silk)
    }
}
