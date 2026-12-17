import Defaults
import SwiftUI

struct VerticalPanel: View {
  @Environment(AppState.self) private var state
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  let width: CGFloat
  let edit: (HistoryItemDecorator) -> Void

  var body: some View {
    VStack(spacing: 0) {
      VerticalHeader(searchFocused: $searchFocused, query: $query, width: width)
      HistoryViewport(width: width, edit: edit) { _ in
        ScrollView(.vertical) {
          LazyVStack(spacing: 7) {
            ForEach(state.history.items) { item in
              HistoryCard(item: item, layout: .vertical) { edit(item) }
                .modifier(PinReordering(item: item, axis: .vertical, length: VerticalCardContent.height))
                .id(item.id)
            }
          }
        }
        .contentMargins(.horizontal, 12, for: .scrollContent)
        .contentMargins(.vertical, 4, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityIdentifier("card-history")
      }
      VerticalFooter(width: width)
    }
  }
}

private struct VerticalHeader: View {
  @Environment(AppState.self) private var state
  @Default(.panelTabs) private var tabs
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  let width: CGFloat

  var body: some View {
    HStack(spacing: 10) {
      HStack(spacing: 7) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Search history", text: $query)
          .textFieldStyle(.plain)
          .lineLimit(1)
          .disableAutocorrection(true)
          .focused($searchFocused)
          .accessibilityIdentifier("card-search-field")
          .onChange(of: state.searchExpanded) {
            if state.searchExpanded { searchFocused = true }
          }
          .onChange(of: searchFocused) {
            if !state.isEditingItem { state.searchExpanded = searchFocused }
          }
        if !query.isEmpty {
          Button {
            query = ""
            searchFocused = true
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(Text("search_clear_accessibility_label"))
          .accessibilityIdentifier("card-search-clear")
        }
      }
      .padding(.horizontal, 11)
      .frame(maxWidth: .infinity, minHeight: 34)
      .background(.background.opacity(0.78), in: Capsule())
      .overlay { Capsule().strokeBorder(.primary.opacity(0.10)).allowsHitTesting(false) }
      .contentShape(Capsule())
      .onTapGesture { searchFocused = true }
      .help(panelCommandHelp("Search history", command: .search))

      Picker("Category", selection: Binding(
        get: { state.history.category },
        set: { category in
          state.history.setCategory(category)
          searchFocused = true
        }
      )) {
        ForEach(tabs.visible) { category in
          Label(category.title, systemImage: category.symbol).tag(category)
        }
      }
      .pickerStyle(.menu)
      .labelsHidden()
      .controlSize(.large)
      .lineLimit(1)
      .frame(width: min(158, width * 0.33))
      .accessibilityIdentifier("card-category-menu")
      .help(Text(verbatim: state.history.category.title))
    }
    .padding(.horizontal, 14)
    .padding(.top, 13)
    .padding(.bottom, 7)
    .excludeFromWindowMovableByBackground()
  }
}

private struct VerticalFooter: View {
  @Environment(AppState.self) private var state
  @Default(.showFooter) private var showFooter
  let width: CGFloat

  var body: some View {
    let needsFullRow = state.navigator.isMultiSelectInProgress || Storage.shared.writeFailed || Storage.shared.cleanupPending
    VStack(spacing: 5) {
      Divider()
      if needsFullRow {
        CardFooter(width: width)
      }
      HStack(spacing: 8) {
        if showFooter && !needsFullRow {
          CardFooter(width: width - 160)
          Divider().frame(height: 15)
        } else {
          Spacer(minLength: 0)
        }
        PanelActions().fixedSize()
      }
      .frame(height: 30)
    }
    .padding(.horizontal, 14)
    .padding(.top, 4)
    .padding(.bottom, 9)
  }
}
