import AppKit.NSEvent
import Sauce

struct KeyShortcut {
  static func create(character: String) -> [KeyShortcut] {
    // Pins without a free key use an empty string and must never match a key event.
    guard let key = Key(character: character, virtualKeyCode: nil) else { return [] }

    return [
      KeyShortcut(key: key),
      KeyShortcut(key: key, modifierFlags: [.option]),
      KeyShortcut(key: key, modifierFlags: HistoryItemAction.pasteKey.union(.shift))
    ]
  }

  let key: Key
  var modifierFlags: NSEvent.ModifierFlags = [.command]

  var description: String {
    guard let character = Sauce.shared.currentASCIICapableCharacter(
      for: Int(Sauce.shared.keyCode(for: key)),
      modifiers: .cocoa([])
    ) else {
      return ""
    }

    return "\(modifierFlags.description)\(character.capitalized)"
  }
}
