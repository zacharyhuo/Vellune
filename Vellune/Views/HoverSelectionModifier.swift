import SwiftUI

private struct HoverSelectionModifier: ViewModifier {
  @Environment(AppState.self) private var appState
  @State private var pending: Task<Void, Never>?
  let id: UUID

  func body(content: Content) -> some View {
    content
      .onHover { inside in
        cancel()
        guard inside else { return }
        if appState.multiSelectionEnabled, !NSEvent.modifierFlags.isDisjoint(with: [.command, .shift]) { return }
        if appState.preview.isOpen {
          // Crossing another card on the way to the inspector must not
          // replace the preview (and its buttons) under the pointer.
          let lead = appState.navigator.leadSelection
          pending = Task {
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled, appState.preview.isOpen,
                  lead == appState.navigator.leadSelection else { return }
            hover()
          }
        } else {
          hover()
        }
      }
      .onDisappear(perform: cancel)
  }

  private func hover() {
    let navigator = appState.navigator
    guard !navigator.isDragAndDropInProgress else { return }
    if navigator.isKeyboardNavigating || navigator.isMultiSelectInProgress {
      navigator.hoverSelectionWhileKeyboardNavigating = id
    } else {
      navigator.selectWithoutScrolling(id: id)
    }
  }

  private func cancel() {
    pending?.cancel()
    pending = nil
    if appState.navigator.hoverSelectionWhileKeyboardNavigating == id {
      appState.navigator.hoverSelectionWhileKeyboardNavigating = nil
    }
  }
}

extension View {
  func hoverSelectionId(_ id: UUID) -> some View {
    modifier(HoverSelectionModifier(id: id))
  }
}
