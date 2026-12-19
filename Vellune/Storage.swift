import Defaults
import Observation
import AppKit.NSPasteboard
import Foundation
import SwiftData

@MainActor
@Observable
final class Storage {
  static let shared = Storage()
  static let root = URL.applicationSupportDirectory.appending(component: "Vellune", directoryHint: .isDirectory)

  @ObservationIgnored private(set) var container: ModelContainer
  var context: ModelContext { container.mainContext }
  private(set) var ready = false
  private(set) var busy = false
  private(set) var isProtected = false
  private(set) var writeFailed = false
  private(set) var cleanupPending = false
  var needsSetup: Bool { manifest?.needsSetup == true }
  var canCapture: Bool { ready && !busy }

  private static func databaseURL(in directory: URL) -> URL {
    directory.appending(component: "History.sqlite", directoryHint: .notDirectory)
  }

  var size: String {
    guard let location = manifest?.active, !location.protected else { return "" }
    let url = Self.databaseURL(in: location.directory(in: root))
    guard let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return "" }
    return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
  }

  private let root: URL
  private let temporary: Bool
  @ObservationIgnored private var manifest: StoreManifest?
  @ObservationIgnored private var vault: HistoryVault?
  @ObservationIgnored private var dirty = false
  @ObservationIgnored private var writer: Task<Void, Never>?

  init(root: URL = Storage.root, temporary: Bool = AppDelegate.isTesting) {
    self.root = root
    self.temporary = temporary
    // Never open a disk-backed SwiftData store until its mode is known.
    do {
      container = try Self.makeContainer(disk: nil)
    } catch {
      fatalError("Unable to initialize the in-memory history model.")
    }
    ready = temporary
  }

  private static func makeContainer(disk: URL?) throws -> ModelContainer {
    let config: ModelConfiguration
    if let disk {
      try FileManager.default.createDirectory(at: disk, withIntermediateDirectories: true,
                                              attributes: [.posixPermissions: 0o700])
      config = ModelConfiguration(url: databaseURL(in: disk))
    } else {
      config = ModelConfiguration(isStoredInMemoryOnly: true)
    }
    return try ModelContainer(for: HistoryItem.self, configurations: config)
  }

  private func store(for location: StoreManifest.Location) -> HistoryVault {
    HistoryVault(keyStore: KeychainStore(id: location.id), directory: location.directory(in: root))
  }

  func prepare(allowingKeychainInteraction: Bool = false) async throws {
    guard !temporary, !ready, !busy else { return }
    busy = true
    defer { busy = false }
    let state = try StoreManifest.open(in: root)
    manifest = state
    if state.needsSetup {
      // A fresh reservation has no database. An older build launched during
      // setup may have used it, so include any such records in the transfer.
      let local = state.active.directory(in: root)
      let database = Self.databaseURL(in: local)
      if FileManager.default.fileExists(atPath: database.path(percentEncoded: false)) {
        container = try Self.makeContainer(disk: local)
      }
      await cleanRetiredStore()
      return
    }
    if state.active.protected {
      let source = store(for: state.active)
      let records = try await source.load(allowingInteraction: allowingKeychainInteraction)
      container = try Self.makeContainer(disk: nil)
      try restore(records, into: context)
      vault = source
    } else {
      // An existing manifest without a database may be an interrupted first
      // launch. Never fall through here on a protected storage read failure.
      container = try Self.makeContainer(disk: state.active.directory(in: root))
    }
    isProtected = state.active.protected
    await cleanRetiredStore()
    ready = true
  }

  func finishSetup(protected: Bool) async throws {
    guard !ready, !busy, needsSetup else { throw StoreManifest.Failure.invalidTransition }
    busy = true
    defer { busy = false }
    if cleanupPending { await cleanRetiredStore() }
    guard let initial = manifest, initial.retired == nil else { throw StoreManifest.Failure.pendingCleanup }
    if protected {
      try await moveHistory(records(in: context), from: initial)
    } else {
      let local = try Self.makeContainer(disk: initial.active.directory(in: root))
      manifest = try initial.useLocalStorage(in: root)
      container = local
    }
    ready = true
  }

  private func records(in context: ModelContext) throws -> [ClipRecord] {
    try context.fetch(FetchDescriptor<HistoryItem>()).map(\.record)
  }

  private func restore(_ records: [ClipRecord], into context: ModelContext) throws {
    for record in records { _ = HistoryItem.insert(record, into: context) }
    try context.save()
  }

  /// Batches bursts of model edits. Only the in-memory model is read on
  /// MainActor. File writes, serialization and encryption run on the vault.
  func commitChanges() {
    guard canCapture else { return }
    do {
      context.processPendingChanges()
      if context.hasChanges { try context.save() }
    } catch {
      writeFailed = true
      return
    }
    guard let vault else {
      writeFailed = false
      return
    }
    dirty = true
    guard writer == nil else { return }
    writer = Task {
      defer { writer = nil }
      while dirty {
        dirty = false
        do {
          try await vault.save(records(in: context))
          writeFailed = false
        } catch {
          writeFailed = true
          return
        }
      }
    }
  }

  func flush() async -> Bool {
    if writeFailed || context.hasChanges { commitChanges() }
    await writer?.value
    return !writeFailed
  }

  /// This operation is called only after explicit confirmation. Keep both
  /// sides recoverable until the candidate has been read back and verified.
  func changeProtection() async throws {
    guard !temporary, canCapture, let initial = manifest, initial.retired == nil else {
      throw StoreManifest.Failure.invalidTransition
    }
    commitChanges()
    busy = true
    defer { busy = false }
    await writer?.value
    guard !writeFailed else { throw HistoryVault.Failure.verificationFailed }
    try await moveHistory(records(in: context), from: initial)
  }

  private func moveHistory(_ source: [ClipRecord], from initial: StoreManifest) async throws {
    let staged = try initial.staging(in: root)
    manifest = staged
    guard let candidate = staged.retired else { throw StoreManifest.Failure.invalidTransition }
    let nextVault = candidate.protected ? store(for: candidate) : nil
    do {
      if let nextVault { try await nextVault.initialize(with: source) }
      let directory = candidate.protected ? nil : candidate.directory(in: root)
      let destination = try Self.makeContainer(disk: directory)
      try restore(source, into: destination.mainContext)
      // An independent context forces a read through the destination store.
      let restored = try records(in: ModelContext(destination))
      guard ClipRecord.sameHistory(source, restored) else { throw HistoryVault.Failure.verificationFailed }
      manifest = try staged.committing(in: root)
      container = destination
      vault = nextVault
      isProtected = candidate.protected
    } catch {
      await cleanRetiredStore()
      throw error
    }

    await cleanRetiredStore()
  }

  func cleanRetiredStore() async {
    guard let state = manifest, let retired = state.retired else { return }
    do {
      if retired.protected {
        try await store(for: retired).destroy()
      } else {
        let url = retired.directory(in: root)
        if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
          try FileManager.default.removeItem(at: url)
        }
      }
      manifest = try state.cleaned(in: root)
      cleanupPending = false
    } catch {
      // Keep the journal so cleanup can be retried, including on next launch.
      cleanupPending = true
    }
  }

  func runHistoryMigrations() {
    func runOnce(_ key: String, _ repair: () throws -> Int) {
      guard Defaults[.migrations][key] != true else { return }
      _ = try? repair()
      Defaults[.migrations][key] = true
    }

    runOnce("2026-08-12-cleanup-orphaned-history-item-contents", cleanupOrphanedContents)
    runOnce("2026-08-31-sanitize-history-item-titles", sanitizeTitles)
    runOnce("2026-09-15-remove-unpersistable-contents", removeUnpersistableContents)
  }

  func cleanupOrphanedContents() throws -> Int {
    let descriptor = FetchDescriptor<HistoryItemContent>(
      predicate: #Predicate { $0.item == nil }
    )
    let count = try context.fetchCount(descriptor)
    guard count > 0 else {
      return 0
    }

    try context.delete(
      model: HistoryItemContent.self,
      where: #Predicate { $0.item == nil }
    )
    context.processPendingChanges()
    try context.save()

    return count
  }

  func removeUnpersistableContents() throws -> Int {
    let contents = try context.fetch(FetchDescriptor<HistoryItemContent>())
    let unwanted = contents.filter {
      !Clipboard.shared.isPersistable(NSPasteboard.PasteboardType($0.type))
    }

    guard !unwanted.isEmpty else {
      return 0
    }

    unwanted.forEach(context.delete)
    context.processPendingChanges()
    try context.save()

    return unwanted.count
  }

  // Repair saved titles before CoreText lays out the first card.
  func sanitizeTitles() throws -> Int {
    let items = try context.fetch(FetchDescriptor<HistoryItem>())
    var count = 0

    for item in items where item.title.containsScalarsUnsafeForTitleLayout {
      item.title = item.title.removingScalarsUnsafeForTitleLayout()
      count += 1
    }

    guard count > 0 else {
      return 0
    }

    context.processPendingChanges()
    try context.save()

    return count
  }
}
