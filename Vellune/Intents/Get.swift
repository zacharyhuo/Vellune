import Foundation
import ImageIO
import UniformTypeIdentifiers
import AppIntents

private nonisolated struct ItemContents: Sendable {
  let text: String?
  let html: Data?
  let file: URL?
  let image: Data?
  let rtf: Data?
}

struct Get: AppIntent, CustomIntentMigratedAppIntent {
  static let intentClassName = "GetIntent"

  static let title: LocalizedStringResource = "Get Item from Clipboard History"
  static let description = IntentDescription("""
  Gets an item from Vellune clipboard history.
  The returned item can be used to access its plain/rich/HTML text, image contents or file location.
  """)

  @Parameter(title: "Selected", default: true)
  var selected: Bool

  @Parameter(title: "Number", default: 1)
  var number: Int

  static var parameterSummary: some ParameterSummary {
    When(\.$selected, .equalTo, false) {
      Summary {
        \.$number
        \.$selected
      }
    } otherwise: {
      Summary {
        \.$selected
      }
    }
  }

  func perform() async throws -> some IntentResult & ReturnsValue<HistoryItemAppEntity> {
    try await HistoryAccess.shared.authorizeIntent()
    let contents = try await MainActor.run { () -> ItemContents in
      let item: HistoryItem
      if selected {
        guard let first = AppState.shared.navigator.selection.first else { throw AppIntentError.notFound }
        item = first.item
      } else {
        item = try AppState.shared.history.itemForIntent(number: number).item
      }

      return ItemContents(
        text: item.text,
        html: item.htmlData,
        file: item.fileURLs.first,
        image: item.imageData,
        rtf: item.rtfData
      )
    }

    let intentItem = HistoryItemAppEntity()
    intentItem.text = contents.text

    if let html = contents.html {
      intentItem.html = String(data: html, encoding: .utf8)
    }

    if let fileURL = contents.file {
      intentItem.file = fileURL
    }

    if let imageData = contents.image {
      let source = CGImageSourceCreateWithData(imageData as CFData, nil)
      let type = source.flatMap { CGImageSourceGetType($0) }.flatMap { UTType($0 as String) } ?? .image
      let suffix = type.preferredFilenameExtension ?? "image"
      intentItem.image = IntentFile(data: imageData, filename: "Vellune." + suffix, type: type)
    }

    if let rtf = contents.rtf {
      intentItem.richText = String(data: rtf, encoding: .utf8)
    }

    return .result(value: intentItem)
  }
}
