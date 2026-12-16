import Foundation
import Testing
@testable import VelluneCore

@Test func protectedHistoryCannotBeMistakenForAnUnfinishedSetup() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  let json = """
    {"active":{"id":"\(UUID().uuidString)","protected":true},"setupPending":true}
    """
  try Data(json.utf8).write(to: root.appendingPathComponent("storage-v1.json"))
  #expect(throws: StoreManifest.Failure.invalidTransition) { try StoreManifest.open(in: root) }
}

@Test func firstLaunchWaitsForAConfirmedChoiceAndDoesNotRepeat() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let first = try StoreManifest.open(in: root)
  #expect(first.needsSetup)
  let restarted = try StoreManifest.open(in: root)
  #expect(restarted.needsSetup)
  let confirmed = try restarted.useLocalStorage(in: root)
  #expect(!confirmed.active.protected)
  #expect(confirmed.active.id == first.active.id)
  #expect(try !StoreManifest.open(in: root).needsSetup)
  #expect(throws: StoreManifest.Failure.invalidTransition) { try confirmed.useLocalStorage(in: root) }
}

@Test func interruptedKeychainSetupDoesNotAuthorizeUnencryptedRecording() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let first = try StoreManifest.open(in: root)
  _ = try first.staging(in: root)
  let interrupted = try StoreManifest.open(in: root)
  #expect(interrupted.needsSetup)
  #expect(throws: StoreManifest.Failure.invalidTransition) { try interrupted.useLocalStorage(in: root) }
  let recovered = try interrupted.cleaned(in: root)
  #expect(recovered.needsSetup)
  _ = try recovered.staging(in: root).committing(in: root)
  let protected = try StoreManifest.open(in: root)
  #expect(protected.active.protected && !protected.needsSetup)
  #expect(throws: StoreManifest.Failure.invalidTransition) { try protected.useLocalStorage(in: root) }
}

@Test(arguments: [true, false])
func upgradingAnExistingStoreSkipsSetup(protected: Bool) throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  let id = UUID()
  let old = Data(#"{"active":{"id":"\#(id.uuidString)","protected":\#(protected)}}"#.utf8)
  let file = root.appendingPathComponent("storage-v1.json")
  try old.write(to: file)
  let state = try StoreManifest.open(in: root)
  #expect(!state.needsSetup)
  #expect(state.active.id == id && state.active.protected == protected)
  #expect(try Data(contentsOf: file) == old)
}

@Test func migrationRecoveryBeforeAndAfterCommit() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let initial = try StoreManifest.open(in: root).useLocalStorage(in: root)
  #expect(!initial.active.protected)
  let staged = try initial.staging(in: root)
  let candidate = try #require(staged.retired)
  #expect(candidate.protected)
  #expect(candidate.id != initial.active.id)
  #expect(try StoreManifest.open(in: root).active == initial.active)
  #expect(throws: StoreManifest.Failure.pendingCleanup) { try staged.staging(in: root) }
  let confirmed = try staged.committing(in: root)
  let afterCrash = try StoreManifest.open(in: root)
  #expect(afterCrash.active == candidate)
  #expect(afterCrash.retired == initial.active)
  let cleaned = try confirmed.cleaned(in: root)
  #expect(try StoreManifest.open(in: root).retired == nil)
  let disabled = try cleaned.staging(in: root).committing(in: root)
  #expect(!disabled.active.protected)
  #expect(disabled.active.id != initial.active.id)
  #expect(disabled.retired == candidate)
}

@Test func missingOrCorruptManifestRefusesPlaintextFallback() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let initial = try StoreManifest.open(in: root)
  try FileManager.default.createDirectory(at: initial.active.directory(in: root), withIntermediateDirectories: true)
  let manifest = root.appendingPathComponent("storage-v1.json")
  try Data("corrupt".utf8).write(to: manifest)
  #expect(throws: (any Error).self) { try StoreManifest.open(in: root) }
  try FileManager.default.removeItem(at: manifest)
  #expect(throws: StoreManifest.Failure.missingManifest) { try StoreManifest.open(in: root) }
}

@Test func sameModeMigrationJournalNeverAuthorizesCleanup() throws {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let first = try StoreManifest.open(in: root)
  let invalid = StoreManifest(active: first.active, retired: .init(id: UUID(), protected: first.active.protected))
  try JSONEncoder().encode(invalid).write(to: root.appendingPathComponent("storage-v1.json"))
  #expect(throws: StoreManifest.Failure.invalidTransition) { try StoreManifest.open(in: root) }
}
