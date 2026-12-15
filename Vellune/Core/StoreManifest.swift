import Foundation

/// The manifest contains no history, titles, keys or source applications.
/// A migration first journals its candidate, then verifies the copy, then
/// atomically swaps the two slots. A crash at either step leaves one authority.
nonisolated struct StoreManifest: Codable, Equatable, Sendable {
  nonisolated struct Location: Codable, Equatable, Sendable {
    let id: UUID
    let protected: Bool

    func directory(in root: URL) -> URL {
      root.appendingPathComponent(id.uuidString, isDirectory: true)
    }
  }

  enum Failure: Error { case missingManifest, pendingCleanup, invalidTransition }

  private(set) var active: Location
  private(set) var retired: Location?
  private static let name = "storage-v1.json"

  static func open(in root: URL) throws -> StoreManifest {
    let manager = FileManager.default
    try manager.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let url = root.appendingPathComponent(name)
    if manager.fileExists(atPath: url.path) {
      let state = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
      if let retired = state.retired {
        guard state.active.id != retired.id, state.active.protected != retired.protected else {
          throw Failure.invalidTransition
        }
      }
      return state
    }
    // A missing or unreadable manifest must never downgrade an existing store.
    guard try manager.contentsOfDirectory(atPath: root.path).isEmpty else { throw Failure.missingManifest }
    let state = StoreManifest(active: Location(id: UUID(), protected: false))
    try state.write(in: root)
    return state
  }

  func staging(in root: URL) throws -> StoreManifest {
    guard retired == nil else { throw Failure.pendingCleanup }
    let candidate = Location(id: UUID(), protected: !active.protected)
    let next = Self(active: active, retired: candidate)
    try next.write(in: root)
    return next
  }

  func committing(in root: URL) throws -> StoreManifest {
    guard let retired, retired.protected != active.protected else { throw Failure.invalidTransition }
    let next = Self(active: retired, retired: active)
    try next.write(in: root)
    return next
  }

  func cleaned(in root: URL) throws -> StoreManifest {
    let next = Self(active: active)
    try next.write(in: root)
    return next
  }

  private func write(in root: URL) throws {
    try JSONEncoder().encode(self).write(to: root.appendingPathComponent(Self.name), options: .atomic)
  }
}
