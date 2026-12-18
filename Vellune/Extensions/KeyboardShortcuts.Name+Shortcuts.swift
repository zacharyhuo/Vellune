import AppKit
import KeyboardShortcuts
import Observation
import Sauce

extension KeyboardShortcuts.Name {
  static let popup = Self("popup", initial: Shortcut(.c, modifiers: [.command, .shift]))
  static let search = Self("search", initial: Shortcut(.f, modifiers: [.command]))
  static let clearSearch = Self("clearSearch", initial: Shortcut(.u, modifiers: [.control]))
  static let previousTab = Self("previousTab", initial: Shortcut(.leftBracket, modifiers: [.command]))
  static let nextTab = Self("nextTab", initial: Shortcut(.rightBracket, modifiers: [.command]))
  static let pin = Self("pin", initial: Shortcut(.p, modifiers: [.option]))
  static let delete = Self("delete", initial: Shortcut(.delete, modifiers: [.option]))
  static let togglePreview = Self("togglePreview", initial: Shortcut(.space, modifiers: [.control]))
  static let typeText = Self("typeText", initial: Shortcut(.return, modifiers: [.control]))
  static let pauseRecording = Self("pauseRecording", initial: Shortcut(.p, modifiers: [.command, .option]))
  static let clearHistory = Self("clearHistory", initial: Shortcut(.delete, modifiers: [.command, .option]))
  static let clearHistoryAll = Self("clearHistoryAll", initial: Shortcut(.delete, modifiers: [.command, .option, .shift]))
  static let settings = Self("settings", initial: Shortcut(.comma, modifiers: [.command]))
  static let quit = Self("quit", initial: Shortcut(.q, modifiers: [.command]))
}

enum PanelCommand: CaseIterable, Identifiable {
  case popup, search, clearSearch, previousTab, nextTab
  case pin, delete, togglePreview, typeText
  case pauseRecording, clearHistory, clearHistoryAll, settings, quit

  var id: String { name.rawValue }

  var name: KeyboardShortcuts.Name {
    switch self {
    case .popup: .popup
    case .search: .search
    case .clearSearch: .clearSearch
    case .previousTab: .previousTab
    case .nextTab: .nextTab
    case .pin: .pin
    case .delete: .delete
    case .togglePreview: .togglePreview
    case .typeText: .typeText
    case .pauseRecording: .pauseRecording
    case .clearHistory: .clearHistory
    case .clearHistoryAll: .clearHistoryAll
    case .settings: .settings
    case .quit: .quit
    }
  }

  var title: String {
    switch self {
    case .popup: AppLanguage.text("Show or hide Vellune")
    case .search: AppLanguage.text("Search history")
    case .clearSearch: AppLanguage.text("search_clear_accessibility_label")
    case .previousTab: AppLanguage.text("Previous tab")
    case .nextTab: AppLanguage.text("Next tab")
    case .pin: AppLanguage.text("Pin or unpin")
    case .delete: AppLanguage.text("Delete selection")
    case .togglePreview: AppLanguage.text("Toggle preview")
    case .typeText: AppLanguage.text("Type text")
    case .pauseRecording: AppLanguage.text("Pause or resume recording")
    case .clearHistory: AppLanguage.text("Clear unpinned history")
    case .clearHistoryAll: AppLanguage.text("Clear history including pins")
    case .settings: AppLanguage.text("preferences")
    case .quit: AppLanguage.text("quit")
    }
  }
}

/// Only the popup has a global handler. Read preferences when a binding
/// changes, not for every key press or every clipboard item.
@Observable
final class PanelShortcuts {
  static let shared = PanelShortcuts()
  private(set) var bindings: [PanelCommand: KeyboardShortcuts.Shortcut] = [:]
  private var commands: [KeyboardShortcuts.Shortcut: PanelCommand] = [:]

  init() {
    reload()
  }

  func reload() {
    var assignments: [PanelCommand: KeyboardShortcuts.Shortcut] = [:]
    var lookup: [KeyboardShortcuts.Shortcut: PanelCommand] = [:]
    for command in PanelCommand.allCases {
      guard let shortcut = command.name.shortcut, lookup[shortcut] == nil else { continue }
      assignments[command] = shortcut
      lookup[shortcut] = command
    }
    bindings = assignments
    commands = lookup
  }

  func command(for event: NSEvent) -> PanelCommand? {
    guard event.type == .keyDown, let shortcut = KeyboardShortcuts.Shortcut(event: event) else { return nil }
    return commands[shortcut]
  }

  func validate(_ shortcut: KeyboardShortcuts.Shortcut, for command: PanelCommand) -> KeyboardShortcuts.ValidationResult {
    if let other = commands[shortcut], other != command {
      return .disallow(reason: String(format: AppLanguage.text("Already assigned to %@."), other.title))
    }

    if HistoryItemAction.shortcut(for: shortcut.modifiers) != nil {
      let numbered: Set<KeyboardShortcuts.Key> = [.one, .two, .three, .four, .five, .six, .seven, .eight, .nine]
      if let key = shortcut.key, numbered.contains(key) {
        return .disallow(reason: AppLanguage.text("This shortcut selects a numbered item."))
      }
      if let key = Sauce.shared.key(for: shortcut.carbonKeyCode), History.shared.usesPin(key) {
        return .disallow(reason: AppLanguage.text("This shortcut selects a pinned item."))
      }
    }
    if shortcut.key == .escape || (shortcut.key == .return && !shortcut.modifiers.contains(.control)) {
      return .disallow(reason: AppLanguage.text("This key is reserved for selection or dismissal."))
    }
    return .allow
  }
}
