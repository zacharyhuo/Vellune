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
  @State private var editing: HistoryItemDecorator?

  var body: some View {
    GeometryReader { bounds in
      switch layout {
      case .horizontal:
        HorizontalPanel(searchFocused: $searchFocused, query: $query, width: bounds.size.width, edit: edit)
      case .vertical:
        VerticalPanel(searchFocused: $searchFocused, query: $query, width: bounds.size.width, edit: edit)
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
        state.preview.enableAutoOpen()
        state.preview.resetAutoOpenSuppression()
        state.preview.startAutoOpen()
      } else {
        modifiers.flags = []
        state.navigator.hoverSelectionWhileKeyboardNavigating = nil
        state.preview.cancelAutoOpen()
      }
    }
    .onChange(of: state.history.items.first?.id) {
      guard phase == .active, !state.navigator.isMultiSelectInProgress else { return }
      if state.navigator.leadHistoryItem.map({ state.history.items.contains($0) }) != true {
        state.navigator.highlightFirst()
      }
    }
    .sheet(item: $editing, onDismiss: {
      state.isEditingItem = false
    }) { item in
      ItemEditorView(for: item)
    }
  }

  private func edit(_ item: HistoryItemDecorator) {
    state.isEditingItem = true
    editing = item
  }
}

/// Both layouts use the same selection, inspector and scroll-to-selection
/// behavior. Each supplies its own lazy scroll view for the available space.
struct HistoryViewport<HistoryList: View>: View {
  @Environment(AppState.self) private var state
  let width: CGFloat
  let edit: (HistoryItemDecorator) -> Void
  let list: (CGSize) -> HistoryList

  var body: some View {
    HStack(spacing: 0) {
      if !state.preview.isOpen || width >= 670 {
        history
      }
      if state.preview.isOpen {
        inspector
          .frame(width: width >= 670 ? min(width * 0.42, 460) : nil)
          .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  @ViewBuilder private var history: some View {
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
            .onChange(of: bounds.size) {
              // Opening the inspector takes space from the strip. Keep the
              // selected card visible in the remaining viewport.
              if state.preview.isOpen {
                state.navigator.scrollTarget = state.navigator.leadSelection
              }
            }
            .task(id: state.navigator.scrollTarget) {
              guard let id = state.navigator.scrollTarget else { return }
              await Task.yield()
              guard !Task.isCancelled, state.navigator.scrollTarget == id else { return }
              proxy.scrollTo(id, anchor: state.preview.isOpen ? .center : nil)
              state.navigator.scrollTarget = nil
            }
        }
      }
      .onMouseMove { state.navigator.isKeyboardNavigating = false }
    }
  }

  private var inspector: some View {
    VStack(spacing: 8) {
      HStack {
        Button {
          state.preview.togglePreview()
        } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Close preview"))
        .accessibilityIdentifier("card-close-preview")
        ToolbarView(edit: edit)
      }
      if let item = state.navigator.leadHistoryItem {
        PreviewItemView(item: item).id(item.id)
      }
    }
    .padding(12)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    .padding(.horizontal, 12)
  }
}

struct CardFooter: View {
  @Environment(AppState.self) private var state
  @Default(.ignoreEvents) private var paused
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
        if paused {
          Label("Paused", systemImage: "pause.circle.fill").foregroundStyle(.orange)
        } else if state.history.items.count == 1 {
          Text("1 item")
        } else {
          Text("\(state.history.items.count) items").monospacedDigit()
        }
        Spacer(minLength: 0)
        if showsShortcutHints {
          Text(Defaults[.pasteByDefault] ? "↩ Paste    ⌥↩ Copy" : "↩ Copy    ⌥↩ Paste")
          Divider().frame(height: 12)
        }
        if batchEnabled {
          iconButton("Select multiple", symbol: "checklist") {
            state.navigator.isManualMultiSelect = true
          }
        }
        if typingEnabled {
          iconButton("Type text", symbol: "keyboard") { state.typeSelection(state.navigator.selection.items) }
        }
        iconButton("Show preview", symbol: "sidebar.right") { state.preview.togglePreview() }
          .accessibilityIdentifier("card-preview")
      }
    }
    .foregroundStyle(.secondary)
    .font(.subheadline)
    .controlSize(.small)
    .padding(.top, 3)
    .frame(height: 29)
    .excludeFromWindowMovableByBackground()
  }

  private func iconButton(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol).frame(width: 24, height: 23).font(.callout).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(title))
    .help(Text(title))
    .disabled(state.navigator.selection.isEmpty)
  }
}
