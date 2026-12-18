import AppKit
import Carbon.HIToolbox
import Defaults
import Sauce

/// Deliver a user-initiated paste or Unicode keystrokes to the app that opened the panel.
@MainActor
final class UserTyping {
  static let shared = UserTyping()
  private var task: Task<Void, Never>?
  private var destination: NSRunningApplication?

  func noteDestination() {
    cancel()
    destination = NSWorkspace.shared.frontmostApplication
  }

  func cancel() {
    task?.cancel()
    task = nil
  }

  /// Construct a complete pair before posting either half. The caller owns
  /// the target and all checks for authorization and active input.
  static func events(for units: [UInt16], source: CGEventSource) -> [CGEvent]? {
    guard !units.isEmpty, units.count <= TypingPlan.maxUnitsPerEvent,
          let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
          let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else { return nil }
    let events = [down, up]
    units.withUnsafeBufferPointer { buffer in
      guard let address = buffer.baseAddress else { return }
      for event in events {
        event.flags = []
        event.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: address)
      }
    }
    return events
  }

  enum Readiness { case wait, ready, cancel }

  static func readiness(target: pid_t, frontmost: pid_t?, flags: NSEvent.ModifierFlags) -> Readiness {
    guard frontmost == target else { return .cancel }
    return flags.isDisjoint(with: [.command, .option, .control, .shift]) ? .ready : .wait
  }

  private static func readiness(for app: NSRunningApplication) -> Readiness {
    guard !app.isTerminated else { return .cancel }
    return readiness(target: app.processIdentifier,
                     frontmost: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                     flags: NSEvent.modifierFlags)
  }

  private func afterKeyRelease(_ deliver: @escaping (NSRunningApplication) async -> Void) {
    cancel()
    guard Accessibility.check() else { return }
    guard let destination, destination != .current else {
      let alert = NSAlert()
      alert.messageText = AppLanguage.text("Select a text field in another app, then reopen Vellune.")
      alert.runModal()
      return
    }
    task = Task {
      // Allow the nonactivating panel to surrender focus and the invocation
      // modifiers to come up. Never follow the user to a different app.
      for _ in 0..<50 {
        try? await Task.sleep(for: .milliseconds(20))
        guard !Task.isCancelled else { return }
        switch Self.readiness(for: destination) {
        case .wait: continue
        case .cancel: return
        case .ready:
          guard Accessibility.granted else { return }
          await deliver(destination)
          return
        }
      }
    }
  }

  static func pasteEvents() -> [CGEvent]? {
    let key = KeyChord.pasteKey
    let modifiers = KeyChord.pasteKeyModifiers
    let useQWERTY = KeyboardLayout.commandSwitchesToQWERTY && modifiers.contains(.command)
    let code = useQWERTY ? key.QWERTYKeyCode : Sauce.shared.keyCode(for: key)
    guard let source = CGEventSource(stateID: .privateState),
          let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true),
          let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false) else { return nil }
    // Include the left Command hardware flag for apps that distinguish sides.
    let flags = CGEventFlags(rawValue: UInt64(modifiers.rawValue) | 0x000008)
    down.flags = flags
    up.flags = flags
    return [down, up]
  }

  func paste() {
    let count = NSPasteboard.general.changeCount
    afterKeyRelease { destination in
      guard count == NSPasteboard.general.changeCount, let events = Self.pasteEvents() else { return }
      for event in events { event.postToPid(destination.processIdentifier) }
    }
  }

  func send(_ text: String) {
    guard Defaults[.typingEnabled], let chunks = TypingPlan.chunks(for: text) else {
      NSSound.beep()
      return
    }
    AppState.shared.popup.close(immediate: true)
    afterKeyRelease { destination in
      guard let source = CGEventSource(stateID: .privateState) else { return }
      for units in chunks {
        guard !Task.isCancelled, Defaults[.typingEnabled], !IsSecureEventInputEnabled(),
              Self.readiness(for: destination) == .ready,
              let pair = Self.events(for: units, source: source) else { return }
        for event in pair { event.postToPid(destination.processIdentifier) }
        try? await Task.sleep(for: .milliseconds(8))
      }
    }
  }
}

extension AppState {
  func typeSelection(_ items: [HistoryItemDecorator]) {
    guard let value = Clipboard.joinedText(items) else {
      NSSound.beep()
      return
    }
    UserTyping.shared.send(value)
  }
}
