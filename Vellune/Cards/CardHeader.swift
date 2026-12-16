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
  @Default(.suppressClearAlert) private var suppressClearAlert
  @Default(.ignoreEvents) private var paused
  @Default(.panelTabs) private var tabs
  @Default(.glassEnabled) private var glass
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  @State private var tabScroll = ScrollPosition(edge: .leading)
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
    .padding(.top, 4)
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
    let visible = tabs.visible
    let labels = visible.map(\.title)
    let selected = visible.firstIndex(of: state.history.category) ?? 0
    return GeometryReader { viewport in
      let available = viewport.size.width
      let strip = TabStripGeometry(
        labels: labels.map(CategoryPicker.measure),
        viewport: available,
        center: width / 2 - viewport.frame(in: .named("card-header")).minX,
        minimumSegmentWidth: CategoryPicker.minimumTabWidth
      )
      ScrollView(.horizontal) {
        CategoryPicker(labels: labels, widths: strip.widths, selected: selected) { index in
          state.history.setCategory(visible[index])
          searchFocused = state.searchExpanded
        }
        .controlSize(.extraLarge)
        .frame(width: strip.widths.reduce(0, +), height: 36)
        .glassEffect(glass ? .regular : .identity, in: Capsule())
        .padding(.vertical, 6)
        .padding(.leading, strip.leading)
      }
      .scrollIndicators(.never)
      .scrollPosition($tabScroll)
      .scrollBounceBehavior(.basedOnSize)
      .onChange(of: selected) {
        withAnimation(animation) { tabScroll.scrollTo(x: strip.offset(for: selected, in: available)) }
      }
      .onChange(of: available) {
        tabScroll.scrollTo(x: strip.offset(for: selected, in: available))
      }
    }
    .frame(height: 48)
    .excludeFromWindowMovableByBackground()
  }

  private func help(_ label: LocalizedStringKey, command: PanelCommand) -> Text {
    guard let shortcut = PanelShortcuts.shared.bindings[command] else { return Text(label) }
    return Text("\(Text(label))  \(shortcut.description)")
  }

  private var actions: some View {
    let all = modifiers.flags.contains(.shift)
    return HStack(spacing: 6) {
      Button {
        state.requestClear(all ? .all : .unpinned)
      } label: {
        Image(systemName: all ? "trash.fill" : "trash")
          .frame(width: 26, height: 26)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(all ? "clear_all" : "clear"))
      .accessibilityIdentifier(all ? "card-clear-all" : "card-clear")
      .help(help(all ? "clear_all_tooltip" : "clear_tooltip", command: all ? .clearHistoryAll : .clearHistory))
      .confirmationDialog(
        state.pendingClear == .all ? "Clear history including pins" : "Clear unpinned history",
        isPresented: Binding(
          get: { state.pendingClear != nil },
          set: { if !$0 { state.pendingClear = nil } }
        ),
        titleVisibility: .visible, presenting: state.pendingClear
      ) { scope in
        Button("clear_alert_confirm", role: .destructive) { state.clear(scope) }
          .accessibilityIdentifier("confirmation-confirm")
        Button("clear_alert_cancel", role: .cancel) {}
      } message: { _ in
        Text("clear_alert_comment")
      }
      .dialogSuppressionToggle(isSuppressed: $suppressClearAlert)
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
