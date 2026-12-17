import AppIntents

extension History {
  // Shortcuts numbers the visible items from one, in the panel's current order.
  func itemForIntent(number: Int) throws -> HistoryItemDecorator {
    let visible = items
    guard number > 0, number <= visible.count else { throw AppIntentError.notFound }
    return visible[number - 1]
  }
}

struct HistoryItemAppEntity: TransientAppEntity {
  static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Clipboard item")

  @Property(title: "File")
  var file: URL?

  @Property(title: "HTML")
  var html: String?

  @Property(title: "Image")
  var image: IntentFile?

  @Property(title: "Rich Text")
  var richText: String?

  @Property(title: "Text")
  var text: String?

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "Clipboard item")
  }
}
