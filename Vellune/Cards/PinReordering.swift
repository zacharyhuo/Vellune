import SwiftUI
import UniformTypeIdentifiers

/// Reordering is local to the panel. A drag never publishes a clip's payload.
/// Commit only on a successful drop, so Escape cannot change the saved order.
struct PinReordering: ViewModifier {
  @Environment(AppState.self) private var state
  @Environment(\.layoutDirection) private var direction
  @State private var edge: HorizontalEdge?
  let item: HistoryItemDecorator
  let width: CGFloat

  private static let type = UTType(exportedAs: "io.github.zacharyhuo.Vellune.pin-reorder")

  func body(content: Content) -> some View {
    if item.isPinned && state.history.canReorderPins {
      content
        .opacity(state.navigator.draggedPins.contains(item.id) ? 0.5 : 1)
        .overlay(alignment: edge == .leading ? .leading : .trailing) {
          if edge != nil {
            Capsule().fill(.tint).frame(width: 3).padding(.vertical, 10)
              .allowsHitTesting(false)
          }
        }
        .onDrag {
          let selection = state.navigator.selection.items
          let pins = item.isSelected ? selection.filter(\.isPinned) : [item]
          state.navigator.draggedPins = Set(pins.map(\.id))
          let provider = NSItemProvider()
          provider.registerDataRepresentation(forTypeIdentifier: Self.type.identifier, visibility: .ownProcess) {
            $0(Data(), nil)
            return nil
          }
          return provider
        }
        .dragConfiguration(.init(
          operationsWithinApp: .init(allowCopy: false, allowMove: true),
          operationsOutsideApp: .init(allowCopy: false, allowMove: false)
        ))
        .onDragSessionUpdated { session in
          if case .ended = session.phase { state.navigator.draggedPins.removeAll() }
        }
        .onDrop(of: [Self.type], delegate: PinDrop(state: state, target: item, width: width,
                                                  direction: direction, edge: $edge))
    } else {
      content
    }
  }
}

private struct PinDrop: DropDelegate {
  let state: AppState
  let target: HistoryItemDecorator
  let width: CGFloat
  let direction: LayoutDirection
  @Binding var edge: HorizontalEdge?

  func validateDrop(info: DropInfo) -> Bool {
    let pins = state.navigator.draggedPins
    return !pins.isEmpty && !pins.contains(target.id)
  }

  private func before(_ info: DropInfo) -> Bool {
    (info.location.x < width / 2) == (direction == .leftToRight)
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    edge = before(info) ? .leading : .trailing
    return DropProposal(operation: .move)
  }

  func dropExited(info: DropInfo) { edge = nil }

  func performDrop(info: DropInfo) -> Bool {
    edge = nil
    let pins = state.history.pinnedItems
    guard validateDrop(info: info), let index = pins.firstIndex(of: target) else { return false }
    let source = IndexSet(pins.indices.filter { state.navigator.draggedPins.contains(pins[$0].id) })
    guard !source.isEmpty else { return false }
    withAnimation(.snappy) {
      state.history.movePin(from: source, to: before(info) ? index : index + 1)
    }
    state.navigator.draggedPins.removeAll()
    return true
  }
}
