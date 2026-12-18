import SwiftUI

/// Actions are bound to the item being shown, even while the pointer crosses
/// other cards. Editing is presented by the main panel so it can take focus.
struct ToolbarView: View {
  @Environment(AppState.self) private var state
  let item: HistoryItemDecorator
  @State private var extracting = false
  @State private var feedback: LocalizedStringKey?

  var body: some View {
    HStack(spacing: 4) {
      action("card-close-preview", symbol: "xmark", label: Text("Close preview")) {
        state.preview.reset()
      }
      if let feedback {
        Text(feedback).font(.callout).lineLimit(1)
      } else {
        Text(item.kind.label).font(.headline)
      }
      Spacer(minLength: 0)
      if item.hasImage {
        action("copy-extracted-text", symbol: "text.viewfinder",
               label: Text("CopyExtractedText", tableName: "PreviewItemView")) {
          extracting = true
        }
        .disabled(extracting)
      }
      action("preview-pin", symbol: item.isPinned ? "pin.slash.fill" : "pin",
             label: panelCommandHelp(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action",
                                     command: .pin)) {
        state.history.togglePin(item)
      }
      action("edit-item", symbol: "pencil", label: Text("EditItem", tableName: "PreviewItemView")) {
        state.edit(item)
      }
      action("preview-delete", symbol: "trash", label: panelCommandHelp("Delete", command: .delete)) {
        guard item == state.navigator.leadHistoryItem else { return }
        state.preview.reset()
        state.deleteSelection()
      }
    }
    .task(id: extracting) {
      guard extracting else { return }
      feedback = "Extracting text…"
      let text = await item.item.extractImageText()
      guard !Task.isCancelled, state.navigator.leadHistoryItem == item else { return }
      if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        feedback = Clipboard.shared.copyInVellune(text) ? "Text copied" : "Could not copy text"
      } else {
        feedback = "No text found"
      }
      try? await Task.sleep(for: .seconds(1.5))
      feedback = nil
      extracting = false
    }
  }

  private func action(_ id: String, symbol: String, label: Text, perform: @escaping () -> Void) -> some View {
    Button(action: perform) {
      Image(systemName: symbol)
        .frame(width: 28, height: 28)
        .contentShape(Circle())
    }
    .buttonStyle(.borderless)
    .accessibilityLabel(label)
    .accessibilityIdentifier(id)
    .help(label)
  }
}
