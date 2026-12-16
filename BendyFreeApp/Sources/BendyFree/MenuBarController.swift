import AppKit
import ServiceManagement

@MainActor
public final class MenuBarController: NSObject, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private let sensor: LidSensor
    private let overlayWindow: BendOverlayWindow
    private let defaults: UserDefaults

    private enum Key {
        static let enabled = "effectEnabled"
        static let style = "style"
        static let startAngle = "startAngle"
    }

    private var isEnabled = true {
        didSet { defaults.set(isEnabled, forKey: Key.enabled) }
    }
    private var angleMenuItem: NSMenuItem?
    private var effectMenuItem: NSMenuItem?
    // internal (not private) so tests can verify the slider and menu item stay in sync.
    var slider: NSSlider?
    var resumeItem: NSMenuItem?

    public init(sensor: LidSensor, overlayWindow: BendOverlayWindow, defaults: UserDefaults = .standard) {
        self.sensor = sensor
        self.overlayWindow = overlayWindow
        self.defaults = defaults
        super.init()

        // Restore the user's last choices.
        if defaults.object(forKey: Key.enabled) != nil {
            isEnabled = defaults.bool(forKey: Key.enabled)
        }
        if let saved = defaults.string(forKey: Key.style), let style = BendStyle(rawValue: saved) {
            overlayWindow.currentStyle = style
        }
        // Anything that is not one of the presets is ignored.
        let savedStart = (defaults.object(forKey: Key.startAngle) as? Int).flatMap(StartAngle.init(rawValue:))
        overlayWindow.startAngle = savedStart ?? .standard
        sensor.startAngle = overlayWindow.startAngle

        setupStatusItem()
        overlayWindow.onStatusChange = { [weak self] _ in self?.updateEffectStatus() }
        sensor.onSimulatingChange = { [weak self] in self?.syncTestControls() }
        updateEffectStatus()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        setStatusIcon(available: true)

        buildMenu()
    }

    private var shownIconAvailable: Bool?

    /// A fixed-width template icon, so the menu bar doesn't shift as the angle changes.
    private func setStatusIcon(available: Bool) {
        guard let button = statusItem?.button, shownIconAvailable != available else { return }
        shownIconAvailable = available
        let name = available ? "laptopcomputer" : "laptopcomputer.slash"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "BendyFree")
            ?? NSImage(systemSymbolName: "laptopcomputer", accessibilityDescription: "BendyFree")
        image?.isTemplate = true
        button.image = image
        button.title = ""
        button.appearsDisabled = !isEnabled
    }

    public func updateAngleDisplay(_ angle: Double) {
        let rounded = Int(angle)
        setStatusIcon(available: true)
        let source = sensor.isSimulating ? "Simulated" : (sensor.isSensorAvailable ? "Hardware Sensor" : "Unavailable")
        angleMenuItem?.title = "Lid Angle: \(rounded)° (\(source))"
        
        if isEnabled {
            overlayWindow.updateAngle(angle, isSimulation: sensor.isSimulating)
        }
    }

    public func showSensorUnavailable() {
        setStatusIcon(available: false)
        angleMenuItem?.title = "Lid sensor unavailable - effect paused"
    }

    public func menuWillOpen(_ menu: NSMenu) { updateEffectStatus() }

    /// The slider is only reachable while the menu is open, so closing it ends the test.
    public func menuDidClose(_ menu: NSMenu) { endTestFold() }

    private func endTestFold() {
        guard sensor.isSimulating else { return }
        overlayWindow.updateAngle(120) // hide the preview and arm the next real fold
        sensor.startMonitoring()
    }

    /// The slider's right end: just above the start angle, so dragging left soon shows something.
    private var openSliderValue: Double { overlayWindow.startAngle.degrees + 10 }

    /// Keeps the slider and Resume item matching the sensor, however a test started or ended.
    private func syncTestControls() {
        resumeItem?.isEnabled = sensor.isSimulating
        if !sensor.isSimulating { slider?.doubleValue = openSliderValue }
    }

    private func updateEffectStatus() {
        let message: String
        if !isEnabled { message = "Effect disabled" }
        else { message = overlayWindow.status }
        effectMenuItem?.title = message
        statusItem?.button?.toolTip = message
    }

    private func buildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        // Otherwise AppKit re-enables every item with a valid action each time the menu
        // updates, and Resume Hardware Sensor never appears greyed out.
        menu.autoenablesItems = false

        let titleItem = NSMenuItem(title: "BendyFree - Desktop Fold", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        angleMenuItem = NSMenuItem(title: "Lid Angle: Detecting...", action: nil, keyEquivalent: "")
        angleMenuItem?.isEnabled = false
        menu.addItem(angleMenuItem!)
        let effectItem = NSMenuItem(title: overlayWindow.status, action: nil, keyEquivalent: "")
        effectItem.isEnabled = false
        effectMenuItem = effectItem
        menu.addItem(effectItem)

        menu.addItem(NSMenuItem.separator())

        // Emergency Reset / Dismiss button
        let resetItem = NSMenuItem(title: "Dismiss Effect (Esc)", action: #selector(dismissEffectNow), keyEquivalent: "\u{1b}")
        resetItem.target = self
        menu.addItem(resetItem)

        // Enable / Disable toggle
        let toggleItem = NSMenuItem(title: "Enable Fold Effect", action: #selector(toggleEnabled), keyEquivalent: "e")
        toggleItem.target = self
        toggleItem.state = isEnabled ? .on : .off
        menu.addItem(toggleItem)

        // Styles submenu
        let stylesItem = NSMenuItem(title: "Style", action: nil, keyEquivalent: "")
        let stylesSubmenu = NSMenu()
        for style in BendStyle.allCases {
            let item = NSMenuItem(title: style.rawValue, action: #selector(selectStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style
            item.state = (overlayWindow.currentStyle == style) ? .on : .off
            stylesSubmenu.addItem(item)
        }
        stylesItem.submenu = stylesSubmenu
        menu.addItem(stylesItem)

        // Start angle submenu
        let startAngleItem = NSMenuItem(title: "Start Angle", action: nil, keyEquivalent: "")
        let startAngleSubmenu = NSMenu()
        for start in StartAngle.allCases {
            let title = "\(start.rawValue)°" + (start == .standard ? " (Default)" : "")
            let item = NSMenuItem(title: title, action: #selector(selectStartAngle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = start
            item.state = (overlayWindow.startAngle == start) ? .on : .off
            startAngleSubmenu.addItem(item)
        }
        startAngleItem.submenu = startAngleSubmenu
        menu.addItem(startAngleItem)

        menu.addItem(NSMenuItem.separator())

        // Test Slider: the right end is open (no effect), 30° is fully folded
        let sliderContainer = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 54))
        let sliderLabel = NSTextField(labelWithString: "Test Fold (Slide left to test):")
        sliderLabel.frame = NSRect(x: 14, y: 28, width: 190, height: 18)
        sliderLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)

        let newSlider = NSSlider(value: openSliderValue, minValue: 25, maxValue: openSliderValue, target: self, action: #selector(sliderMoved(_:)))
        newSlider.frame = NSRect(x: 12, y: 4, width: 196, height: 22)
        newSlider.isContinuous = true
        self.slider = newSlider

        sliderContainer.addSubview(sliderLabel)
        sliderContainer.addSubview(newSlider)

        let testItem = NSMenuItem()
        testItem.view = sliderContainer
        testItem.isEnabled = false // only the slider inside is interactive, not the row
        menu.addItem(testItem)

        let newResumeItem = NSMenuItem(title: "Resume Hardware Sensor", action: #selector(resumeHardware), keyEquivalent: "")
        newResumeItem.target = self
        newResumeItem.isEnabled = sensor.isSimulating // nothing to resume until Test Fold is used
        self.resumeItem = newResumeItem
        menu.addItem(newResumeItem)

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(NSMenuItem.separator())

        let websiteItem = NSMenuItem(title: "Visit trybendyfree.in", action: #selector(openWebsite), keyEquivalent: "")
        websiteItem.target = self
        menu.addItem(websiteItem)

        let quitItem = NSMenuItem(title: "Quit BendyFree", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    @objc private func dismissEffectNow() {
        endTestFold() // first, since it would clear the dismissal
        overlayWindow.dismissEffect()
    }

    @objc private func toggleEnabled(_ sender: NSMenuItem) {
        isEnabled.toggle()
        sender.state = isEnabled ? .on : .off
        statusItem?.button?.appearsDisabled = !isEnabled
        if !isEnabled {
            overlayWindow.dismissEffect()
        } else {
            // An explicit enable action should not inherit an old dismissal latch.
            overlayWindow.updateAngle(120)
            overlayWindow.updateAngle(sensor.currentAngle, isSimulation: sensor.isSimulating)
        }
        updateEffectStatus()
    }

    @objc private func selectStyle(_ sender: NSMenuItem) {
        guard let style = sender.representedObject as? BendStyle else { return }
        overlayWindow.currentStyle = style
        defaults.set(style.rawValue, forKey: Key.style)
        sender.menu?.items.forEach { $0.state = .off }
        sender.state = .on
    }

    @objc private func selectStartAngle(_ sender: NSMenuItem) {
        guard let start = sender.representedObject as? StartAngle else { return }
        overlayWindow.startAngle = start
        sensor.startAngle = start
        defaults.set(start.rawValue, forKey: Key.startAngle)
        sender.menu?.items.forEach { $0.state = .off }
        sender.state = .on
        slider?.maxValue = openSliderValue
        syncTestControls()
        // Apply it to the current angle now, unless there is no reading to trust.
        if sensor.isSimulating || sensor.isSensorAvailable { updateAngleDisplay(sensor.currentAngle) }
    }

    @objc private func sliderMoved(_ sender: NSSlider) {
        if !sensor.isSimulating { overlayWindow.updateAngle(120) }
        let simulatedAngle = sender.doubleValue
        sensor.simulateAngle(simulatedAngle)
    }

    @objc private func resumeHardware() { endTestFold() }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("[BendyFree] Launch at login failed: %@", error.localizedDescription)
        }
        sender.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func openWebsite() {
        if let url = URL(string: "https://trybendyfree.in") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        overlayWindow.dismissEffect()
        NSApplication.shared.terminate(nil)
    }
}
