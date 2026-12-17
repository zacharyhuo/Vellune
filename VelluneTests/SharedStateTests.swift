import AppKit
import Testing
@testable import Vellune

@Suite(.serialized)
enum SharedStateTests {}

@MainActor
func historyItem(_ text: String?, persisted: Bool = true) -> HistoryItem {
  historyItem(text?.data(using: .utf8), .string, persisted: persisted)
}

@MainActor
func historyItem(_ data: Data?, _ type: NSPasteboard.PasteboardType, persisted: Bool = true) -> HistoryItem {
  historyItem(contents: [HistoryItemContent(type: type.rawValue, value: data)], persisted: persisted)
}

@MainActor
func historyItem(_ image: NSImage) -> HistoryItem {
  historyItem(image.tiffRepresentation, .tiff)
}

@MainActor
func historyItem(_ url: URL) -> HistoryItem {
  historyItem(contents: [
    HistoryItemContent(type: NSPasteboard.PasteboardType.fileURL.rawValue, value: url.dataRepresentation),
    HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue, value: Data(url.lastPathComponent.utf8))
  ])
}

@MainActor
private func historyItem(contents: [HistoryItemContent], persisted: Bool = true) -> HistoryItem {
  let item = HistoryItem()
  if persisted { Storage.shared.context.insert(item) }
  item.contents = contents
  item.title = item.generateTitle()
  return item
}
