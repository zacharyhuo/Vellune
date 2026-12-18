import AppKit.NSWorkspace
import Defaults
import Foundation
import Observation
import Sauce

@Observable
final class HistoryItemDecorator: Identifiable, Hashable {
  private static let previewMaxParagraphSize = 10_000

  static func == (lhs: HistoryItemDecorator, rhs: HistoryItemDecorator) -> Bool {
    return lhs.id == rhs.id
  }

  let id = UUID()

  var title: String { item.title }
  var attributedTitle: AttributedString?

  var selectionIndex: Int = -1
  var isSelected: Bool {
    return selectionIndex != -1
  }
  var shortcuts: [KeyShortcut] = []

  var application: String? {
    item.universalClipboard ? "iCloud" : applicationImage.displayName
  }

  var sourceName: String {
    application ?? item.application ?? AppLanguage.text("Unknown app")
  }

  var kind: ClipKind {
    let types = item.contents.map { NSPasteboard.PasteboardType($0.type) }
    let universalImage = item.universalClipboardImage
    let image = universalImage || types.contains { StorageType.images.types.contains($0) }
    let file = types.contains(.fileURL) && !universalImage && !item.fileURLs.isEmpty
    return ClipKind.classify(hasFiles: file, hasImage: image, text: title)
  }

  var supportsTyping: Bool {
    switch kind {
    case .file, .image: false
    case .text, .link, .color: true
    }
  }

  var hasImage: Bool { kind == .image }
  var hasFileURLs: Bool { !item.fileURLs.isEmpty }
  var hasPlainText: Bool { item.text != nil }
  var hasRichText: Bool { item.rtfData != nil || item.htmlData != nil }

  var imageDetails: ClipboardImage.Details?
  private(set) var previewText = SizedString("")
  let applicationImage: ApplicationImage

  var text: String { previewText.string.shortened(to: 10_000) }

  var isPinned: Bool { item.pin != nil }
  var isUnpinned: Bool { item.pin == nil }

  func hash(into hasher: inout Hasher) {
    // Equality uses identity. SwiftUI observes title and search highlights
    // directly. Mutating a selection must not change a Set or Dictionary key.
    hasher.combine(id)
  }

  let item: HistoryItem

  var multiSelectionIndex: Int? {
    guard selectionIndex >= 0, AppState.shared.navigator.isMultiSelectInProgress else {
      return nil
    }
    return selectionIndex
  }

  // Describe the complete item independently of its potentially truncated visual content.
  var accessibilityLabel: String {
    var parts: [String] = []
    if let size = imageDetails {
      parts.append(
        String(
          format: AppLanguage.text("history_item_image_accessibility_label_no_app"),
          size.width,
          size.height
        )
      )
    } else if hasImage {
      parts.append(AppLanguage.text("history_item_image_accessibility_generic"))
    } else {
      parts.append(title.shortened(to: 180))
    }
    if hasImage && !title.isEmpty { parts.append(title.shortened(to: 180)) }
    parts.append(sourceName)
    if isPinned {
      parts.append(AppLanguage.text("history_item_pinned_accessibility_value"))
    }
    if let index = multiSelectionIndex {
      parts.append(
        String(
          format: AppLanguage.text("history_item_selected_accessibility_value"),
          index + 1,
          AppState.shared.navigator.selection.count
        )
      )
    }
    return parts.joined(separator: ", ")
  }

  init(_ item: HistoryItem, shortcuts: [KeyShortcut] = []) {
    self.item = item
    self.shortcuts = shortcuts
    self.applicationImage = ApplicationImageCache.shared.getImage(item: item)

    synchronizeItemPin()
    synchronizeItemText()
  }

  func highlight(_ query: String, _ ranges: [Range<String.Index>]) {
    guard !query.isEmpty, !title.isEmpty else {
      attributedTitle = nil
      return
    }

    var attributedString = AttributedString(title.shortened(to: 500))
    for range in ranges {
      if let lowerBound = AttributedString.Index(range.lowerBound, within: attributedString),
         let upperBound = AttributedString.Index(range.upperBound, within: attributedString) {
        switch Defaults[.highlightMatch] {
        case .bold:
          attributedString[lowerBound..<upperBound].inlinePresentationIntent = .stronglyEmphasized
        case .italic:
          attributedString[lowerBound..<upperBound].inlinePresentationIntent = .emphasized
        case .underline:
          attributedString[lowerBound..<upperBound].underlineStyle = .single
        case .color:
          attributedString[lowerBound..<upperBound].backgroundColor = .findHighlightColor
          attributedString[lowerBound..<upperBound].foregroundColor = .black
        }
      }
    }

    attributedTitle = attributedString
  }

  private func synchronizeItemPin() {
    _ = withObservationTracking {
      item.pin
    } onChange: { [weak self] in
      DispatchQueue.main.async {
        guard let self else { return }
        if let pin = self.item.pin {
          self.shortcuts = KeyShortcut.create(character: pin)
        }
        // History assigns numeric shortcuts when unpinning. Preserve them when
        // this observation callback runs after the history has been updated.
        self.synchronizeItemPin()
      }
    }
  }

  private func synchronizeItemText() {
    previewText = withObservationTracking {
      SizedString(item.previewableText, maxParagraphBytes: Self.previewMaxParagraphSize)
    } onChange: { [weak self] in
      DispatchQueue.main.async { [weak self] in
        self?.synchronizeItemText()
      }
    }
  }
}
