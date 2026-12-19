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

/// One non-synchronizing key per vault. Creating it must never replace a key.
nonisolated protocol VaultKeyStore: Sendable {
  func read(allowingInteraction: Bool) throws -> Data?
  func create(_ key: Data) throws
  func remove() throws
}

/// Only the vault key lives in Keychain. An atomic replacement of the sealed
/// index commits a batch of immutable, individually authenticated files.
actor HistoryVault {
  nonisolated enum Failure: Error {
    case missing, invalidRecord, alreadyExists, notLoaded, verificationFailed
  }

  private struct Entry {
    let record: ClipRecord
    let file: UUID
  }

  private struct Snapshot {
    let key: SymmetricKey
    let entries: [UUID: Entry]
    let order: [UUID]
  }

  private static let index = "index-v2"
  private let keyStore: any VaultKeyStore
  private let directory: URL
  private let writeFile: @Sendable (Data, URL) throws -> Void
  private var snapshot: Snapshot?
  private var garbage = Set<UUID>()

  init(keyStore: any VaultKeyStore, directory: URL,
       writeFile: @escaping @Sendable (Data, URL) throws -> Void = { try $0.write(to: $1, options: .atomic) }) {
    self.keyStore = keyStore
    self.directory = directory
    self.writeFile = writeFile
  }

  func initialize(with records: [ClipRecord]) throws {
    guard snapshot == nil, !FileManager.default.fileExists(atPath: directory.path) else {
      throw Failure.alreadyExists
    }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                            attributes: [.posixPermissions: 0o700])
    let key = SymmetricKey(size: .bits256)
    try keyStore.create(key.withUnsafeBytes { Data($0) })
    try commit(records, using: key)
    // Verify the persisted key and every file before the manifest switches.
    _ = try readSnapshot(verifying: records, allowingInteraction: false)
  }

  func load(allowingInteraction: Bool = false) throws -> [ClipRecord] {
    try readSnapshot(verifying: nil, allowingInteraction: allowingInteraction)
  }

  private func readSnapshot(verifying source: [ClipRecord]?, allowingInteraction: Bool) throws -> [ClipRecord] {
    snapshot = nil
    guard let bytes = try keyStore.read(allowingInteraction: allowingInteraction) else {
      throw Failure.missing
    }
    guard bytes.count == 32 else { throw Failure.invalidRecord }
    let key = SymmetricKey(data: bytes)
    let order = try read([UUID].self, named: Self.index, using: key)
    let files = Set(order)
    guard files.count == order.count else { throw Failure.invalidRecord }
    if let source, source.count != order.count { throw Failure.verificationFailed }

    var entries: [UUID: Entry] = [:]
    var records: [ClipRecord] = []
    entries.reserveCapacity(order.count)
    records.reserveCapacity(order.count)
    for (offset, file) in order.enumerated() {
      let decoded = try read(ClipRecord.self, named: file.uuidString, using: key)
      let record: ClipRecord
      if let source {
        // Reuse the model's original buffers only after verifying the readback.
        guard decoded == source[offset] else { throw Failure.verificationFailed }
        record = source[offset]
      } else {
        record = decoded
      }
      guard entries[record.id] == nil else { throw Failure.invalidRecord }
      entries[record.id] = Entry(record: record, file: file)
      records.append(record)
    }

    // Never reclaim a staged file until the entire committed snapshot is valid.
    let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    garbage = Set(names.compactMap(UUID.init(uuidString:))).subtracting(files)
    try collectGarbage()
    snapshot = Snapshot(key: key, entries: entries, order: order)
    return records
  }

  func save(_ records: [ClipRecord]) throws {
    guard let key = snapshot?.key else { throw Failure.notLoaded }
    try commit(records, using: key)
  }

  private func commit(_ records: [ClipRecord], using key: SymmetricKey) throws {
    guard Set(records.map(\.id)).count == records.count else { throw Failure.invalidRecord }
    var updated: [UUID: Entry] = [:]
    var order: [UUID] = []
    var staged: [UUID] = []
    updated.reserveCapacity(records.count)
    order.reserveCapacity(records.count)
    do {
      for record in records {
        let entry: Entry
        if let prior = snapshot?.entries[record.id], prior.record == record {
          entry = prior
        } else {
          let file = UUID()
          staged.append(file)
          try write(record, named: file.uuidString, using: key)
          entry = Entry(record: record, file: file)
        }
        updated[record.id] = entry
        order.append(entry.file)
      }
      if snapshot?.order != order {
        try write(order, named: Self.index, using: key)
      }
    } catch {
      garbage.formUnion(staged)
      try? collectGarbage()
      throw error
    }
    if let snapshot {
      for (id, entry) in snapshot.entries where updated[id]?.file != entry.file {
        garbage.insert(entry.file)
      }
    }
    snapshot = Snapshot(key: key, entries: updated, order: order)
    try collectGarbage()
  }

  /// Only for an abandoned migration or an already detached vault.
  func destroy() throws {
    snapshot = nil
    try keyStore.remove()
    if FileManager.default.fileExists(atPath: directory.path) {
      try FileManager.default.removeItem(at: directory)
    }
  }

  private func collectGarbage() throws {
    for file in garbage {
      let url = directory.appendingPathComponent(file.uuidString)
      if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
      garbage.remove(file)
    }
  }

  private func read<Value: Decodable>(_ type: Value.Type, named name: String, using key: SymmetricKey) throws -> Value {
    let bytes = try Data(contentsOf: directory.appendingPathComponent(name))
    let box = try AES.GCM.SealedBox(combined: bytes)
    let data = try AES.GCM.open(box, using: key, authenticating: Data(name.utf8))
    return try PropertyListDecoder().decode(type, from: data)
  }

  private func write<Value: Encodable>(_ value: Value, named name: String, using key: SymmetricKey) throws {
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    // CryptoKit generates a fresh nonce. Binding the name prevents object swaps.
    let box = try AES.GCM.seal(encoder.encode(value), using: key, authenticating: Data(name.utf8))
    guard let bytes = box.combined else { throw Failure.invalidRecord }
    try writeFile(bytes, directory.appendingPathComponent(name))
  }
}
