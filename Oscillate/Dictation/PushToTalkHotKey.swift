import AppKit
import Carbon.HIToolbox
import OSLog

/// A global press-and-hold key, registered through Carbon.
///
/// Carbon's `RegisterEventHotKey` is used deliberately in preference to an `NSEvent` global
/// monitor or a `CGEventTap`: those see *every* keystroke you type and need Accessibility or
/// Input Monitoring to work. A Carbon hot key needs no permission at all and the system only
/// ever tells us about the one combination we registered — the app never observes anything
/// else the user types.
@MainActor
final class PushToTalkHotKey {
    static let shared = PushToTalkHotKey()

    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var isRegistered = false

    private init() {}

    /// Default is Right Option. `keyCode` is a virtual key code; `modifiers` are Carbon flags.
    func register(keyCode: UInt32 = UInt32(kVK_F5), modifiers: UInt32 = 0) {
        unregister()

        var eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]

        let callback: EventHandlerUPP = { _, event, _ in
            guard let event else { return noErr }
            let kind = GetEventKind(event)
            DispatchQueue.main.async {
                if kind == UInt32(kEventHotKeyPressed) {
                    PushToTalkHotKey.shared.onPress?()
                } else if kind == UInt32(kEventHotKeyReleased) {
                    PushToTalkHotKey.shared.onRelease?()
                }
            }
            return noErr
        }

        InstallEventHandler(GetApplicationEventTarget(), callback, 2, &eventTypes, nil, &handlerRef)

        let id = EventHotKeyID(signature: OSType(0x4F53_4349), id: 1) // 'OSCI'
        let status = RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef)
        isRegistered = status == noErr
        if !isRegistered {
            Logger.features.warning("could not register the dictation hot key (status \(status))")
        }
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
        isRegistered = false
    }
}
