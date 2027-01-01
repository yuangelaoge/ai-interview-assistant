import Carbon
import Foundation

enum GlobalHotkeyAction: UInt32, CaseIterable {
    case toggleVisibility = 1   // ⌥⇧H
    case triggerAnswer = 2      // ⌥⇧A
    case toggleListening = 3    // ⌥⇧L
    case screenshotSolve = 4    // ⌥⇧S
}

final class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    var onAction: ((GlobalHotkeyAction) -> Void)?

    private init() {}

    func registerDefaults() {
        unregisterAll()

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let userData, let event else { return noErr }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                if status == noErr, let action = GlobalHotkeyAction(rawValue: hotKeyID.id) {
                    let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                    DispatchQueue.main.async {
                        manager.onAction?(action)
                    }
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )

        let modifiers = UInt32(optionKey | shiftKey)
        register(keyCode: UInt32(kVK_ANSI_H), modifiers: modifiers, action: .toggleVisibility)
        register(keyCode: UInt32(kVK_ANSI_A), modifiers: modifiers, action: .triggerAnswer)
        register(keyCode: UInt32(kVK_ANSI_L), modifiers: modifiers, action: .toggleListening)
        register(keyCode: UInt32(kVK_ANSI_S), modifiers: modifiers, action: .screenshotSolve)
    }

    private func register(keyCode: UInt32, modifiers: UInt32, action: GlobalHotkeyAction) {
        var hotKeyRef: EventHotKeyRef?
        let signature: OSType = 0x49435032 // "ICP2"
        let hotKeyID = EventHotKeyID(signature: signature, id: action.rawValue)
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let ref = hotKeyRef {
            hotKeyRefs.append(ref)
        }
    }

    func unregisterAll() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }
}
