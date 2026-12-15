import Defaults
import SwiftUI

struct CardPanel: View {
  @Environment(AppState.self) private var state
  @Environment(ModifierFlags.self) private var modifiers
  @Environment(\.scenePhase) private var phase
  @FocusState.Binding var searchFocused: Bool
  @Binding var query: String
  @Default(.placement) private var placement
  @Default(.showFooter) private var showFooter
  @State private var editing: HistoryItemDecorator?

  var body: some View {
    GeometryReader { bounds in
      VStack(spacing: 0) {
        CardHeader(searchFocused: $searchFocused, query: $query, width: bounds.size.width)
        HStack(spacing: 0) {
          if !state.preview.state.isOpen || bounds.size.width >= 670 {
            history
          }
          if state.preview.state.isOpen {
            inspector
              .frame(width: bounds.size.width >= 670 ? min(bounds.size.width * 0.42, 460) : nil)
              .transition(.opacity)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        if showFooter || state.navigator.isMultiSelectInProgress || Storage.shared.writeFailed || Storage.shared.cleanupPending {
          CardFooter(width: bounds.size.width)
        }
      }
      .padding(.bottom, 8)
    }
    .onChange(of: phase, initial: true) {
      state.navigator.isKeyboardNavigating = true
      if phase == .active {
        searchFocused = true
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

  @ViewBuilder private var history: some View {
    if state.history.items.isEmpty {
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
          ScrollView(placement.isVertical ? .vertical : .horizontal) {
            if placement.isVertical {
              LazyVStack(spacing: 12) {
                cards(width: nil, height: min(max(bounds.size.width * 0.58, 166), 270))
              }
              .padding(.horizontal, 14)
              .padding(.vertical, 5)
            } else {
              LazyHStack(spacing: 12) {
                cards(width: min(max(bounds.size.height * 1.07, 220), 340), height: bounds.size.height - 10)
              }
              .padding(.horizontal, 14)
            }
          }
          .scrollIndicators(.never)
          .scrollContentBackground(.hidden)
          .accessibilityIdentifier("card-history")
          .onChange(of: bounds.size) {
            // Opening the inspector takes space from the strip. Keep the
            // selected card visible in the remaining viewport.
            if state.preview.state.isOpen {
              state.navigator.scrollTarget = state.navigator.leadSelection
            }
          }
          .task(id: state.navigator.scrollTarget) {
            guard let id = state.navigator.scrollTarget else { return }
            await Task.yield()
            guard !Task.isCancelled, state.navigator.scrollTarget == id else { return }
            proxy.scrollTo(id, anchor: state.preview.state.isOpen ? .center : nil)
            state.navigator.scrollTarget = nil
          }
        }
      }
      .onMouseMove { state.navigator.isKeyboardNavigating = false }
    }
  }

  private func cards(width: CGFloat?, height: CGFloat) -> some View {
    ForEach(state.history.items) { item in
      HistoryCard(item: item) {
        state.isEditingItem = true
        editing = item
      }
      .frame(width: width, height: max(110, height))
      .id(item.id)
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
        ToolbarView()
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

private struct CardFooter: View {
  @Environment(AppState.self) private var state
  @Default(.ignoreEvents) private var paused
  @Default(.batchEnabled) private var batchEnabled
  @Default(.typingEnabled) private var typingEnabled
  let width: CGFloat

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
        if width > 680 {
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
    .padding(.horizontal, 20)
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
