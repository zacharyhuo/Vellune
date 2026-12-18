import AppKit
import Defaults

extension AppState {
  /// Called only for the key panel, never while editing an item, displaying
  /// a sheet, or composing marked text with an input method.
  func perform(_ command: PanelCommand) -> Bool {
    switch command {
    case .popup:
      // The global handler and PopupState own opening, cycling and dismissal.
      return false
    case .search:
      searchExpanded = true
      (NSApp.keyWindow?.firstResponder as? NSTextView)?.selectAll(nil)
    case .clearSearch:
      history.searchQuery = ""
    case .previousTab, .nextTab:
      let step = command == .previousTab ? -1 : 1
      history.setCategory(Defaults[.panelTabs].neighbor(of: history.category, step: step))
    case .togglePreview:
      preview.togglePreview()
    case .delete:
      deleteSelection()
    case .pin:
      togglePin()
    case .typeText:
      guard Defaults[.typingEnabled] else { return false }
      typeSelection(navigator.selection)
    case .pauseRecording:
      Clipboard.shared.setPaused(!Defaults[.recordingMode].isPaused)
    case .clearHistory, .clearHistoryAll:
      requestClear(command == .clearHistory ? .unpinned : .all)
    case .settings:
      openPreferences()
    case .quit:
      quit()
    }
    return true
  }

  func handleNavigation(_ event: NSEvent) -> Bool {
    guard NSApp.characterPickerWindow?.isVisible != true else { return false }
    switch KeyChord(event) {
    case .deleteOneCharFromSearch:
      _ = history.searchQuery.popLast()
    case .deleteLastWordFromSearch:
      let remaining = history.searchQuery.split(separator: " ").dropLast().joined(separator: " ")
      history.searchQuery = remaining.isEmpty ? "" : remaining + " "
    case .moveToNext: navigator.highlightNext()
    case .moveToLast: navigator.highlightLast()
    case .moveToPrevious: navigator.highlightPrevious()
    case .moveToFirst: navigator.highlightFirst()
    case .extendToNext: navigator.extendHighlightToNext()
    case .extendToLast: navigator.extendHighlightToLast()
    case .extendToPrevious: navigator.extendHighlightToPrevious()
    case .extendToFirst: navigator.extendHighlightToFirst()
    case .selectCurrentItem:
      select(flags: event.modifierFlags.intersection([.command, .option, .control, .shift]))
    case .close:
      if Defaults[.panelLayout] == .vertical {
        if history.searchQuery.isEmpty { popup.close() } else { history.searchQuery = "" }
      } else if searchExpanded {
        collapseSearch()
      } else {
        popup.close()
      }
    case .unknown, .ignored:
      guard let item = history.shortcutItem(for: event) else { return false }
      navigator.select(item: item)
      history.select(item, flags: event.modifierFlags.intersection([.command, .option, .control, .shift]))
    }
    return true
  }

  func collapseSearch() {
    history.searchQuery = ""
    searchExpanded = false
  }
}
