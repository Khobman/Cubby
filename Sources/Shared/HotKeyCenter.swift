import AppKit
import Carbon.HIToolbox

/// Global keyboard shortcuts via Carbon hot keys.
/// These work from any app and don't need Accessibility permission.
final class HotKeyCenter {
    enum Action: Hashable {
        case toggleOverlay
        case dashboard
        case drawer(Int)
    }

    static let shared = HotKeyCenter()
    var onTrigger: ((Action) -> Void)?

    private var refs: [EventHotKeyRef] = []
    private var actions: [UInt32: Action] = [:]
    private var handler: EventHandlerRef?

    private init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hotKey = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
            let id = hotKey.id
            DispatchQueue.main.async { HotKeyCenter.shared.fire(id) }
            return noErr
        }, 1, &spec, nil, &handler)
    }

    func register(_ bindings: [(KeyCombo, Action)]) {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        actions.removeAll()
        for (offset, binding) in bindings.enumerated() {
            let id = UInt32(offset + 1)
            var ref: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: OSType(0x4342_4259), id: id) // "CBBY"
            let status = RegisterEventHotKey(binding.0.keyCode, binding.0.modifiers, hotKeyID,
                                             GetApplicationEventTarget(), 0, &ref)
            if status == noErr, let ref {
                refs.append(ref)
                actions[id] = binding.1
            }
        }
    }

    private func fire(_ id: UInt32) {
        if let action = actions[id] { onTrigger?(action) }
    }

    // MARK: Helpers

    static let numberKeyCodes: [UInt32] = [18, 19, 20, 21, 23, 22, 26, 28, 25] // 1 … 9
    static let controlOption = UInt32(controlKey | optionKey)

    static func combo(from event: NSEvent) -> KeyCombo? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        var symbols = ""
        if flags.contains(.control) { carbon |= UInt32(controlKey); symbols += "⌃" }
        if flags.contains(.option) { carbon |= UInt32(optionKey); symbols += "⌥" }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey); symbols += "⇧" }
        if flags.contains(.command) { carbon |= UInt32(cmdKey); symbols += "⌘" }
        guard carbon != 0 else { return nil } // require at least one modifier
        return KeyCombo(keyCode: UInt32(event.keyCode), modifiers: carbon, display: symbols + keyName(event))
    }

    private static func keyName(_ event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_Escape: return "⎋"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: return (event.charactersIgnoringModifiers ?? "?").uppercased()
        }
    }
}
