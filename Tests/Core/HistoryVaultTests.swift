import Foundation
import Testing
@testable import VelluneCore

private enum Fault: Error { case unavailable }

private final class TestStore: SecretStore, @unchecked Sendable {
  private let lock = NSLock()
  private var storage: [String: Data] = [:]
  private var readFailure = false
  private var failIndex = false
  private var duplicateFirstObject = false
  private var writeCount = 0
  private var readCount = 0

  func failReads() { lock.withLock { readFailure = true } }
  func failNextCommit() { lock.withLock { failIndex = true } }
  func repeatFirstObject() { lock.withLock { duplicateFirstObject = true } }
  var reads: Int { lock.withLock { readCount } }
  var writes: Int { lock.withLock { writeCount } }
  func get(_ account: String) throws -> Data? {
    try lock.withLock {
      readCount += 1
      if readFailure { throw Fault.unavailable }
      return storage[account]
    }
  }

  func put(_ data: Data, for account: String) throws {
    try lock.withLock {
      if failIndex && account == "history-v1" {
        failIndex = false
        throw Fault.unavailable
      }
      writeCount += 1
      if duplicateFirstObject, account != "history-v1", let first = storage.values.first {
        storage[account] = first
      } else {
        storage[account] = data
      }
    }
  }

  func remove(_ account: String) { _ = lock.withLock { storage.removeValue(forKey: account) } }
  func accounts() -> [String] { lock.withLock { Array(storage.keys) } }
}

private struct Fixture {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let store = TestStore()
  var vault: HistoryVault { HistoryVault(secrets: store, directory: directory) }

  func clean() { try? FileManager.default.removeItem(at: directory) }
  func files() throws -> [URL] {
    try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
  }

  func record(_ text: String, bytes: Int = 0) -> ClipRecord {
    let date = Date(timeIntervalSinceReferenceDate: 801_001_000)
    var contents: [ClipRecord.Content] = [
      .init(type: "public.utf8-plain-text", value: Data(text.utf8)),
      .init(type: "optional", value: nil)
    ]
    if bytes > 0 { contents.append(.init(type: "public.png", value: Data(repeating: 77, count: bytes))) }
    return ClipRecord(id: UUID(), application: "Example.app", firstCopiedAt: date,
                      lastCopiedAt: date + 12, numberOfCopies: 4, pin: "q", title: text, contents: contents)
  }
}

@Test func reopeningAtCapacityReadsOneSecretAndEditsNeverAskAgain() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  var records = (0..<999).map { fixture.record("clip-\($0)", bytes: $0 == 0 ? 16_000 : 0) }
  try await fixture.vault.initialize(with: records)
  let vault = fixture.vault
  let reads = fixture.store.reads
  let writes = fixture.store.writes
  let restored = try await vault.load()
  #expect(restored == records)
  #expect(fixture.store.reads - reads == 1)
  #expect(fixture.store.accounts().count == 1)

  records[1].pin = nil
  records.removeLast()
  try await vault.save(records)
  try await vault.save(records)
  #expect(fixture.store.reads - reads == 1)
  #expect(fixture.store.writes == writes)
  #expect(try await fixture.vault.load() == records)
}

@Test func smallHistoryLivesInKeychainOnly() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("私人文字"), fixture.record("✈️")]
  try await fixture.vault.initialize(with: records)
  #expect(try fixture.files().isEmpty)
  #expect(fixture.store.accounts().count == 3)
  let reopened = fixture.vault
  let restored = try await reopened.load()
  #expect(restored == records)
  let oldWrites = fixture.store.writes
  try await reopened.save(records)
  #expect(fixture.store.writes == oldWrites)
  var edited = records[0]
  edited.pin = nil
  try await reopened.save([records[1], edited])
  #expect(fixture.store.writes == oldWrites + 2)
  #expect(fixture.store.accounts().count == 3)
  let reordered = try await fixture.vault.load()
  #expect(reordered == [records[1], edited])
}

@Test func migrationVerifiesEveryRecordBeforeAcceptingWrites() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("First"), fixture.record("Second")]
  let vault = fixture.vault
  // Both returned objects decode successfully, but the second is wrong.
  fixture.store.repeatFirstObject()
  await #expect(throws: HistoryVault.Failure.verificationFailed) {
    try await vault.initialize(with: records)
  }
  await #expect(throws: HistoryVault.Failure.notLoaded) {
    try await vault.save(records)
  }
}

@Test func largeObjectsAreSealedAndAuthenticated() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let secret = "unique-private-existing-clipboard"
  let records = [fixture.record(secret, bytes: 256_000)]
  try await fixture.vault.initialize(with: records)
  let file = try #require(fixture.files().first)
  var bytes = try Data(contentsOf: file)
  #expect(bytes.range(of: Data(secret.utf8)) == nil)
  #expect(bytes.range(of: Data(repeating: 77, count: 64)) == nil)
  #expect(!file.lastPathComponent.contains(secret))
  bytes[bytes.endIndex - 1] ^= 0x01
  try bytes.write(to: file)
  let reopened = fixture.vault
  await #expect(throws: (any Error).self) { try await reopened.load() }
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await reopened.save([]) }
  #expect(fixture.store.accounts().count == 2)
}

@Test func failedIndexSwapLeavesPriorHistoryIntact() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  let original = [fixture.record("original", bytes: 10_000)]
  try await vault.initialize(with: original)
  let oldIDs = Set(fixture.store.accounts())
  let files = try fixture.files()
  fixture.store.failNextCommit()
  await #expect(throws: Fault.unavailable) {
    try await vault.save([fixture.record("replacement", bytes: 40_000)])
  }
  #expect(Set(fixture.store.accounts()) == oldIDs)
  #expect(try fixture.files() == files)
  let restored = try await fixture.vault.load()
  #expect(restored == original)
}

@Test func inaccessibleOrIncompleteKeychainDoesNotResetHistory() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let entry = fixture.record("private")
  let vault = fixture.vault
  await #expect(throws: HistoryVault.Failure.missing) { try await vault.load() }
  try await vault.initialize(with: [entry])
  await #expect(throws: HistoryVault.Failure.alreadyExists) { try await fixture.vault.initialize(with: []) }
  await #expect(throws: HistoryVault.Failure.invalidRecord) { try await vault.save([entry, entry]) }
  let recordAccount = try #require(fixture.store.accounts().first(where: { $0 != "history-v1" }))
  fixture.store.remove(recordAccount)
  await #expect(throws: HistoryVault.Failure.missing) { try await vault.load() }
  fixture.store.failReads()
  await #expect(throws: Fault.unavailable) { try await vault.load() }
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await vault.save([]) }
  #expect(fixture.store.accounts() == ["history-v1"])
}

@Test func pruningAndDestroyRemoveAllRetiredObjects() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  let entries = (0..<200).map { fixture.record(String($0), bytes: $0 == 3 ? 4_000 : 0) }
  try await vault.initialize(with: entries)
  #expect(try fixture.files().count == 2) // encrypted index + one large clip
  try await vault.save([entries[7]])
  #expect(try fixture.files().isEmpty)
  #expect(fixture.store.accounts().count == 2)
  try await vault.save([])
  #expect(fixture.store.accounts() == ["history-v1"])
  try await vault.destroy()
  #expect(fixture.store.accounts().isEmpty)
  #expect(!FileManager.default.fileExists(atPath: fixture.directory.path))
}

@Test func interruptedWriteIsCollectedOnlyAfterValidLoad() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("kept")]
  try await fixture.vault.initialize(with: records)
  try fixture.store.put(Data("leftover".utf8), for: UUID().uuidString)
  try Data().write(to: fixture.directory.appendingPathComponent(UUID().uuidString))
  let restored = try await fixture.vault.load()
  #expect(restored == records)
  #expect(try fixture.files().isEmpty)
  #expect(fixture.store.accounts().count == 2)
}

@Test func migrationVerifiesMetadataAndDuplicateRepresentations() {
  let fixture = Fixture()
  var original = fixture.record("full representation")
  original.contents.append(original.contents[0])
  var reordered = original
  reordered.contents.swapAt(0, 1)
  #expect(ClipRecord.sameHistory([original], [reordered]))
  #expect(!ClipRecord.sameHistory([original, original], [original, original]))
  reordered.pin = nil
  #expect(!ClipRecord.sameHistory([original], [reordered]))
  reordered.pin = original.pin
  reordered.contents.removeLast()
  #expect(!ClipRecord.sameHistory([original], [reordered]))
  reordered.contents.append(.init(type: "optional", value: nil))
  #expect(!ClipRecord.sameHistory([original], [reordered]))
  reordered = original
  reordered.contents[1].value = Data()
  #expect(!ClipRecord.sameHistory([original], [reordered]))
}

@Test func failedLargeIndexUpdateDoesNotLeakStagedObjects() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  let kept = (0..<200).map { fixture.record("entry-\($0)") }
  try await vault.initialize(with: kept)
  let files = try Set(fixture.files())
  let accounts = Set(fixture.store.accounts())
  let next = kept.dropFirst() + [fixture.record("replacement", bytes: 100_000)]
  fixture.store.failNextCommit()
  await #expect(throws: Fault.unavailable) { try await vault.save(Array(next)) }
  #expect(try Set(fixture.files()) == files)
  #expect(Set(fixture.store.accounts()) == accounts)
  let current = try await fixture.vault.load()
  #expect(current == kept)
}

@Test func editingAtCapacityKeepsUnchangedObjectsAndEncryptedAttachments() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  var records = (0..<999).map { index in
    fixture.record("Sample \(index) 🗒", bytes: index.isMultiple(of: 125) ? 256 * 1024 : 0)
  }
  try await vault.initialize(with: records)
  let accounts = Set(fixture.store.accounts())
  let files = try Set(fixture.files())
  #expect(accounts.count == 1_000)
  #expect(files.count == 9) // Eight encrypted records and the encrypted index.

  let writes = fixture.store.writes
  records[27].title = "Edited"
  try await vault.save(records)
  #expect(fixture.store.writes == writes + 2)
  #expect(accounts.intersection(fixture.store.accounts()).count == 999)
  #expect(try files.intersection(fixture.files()).count == 8)
  try await vault.save(records)
  #expect(fixture.store.writes == writes + 2)
  let reopened = try await fixture.vault.load()
  #expect(ClipRecord.sameHistory(records, reopened))
}
