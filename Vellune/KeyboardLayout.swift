import Carbon

enum KeyboardLayout {
  // Dvorak – QWERTY ⌘ and bépo – Azerty ⌘ switch layouts while Command is down.
  static var commandSwitchesToQWERTY: Bool {
    let source = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
    return withExtendedLifetime(source) {
      guard let name = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) else { return false }
      let localizedName = Unmanaged<CFString>.fromOpaque(name).takeUnretainedValue() as String
      return localizedName.hasSuffix("⌘")
    }
  }
}
