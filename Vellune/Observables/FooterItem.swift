import SwiftUI
import Sauce

@Observable
class FooterItem: Equatable, Identifiable, HasVisibility {
  struct Confirmation {
    var message: LocalizedStringKey
    var comment: LocalizedStringKey
    var confirm: LocalizedStringKey
    var cancel: LocalizedStringKey
  }

  static func == (lhs: FooterItem, rhs: FooterItem) -> Bool {
    return lhs.id == rhs.id
  }

  let id = UUID()

  var title: String
  let command: PanelCommand?
  var shortcuts: [KeyShortcut] {
    guard let command, let shortcut = PanelShortcuts.shared.bindings[command] else { return [] }
    let key = Sauce.shared.key(for: shortcut.carbonKeyCode)
    return [KeyShortcut(key: key, modifierFlags: shortcut.modifiers)]
  }
  var help: LocalizedStringKey?
  var isSelected: Bool = false
  var confirmation: Confirmation?
  var showConfirmation: Bool = false
  var suppressConfirmation: Binding<Bool>?
  var isVisible: Bool = true
  var action: () -> Void

  func perform() {
    if confirmation != nil, suppressConfirmation?.wrappedValue == false {
      showConfirmation = true
    } else {
      action()
    }
  }

  init(
    title: String,
    command: PanelCommand? = nil,
    help: LocalizedStringKey? = nil,
    confirmation: Confirmation? = nil,
    suppressConfirmation: Binding<Bool>? = nil,
    action: @escaping () -> Void
  ) {
    self.title = title
    self.command = command
    self.help = help
    self.confirmation = confirmation
    self.suppressConfirmation = suppressConfirmation
    self.action = action
  }
}
