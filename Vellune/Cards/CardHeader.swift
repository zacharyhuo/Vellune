import Defaults
import SwiftUI

extension ClipCategory {
  var title: String {
    switch self {
    case .all: String(localized: "All")
    case .text: String(localized: "Text")
    case .links: String(localized: "Links")
    case .images: String(localized: "Images")
    case .files: String(localized: "Files")
    case .pinned: String(localized: "Pinned")
    case .applications(let tab): tab.name
    }
  }

  var symbol: String {
    switch self {
    case .all: "square.stack"
    case .text: "text.alignleft"
    case .links: "link"
    case .images: "photo"
    case .files: "folder"
    case .pinned: "pin"
    case .applications: "app.dashed"
    }
  }
}

struct CardHeader: View {
  @Environment(AppState.self) private var state
  @Environment(ModifierFlags.self) private var modifiers
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Default(.ignoreEvents) private var paused
  @Default(.panelTabs) private var tabs
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  let width: CGFloat

  private var animation: Animation? { reduceMotion ? nil : .smooth(duration: 0.22) }

  var body: some View {
    HStack(spacing: 16) {
      search
      categories
        .frame(minWidth: 0, maxWidth: .infinity)
      actions.fixedSize()
    }
    .padding(.horizontal, width < 500 ? 10 : 16)
    .padding(.top, 12)
    .padding(.bottom, 8)
    .coordinateSpace(.named("card-header"))
    .animation(animation, value: state.searchExpanded)
    .onChange(of: tabs) {
      let current = state.history.category
      state.history.setCategory(tabs.visible.first { $0.id == current.id } ?? .all)
    }
  }

  private var search: some View {
    let expanded = state.searchExpanded
    return HStack(spacing: 0) {
      Button {
        if expanded {
          state.collapseSearch()
        } else {
          state.searchExpanded = true
        }
      } label: {
        Image(systemName: "magnifyingglass")
          .font(.system(size: 14, weight: .medium))
          .frame(width: 32, height: 32)
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(expanded ? "Close search" : "Search history"))
      .accessibilityIdentifier("card-search-button")
      .help(expanded ? Text("Close search") : help("Search history", command: .search))

      if expanded {
        TextField("Search history", text: $query)
          .textFieldStyle(.plain)
          .lineLimit(1)
          .disableAutocorrection(true)
          .focused($searchFocused)
          .accessibilityIdentifier("card-search-field")
          .task {
            // The field joins the AppKit responder chain after it is mounted.
            await Task.yield()
            if !Task.isCancelled, state.searchExpanded { searchFocused = true }
          }
          .transition(.opacity)
        if !query.isEmpty {
          Button {
            query = ""
            searchFocused = true
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(Text("search_clear_accessibility_label"))
        }
        Spacer().frame(width: 9)
      }
    }
    // Leave room for at least one tab even at the minimum panel width.
    .frame(width: expanded ? min(212, max(94, width - 266)) : 32, height: 32, alignment: .leading)
    .background(.background.opacity(0.78), in: Capsule())
    .overlay { Capsule().strokeBorder(.primary.opacity(0.10)).allowsHitTesting(false) }
    .clipShape(Capsule())
    .excludeFromWindowMovableByBackground()
  }

  private var categories: some View {
    let current = state.history.category
    return GeometryReader { viewport in
      ScrollViewReader { proxy in
        ScrollView(.horizontal) {
          TabStripLayout(
            width: viewport.size.width,
            center: width / 2 - viewport.frame(in: .named("card-header")).minX
          ) {
            ForEach(tabs.visible) { category in
              let selected = current == category
              Button {
                state.history.setCategory(category)
                searchFocused = state.searchExpanded
              } label: {
                Text(verbatim: category.title)
                  .font(.body.weight(.medium))
                  .lineLimit(1)
                  .fixedSize()
                  .frame(maxWidth: .infinity, minHeight: 28)
                  .foregroundStyle(selected ? Color.white : Color.primary)
                  .background(selected ? Color.accentColor : .clear, in: Capsule())
                  .contentShape(Capsule())
              }
              .buttonStyle(.plain)
              .accessibilityAddTraits(selected ? .isSelected : [])
              .help(Text(verbatim: category.title))
              .id(category.id)
            }
          }
        }
        .scrollIndicators(.never)
        .clipped()
        .accessibilityLabel(Text("Category"))
        .accessibilityIdentifier("card-categories")
        .onChange(of: current.id) {
          withAnimation(animation) { proxy.scrollTo(current.id) }
        }
        .onChange(of: viewport.size.width) {
          proxy.scrollTo(current.id)
        }
      }
    }
    .frame(height: 32)
    .clipped()
    .excludeFromWindowMovableByBackground()
  }

  private func help(_ label: LocalizedStringKey, command: PanelCommand) -> Text {
    guard let shortcut = PanelShortcuts.shared.bindings[command] else { return Text(label) }
    return Text(label) + Text(verbatim: "  " + shortcut.description)
  }

  private var actions: some View {
    let all = modifiers.flags.contains(.shift)
    return HStack(spacing: 6) {
      ZStack {
        clearButton(index: 0, all: false).invisible(all).allowsHitTesting(!all)
        clearButton(index: 1, all: true).invisible(!all).allowsHitTesting(all)
      }
      action("preferences", symbol: "gearshape", command: .settings) {
        state.openPreferences()
      }
      .contextMenu { Button("about") { state.openAbout() } }
      action(paused ? "Resume recording" : "Pause recording",
             symbol: paused ? "play.fill" : "pause.fill", command: .pauseRecording) {
        Clipboard.shared.setPaused(!paused)
      }
      .foregroundStyle(paused ? Color.orange : Color.primary)
      action("quit", symbol: "power", command: .quit) { state.quit() }
    }
    .font(.system(size: 14, weight: .medium))
    .excludeFromWindowMovableByBackground()
  }

  private func clearButton(index: Int, all: Bool) -> some View {
    ConfirmationView(item: state.footer.items[index]) {
      Image(systemName: all ? "trash.fill" : "trash")
        .frame(width: 26, height: 26)
        .contentShape(Rectangle())
        .accessibilityLabel(Text(all ? "clear_all" : "clear"))
        .accessibilityIdentifier(all ? "card-clear-all" : "card-clear")
    }
    .help(help(all ? "clear_all_tooltip" : "clear_tooltip", command: all ? .clearHistoryAll : .clearHistory))
  }

  private func action(_ label: LocalizedStringKey, symbol: String, command: PanelCommand,
                      perform: @escaping () -> Void) -> some View {
    Button(action: perform) {
      Image(systemName: symbol).frame(width: 26, height: 26).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("card-" + (command == .pauseRecording ? "pause" : command.id))
    .help(help(label, command: command))
  }
}

/// Measure the actual localized SwiftUI labels, including the user's font
/// settings. Search and the toolbar only define the available viewport.
private struct TabStripLayout: Layout {
  let width: CGFloat
  let center: CGFloat

  func makeCache(subviews: Subviews) -> [CGFloat] {
    subviews.map { ceil($0.sizeThatFits(.unspecified).width) }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat]) -> CGSize {
    let strip = TabStripGeometry(labels: cache, viewport: width, center: center)
    return CGSize(width: strip.contentWidth, height: 32)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat]) {
    let strip = TabStripGeometry(labels: cache, viewport: width, center: center)
    var x = bounds.minX + strip.leading
    for (view, textWidth) in zip(subviews, cache) {
      let pill = textWidth + 2 * strip.inset
      view.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading,
                 proposal: ProposedViewSize(width: pill, height: 28))
      x += pill + TabStripGeometry.spacing
    }
  }
}
