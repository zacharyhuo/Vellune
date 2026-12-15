import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif

/// A value copy of one complete history entry. Never pass SwiftData models
/// across the main actor boundary or serialize a human-readable title as a key.
nonisolated struct ClipRecord: Codable, Equatable, Sendable {
  nonisolated struct Content: Codable, Hashable, Sendable {
    var type: String
    var value: Data?
  }

  var id: UUID
  var application: String?
  var firstCopiedAt: Date
  var lastCopiedAt: Date
  var numberOfCopies: Int
  var pin: String?
  var title: String
  var contents: [Content]

  /// SwiftData does not promise a stable order for to-many relationships.
  /// Preserve multiplicity when verifying the round-trip, including nil data.
  static func sameHistory(_ lhs: [ClipRecord], _ rhs: [ClipRecord]) -> Bool {
    guard lhs.count == rhs.count else { return false }
    var indexed: [UUID: ClipRecord] = [:]
    for record in lhs {
      guard indexed.updateValue(record, forKey: record.id) == nil else { return false }
    }
    for var restored in rhs {
      guard var original = indexed.removeValue(forKey: restored.id) else { return false }
      if original.contents != restored.contents {
        var counts: [Content: Int] = [:]
        for value in original.contents { counts[value, default: 0] += 1 }
        for value in restored.contents { counts[value, default: 0] -= 1 }
        guard counts.values.allSatisfy({ $0 == 0 }) else { return false }
      }
      original.contents = []
      restored.contents = []
      guard original == restored else { return false }
    }
    return true
  }
}

/// Operations are scoped to one randomly named vault. A missing value and an
/// inaccessible keychain must be distinguishable, including on first launch.
nonisolated protocol SecretStore: Sendable {
  func get(_ account: String) throws -> Data?
  func put(_ data: Data, for account: String) throws
  func remove(_ account: String) throws
  func accounts() throws -> [String]
}

/// Writes are serialized and run away from AppKit. The index is a single
/// Keychain item and the commit point. Until it is replaced, all objects named
/// by the old index remain valid, including after an interrupted write.
actor HistoryVault {
  nonisolated enum Failure: Error {
    case missing, invalidRecord, alreadyExists, notLoaded, verificationFailed
  }

  private nonisolated struct Index: Codable {
    var version = 1
    var accounts: [UUID]
  }

  private nonisolated enum Envelope: Codable {
    case inline(Data)
    case encrypted(file: UUID, key: Data)

    var fileID: UUID? {
      if case .encrypted(let id, _) = self { return id }
      return nil
    }
  }

  private struct Entry {
    let record: ClipRecord
    let account: UUID
    let file: UUID?
  }

  private static let indexAccount = "history-v1"
  private static let inlineLimit = 3_000
  private let secrets: any SecretStore
  private let directory: URL
  private var live: [UUID: Entry]?
  private var indexFile: UUID?
  private var orderedAccounts: [UUID]?
  private var garbageAccounts = Set<String>()
  private var garbageFiles = Set<UUID>()

  init(secrets: any SecretStore, directory: URL) {
    self.secrets = secrets
    self.directory = directory
  }

  func initialize(with records: [ClipRecord]) throws {
    guard try secrets.get(Self.indexAccount) == nil else { throw Failure.alreadyExists }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                             attributes: [.posixPermissions: 0o700])
    live = [:]
    orderedAccounts = nil
    try save(records)
    _ = try readSnapshot(verifying: records)
  }

  func load() throws -> [ClipRecord] {
    try readSnapshot(verifying: nil)
  }

  private func readSnapshot(verifying source: [ClipRecord]?) throws -> [ClipRecord] {
    live = nil
    let (index, file) = try read(Index.self, account: Self.indexAccount)
    guard index.version == 1, Set(index.accounts).count == index.accounts.count else {
      throw Failure.invalidRecord
    }
    if let source, source.count != index.accounts.count { throw Failure.verificationFailed }
    var entries: [UUID: Entry] = [:]
    var records: [ClipRecord] = []
    entries.reserveCapacity(index.accounts.count)
    records.reserveCapacity(index.accounts.count)
    for (offset, account) in index.accounts.enumerated() {
      let (decoded, file) = try read(ClipRecord.self, account: account.uuidString)
      let record: ClipRecord
      if let source {
        // Verify each object before sharing its original copy-on-write buffers
        // with the model. Avoid retaining a second set of large attachments.
        guard decoded == source[offset] else { throw Failure.verificationFailed }
        record = source[offset]
      } else {
        record = decoded
      }
      guard entries[record.id] == nil else { throw Failure.invalidRecord }
      entries[record.id] = Entry(record: record, account: account, file: file)
      records.append(record)
    }
    // A crash can strand staged objects. Only collect after successful
    // authentication and decoding of the entire committed snapshot.
    let accounts = Set(index.accounts.map(\.uuidString) + [Self.indexAccount])
    garbageAccounts = Set(try secrets.accounts()).subtracting(accounts)
    var activeFiles = Set(entries.values.compactMap(\.file))
    if let file { activeFiles.insert(file) }
    let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    garbageFiles = Set(names.compactMap(UUID.init(uuidString:))).subtracting(activeFiles)
    try collectGarbage()
    indexFile = file
    live = entries
    orderedAccounts = index.accounts
    return records
  }

  func save(_ records: [ClipRecord]) throws {
    guard let live else { throw Failure.notLoaded }
    guard Set(records.map(\.id)).count == records.count else { throw Failure.invalidRecord }
    var updated: [UUID: Entry] = [:]
    var ordered: [UUID] = []
    var staged: [Entry] = []
    updated.reserveCapacity(records.count)
    ordered.reserveCapacity(records.count)
    do {
      for record in records {
        let entry: Entry
        if let prior = live[record.id], prior.record == record {
          entry = prior
        } else {
          let account = UUID()
          let file = try write(record, account: account.uuidString)
          entry = Entry(record: record, account: account, file: file)
          staged.append(entry)
        }
        updated[record.id] = entry
        ordered.append(entry.account)
      }
      // Avoid rewriting the index on a redundant save, including the
      // encrypted sidecar once a history grows beyond the inline limit.
      if orderedAccounts != ordered {
        let file = try write(Index(accounts: ordered), account: Self.indexAccount)
        if let indexFile { garbageFiles.insert(indexFile) }
        indexFile = file
        orderedAccounts = ordered
      }
    } catch {
      for entry in staged { retire(entry) }
      try? collectGarbage()
      throw error
    }
    for (id, entry) in live where updated[id]?.account != entry.account { retire(entry) }
    self.live = updated
    try collectGarbage()
  }

  /// Only for an abandoned migration or an already detached vault.
  func destroy() throws {
    live = nil
    orderedAccounts = nil
    indexFile = nil
    for account in try secrets.accounts() { try secrets.remove(account) }
    if FileManager.default.fileExists(atPath: directory.path) {
      try FileManager.default.removeItem(at: directory)
    }
  }

  private func retire(_ entry: Entry) {
    garbageAccounts.insert(entry.account.uuidString)
    if let file = entry.file { garbageFiles.insert(file) }
  }

  private func collectGarbage() throws {
    for account in garbageAccounts {
      try secrets.remove(account)
      garbageAccounts.remove(account)
    }
    for file in garbageFiles {
      let url = directory.appendingPathComponent(file.uuidString)
      if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
      garbageFiles.remove(file)
    }
  }

  private func read<Value: Decodable>(_ type: Value.Type, account: String) throws -> (Value, UUID?) {
    guard let encoded = try secrets.get(account) else { throw Failure.missing }
    let envelope = try PropertyListDecoder().decode(Envelope.self, from: encoded)
    let data: Data
    switch envelope {
    case .inline(let bytes):
      data = bytes
    case .encrypted(let file, let key):
      let bytes = try Data(contentsOf: directory.appendingPathComponent(file.uuidString))
      let box = try AES.GCM.SealedBox(combined: bytes)
      data = try AES.GCM.open(box, using: SymmetricKey(data: key), authenticating: Data(account.utf8))
    }
    return (try PropertyListDecoder().decode(type, from: data), envelope.fileID)
  }

  private func write<Value: Encodable>(_ value: Value, account: String) throws -> UUID? {
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    let data = try encoder.encode(value)
    let envelope: Envelope
    if data.count <= Self.inlineLimit {
      envelope = .inline(data)
    } else {
      // Avoid large Keychain items (especially images). The key is unique per
      // immutable object and never leaves the Keychain in persistent storage.
      let key = SymmetricKey(size: .bits256)
      let file = UUID()
      let box = try AES.GCM.seal(data, using: key, authenticating: Data(account.utf8))
      guard let combined = box.combined else { throw Failure.invalidRecord }
      try combined.write(to: directory.appendingPathComponent(file.uuidString), options: .atomic)
      envelope = .encrypted(file: file, key: key.withUnsafeBytes { Data($0) })
    }
    do {
      try secrets.put(encoder.encode(envelope), for: account)
    } catch {
      if let file = envelope.fileID { garbageFiles.insert(file) }
      throw error
    }
    return envelope.fileID
  }
}
