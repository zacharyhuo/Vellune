import Foundation
import Testing
@testable import VelluneCore

private enum Fault: Error { case unavailable, interactionRequired }

private final class TestStore: VaultKeyStore, @unchecked Sendable {
  private let lock = NSLock()
  private var storedKey: Data?
  private var readFailure = false
  private var requirePermission = false
  private var writeCount = 0
  private var readCount = 0
  private var promptCount = 0

  func failReads(_ fail: Bool = true) { lock.withLock { readFailure = fail } }
  func requireAccess() { lock.withLock { requirePermission = true } }
  var prompts: Int { lock.withLock { promptCount } }
  var reads: Int { lock.withLock { readCount } }
  var writes: Int { lock.withLock { writeCount } }
  var hasKey: Bool { lock.withLock { storedKey != nil } }
  func read(allowingInteraction: Bool) throws -> Data? {
    try lock.withLock {
      readCount += 1
      if allowingInteraction { promptCount += 1 }
      if readFailure { throw Fault.unavailable }
      if requirePermission && !allowingInteraction { throw Fault.interactionRequired }
      return storedKey
    }
  }

  func create(_ key: Data) throws {
    try lock.withLock {
      guard storedKey == nil else { throw HistoryVault.Failure.alreadyExists }
      writeCount += 1
      storedKey = key
    }
  }

  func remove() {
    lock.withLock {
      writeCount += 1
      storedKey = nil
    }
  }
}

// Inject a failed atomic replacement or a damaged object at the filesystem boundary.
private final class FileWrites: @unchecked Sendable {
  private let lock = NSLock()
  private var failIndex = false
  private var damageObject = false
  private var count = 0
  var writes: Int { lock.withLock { count } }
  func failNextCommit() { lock.withLock { failIndex = true } }
  func corruptNextObject() { lock.withLock { damageObject = true } }

  func write(_ data: Data, to url: URL) throws {
    try lock.withLock {
      let isObject = UUID(uuidString: url.lastPathComponent) != nil
      if !isObject && failIndex {
        failIndex = false
        throw Fault.unavailable
      }
      var bytes = data
      if isObject && damageObject {
        damageObject = false
        bytes[bytes.startIndex] ^= 1
      }
      try bytes.write(to: url, options: .atomic)
      count += 1
    }
  }
}

private struct Fixture {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let store = TestStore()
  let output = FileWrites()
  var vault: HistoryVault {
    HistoryVault(keyStore: store, directory: directory, writeFile: output.write)
  }
  func objects() throws -> [URL] {
    try files().filter { UUID(uuidString: $0.lastPathComponent) != nil }
  }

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
  #expect(fixture.store.prompts == 0)
  #expect(fixture.store.reads - reads == 1)
  #expect(fixture.store.hasKey)

  records[1].pin = nil
  records.removeLast()
  try await vault.save(records)
  try await vault.save(records)
  #expect(fixture.store.reads - reads == 1)
  #expect(fixture.store.writes == writes)
  #expect(try await fixture.vault.load() == records)
}

@Test func smallRecordsAndIndexAreEncryptedOnDisk() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("私人文字"), fixture.record("✈️")]
  try await fixture.vault.initialize(with: records)
  #expect(try fixture.files().count == 3)
  for file in try fixture.files() {
    let bytes = try Data(contentsOf: file)
    #expect(bytes.range(of: Data("私人文字".utf8)) == nil)
    #expect(bytes.range(of: Data("public.utf8-plain-text".utf8)) == nil)
  }
  #expect(fixture.store.hasKey)
  let reopened = fixture.vault
  let restored = try await reopened.load()
  #expect(restored == records)
  let oldWrites = fixture.output.writes
  try await reopened.save(records)
  #expect(fixture.output.writes == oldWrites)
  var edited = records[0]
  edited.pin = nil
  try await reopened.save([records[1], edited])
  #expect(fixture.output.writes == oldWrites + 2)
  #expect(fixture.store.hasKey)
  let reordered = try await fixture.vault.load()
  #expect(reordered == [records[1], edited])
}

@Test func migrationVerifiesEveryRecordBeforeAcceptingWrites() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("First"), fixture.record("Second")]
  let vault = fixture.vault
  fixture.output.corruptNextObject()
  await #expect(throws: (any Error).self) {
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
  let file = try #require(fixture.objects().first)
  var bytes = try Data(contentsOf: file)
  #expect(bytes.range(of: Data(secret.utf8)) == nil)
  #expect(bytes.range(of: Data(repeating: 77, count: 64)) == nil)
  #expect(!file.lastPathComponent.contains(secret))
  bytes[bytes.endIndex - 1] ^= 0x01
  try bytes.write(to: file)
  let reopened = fixture.vault
  await #expect(throws: (any Error).self) { try await reopened.load() }
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await reopened.save([]) }
  #expect(fixture.store.hasKey)
}

@Test func damagedIndexStopsBeforeDeletingAnyObjects() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  let records = [fixture.record("one"), fixture.record("two")]
  try await vault.initialize(with: records)
  let files = try fixture.files()
  let index = try #require(files.first { UUID(uuidString: $0.lastPathComponent) == nil })
  let bytes = try Data(contentsOf: index)
  try Data(bytes.dropLast()).write(to: index, options: .atomic)
  await #expect(throws: (any Error).self) { try await vault.load() }
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await vault.save([]) }
  #expect(try Set(fixture.files()) == Set(files))
  try bytes.write(to: index, options: .atomic)
  #expect(try await vault.load() == records)
}

@Test func failedIndexSwapLeavesPriorHistoryIntact() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  let original = [fixture.record("original", bytes: 10_000)]
  try await vault.initialize(with: original)
  let keyWrites = fixture.store.writes
  let files = try Set(fixture.files())
  fixture.output.failNextCommit()
  await #expect(throws: Fault.unavailable) {
    try await vault.save([fixture.record("replacement", bytes: 40_000)])
  }
  #expect(fixture.store.writes == keyWrites)
  #expect(try Set(fixture.files()) == files)
  let restored = try await fixture.vault.load()
  #expect(restored == original)
}

@Test func deniedKeyAccessStopsUntilAnExplicitRetry() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("private"), fixture.record("another")]
  let vault = fixture.vault
  try await vault.initialize(with: records)
  let files = try Set(fixture.files())
  let reads = fixture.store.reads
  let writes = fixture.store.writes
  fixture.store.requireAccess()
  await #expect(throws: Fault.interactionRequired) { try await vault.load() }
  #expect(fixture.store.reads == reads + 1)
  #expect(fixture.store.prompts == 0)
  fixture.store.failReads()
  await #expect(throws: Fault.unavailable) { try await vault.load(allowingInteraction: true) }
  #expect(fixture.store.prompts == 1)
  #expect(fixture.store.reads == reads + 2)
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await vault.save([]) }
  #expect(fixture.store.writes == writes)
  #expect(try Set(fixture.files()) == files)
  fixture.store.failReads(false)
  #expect(try await vault.load(allowingInteraction: true) == records)
  #expect(fixture.store.prompts == 2)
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
  let files = try Set(fixture.files())
  fixture.store.remove()
  await #expect(throws: HistoryVault.Failure.missing) { try await vault.load() }
  await #expect(throws: HistoryVault.Failure.alreadyExists) { try await fixture.vault.initialize(with: []) }
  try fixture.store.create(Data(repeating: 0, count: 16))
  await #expect(throws: HistoryVault.Failure.invalidRecord) { try await vault.load() }
  fixture.store.remove()
  try fixture.store.create(Data(repeating: 0, count: 32))
  await #expect(throws: (any Error).self) { try await vault.load() }
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await vault.save([]) }
  #expect(try Set(fixture.files()) == files)
}

@Test func swappedOrMissingObjectsFailBeforeGarbageCollection() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  try await vault.initialize(with: [fixture.record("one"), fixture.record("two")])
  let files = try fixture.objects()
  try #require(files.count == 2)
  let orphan = fixture.directory.appendingPathComponent(UUID().uuidString)
  try Data().write(to: orphan)
  let first = try Data(contentsOf: files[0])
  try Data(contentsOf: files[1]).write(to: files[0], options: .atomic)
  await #expect(throws: (any Error).self) { try await vault.load() }
  try first.write(to: files[0], options: .atomic)
  try FileManager.default.removeItem(at: files[1])
  await #expect(throws: (any Error).self) { try await vault.load() }
  await #expect(throws: HistoryVault.Failure.notLoaded) { try await vault.save([]) }
  #expect(FileManager.default.fileExists(atPath: orphan.path))
}

@Test func pruningAndDestroyRemoveAllRetiredObjects() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let vault = fixture.vault
  let entries = (0..<200).map { fixture.record(String($0), bytes: $0 == 3 ? 4_000 : 0) }
  try await vault.initialize(with: entries)
  #expect(try fixture.files().count == 201)
  try await vault.save([entries[7]])
  #expect(try fixture.files().count == 2)
  try await vault.save([])
  #expect(try fixture.files().count == 1)
  #expect(fixture.store.hasKey)
  try await vault.destroy()
  #expect(!fixture.store.hasKey)
  #expect(!FileManager.default.fileExists(atPath: fixture.directory.path))
}

@Test func interruptedWriteIsCollectedOnlyAfterValidLoad() async throws {
  let fixture = Fixture()
  defer { fixture.clean() }
  let records = [fixture.record("kept")]
  try await fixture.vault.initialize(with: records)
  try Data().write(to: fixture.directory.appendingPathComponent(UUID().uuidString))
  let restored = try await fixture.vault.load()
  #expect(restored == records)
  #expect(try fixture.files().count == 2)
  #expect(fixture.store.hasKey)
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
  let keyWrites = fixture.store.writes
  let next = kept.dropFirst() + [fixture.record("replacement", bytes: 100_000)]
  fixture.output.failNextCommit()
  await #expect(throws: Fault.unavailable) { try await vault.save(Array(next)) }
  #expect(try Set(fixture.files()) == files)
  #expect(fixture.store.writes == keyWrites)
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
  let keyWrites = fixture.store.writes
  let files = try Set(fixture.files())
  #expect(keyWrites == 1)
  #expect(files.count == 1_000) // One file per record and the encrypted index.

  let writes = fixture.output.writes
  records[27].title = "Edited"
  try await vault.save(records)
  #expect(fixture.output.writes == writes + 2)
  #expect(fixture.store.writes == keyWrites)
  #expect(try files.intersection(fixture.files()).count == 999)
  try await vault.save(records)
  #expect(fixture.output.writes == writes + 2)
  let reopened = try await fixture.vault.load()
  #expect(ClipRecord.sameHistory(records, reopened))
}
