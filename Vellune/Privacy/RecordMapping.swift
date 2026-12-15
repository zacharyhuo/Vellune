import SwiftData
import Foundation

@MainActor
extension HistoryItem {
  var record: ClipRecord {
    ClipRecord(
      id: recordID, application: application, firstCopiedAt: firstCopiedAt, lastCopiedAt: lastCopiedAt,
      numberOfCopies: numberOfCopies, pin: pin, title: title,
      contents: contents.map { ClipRecord.Content(type: $0.type, value: $0.value) }
    )
  }

  static func insert(_ record: ClipRecord, into context: ModelContext) -> HistoryItem {
    let item = HistoryItem()
    context.insert(item)
    item.recordID = record.id
    item.application = record.application
    item.firstCopiedAt = record.firstCopiedAt
    item.lastCopiedAt = record.lastCopiedAt
    item.numberOfCopies = record.numberOfCopies
    item.pin = record.pin
    item.title = record.title
    item.contents = record.contents.map { HistoryItemContent(type: $0.type, value: $0.value) }
    return item
  }
}
