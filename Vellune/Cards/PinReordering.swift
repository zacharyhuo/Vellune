import SwiftUI
import UniformTypeIdentifiers

/// Reordering is local to the panel. A drag never publishes a clip's payload.
/// Commit only on a successful drop, so Escape cannot change the saved order.
struct PinReordering: ViewModifier {
  @Environment(AppState.self) private var state
  @Environment(\.layoutDirection) private var direction
  @State private var insertBefore: Bool?
  let item: HistoryItemDecorator
  let axis: Axis
  let length: CGFloat

  private var markerAlignment: Alignment {
    if axis == .vertical { return insertBefore == true ? .top : .bottom }
    return insertBefore == true ? .leading : .trailing
  }

  private static let type = UTType(exportedAs: "io.github.zacharyhuo.Vellune.pin-reorder")

  func body(content: Content) -> some View {
    if item.isPinned && state.history.canReorderPins {
      content
        .opacity(state.navigator.draggedPins.contains(item.id) ? 0.5 : 1)
        .overlay(alignment: markerAlignment) {
          if insertBefore != nil {
            Capsule().fill(.tint)
              .frame(width: axis == .horizontal ? 3 : nil, height: axis == .vertical ? 3 : nil)
              .padding(axis == .horizontal ? .vertical : .horizontal, 10)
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
        .onDrop(of: [Self.type], delegate: PinDrop(state: state, target: item, axis: axis, length: length,
                                                  direction: direction, insertBefore: $insertBefore))
    } else {
      content
    }
  }
}

private struct PinDrop: DropDelegate {
  let state: AppState
  let target: HistoryItemDecorator
  let axis: Axis
  let length: CGFloat
  let direction: LayoutDirection
  @Binding var insertBefore: Bool?

  func validateDrop(info: DropInfo) -> Bool {
    let pins = state.navigator.draggedPins
    return !pins.isEmpty && !pins.contains(target.id)
  }

  private func before(_ info: DropInfo) -> Bool {
    if axis == .vertical { return info.location.y < length / 2 }
    return (info.location.x < length / 2) == (direction == .leftToRight)
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    insertBefore = before(info)
    return DropProposal(operation: .move)
  }

  func dropExited(info: DropInfo) { insertBefore = nil }

  func performDrop(info: DropInfo) -> Bool {
    insertBefore = nil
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
