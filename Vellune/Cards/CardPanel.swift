import Defaults
import SwiftUI

struct CardPanel: View {
  @Environment(AppState.self) private var state
  @Environment(ModifierFlags.self) private var modifiers
  @Environment(\.scenePhase) private var phase
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  @Default(.panelLayout) private var layout
  @Default(.panelTabs) private var tabs

  var body: some View {
    @Bindable var state = state
    GeometryReader { bounds in
      switch layout {
      case .horizontal:
        HorizontalPanel(searchFocused: $searchFocused, query: $query, width: bounds.size.width)
      case .vertical:
        VerticalPanel(searchFocused: $searchFocused, query: $query, width: bounds.size.width)
      }
    }
    .onChange(of: tabs) {
      let current = state.history.category
      state.history.setCategory(tabs.visible.first { $0.id == current.id } ?? .all)
    }
    .onChange(of: phase, initial: true) {
      state.navigator.isKeyboardNavigating = true
      if phase == .active {
        if layout == .vertical { state.searchExpanded = true }
        searchFocused = state.searchExpanded
        state.navigator.select(item: state.history.firstUnpinnedItem ?? state.history.firstPinnedItem)
      } else {
        modifiers.flags = []
        state.navigator.hoverSelectionWhileKeyboardNavigating = nil
        state.preview.reset()
      }
    }
    .onChange(of: state.history.items.first?.id) {
      guard phase == .active, !state.navigator.isMultiSelectInProgress else { return }
      if state.navigator.leadHistoryItem.map({ state.history.items.contains($0) }) != true {
        state.navigator.highlightFirst()
      }
    }
    .onChange(of: state.navigator.isMultiSelectInProgress || state.navigator.isDragAndDropInProgress) {
      state.preview.reset()
    }
    .onChange(of: query) { state.preview.reset() }
    .sheet(item: $state.editingItem) { item in
      ItemEditorView(for: item)
    }
  }
}

struct HistoryViewport<HistoryList: View>: View {
  @Environment(AppState.self) private var state
  let list: (CGSize) -> HistoryList

  var body: some View {
    if state.history.items.isEmpty {
      let query = state.history.searchQuery
      ContentUnavailableView {
        Label(query.isEmpty && state.history.category == .all ? "Your clipboard is empty" : "No matching items",
              systemImage: query.isEmpty ? "clipboard" : "magnifyingglass")
      } description: {
        Text(query.isEmpty && state.history.category == .all
             ? "Copy text, an image or a file to see it here." : "Try another category or search.")
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .accessibilityIdentifier("card-empty")
    } else {
      GeometryReader { bounds in
        ScrollViewReader { proxy in
          list(bounds.size)
            .task(id: state.navigator.scrollTarget) {
              guard let id = state.navigator.scrollTarget else { return }
              await Task.yield()
              guard !Task.isCancelled, state.navigator.scrollTarget == id else { return }
              proxy.scrollTo(id)
              state.navigator.scrollTarget = nil
            }
        }
      }
      .onMouseMove { state.navigator.isKeyboardNavigating = false }
    }
  }
}

struct CardFooter: View {
  @Environment(AppState.self) private var state
  @Default(.recordingMode) private var recordingMode
  @Default(.batchEnabled) private var batchEnabled
  @Default(.typingEnabled) private var typingEnabled
  var showsShortcutHints = false

  var body: some View {
    HStack(spacing: 10) {
      if Storage.shared.writeFailed || Storage.shared.cleanupPending {
        Label("Storage needs attention", systemImage: "exclamationmark.triangle")
          .foregroundStyle(.orange)
          .lineLimit(1)
        Spacer()
        Button("preferences") { state.openPreferences() }
      } else if state.navigator.isMultiSelectInProgress {
        Text("\(state.navigator.selection.count) selected")
        Spacer(minLength: 0)
        Button("Cancel") {
          state.navigator.isManualMultiSelect = false
          state.navigator.select(item: state.navigator.leadHistoryItem)
        }
        Button("Copy") { state.select(flags: HistoryItemAction.copy.modifierFlags) }
        Button("Paste") { state.select(flags: HistoryItemAction.paste.modifierFlags) }
          .buttonStyle(.borderedProminent)
          .accessibilityIdentifier("batch-paste")
      } else {
        if recordingMode.isPaused {
          Label("Paused", systemImage: "pause.circle.fill").foregroundStyle(.orange)
        } else if state.history.items.count == 1 {
          Text("1 item")
        } else {
          Text("\(state.history.items.count) items").monospacedDigit()
        }
        Spacer(minLength: 0)
        if showsShortcutHints {
          Text(Defaults[.pasteByDefault] ? "↩ Paste    ⌥↩ Copy" : "↩ Copy    ⌥↩ Paste")
        }
        if batchEnabled {
          iconButton(Text("Select multiple"), symbol: "checklist") {
            state.navigator.isManualMultiSelect = true
          }
        }
        if typingEnabled {
          iconButton(panelCommandHelp("Type text", command: .typeText), symbol: "keyboard") {
            state.typeSelection(state.navigator.selection)
          }
          .disabled(state.navigator.leadHistoryItem?.supportsTyping != true)
        }
      }
    }
    .foregroundStyle(.secondary)
    .font(.subheadline)
    .controlSize(.small)
    .padding(.top, 3)
    .frame(height: 29)
    .excludeFromWindowMovableByBackground()
  }

  private func iconButton(_ title: Text, symbol: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol).frame(width: 24, height: 23).font(.callout).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .help(title)
    .disabled(state.navigator.selection.isEmpty)
  }
}
