import AppKit.NSEvent
import Defaults

enum HistoryItemAction: CaseIterable {
  case copy
  case paste
  case pasteWithoutFormatting

  static var pasteKey: NSEvent.ModifierFlags {
    Defaults[.pasteByDefault] ? .command : .option
  }

  // Shift reverses formatting only for paste. An explicit copy always keeps formatting.
  var modifierFlags: NSEvent.ModifierFlags {
    let pasteKey = Self.pasteKey
    if self == .copy { return pasteKey == .command ? .option : .command }

    let plain = self == .pasteWithoutFormatting
    return plain == Defaults[.removeFormattingByDefault] ? pasteKey : pasteKey.union(.shift)
  }

  static func shortcut(for flags: NSEvent.ModifierFlags) -> Self? {
    guard !flags.isEmpty else { return nil }
    return allCases.first { $0.modifierFlags == flags }
  }

  static func resolve(_ flags: NSEvent.ModifierFlags) -> (paste: Bool, plain: Bool)? {
    // Return without modifiers can copy as plain text even when automatic paste is off.
    if flags.isEmpty { return (Defaults[.pasteByDefault], Defaults[.removeFormattingByDefault]) }
    guard let action = shortcut(for: flags) else { return nil }
    return (action != .copy, action == .pasteWithoutFormatting)
  }
}
