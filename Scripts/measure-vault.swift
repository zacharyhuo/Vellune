// Measure the encrypted store in isolation with synthetic records. Secret
// writes go to memory. Count actual encrypted file writes separately.
import Dispatch
import Foundation

private final class MemoryStore: VaultKeyStore, @unchecked Sendable {
  private let lock = NSLock()
  private var key: Data?
  private var count = 0
  private var lookups = 0

  var writes: Int { lock.withLock { count } }
  var reads: Int { lock.withLock { lookups } }
  func read(allowingInteraction: Bool) -> Data? {
    precondition(!allowingInteraction, "Unexpected interactive key request")
    return lock.withLock {
      lookups += 1
      return key
    }
  }
  func create(_ bytes: Data) {
    lock.withLock {
      precondition(key == nil, "Unexpected Keychain write")
      key = bytes
    }
  }
  func writeFile(_ bytes: Data, to url: URL) throws {
    try bytes.write(to: url, options: .atomic)
    lock.withLock { count += 1 }
  }
  func remove() { lock.withLock { key = nil } }
  var hasKey: Bool { lock.withLock { key != nil } }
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
      let vault = HistoryVault(keyStore: store, directory: root, writeFile: store.writeFile)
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
      let reads = store.reads
      let reopen = DispatchTime.now()
      let restored = try await HistoryVault(keyStore: store, directory: root).load()
      let loadTime = elapsed(since: reopen)
      precondition(restored == records)
      let objects = try files.contentsOfDirectory(atPath: root.path)
      precondition(objects.count == count + 1)
      precondition(store.hasKey && store.reads - reads == 1)
      changes.sort()
      repeated.sort()
      print("\(count) records, \((count + 19) / 20) MiB of attachments, 300 edits, 300 repeated saves, 1 key read")
      print(String(format: "Migration and verification %.2f ms, reopen %.2f ms", initialization, loadTime))
      print(String(format: "Edit p50 %.3f ms, p95 %.3f ms, identical save p50 %.3f ms",
                   changes[149], changes[284], repeated[149]))
      try await vault.destroy()
      precondition(!store.hasKey && !files.fileExists(atPath: root.path))
    }
  }
}
