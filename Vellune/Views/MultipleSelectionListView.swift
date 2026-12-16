import SwiftUI

struct MultipleSelectionListView<Element: Identifiable, RowContent: View>: View {
  let items: [Element]
  @ViewBuilder let content: (Element?, Element, Element?, Int) -> RowContent

  var body: some View {
    LazyVStack(spacing: 0) {
      ForEach(items.enumerated(), id: \.element.id) { index, item in
        let previous = index > 0 ? items[index - 1] : nil
        let next = index + 1 < items.count ? items[index + 1] : nil
        content(previous, item, next, index)
      }
    }
  }
}
