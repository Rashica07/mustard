import Carbon.HIToolbox

/// One shortcut that works while another app is in front. This is the system's own public way: it asks for no permission
/// and works inside the sandbox. A shortcut without Control or Command would be refused there.
@MainActor final class HotKey {
  private static var action: (() -> Void)?
  private var ref: EventHotKeyRef?

  /// nil when the system refuses, for example because another app already has the shortcut.
  init?(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
    Self.action = action
    var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let handled = InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in MainActor.assumeIsolated { HotKey.action?() }; return noErr }, 1, &pressed, nil, nil)
    let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), EventHotKeyID(signature: OSType(0x4D535444), id: 1), GetApplicationEventTarget(), 0, &ref)
    NSLog("Quick bar shortcut: handler %d, registration %d", handled, status)
    guard handled == noErr, status == noErr else { return nil }
  }
}
