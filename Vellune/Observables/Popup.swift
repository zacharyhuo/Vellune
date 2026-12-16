import AppKit.NSRunningApplication
import Defaults
import KeyboardShortcuts
import Observation

enum PopupState {
  // Default; shortcut will toggle the popup
  case toggle
  // In this mode, every additional press of the main key
  // will cycle to the next item in the paste history list.
  // Releasing the modifier keys will accept selection and close the popup
  case cycle
  // Transition state when the shortcut is first pressed and
  // we don't know whether we are in "toggle" or "cycle" mode.
  case opening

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

@Observable
class Popup {
  static let verticalSeparatorPadding = 6.0
  static let horizontalSeparatorPadding = 6.0
  static let verticalPadding: CGFloat = 5
  static let horizontalPadding: CGFloat = 5
  static let minimumPreviewHeight: CGFloat = 150

  // Radius used for items inset by the padding. Ensures they visually have the same curvature
  // as the menu.
  static let cornerRadius: CGFloat = if #available(macOS 26.0, *) {
    7
  } else {
    4
  }

  static let itemHeight: CGFloat = if #available(macOS 26.0, *) {
    24
  } else {
    22
  }

  var needsResize = false
  var height: CGFloat = 0
  var headerHeight: CGFloat = 0
  var extraTopHeight: CGFloat = 0
  var extraBottomHeight: CGFloat = 0
  var footerHeight: CGFloat = 0

  var minimumHeight: CGFloat {
    // Reserve space for 3 items
    return suitableHeight(for: 3 * Popup.itemHeight)
  }

  private var eventsMonitor: Any?

  private var state: PopupState = .toggle

  init() {
    KeyboardShortcuts.onKeyDown(for: .popup, action: handleFirstKeyDown)
    initEventsMonitor()
  }

  isolated deinit {
      deinitEventsMonitor()
  }

  private func initEventsMonitor() {
    guard eventsMonitor == nil else { return }

    self.eventsMonitor = NSEvent.addLocalMonitorForEvents(
      matching: [.flagsChanged, .keyDown],
      handler: handleEvent
    )
  }

  private func deinitEventsMonitor() {
    guard let eventsMonitor else { return }

    NSEvent.removeMonitor(eventsMonitor)
    self.eventsMonitor = nil
  }

  func open(height: CGFloat, at popupPosition: PopupPosition = Defaults[.popupPosition]) {
    AppState.shared.appDelegate?.panel.open(height: height, at: popupPosition)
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
    AppState.shared.appDelegate?.panel.isPresented != true
  }

  func preferredHeight(for newHeight: CGFloat) -> CGFloat {
    var height = newHeight

    var minHeight = self.minimumHeight
    // If the preview is non-empty make sure the window accommodates for it to be visible.
    if AppState.shared.preview.state.isOpen && AppState.shared.navigator.leadSelection != nil {
      minHeight = max(minHeight, Self.minimumPreviewHeight)
    }
    minHeight = max(headerHeight + Self.verticalPadding, minHeight)

    height = max(height, minHeight)
    height = min(height, Defaults[.windowSize].height)
    return height
  }

  private func suitableHeight(for historyListHeight: CGFloat) -> CGFloat {
    return historyListHeight + headerHeight + extraTopHeight + extraBottomHeight + footerHeight
  }

  func resize(height: CGFloat) {
    self.height = suitableHeight(for: height)
    AppState.shared.appDelegate?.panel.verticallyResize(to: preferredHeight(for: self.height))
    needsResize = false
  }

  private func handleFirstKeyDown() {
    guard !AppState.shared.isEditingItem else { return }

    if isClosed() {
      guard Storage.shared.canCapture, !HistoryAccess.shared.authenticating else { return }
      state = .opening
      KeyboardShortcuts.disable(.popup)  // Handle events via eventsMonitor. Re-enable on popup close
      open(height: height)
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
    if isHotKeyCode(Int(event.keyCode)) {
      switch state.pressedPrimaryKey(matchesShortcut: isHotKeyModifiers(event.modifierFlags)) {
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

  private func isHotKeyCode(_ keyCode: Int) -> Bool {
    guard let shortcut = KeyboardShortcuts.Name.popup.shortcut else {
      return false
    }

    return shortcut.key?.rawValue == keyCode
  }

  private func isHotKeyModifiers(_ modifiers: NSEvent.ModifierFlags) -> Bool {
    guard let shortcut = KeyboardShortcuts.Name.popup.shortcut else {
      return false
    }

    return modifiers.intersection(PopupState.modifiers) ==
      shortcut.modifiers.intersection(PopupState.modifiers)
  }
}
