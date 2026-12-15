import AppKit
import Carbon.HIToolbox
import Defaults

/// An explicit, user-initiated alternative for text-only destinations.
/// No pasteboard write, background keyboard monitor or automatic retry.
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

  func send(_ text: String) {
    guard Defaults[.typingEnabled],
          let destination,
          destination.bundleIdentifier != Bundle.main.bundleIdentifier,
          let chunks = TypingPlan.chunks(for: text) else {
      NSSound.beep()
      return
    }
    guard Accessibility.check() else { return }

    cancel()
    AppState.shared.popup.close(immediate: true)
    task = Task {
      guard let source = CGEventSource(stateID: .privateState) else { return }
      // Allow the invocation keys to come up before delivering text.
      for _ in 0..<30 {
        try? await Task.sleep(for: .milliseconds(20))
        guard !Task.isCancelled else { return }
        if NSEvent.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift]) { break }
      }
      for units in chunks {
        guard !Task.isCancelled, Defaults[.typingEnabled], !destination.isTerminated,
              NSWorkspace.shared.frontmostApplication == destination, !IsSecureEventInputEnabled(),
              NSEvent.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift]),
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
