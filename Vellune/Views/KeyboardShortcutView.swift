import SwiftUI

struct KeyboardShortcutView: View {
  var shortcut: KeyShortcut?

  var body: some View {
    let description = shortcut?.description ?? ""
    let character = description.last?.description ?? ""
    HStack(spacing: 1) {
      ForEach(Array(description.dropLast().unicodeScalars), id: \.self) { scalar in
        Text(String(scalar))
      }
      Text(character).frame(width: 12, alignment: .center)
    }
    .lineLimit(1)
    .opacity(character.isEmpty ? 0 : 0.7)
  }
}

#Preview {
  List {
    KeyboardShortcutView(shortcut: KeyShortcut(key: .a, modifierFlags: [.command]))
    KeyboardShortcutView(shortcut: KeyShortcut(key: .w))
    KeyboardShortcutView(shortcut: KeyShortcut(key: .one, modifierFlags: [.command]))
    KeyboardShortcutView(shortcut: KeyShortcut(key: .two, modifierFlags: [.command]))
    KeyboardShortcutView()

    KeyboardShortcutView(shortcut: KeyShortcut(key: .delete, modifierFlags: [.command, .option, .control, .shift]))
    KeyboardShortcutView(shortcut: KeyShortcut(key: .c, modifierFlags: [.command, .option]))
  }
}
