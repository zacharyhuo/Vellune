import Defaults
import SwiftUI

/// Owns one non-key child panel. The list keeps its geometry and keyboard focus.
final class PreviewController {
  private var window: NSPanel?
  private var pending: Task<Void, Never>?
  private var hoveredCard: UUID?
  private var insidePreview = false
  private var keyboardPreview = false

  func enter(_ id: UUID) {
    let state = AppState.shared
    let navigator = state.navigator
    guard !state.isEditingItem, !navigator.isDragAndDropInProgress,
          !navigator.isMultiSelectInProgress else { return }
    pending?.cancel()
    hoveredCard = id
    // Crossing another card on the way to the preview must not change its actions.
    if window == nil { navigator.selectWithoutScrolling(id: id) }
    guard Defaults[.previewCards] || window != nil else { return }

    pending = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(500))
      guard let self, !Task.isCancelled, hoveredCard == id, !insidePreview,
            !navigator.isKeyboardNavigating, !navigator.isMultiSelectInProgress,
            !navigator.isDragAndDropInProgress, !state.isEditingItem,
            NSEvent.pressedMouseButtons == 0 else { return }
      navigator.selectWithoutScrolling(id: id)
      if navigator.leadSelection == id { show() }
    }
  }

  func leave(_ id: UUID) {
    guard hoveredCard == id else { return }
    hoveredCard = nil
    scheduleDismissal()
  }

  func hoverPreview(_ inside: Bool) {
    insidePreview = inside
    if inside {
      pending?.cancel()
    } else if hoveredCard == nil {
      scheduleDismissal()
    }
  }

  private func scheduleDismissal() {
    pending?.cancel()
    guard window != nil, !keyboardPreview, !insidePreview else { return }
    // Let the pointer cross the gap between the two windows.
    pending = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(350))
      if !Task.isCancelled { self?.reset() }
    }
  }

  func keyboardSelectionChanged() {
    pending?.cancel()
    keyboardPreview = window != nil
  }

  func togglePreview() {
    if window != nil {
      reset()
    } else {
      pending?.cancel()
      show()
      keyboardPreview = window != nil
    }
  }

  private func show() {
    let state = AppState.shared
    guard window == nil, state.navigator.leadHistoryItem != nil, !state.navigator.isMultiSelectInProgress,
          let parent = state.appDelegate?.panel, parent.isPresented, parent.isKeyWindow,
          !parent.inLiveResize, parent.attachedSheet == nil, parent.screen != nil else { return }
    let child = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
    child.setAccessibilityIdentifier("vellune-preview")
    child.isReleasedWhenClosed = false
    child.becomesKeyOnlyIfNeeded = true
    child.hidesOnDeactivate = false
    child.level = parent.level
    child.isOpaque = false
    child.backgroundColor = .clear
    child.hasShadow = true
    child.animationBehavior = .none
    let host = NSHostingView(rootView: InspectorView().environment(state).modifier(AppAppearance()))
    host.sizingOptions = []
    child.contentView = host
    HistoryAccess.shared.protect(child)
    window = child
    reposition(beside: parent)
    parent.addChildWindow(child, ordered: .above)
    child.orderFront(nil)
  }

  func reposition(beside parent: NSWindow) {
    guard let window, let screen = parent.screen else { return }
    let frame = PanelPlacement.current.previewFrame(beside: parent.frame, in: screen.visibleFrame,
                                                     preferLeft: Defaults[.previewOnLeft])
    window.setFrame(frame, display: true)
  }

  func reset() {
    pending?.cancel()
    pending = nil
    hoveredCard = nil
    keyboardPreview = false
    insidePreview = false
    guard let window else { return }
    self.window = nil
    window.parent?.removeChildWindow(window)
    window.close()
  }
}
