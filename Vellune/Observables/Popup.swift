import AppKit.NSRunningApplication
import KeyboardShortcuts

enum PopupState {
  case toggle
  case opening  // A second press before releasing the modifiers begins cycling.
  case cycle    // Releasing the modifiers accepts the highlighted item.

  enum Action { case passThrough, advance, close, accept }

  // Caps Lock can remain on across an entire session. Treat only keys
  // that can be held as part of the shortcut as cycling modifiers.
  static let modifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift, .function]

  mutating func pressedPrimaryKey(matchesShortcut: Bool) -> Action {
    if self == .toggle { return matchesShortcut ? .close : .passThrough }
    self = .cycle
    return .advance
  }

  mutating func changedModifiers(_ flags: NSEvent.ModifierFlags) -> Action {
    guard flags.isDisjoint(with: Self.modifiers) else { return .passThrough }
    let accept = self == .cycle
    self = .toggle
    return accept ? .accept : .passThrough
  }
}

final class Popup {
  private var eventsMonitor: Any?
  private var state: PopupState = .toggle

  init() {
    KeyboardShortcuts.onKeyDown(for: .popup) { [weak self] in self?.handleFirstKeyDown() }
    eventsMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
      guard let self else { return event }
      return self.handleEvent(event)
    }
  }

  isolated deinit {
    if let eventsMonitor { NSEvent.removeMonitor(eventsMonitor) }
  }

  func reset() {
    state = .toggle
    KeyboardShortcuts.enable(.popup)
  }

  func didUnlock() {
    // The key-up event may have gone to the system authentication prompt.
    if state == .opening { _ = state.changedModifiers(NSEvent.modifierFlags) }
  }

  func close(immediate: Bool = false) {
    if immediate {
      AppState.shared.appDelegate?.panel?.dismissImmediately()
    } else {
      AppState.shared.appDelegate?.panel?.close()
    }
  }

  func isClosed() -> Bool {
    AppState.shared.appDelegate?.panel?.isPresented != true
  }

  private func handleFirstKeyDown() {
    guard !AppState.shared.isEditingItem else { return }

    if isClosed() {
      if AppState.shared.appDelegate?.showSetupIfNeeded() == true { return }
      guard Storage.shared.canCapture, !HistoryAccess.shared.authenticating else { return }
      state = .opening
      KeyboardShortcuts.disable(.popup)  // Handle events via eventsMonitor. Re-enable on popup close
      AppState.shared.appDelegate?.panel.open()
      return
    }

    // Vellune was not opened via shortcut. We assume toggle mode and close it
    close()
  }

  private func handleEvent(_ event: NSEvent) -> NSEvent? {
    guard !isClosed(), !AppState.shared.isEditingItem,
          let panel = AppState.shared.appDelegate?.panel, panel.isKeyWindow,
          panel.attachedSheet == nil, NSApp.alertWindow?.isVisible != true else { return event }

    switch event.type {
    case .keyDown:
      return handleKeyDown(event)
    case .flagsChanged:
      return handleFlagsChanged(event)
    default:
      return event
    }
  }

  private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
    if let client = NSApp.keyWindow?.firstResponder as? NSTextInputClient, client.hasMarkedText() {
      return event
    }
    let app = AppState.shared
    if let shortcut = KeyboardShortcuts.Name.popup.shortcut, shortcut.key?.rawValue == Int(event.keyCode) {
      let modifiers = event.modifierFlags.intersection(PopupState.modifiers)
      let matches = modifiers == shortcut.modifiers.intersection(PopupState.modifiers)
      switch state.pressedPrimaryKey(matchesShortcut: matches) {
      case .advance:
        app.navigator.highlightNext(allowCycle: true)
        return nil
      case .close:
        close()
        return nil
      default: break
      }
    }

    if let command = PanelShortcuts.shared.command(for: event) {
      guard !event.isARepeat else { return nil }
      return app.perform(command) ? nil : event
    }
    if app.handleNavigation(event) { return nil }
    return event
  }

  private func handleFlagsChanged(_ event: NSEvent) -> NSEvent? {
    guard state.changedModifiers(event.modifierFlags) == .accept else { return event }
    DispatchQueue.main.async {
      guard !self.isClosed() else { return }
      AppState.shared.select(flags: [])
    }
    return nil
  }
}
