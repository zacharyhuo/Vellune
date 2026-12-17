import Defaults
import SwiftHEXColors
import SwiftUI

extension ClipKind {
  var symbol: String {
    switch self {
    case .text: "text.alignleft"
    case .image: "photo"
    case .file: "doc"
    case .link: "link"
    case .color: "eyedropper"
    }
  }

  var label: LocalizedStringKey {
    switch self {
    case .text: "Text"
    case .image: "Image"
    case .file: "File"
    case .link: "Link"
    case .color: "Color"
    }
  }
}

struct HistoryCard: View {
  @Environment(AppState.self) private var state
  @Default(.typingEnabled) private var typingEnabled
  @Default(.batchEnabled) private var batchEnabled
  @State private var confirmingIgnore = false
  let item: HistoryItemDecorator
  let layout: PanelLayout
  let edit: () -> Void

  private var ignorableSource: String? {
    guard let source = item.item.application, !source.isEmpty, source != Bundle.main.bundleIdentifier,
          !item.item.universalClipboard else { return nil }
    let policy = CapturePolicy(applications: Set(Defaults[.ignoredApps]),
                               allowList: Defaults[.ignoreAllAppsExceptListed])
    return policy.permits(foreground: source, declared: nil) ? source : nil
  }

  var body: some View {
    let kind = item.kind
    Button(action: select) {
      switch layout {
      case .horizontal:
        HorizontalCardContent(item: item, kind: kind)
      case .vertical:
        VerticalCardContent(item: item, kind: kind)
      }
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: item.accessibilityLabel))
    .accessibilityValue(Text("\(Text(kind.label)) \(Text(item.item.lastCopiedAt, style: .relative))"))
    .accessibilityAddTraits(item.isSelected ? .isSelected : [])
    .accessibilityIdentifier("history-card")
    .accessibilityAction(named: Text(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action")) {
      state.history.togglePin(item)
    }
    .accessibilityAction(named: Text("history_item_delete_action")) { delete() }
    .contextMenu { menu }
    .confirmationDialog("Ignore future copies from \(item.sourceName)?", isPresented: $confirmingIgnore,
                        titleVisibility: .visible) {
      Button("Ignore this app") {
        guard let source = ignorableSource else { return }
        Defaults[.ignoredApps] = CapturePolicy.excluding(source, from: Defaults[.ignoredApps],
                                                       allowList: Defaults[.ignoreAllAppsExceptListed])
      }
      .accessibilityIdentifier("ignore-confirm")
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Existing history will remain. Review the app list in Settings → Ignore.")
    }
    .hoverSelectionId(item.id)
    .excludeFromWindowMovableByBackground()
  }

  static func color(_ text: String) -> NSColor? {
    NSColor(hexString: text.trimmingCharacters(in: .whitespacesAndNewlines))
  }

  private func select() {
    let flags = NSEvent.ModifierFlags.currentModifierFlags
    let navigator = state.navigator
    if batchEnabled && (flags.contains(.command) || navigator.isManualMultiSelect) {
      navigator.addToSelection(item: item)
    } else if batchEnabled, flags == .shift, let from = navigator.leadHistoryItem {
      navigator.extendSelection(from: from, to: item, isRange: true)
    } else {
      state.history.select(item, flags: flags)
    }
  }

  private func delete() {
    state.navigator.select(item: item)
    state.deleteSelection()
  }

  @ViewBuilder private var menu: some View {
    Button("Copy") { state.history.select(item, flags: HistoryItemAction.copy.modifierFlags) }
    Button("Paste") { state.history.select(item, flags: HistoryItemAction.paste.modifierFlags) }
    Button("Paste as plain text") {
      state.history.select(item, flags: HistoryItemAction.pasteWithoutFormatting.modifierFlags)
    }
    if typingEnabled, item.kind != .image, item.kind != .file {
      Button("Type text") { state.typeSelection([item]) }
    }
    if batchEnabled {
      Button("Select for batch") {
        state.navigator.select(item: item)
        state.navigator.isManualMultiSelect = true
      }
    }
    Divider()
    Button(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action") { state.history.togglePin(item) }
    Button("Show preview") {
      state.navigator.select(item: item)
      if !state.preview.isOpen { state.preview.togglePreview() }
    }
    Button("Edit…", action: edit)
    if item.isPinned && state.history.canReorderPins,
       let index = state.history.pinnedItems.firstIndex(of: item) {
      Button("Move pin earlier") { state.history.movePin(from: IndexSet(integer: index), to: index - 1) }
        .disabled(index == 0)
      Button("Move pin later") { state.history.movePin(from: IndexSet(integer: index), to: index + 2) }
        .disabled(index + 1 == state.history.pinnedItems.count)
    }
    Divider()
    if ignorableSource != nil {
      Button("Ignore copies from this app…") { confirmingIgnore = true }
    }
    Button("Delete", role: .destructive, action: delete)
  }
}

struct HistoryCardBadge: View {
  @Environment(ModifierFlags.self) private var modifiers
  let item: HistoryItemDecorator

  private var shortcut: KeyShortcut? {
    item.shortcuts.first { $0.modifierFlags == modifiers.flags } ?? item.shortcuts.first
  }

  var body: some View {
    if let index = item.multiSelectionIndex {
      Text("\(index + 1)")
        .font(.caption.weight(.bold))
        .foregroundStyle(.white)
        .frame(width: 21, height: 21)
        .background(.tint, in: Circle())
    } else if let shortcut {
      KeyboardShortcutView(shortcut: shortcut)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
    }
  }
}
