import AppKit
import Defaults
import Foundation
import SwiftUI

@Observable
class AppState: Sendable {
  static let shared = AppState(history: History.shared, footer: Footer())

  var multiSelectionEnabled: Bool { Defaults[.batchEnabled] }

  var appDelegate: AppDelegate?
  var popup: Popup
  var history: History
  var footer: Footer
  var navigator: NavigationManager
  var preview: SlideoutController

  var isEditingItem: Bool = false
  var suppressPopupAutoClose: Bool {
    return navigator.isDragAndDropInProgress || isEditingItem
  }

  var searchExpanded = false

  var searchVisible: Bool {
    if searchExpanded { return true }
    if !Defaults[.showSearch] { return false }
    switch Defaults[.searchVisibility] {
    case .always: return true
    case .duringSearch: return !history.searchQuery.isEmpty
    }
  }

  var menuIconText: String {
    guard HistoryAccess.permitsExternalPreview else { return "" }
    var title = history.firstUnpinnedItem?.text.shortened(to: 100)
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    title.unicodeScalars.removeAll(where: CharacterSet.newlines.contains)
    return title.shortened(to: 20)
  }

  private let about = About()
  private var settingsWindow: NSWindow?

  init(history: History, footer: Footer) {
    self.history = history
    self.footer = footer
    popup = Popup()
    navigator = NavigationManager(history: history, footer: footer)
    preview = SlideoutController(
      onContentResize: { contentWidth in
        Defaults[.windowSize].width = contentWidth
      },
      onSlideoutResize: { previewWidth in
        Defaults[.previewWidth] = previewWidth
      })
    preview.contentWidth = Defaults[.windowSize].width
    preview.slideoutWidth = Defaults[.previewWidth]
  }

  @MainActor
  func select(flags modifierFlags: NSEvent.ModifierFlags) {
    if !navigator.selection.isEmpty {
      if navigator.isMultiSelectInProgress {
        let batch = navigator.selection.items
        let action = HistoryItemAction(modifierFlags)
        guard multiSelectionEnabled, modifierFlags.isEmpty || action != .unknown else { return }
        let paste = modifierFlags.isEmpty ? Defaults[.pasteByDefault] : action != .copy
        let plain = modifierFlags.isEmpty ? Defaults[.removeFormattingByDefault] : action == .pasteWithoutFormatting
        guard Clipboard.shared.copyBatch(batch, plain: plain) else {
          NSSound.beep()
          return
        }
        navigator.isManualMultiSelect = false
        popup.close(immediate: true)
        if paste { Clipboard.shared.paste() }
      } else {
        history.select(navigator.selection.first, flags: modifierFlags)
      }
    } else if let item = footer.selectedItem {
      item.perform()
    } else {
      guard !history.searchQuery.isEmpty else { return }
      Clipboard.shared.copyInVellune(history.searchQuery)
      history.searchQuery = ""
    }
  }

  @MainActor
  func togglePin() {
    withTransaction(Transaction()) {
      navigator.selection.forEach { _, item in
        history.togglePin(item)
      }
    }
  }

  @MainActor
  func deleteSelection() {
    guard let leadItem = navigator.leadHistoryItem else { return }
    let nextUnselectedItem = history.nearestVisible(to: leadItem) { !$0.isSelected }

    withTransaction(Transaction()) {
      navigator.selection.forEach { _, item in
        history.delete(item)
      }
      navigator.select(item: nextUnselectedItem)
    }
  }

  func openAbout() {
    about.openAbout(nil)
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
