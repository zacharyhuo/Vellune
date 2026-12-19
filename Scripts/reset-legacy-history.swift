// Run from the repository root with Vellune stopped. Never read password data.
import AppKit
import Security

let bundleID = "io.github.zacharyhuo.Vellune"
let files = FileManager.default
let manifestName = "storage-v1.json"
let legacyIndex = "history-v1"

struct Manifest: Decodable {
  struct Location: Decodable {
    let id: UUID
    let protected: Bool
  }
  let active: Location
  let retired: Location?
  let setupPending: Bool?
}

struct ResetError: Error, CustomStringConvertible {
  let description: String
  init(_ message: String) { description = message }
}

func service(for id: UUID) -> [String: Any] {
  [kSecClass as String: kSecClassGenericPassword,
   kSecAttrService as String: "\(bundleID).history.\(id.uuidString)",
   kSecAttrSynchronizable as String: false]
}

func accounts(for id: UUID) throws -> Set<String> {
  var query = service(for: id)
  query[kSecReturnAttributes as String] = true
  query[kSecMatchLimit as String] = kSecMatchLimitAll
  var result: CFTypeRef?
  let status = SecItemCopyMatching(query as CFDictionary, &result)
  if status == errSecItemNotFound { return [] }
  guard status == errSecSuccess, let rows = result as? [[String: Any]] else {
    throw ResetError("Cannot list Keychain items (\(status)).")
  }
  let names = Set(rows.compactMap { $0[kSecAttrAccount as String] as? String })
  guard names.count == rows.count else { throw ResetError("Unexpected Keychain attributes.") }
  return names
}

func inspect(_ root: URL) throws -> (id: UUID, accounts: Set<String>) {
  let url = root.appendingPathComponent(manifestName)
  let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: url))
  let id = manifest.active.id
  guard manifest.active.protected, manifest.retired == nil, manifest.setupPending != true else {
    throw ResetError("Expected an encrypted store with no pending setup or migration.")
  }
  let directory = root.appendingPathComponent(id.uuidString)
  let names = try files.contentsOfDirectory(atPath: root.path)
  guard Set(names) == [manifestName, id.uuidString],
        files.isWritableFile(atPath: root.path), files.isWritableFile(atPath: directory.path),
        files.isDeletableFile(atPath: url.path), files.isDeletableFile(atPath: directory.path),
        try files.attributesOfItem(atPath: root.path)[.type] as? FileAttributeType == .typeDirectory,
        try files.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType == .typeRegular,
        try files.attributesOfItem(atPath: directory.path)[.type] as? FileAttributeType == .typeDirectory else {
    throw ResetError("Unexpected history directory. Stopping.")
  }
  let objects = try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
  for file in objects {
    guard UUID(uuidString: file.lastPathComponent) != nil, files.isDeletableFile(atPath: file.path),
          try files.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType == .typeRegular else {
      throw ResetError("New or unknown history format. Stopping.")
    }
  }
  let items = try accounts(for: id)
  guard items.contains(legacyIndex), items.allSatisfy({ $0 == legacyIndex || UUID(uuidString: $0) != nil }) else {
    throw ResetError("No matching legacy Keychain index, or unexpected items. Stopping.")
  }
  return (id, items)
}

func reset(_ root: URL, confirm: (UUID, Int) -> Bool) throws {
  let target = try inspect(root)
  guard confirm(target.id, target.accounts.count) else { return }
  guard try inspect(root) == target else { throw ResetError("History changed. Stopping.") }

  // Leave the index in place until the other accounts have been removed so
  // that a denied deletion can be retried without reading any clip.
  for account in target.accounts.subtracting([legacyIndex]).sorted() + [legacyIndex] {
    var query = service(for: target.id)
    query[kSecAttrAccount as String] = account
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess else { throw ResetError("Keychain deletion failed (\(status)).") }
  }
  guard try accounts(for: target.id).isEmpty else { throw ResetError("Keychain cleanup incomplete.") }
  try files.removeItem(at: root.appendingPathComponent(target.id.uuidString))
  try files.removeItem(at: root.appendingPathComponent(manifestName))
  print("Legacy history removed. Relaunch Vellune to set up a new history.")
}

#if TEST_RESET
// Exercise the destructive path only with synthetic items in a fresh service.
func testReset() throws {
  let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let id = UUID()
  let directory = root.appendingPathComponent(id.uuidString)
  try files.createDirectory(at: directory, withIntermediateDirectories: true)
  defer {
    try? files.removeItem(at: root)
    _ = SecItemDelete(service(for: id) as CFDictionary)
  }
  let manifest = root.appendingPathComponent(manifestName)
  let json = #"{"active":{"id":"\#(id.uuidString)","protected":true}}"#
  try Data(json.utf8).write(to: manifest)
  // The reset tool is a different executable from the one that wrote the clips.
  var access: SecAccess?
  let created = SecAccessCreate("Vellune test" as CFString, [] as CFArray, &access)
  guard created == errSecSuccess, let access else { throw ResetError("Cannot set up the test ACL.") }
  for account in [legacyIndex, UUID().uuidString, UUID().uuidString] {
    var item = service(for: id)
    item[kSecAttrAccount as String] = account
    item[kSecAttrAccess as String] = access
    item[kSecValueData as String] = Data("test".utf8)
    precondition(SecItemAdd(item as CFDictionary, nil) == errSecSuccess)
  }
  precondition(SecKeychainSetUserInteractionAllowed(false) == errSecSuccess)
  try Data(json.replacingOccurrences(of: "true", with: "false").utf8).write(to: manifest)
  precondition((try? inspect(root)) == nil)
  let pending = #"{"active":{"id":"\#(id.uuidString)","protected":true},"retired":{"id":"\#(UUID())","protected":false}}"#
  try Data(pending.utf8).write(to: manifest)
  precondition((try? inspect(root)) == nil)
  try Data(json.utf8).write(to: manifest)
  let index = directory.appendingPathComponent("index-v2")
  try Data().write(to: index)
  precondition((try? inspect(root)) == nil)
  try files.removeItem(at: index)
  try Data().write(to: directory.appendingPathComponent(UUID().uuidString))
  try reset(root) { _, _ in false }
  let untouched = try inspect(root)
  precondition(untouched.accounts.count == 3)
  try reset(root) { $0 == id && $1 == 3 }
  let remaining = try accounts(for: id)
  let names = try files.contentsOfDirectory(atPath: root.path)
  precondition(remaining.isEmpty && names.isEmpty)
}
try testReset()
#else
func stopped() -> Bool {
  NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
}

do {
  guard CommandLine.arguments.count == 1 else { throw ResetError("Run without arguments.") }
  guard stopped() else { throw ResetError("Quit Vellune first.") }
  guard SecKeychainSetUserInteractionAllowed(false) == errSecSuccess else {
    throw ResetError("Cannot disable Keychain prompts.")
  }
  let root = files.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Containers/\(bundleID)/Data/Library/Application Support/Vellune", isDirectory: true
  )
  try reset(root) { id, count in
    print("Permanently delete ALL legacy clips and pins in \(id) and \(count) Keychain items?")
    print("Type DELETE to confirm. Anything else cancels.")
    guard readLine() == "DELETE", stopped() else {
      print("Cancelled. No changes made.")
      return false
    }
    return true
  }
} catch {
  print("Vellune reset stopped. \(error)")
  exit(1)
}
#endif
