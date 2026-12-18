import AppKit
import Defaults
import Foundation
import SwiftUI

@Observable
final class AppState: Sendable {
  static let shared = AppState(history: History.shared)

  var multiSelectionEnabled: Bool { Defaults[.batchEnabled] }

  var appDelegate: AppDelegate?
  let popup = Popup()
  let history: History
  let navigator: NavigationManager
  let preview = PreviewController()

  enum ClearScope { case unpinned, all }
  var pendingClear: ClearScope?

  var editingItem: HistoryItemDecorator?
  var isEditingItem: Bool { editingItem != nil }

  func edit(_ item: HistoryItemDecorator) {
    preview.reset()
    editingItem = item
  }

  var suppressPopupAutoClose: Bool {
    return navigator.isDragAndDropInProgress || isEditingItem
  }

  var searchExpanded = false

  var menuIconText: String {
    guard HistoryAccess.permitsExternalPreview else { return "" }
    var title = history.firstUnpinnedItem?.text.shortened(to: 100)
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    title.unicodeScalars.removeAll(where: CharacterSet.newlines.contains)
    return title.shortened(to: 20)
  }

  private var settingsWindow: NSWindow?

  init(history: History) {
    self.history = history
    navigator = NavigationManager(history: history)
  }

  func requestClear(_ scope: ClearScope) {
    preview.reset()
    if Defaults[.suppressClearAlert] {
      clear(scope)
    } else {
      pendingClear = scope
    }
  }

  func clear(_ scope: ClearScope) {
    switch scope {
    case .unpinned: history.clear()
    case .all: history.clearAll()
    }
  }

  @MainActor
  func select(flags modifierFlags: NSEvent.ModifierFlags) {
    let selection = navigator.selection
    guard !selection.isEmpty else {
      guard !history.searchQuery.isEmpty else { return }
      Clipboard.shared.copyInVellune(history.searchQuery)
      history.searchQuery = ""
      return
    }
    guard navigator.isMultiSelectInProgress else {
      history.select(selection.first, flags: modifierFlags)
      return
    }

    guard multiSelectionEnabled, let action = HistoryItemAction.resolve(modifierFlags) else { return }
    guard Clipboard.shared.copyBatch(selection, plain: action.plain) else {
      NSSound.beep()
      return
    }
    navigator.isManualMultiSelect = false
    popup.close(immediate: true)
    if action.paste { UserTyping.shared.paste() }
  }

  @MainActor
  func togglePin() {
    withTransaction(Transaction()) {
      for item in navigator.selection {
        history.togglePin(item)
      }
    }
  }

  @MainActor
  func deleteSelection() {
    guard let leadItem = navigator.leadHistoryItem else { return }
    let nextUnselectedItem = history.items.nearest(to: leadItem) { !$0.isSelected }

    withTransaction(Transaction()) {
      for item in navigator.selection {
        history.delete(item)
      }
      navigator.select(item: nextUnselectedItem)
    }
  }

  @MainActor
  func closePreferences() {
    settingsWindow?.close()
  }

  func openPreferences() {
    if Defaults[.unlockWithTouchID] && popup.isClosed() {
      Task {
        if await HistoryAccess.shared.authenticate() { showPreferences() }
      }
    } else {
      showPreferences()
    }
  }

  private func showPreferences() {
    popup.close(immediate: true)
    let window = settingsWindow ?? SettingsView.makeWindow()
    settingsWindow = window
    HistoryAccess.shared.protect(window)
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
  }

  func quit() {
    NSApp.terminate(self)
  }
}
