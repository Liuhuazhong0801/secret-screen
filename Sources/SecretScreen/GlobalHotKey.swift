import AppKit
import Carbon.HIToolbox
import SecretScreenCore

struct HotKeyRegistrationError: Error, CustomStringConvertible {
    let operation: String
    let status: OSStatus

    var description: String {
        "\(operation) failed with OSStatus \(status)"
    }
}

@MainActor
final class GlobalHotKey {
    private static let signature: OSType = 0x53534352 // 'SSCR'

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    let actionKind: ShortcutAction
    let shortcut: KeyboardShortcut
    private let action: @MainActor () -> Void

    private var identifier: UInt32 {
        switch actionKind {
        case .overlayToggle: 1
        case .spotlightToggle: 2
        }
    }

    private static let eventHandler: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else {
            return OSStatus(eventNotHandledErr)
        }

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
        guard status == noErr else { return status }
        let registrar = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
        return MainActor.assumeIsolated {
            guard
                hotKeyID.signature == GlobalHotKey.signature,
                hotKeyID.id == registrar.identifier
            else {
                return OSStatus(eventNotHandledErr)
            }
            registrar.action()
            return noErr
        }
    }

    init(
        actionKind: ShortcutAction,
        shortcut: KeyboardShortcut,
        action: @escaping @MainActor () -> Void
    ) {
        self.actionKind = actionKind
        self.shortcut = shortcut
        self.action = action
    }

    func register() throws {
        guard hotKeyRef == nil, eventHandlerRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.eventHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        guard installStatus == noErr else {
            throw HotKeyRegistrationError(operation: "InstallEventHandler", status: installStatus)
        }

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: identifier)
        let registerStatus = RegisterEventHotKey(
            shortcut.keyCode,
            carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard registerStatus == noErr else {
            unregister()
            throw HotKeyRegistrationError(operation: "RegisterEventHotKey", status: registerStatus)
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private var carbonModifiers: UInt32 {
        var value: UInt32 = 0
        if shortcut.modifiers.contains(.command) { value |= UInt32(cmdKey) }
        if shortcut.modifiers.contains(.option) { value |= UInt32(optionKey) }
        if shortcut.modifiers.contains(.control) { value |= UInt32(controlKey) }
        if shortcut.modifiers.contains(.shift) { value |= UInt32(shiftKey) }
        return value
    }
}
