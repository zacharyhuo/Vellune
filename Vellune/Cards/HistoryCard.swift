import Defaults
import ImageIO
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
  @Environment(ModifierFlags.self) private var modifiers
  @Default(.showApplicationIcons) private var showApplicationIcons
  @Default(.showHexColorSwatch) private var showColor
  @Default(.typingEnabled) private var typingEnabled
  @Default(.batchEnabled) private var batchEnabled
  @State private var confirmingIgnore = false
  let item: HistoryItemDecorator
  let edit: () -> Void

  private var appName: String {
    item.application ?? item.item.application ?? String(localized: "Unknown app")
  }

  private var shortcut: KeyShortcut? {
    item.shortcuts.first { $0.isVisible(item.shortcuts, modifiers.flags) }
  }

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
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 7) {
          if showApplicationIcons {
            AppImageView(appImage: item.applicationImage, size: CGSize(width: 24, height: 24))
          }
          Text(verbatim: appName).font(.body.weight(.semibold)).lineLimit(1)
          Spacer(minLength: 2)
          if item.isPinned {
            Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.tint)
          }
          Text(item.item.lastCopiedAt, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
            .lineLimit(1).font(.subheadline).foregroundStyle(.secondary)
            .help(Text(item.item.lastCopiedAt, format: .dateTime))
        }
        preview(kind)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          .clipped()
        HStack(spacing: 6) {
          Label(kind.label, systemImage: kind.symbol).foregroundStyle(.secondary)
          Spacer(minLength: 0)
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
        .font(.subheadline.weight(.medium))
        .frame(height: 21)
      }
      .padding(14)
      .modifier(CardSurface(selected: item.isSelected))
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: [appName, item.title.shortened(to: 180)].joined(separator: ", ")))
    .accessibilityValue(Text(kind.label) + Text(" ") + Text(item.item.lastCopiedAt, style: .relative))
    .accessibilityAddTraits(item.isSelected ? .isSelected : [])
    .accessibilityIdentifier("history-card")
    .accessibilityAction(named: Text(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action")) {
      state.history.togglePin(item)
    }
    .accessibilityAction(named: Text("history_item_delete_action")) { delete() }
    .contextMenu { menu }
    .confirmationDialog("Ignore future copies from \(appName)?", isPresented: $confirmingIgnore,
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

  @ViewBuilder private func preview(_ kind: ClipKind) -> some View {
    switch kind {
    case .image:
      CardThumbnail(item: item)
    case .color where showColor:
      if let color = NSColor(hexString: item.title.trimmingCharacters(in: .whitespacesAndNewlines)) {
        VStack(alignment: .leading, spacing: 8) {
          RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: color))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.12)) }
          Text(verbatim: item.title).font(.system(.body, design: .monospaced))
        }
      } else {
        textPreview
      }
    case .link:
      VStack(alignment: .leading, spacing: 6) {
        if let host = URL(string: item.title)?.host {
          Label {
            Text(verbatim: host).lineLimit(1).truncationMode(.middle)
          } icon: {
            Image(systemName: "globe")
          }
          .font(.headline).foregroundStyle(.tint)
        }
        textPreview
      }
    case .file:
      VStack(alignment: .leading, spacing: 6) {
        ForEach(Array(item.item.fileURLs.prefix(4).enumerated()), id: \.offset) { _, url in
          Label {
            Text(verbatim: url.lastPathComponent).lineLimit(1).truncationMode(.middle)
          } icon: {
            Image(systemName: "doc.fill").foregroundStyle(.secondary)
          }
        }
        if item.item.fileURLs.count > 4 {
          Text("+\(item.item.fileURLs.count - 4)").foregroundStyle(.secondary)
        }
      }
    default:
      textPreview
    }
  }

  private var textPreview: some View {
    Group {
      if let text = item.attributedTitle, !state.history.searchQuery.isEmpty {
        Text(text)
      } else {
        Text(verbatim: item.title.shortened(to: 600).removingScalarsUnsafeForTitleLayout())
      }
    }
    .font(.system(size: 15))
    .lineSpacing(3)
    .multilineTextAlignment(.leading)
    .lineLimit(12)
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
      if !state.preview.state.isOpen { state.preview.togglePreview() }
    }
    Button("Edit…", action: edit)
    if item.isPinned && state.history.category == .all && state.history.searchQuery.isEmpty,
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

private struct CardThumbnail: View {
  let item: HistoryItemDecorator
  @State private var thumbnail: CGImage?
  @State private var failed = false

  var body: some View {
    ZStack {
      Color.secondary.opacity(0.06)
      if let thumbnail {
        Image(decorative: thumbnail, scale: 1).resizable().scaledToFit()
      } else if failed {
        Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary)
      } else {
        ProgressView().controlSize(.small)
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .task(id: item.id) {
      guard thumbnail == nil, !failed else { return }
      guard let data = item.item.imageData else { failed = true; return }
      let image = await Self.decode(data)
      guard !Task.isCancelled else { return }
      thumbnail = image
      failed = image == nil
    }
  }

  @concurrent
  private static func decode(_ data: Data) async -> CGImage? {
    guard !Task.isCancelled, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: 640
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }
}
