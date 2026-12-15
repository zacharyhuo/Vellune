import Defaults
import SwiftUI

extension ClipCategory {
  var label: LocalizedStringKey {
    switch self {
    case .all: "All"
    case .text: "Text"
    case .links: "Links"
    case .images: "Images"
    case .files: "Files"
    case .pinned: "Pinned"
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
    }
  }
}

struct CardHeader: View {
  @Environment(AppState.self) private var state
  @Environment(ModifierFlags.self) private var modifiers
  @Environment(\.scenePhase) private var phase
  @Default(.ignoreEvents) private var paused
  @Default(.showSearch) private var showSearch
  @Default(.searchVisibility) private var searchVisibility
  @FocusState.Binding var searchFocused: Bool
  @State private var expanded = false
  @Binding var query: String
  let width: CGFloat

  private var narrow: Bool { width < 620 }
  private var searchOpen: Bool {
    expanded || !query.isEmpty || (showSearch && searchVisibility == .always && width >= 814)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        search
        if !narrow {
          categories
        } else if !searchOpen {
          Text("Vellune").font(.headline).foregroundStyle(.secondary)
            .contextMenu { Button("about") { state.openAbout() } }
        }
        Spacer(minLength: 0)
        actions
      }
      if narrow { categories }
    }
    .padding(.horizontal, 16)
    .padding(.top, 13)
    .padding(.bottom, 8)
    .onChange(of: phase) {
      if phase == .background { expanded = false }
    }
    .onChange(of: query) {
      if !query.isEmpty { searchFocused = true }
    }
  }

  private var search: some View {
    HStack(spacing: 4) {
      Button {
        if searchOpen && !query.isEmpty { query = "" }
        expanded = !searchOpen
        searchFocused = true
      } label: {
        Image(systemName: "magnifyingglass").frame(width: 24, height: 26)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text("Search history"))
      .accessibilityIdentifier("card-search-button")
      .help(Text("Search history"))

      // The field stays mounted to receive type-to-search and IME input
      // even when the compact presentation shows only a magnifying glass.
      TextField("search_placeholder", text: $query)
        .textFieldStyle(.plain)
        .lineLimit(1)
        .disableAutocorrection(true)
        .focused($searchFocused)
        .accessibilityIdentifier("card-search-field")
        .onSubmit { state.select(flags: .currentModifierFlags) }
        .frame(width: searchOpen ? nil : 0)
        .opacity(searchOpen ? 1 : 0)
      if !query.isEmpty {
        Button {
          query = ""
          searchFocused = true
        } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("search_clear_accessibility_label"))
        .padding(.trailing, 6)
      }
    }
    .padding(.leading, 3)
    .frame(width: searchOpen ? min(max(width - 192, 112), narrow ? 250 : 186) : 31, height: 30)
    .background(.background.opacity(searchOpen ? 0.70 : 0), in: Capsule())
    .overlay { Capsule().strokeBorder(.primary.opacity(searchOpen ? 0.10 : 0)) }
    .excludeFromWindowMovableByBackground()
  }

  private var categories: some View {
    let selection = Binding(get: { state.history.category }, set: { value in
      state.history.setCategory(value)
      searchFocused = true
    })
    let useSymbols = narrow || width < (searchOpen ? 815 : 664)
    return Picker("Category", selection: selection) {
      ForEach(ClipCategory.allCases, id: \.self) { category in
        if useSymbols {
          Image(systemName: category.symbol)
            .accessibilityLabel(Text(category.label))
            .help(Text(category.label))
            .tag(category)
        } else {
          Text(category.label).tag(category)
        }
      }
    }
    .labelsHidden()
    .pickerStyle(.segmented)
    .controlSize(narrow || useSymbols ? .regular : .large)
    .tint(.accentColor)
    .frame(maxWidth: narrow ? .infinity : 438)
    .accessibilityIdentifier("card-categories")
    .excludeFromWindowMovableByBackground()
  }

  private var actions: some View {
    let all = modifiers.flags.contains(.shift)
    return HStack(spacing: 6) {
      ZStack {
        clearButton(index: 0, all: false).invisible(all).allowsHitTesting(!all)
        clearButton(index: 1, all: true).invisible(!all).allowsHitTesting(all)
      }
      action("preferences", symbol: "gearshape", id: "settings") {
        state.openPreferences()
      }
      .contextMenu { Button("about") { state.openAbout() } }
      action(paused ? "Resume recording" : "Pause recording",
             symbol: paused ? "play.fill" : "pause.fill", id: "pause") {
        Clipboard.shared.setPaused(!paused)
      }
      .foregroundStyle(paused ? Color.orange : Color.primary)
      action("quit", symbol: "power", id: "quit") { state.quit() }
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
    .help(Text(all ? "clear_all_tooltip" : "clear_tooltip"))
  }

  private func action(_ label: LocalizedStringKey, symbol: String, id: String,
                      perform: @escaping () -> Void) -> some View {
    Button(action: perform) {
      Image(systemName: symbol).frame(width: 26, height: 26).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("card-" + id)
    .help(Text(label))
  }
}
