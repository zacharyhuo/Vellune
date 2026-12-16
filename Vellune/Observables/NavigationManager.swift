import Foundation
import SwiftUI

@Observable
final class NavigationManager {
  private let history: History

  init(history: History) {
    self.history = history
  }

  var selection: Selection<HistoryItemDecorator> = Selection() {
    willSet {
      selection.forEach { _, item in item.selectionIndex = -1 }
      newValue.forEach { index, item in item.selectionIndex = index }
    }
  }

  var scrollTarget: UUID?
  var leadSelection: UUID? { leadHistoryItem?.id }

  private(set) var leadHistoryItem: HistoryItemDecorator? {
    didSet {
      guard oldValue?.id != leadHistoryItem?.id else { return }

      // Announce the visual selection change, keeping repeated navigation updates concise.
      if let item = leadHistoryItem {
        announceForAccessibility {
          var parts = [item.hasImage ?
                       NSLocalizedString("history_item_image_accessibility_generic", comment: "") :
                       item.title]
          if let application = item.application {
            parts.append(application)
          }
          if item.isPinned {
            parts.append(NSLocalizedString("history_item_pinned_accessibility_value", comment: ""))
          }
          return parts.joined(separator: ", ")
        }
      }

      let preview = AppState.shared.preview
      if leadHistoryItem != nil {
        preview.resetAutoOpenSuppression()
        preview.startAutoOpen()
      } else {
        preview.reset()
      }
    }
  }

  var isManualMultiSelect: Bool = false
  var isMultiSelectInProgress: Bool {
    return isManualMultiSelect || selection.count > 1
  }
  var draggedPins: Set<UUID> = [] {
    didSet { updateSelectionState() }
  }
  var isDragAndDropInProgress: Bool { !draggedPins.isEmpty }

  var hoverSelectionWhileKeyboardNavigating: UUID?
  var isKeyboardNavigating = true {
    didSet {
      updateSelectionState()
    }
  }

  private func updateSelectionState() {
    if !isKeyboardNavigating && !isMultiSelectInProgress && !isDragAndDropInProgress,
       let hoverSelection = hoverSelectionWhileKeyboardNavigating {
      hoverSelectionWhileKeyboardNavigating = nil
      selectWithoutScrolling(id: hoverSelection)
    }
  }

  var isFirstItemHighlighted: Bool { history.items.first == leadHistoryItem }

  func selectWithoutScrolling(id: UUID) {
    guard !isMultiSelectInProgress, let item = history.items.first(where: { $0.id == id }) else { return }
    setSelection(item)
  }

  private func setSelection(_ item: HistoryItemDecorator?) {
    leadHistoryItem = item
    selection = Selection(items: item.map { [$0] } ?? [])
  }

  func select(item: HistoryItemDecorator? = nil) {
    withTransaction(Transaction()) {
      setSelection(item)
      scrollTarget = item?.id
    }
  }

  func addToSelection(item: HistoryItemDecorator) {
    var newSelectionState = selection
    var newLeadItem = leadHistoryItem

    if item.isSelected {
      if newSelectionState.count <= 1 {
        isManualMultiSelect = !isManualMultiSelect
      } else {
        newSelectionState.remove(item)
        if item == newLeadItem {
          newLeadItem = newSelectionState.items.last ?? leadHistoryItem
        }
      }
    } else {
      newSelectionState.add(item)
      newLeadItem = item
    }

    withTransaction(Transaction()) {
      selection = newSelectionState
      leadHistoryItem = newLeadItem
      scrollTarget = leadSelection
    }
  }

  func extendSelection(
    from fromItem: HistoryItemDecorator,
    to toItem: HistoryItemDecorator,
    isRange: Bool
  ) {
    var newSelectionState = selection

    if isRange {
      if let itemRange = history.items.between(from: fromItem, to: toItem) {
        newSelectionState = Selection(items: itemRange)
      }
    } else {
      if toItem.isSelected {
        newSelectionState.remove(fromItem)
      } else {
        newSelectionState.add(toItem)
      }
    }

    withTransaction(Transaction()) {
      selection = newSelectionState
      leadHistoryItem = toItem
      scrollTarget = leadSelection
    }
  }

  private func highlight(_ item: HistoryItemDecorator?) {
    isKeyboardNavigating = true
    isManualMultiSelect = false
    select(item: item)
  }

  private func adjacent(_ step: Int) -> HistoryItemDecorator? {
    let items = history.items
    guard let leadHistoryItem, let index = items.firstIndex(of: leadHistoryItem),
          items.indices.contains(index + step) else { return nil }
    return items[index + step]
  }

  func highlightFirst() { highlight(history.items.first) }
  func highlightLast() { highlight(history.items.last) }

  func highlightPrevious() {
    if let previous = adjacent(-1) { highlight(previous) }
  }

  func highlightNext(allowCycle: Bool = false) {
    if let next = adjacent(1) {
      highlight(next)
    } else if allowCycle {
      highlightFirst()
    }
  }

  private func extend(to item: HistoryItemDecorator?, range: Bool = false) {
    guard let item else { return }
    guard let leadHistoryItem else { return highlight(item) }
    isKeyboardNavigating = true
    extendSelection(from: leadHistoryItem, to: item, isRange: range)
  }

  func extendHighlightToNext() { extend(to: adjacent(1)) }
  func extendHighlightToPrevious() { extend(to: adjacent(-1)) }
  func extendHighlightToFirst() { extend(to: history.items.first, range: true) }
  func extendHighlightToLast() { extend(to: history.items.last, range: true) }
}
