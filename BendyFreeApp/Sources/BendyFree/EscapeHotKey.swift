import Carbon.HIToolbox

/// A system-wide Escape hotkey, registered only while the effect is showing.
///
/// `NSEvent.addGlobalMonitorForEvents` only sees other apps' key presses once the user
/// grants Accessibility permission, and a menu-bar app is almost never the active app,
/// so a local monitor rarely fires either. A Carbon hotkey needs no permission.
/// While registered it takes Escape away from other apps, so it must stay registered
/// only while the overlay is up.
@MainActor
final class EscapeHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let onPress: () -> Void

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
    }

    var isRegistered: Bool { hotKeyRef != nil }

    func register() {
        guard hotKeyRef == nil else { return }

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let hotKey = Unmanaged<EscapeHotKey>.fromOpaque(userData).takeUnretainedValue()
            // Carbon delivers application events on the main thread.
            MainActor.assumeIsolated { hotKey.onPress() }
            return noErr
        }, 1, &eventType, context, &handlerRef)
        guard installStatus == noErr else {
            NSLog("[BendyFree] Escape handler install failed: %d", installStatus)
            return
        }

        let hotKeyID = EventHotKeyID(signature: OSType(0x4246_4553), id: 1) // "BFES"
        let registerStatus = RegisterEventHotKey(UInt32(kVK_Escape), 0, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        if registerStatus != noErr {
            NSLog("[BendyFree] Escape hotkey registration failed: %d", registerStatus)
            hotKeyRef = nil
            unregister()
        }
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }
}
