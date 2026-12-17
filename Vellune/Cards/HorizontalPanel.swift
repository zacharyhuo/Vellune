import Defaults
import SwiftUI

struct HorizontalPanel: View {
  @Environment(AppState.self) private var state
  @Default(.showFooter) private var showFooter
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  let width: CGFloat
  let edit: (HistoryItemDecorator) -> Void

  var body: some View {
    VStack(spacing: 0) {
      CardHeader(searchFocused: $searchFocused, query: $query, width: width)
      HistoryViewport(width: width, edit: edit) { size in
        ScrollView(.horizontal) {
          let width = min(max(size.height * 1.07, 220), 340)
          LazyHStack(spacing: 12) {
            ForEach(state.history.items) { item in
              HistoryCard(item: item, layout: .horizontal) { edit(item) }
                .frame(width: width, height: max(110, size.height - 10))
                .modifier(PinReordering(item: item, axis: .horizontal, length: width))
                .id(item.id)
            }
          }
        }
        .scrollIndicators(.never)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier("card-history")
        .modifier(CardRowEdges())
      }
      if showFooter || state.navigator.isMultiSelectInProgress || Storage.shared.writeFailed || Storage.shared.cleanupPending {
        CardFooter(showsShortcutHints: width > 680)
          .padding(.horizontal, 20)
      }
    }
    .padding(.bottom, 8)
  }
}

private struct CardRowEdges: ViewModifier {
  private let inset: CGFloat = 14
  private let fade: CGFloat = 6
  private let ramp = Gradient(stops: [
    .init(color: .clear, location: 0),
    .init(color: .black.opacity(0.68), location: 0.5),
    .init(color: .black, location: 1)
  ])

  func body(content: Content) -> some View {
    // Reserve the fade inside the inset. Native scrolling keeps complete
    // cards and their selection rings within the opaque part of the mask.
    content
      .contentMargins(.horizontal, fade, for: .scrollContent)
      .mask {
        HStack(spacing: 0) {
          LinearGradient(gradient: ramp, startPoint: .leading, endPoint: .trailing)
            .frame(width: fade)
          Color.black
          LinearGradient(gradient: ramp, startPoint: .trailing, endPoint: .leading)
            .frame(width: fade)
        }
      }
      .padding(.horizontal, inset - fade)
  }
}
