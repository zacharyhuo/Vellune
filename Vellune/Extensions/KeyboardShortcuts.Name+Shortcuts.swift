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
    case .popup: String(localized: "Show or hide Vellune")
    case .search: String(localized: "Search history")
    case .clearSearch: String(localized: "search_clear_accessibility_label")
    case .previousTab: String(localized: "Previous tab")
    case .nextTab: String(localized: "Next tab")
    case .pin: String(localized: "Pin or unpin")
    case .delete: String(localized: "Delete selection")
    case .togglePreview: String(localized: "Toggle preview")
    case .typeText: String(localized: "Type text")
    case .pauseRecording: String(localized: "Pause or resume recording")
    case .clearHistory: String(localized: "Clear unpinned history")
    case .clearHistoryAll: String(localized: "Clear history including pins")
    case .settings: String(localized: "preferences")
    case .quit: String(localized: "quit")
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
      return .disallow(reason: String(localized: "Already assigned to \(other.title)."))
    }

    let numbered: Set<KeyboardShortcuts.Key> = [.one, .two, .three, .four, .five, .six, .seven, .eight, .nine]
    if HistoryItemAction(shortcut.modifiers) != .unknown,
       let key = shortcut.key, numbered.contains(key) {
      return .disallow(reason: String(localized: "This shortcut selects a numbered item."))
    }
    if HistoryItemAction(shortcut.modifiers) != .unknown,
       let key = Sauce.shared.key(for: shortcut.carbonKeyCode), History.shared.usesPin(key) {
      return .disallow(reason: String(localized: "This shortcut selects a pinned item."))
    }
    if shortcut.key == .escape || (shortcut.key == .return && !shortcut.modifiers.contains(.control)) {
      return .disallow(reason: String(localized: "This key is reserved for selection or dismissal."))
    }
    return .allow
  }
}
