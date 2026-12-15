// Measure the encrypted store in isolation with synthetic records. Secret
// writes go to memory, so this deliberately excludes login Keychain latency.
import Dispatch
import Foundation

private final class MemoryStore: SecretStore, @unchecked Sendable {
  private let lock = NSLock()
  private var values: [String: Data] = [:]
  private var count = 0

  var writes: Int { lock.withLock { count } }
  func get(_ account: String) -> Data? { lock.withLock { values[account] } }
  func put(_ bytes: Data, for account: String) {
    lock.withLock {
      count += 1
      values[account] = bytes
    }
  }
  func remove(_ account: String) { _ = lock.withLock { values.removeValue(forKey: account) } }
  func accounts() -> [String] { lock.withLock { Array(values.keys) } }
}

@main
struct MeasureVault {
  private static func elapsed(since start: DispatchTime) -> Double {
    Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
  }

  private static func fixture(_ number: Int) -> ClipRecord {
    let note = "Vellune \(number) 中文与 Unicode 👩‍💻"
    var contents: [ClipRecord.Content] = [.init(type: "public.utf8-plain-text", value: Data(note.utf8))]
    if number.isMultiple(of: 20) {
      let bytes = Data(repeating: UInt8(number % 255), count: 1024 * 1024)
      contents.append(.init(type: "public.data", value: bytes))
    }
    return ClipRecord(id: UUID(), application: "sample", firstCopiedAt: .now, lastCopiedAt: .now,
                      numberOfCopies: 1, pin: nil, title: note, contents: contents)
  }

  static func main() async throws {
    for count in [200, 999] {
      let files = FileManager.default
      let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? files.removeItem(at: root) }
      let store = MemoryStore()
      let vault = HistoryVault(secrets: store, directory: root)
      var records = (0..<count).map(fixture)
      let start = DispatchTime.now()
      try await vault.initialize(with: records)
      let initialization = elapsed(since: start)
      var changes: [Double] = []
      var repeated: [Double] = []
      for i in 0..<300 {
        // Edit one small record. Every twentieth entry is a 1 MiB attachment.
        let index = i % (count - 1) + 1
        let target = index.isMultiple(of: 20) ? index + 1 : index
        let writes = store.writes
        records[target].numberOfCopies += 1
        let edit = DispatchTime.now()
        try await vault.save(records)
        changes.append(elapsed(since: edit))
        precondition(store.writes == writes + 2, "Expected one object and the index")
        let repeatSave = DispatchTime.now()
        try await vault.save(records)
        repeated.append(elapsed(since: repeatSave))
        precondition(store.writes == writes + 2, "Identical save wrote to the store")
      }
      let reopen = DispatchTime.now()
      let restored = try await HistoryVault(secrets: store, directory: root).load()
      let loadTime = elapsed(since: reopen)
      precondition(restored == records)
      let objects = try files.contentsOfDirectory(atPath: root.path)
      precondition(objects.count == ((count + 19) / 20) + 1)
      precondition(store.accounts().count == count + 1)
      changes.sort()
      repeated.sort()
      print("\(count) records, \(objects.count - 1) MiB of attachments, 300 edits, 300 repeated saves")
      print(String(format: "Migration and verification %.2f ms, reopen %.2f ms", initialization, loadTime))
      print(String(format: "Edit p50 %.3f ms, p95 %.3f ms, identical save p50 %.3f ms",
                   changes[149], changes[284], repeated[149]))
      try await vault.destroy()
      precondition(store.accounts().isEmpty && !files.fileExists(atPath: root.path))
    }
  }
}
