import SwiftUI

private struct HoverSelectionModifier: ViewModifier {
  @Environment(AppState.self) private var state
  let id: UUID

  func body(content: Content) -> some View {
    content
      .onHover { inside in
        guard inside else { leave(); return }
        if state.multiSelectionEnabled, !NSEvent.modifierFlags.isDisjoint(with: [.command, .shift]) { return }
        let navigator = state.navigator
        if navigator.isKeyboardNavigating {
          navigator.hoverSelectionWhileKeyboardNavigating = id
        } else {
          state.preview.enter(id)
        }
      }
      .onDisappear(perform: leave)
  }

  private func leave() {
    state.preview.leave(id)
    if state.navigator.hoverSelectionWhileKeyboardNavigating == id {
      state.navigator.hoverSelectionWhileKeyboardNavigating = nil
    }
  }
}

extension View {
  func hoverSelectionId(_ id: UUID) -> some View {
    modifier(HoverSelectionModifier(id: id))
  }
}
