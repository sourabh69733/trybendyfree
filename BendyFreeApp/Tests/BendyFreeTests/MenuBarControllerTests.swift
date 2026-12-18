import XCTest
@testable import BendyFree

@MainActor
final class MenuBarControllerTests: XCTestCase {
    private func makeController() -> (MenuBarController, LidSensor) {
        let sensor = LidSensor()
        let overlay = BendOverlayWindow()
        let controller = MenuBarController(sensor: sensor, overlayWindow: overlay, defaults: freshDefaults(), loginItem: FakeLoginItem())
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
    // Sensor" must put the slider back to its open end and disable itself again -
    // otherwise the slider is left showing a stale, misleading position.
    func testResumeHardwarePutsSliderBackAndDisablesItself() {
        let (controller, sensor) = makeController()
        controller.slider?.doubleValue = 40
        controller.perform(Selector(("sliderMoved:")), with: controller.slider)

        controller.perform(Selector(("resumeHardware")))

        XCTAssertFalse(sensor.isSimulating)
        XCTAssertEqual(controller.slider?.doubleValue, 90)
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
        let first = MenuBarController(sensor: LidSensor(), overlayWindow: BendOverlayWindow(), defaults: defaults, loginItem: FakeLoginItem())
        let shadeItem = NSMenuItem(title: "Shade", action: nil, keyEquivalent: "")
        shadeItem.representedObject = BendStyle.shade
        first.perform(Selector(("selectStyle:")), with: shadeItem)

        let overlay = BendOverlayWindow()
        _ = MenuBarController(sensor: LidSensor(), overlayWindow: overlay, defaults: defaults, loginItem: FakeLoginItem())
        XCTAssertEqual(overlay.currentStyle, .shade)
    }

    func testDisabledEffectStaysDisabledOnNextLaunch() {
        let defaults = freshDefaults()
        let first = MenuBarController(sensor: LidSensor(), overlayWindow: BendOverlayWindow(), defaults: defaults, loginItem: FakeLoginItem())
        first.perform(Selector(("toggleEnabled:")), with: NSMenuItem())

        let overlay = BendOverlayWindow()
        let second = MenuBarController(sensor: LidSensor(), overlayWindow: overlay, defaults: defaults, loginItem: FakeLoginItem())
        second.updateAngleDisplay(60)
        XCTAssertFalse(overlay.isVisible, "a disabled effect must not show after relaunch")
    }

    func testNothingSavedMeansEnabledSilk() {
        let overlay = BendOverlayWindow()
        _ = MenuBarController(sensor: LidSensor(), overlayWindow: overlay, defaults: freshDefaults(), loginItem: FakeLoginItem())
        XCTAssertEqual(overlay.currentStyle, .silk)
    }
}

// AppKit calls update() on a menu before showing it, so these check what the user
// actually sees rather than only what the controller last assigned.
extension MenuBarControllerTests {
    /// Auto-enabling only runs when an application object exists.
    private func updatedMenu(of controller: MenuBarController) throws -> NSMenu {
        _ = NSApplication.shared
        let menu = try XCTUnwrap(controller.resumeItem?.menu)
        menu.update()
        return menu
    }

    func testResumeItemStateSurvivesTheMenuUpdating() throws {
        let (controller, _) = makeController()
        _ = try updatedMenu(of: controller)
        XCTAssertEqual(controller.resumeItem?.isEnabled, false, "nothing to resume yet")

        controller.slider?.doubleValue = 40
        controller.perform(Selector(("sliderMoved:")), with: controller.slider)
        _ = try updatedMenu(of: controller)
        XCTAssertEqual(controller.resumeItem?.isEnabled, true)

        controller.perform(Selector(("resumeHardware")))
        _ = try updatedMenu(of: controller)
        XCTAssertEqual(controller.resumeItem?.isEnabled, false, "already back on the sensor")
    }

    func testEveryOtherItemHasTheRightStateAfterTheMenuUpdates() throws {
        let (controller, _) = makeController()
        let menu = try updatedMenu(of: controller)
        let items = menu.items.filter { !$0.isSeparatorItem && $0 !== controller.resumeItem }

        let informational = items.prefix(3)
        XCTAssertTrue(informational.allSatisfy { !$0.isEnabled }, "title, angle and status are labels")

        let sliderRow = items.first { $0.view != nil }
        XCTAssertEqual(sliderRow?.isEnabled, false, "the row itself is not clickable")
        XCTAssertEqual(controller.slider?.isEnabled, true, "the slider inside it is")

        let usable = items.dropFirst(3).filter { $0.view == nil }
        XCTAssertEqual(usable.map(\.title), [
            "Dismiss Effect (Esc)", "Enable Fold Effect", "Style", "Start Angle",
            "Launch at Login", "Visit trybendyfree.in", "Quit BendyFree"
        ])
        XCTAssertTrue(usable.allSatisfy(\.isEnabled))

        let styles = try XCTUnwrap(menu.item(withTitle: "Style")?.submenu)
        styles.update()
        XCTAssertEqual(styles.items.map(\.title), BendStyle.allCases.map(\.rawValue))
        XCTAssertTrue(styles.items.allSatisfy(\.isEnabled))

        let startAngles = try XCTUnwrap(menu.item(withTitle: "Start Angle")?.submenu)
        startAngles.update()
        XCTAssertEqual(startAngles.items.map(\.title), ["110°", "95°", "80° (Default)"])
        XCTAssertTrue(startAngles.items.allSatisfy(\.isEnabled))
    }
}
