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

  func send(_ text: String) {
    guard Defaults[.typingEnabled],
          let destination,
          destination.bundleIdentifier != Bundle.main.bundleIdentifier,
          let chunks = TypingPlan.chunks(for: text) else {
      NSSound.beep()
      return
    }
    guard CGPreflightPostEventAccess() else {
      _ = CGRequestPostEventAccess()
      return
    }

    cancel()
    AppState.shared.popup.close(immediate: true)
    task = Task {
      let source = CGEventSource(stateID: .privateState)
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
              let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else { return }
        for event in [down, up] {
          event.flags = []
          units.withUnsafeBufferPointer { buffer in
            if let address = buffer.baseAddress {
              event.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: address)
            }
          }
          event.postToPid(destination.processIdentifier)
        }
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
