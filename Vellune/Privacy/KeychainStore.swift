import Foundation
import Security

/// One nonsynchronizing generic password per protected store.
nonisolated struct KeychainStore: VaultKeyStore {
  nonisolated struct Failure: Error {
    let status: OSStatus

    var needsAccess: Bool {
      status == errSecInteractionRequired || status == errSecInteractionNotAllowed
        || status == errSecAuthFailed || status == errSecUserCanceled
    }
  }

  let id: UUID

  // Login Keychain ACL prompts use the file-based API (see Apple TN3137).
  // Serialize the process-wide UI switch and restore it before returning.
  // Never hold it across an await or while opening the rest of the vault.
  private static let lock = NSLock()

  private func perform(allowingInteraction: Bool = false, _ operation: () -> OSStatus) throws -> OSStatus {
    try Self.lock.withLock {
      if allowingInteraction { return operation() }
      var enabled: DarwinBoolean = false
      let status = SecKeychainGetUserInteractionAllowed(&enabled)
      guard status == errSecSuccess else { throw Failure(status: status) }
      guard enabled.boolValue else { return operation() }
      let disable = SecKeychainSetUserInteractionAllowed(false)
      guard disable == errSecSuccess else { throw Failure(status: disable) }
      defer { _ = SecKeychainSetUserInteractionAllowed(true) }
      return operation()
    }
  }

  private var query: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "io.github.zacharyhuo.Vellune.history." + id.uuidString,
      kSecAttrAccount as String: "history-key-v2",
      kSecAttrSynchronizable as String: false
    ]
  }

  func read(allowingInteraction: Bool = false) throws -> Data? {
    var request = query
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = try perform(allowingInteraction: allowingInteraction) {
      SecItemCopyMatching(request as CFDictionary, &result)
    }
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess else { throw Failure(status: status) }
    guard let bytes = result as? Data else { throw Failure(status: errSecDecode) }
    return bytes
  }

  func create(_ key: Data) throws {
    var attributes = query
    attributes[kSecValueData as String] = key
    attributes[kSecAttrLabel as String] = "Vellune"
    let status = try perform { SecItemAdd(attributes as CFDictionary, nil) }
    if status == errSecDuplicateItem { throw HistoryVault.Failure.alreadyExists }
    guard status == errSecSuccess else { throw Failure(status: status) }
  }

  func remove() throws {
    let status = try perform { SecItemDelete(query as CFDictionary) }
    guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
  }
}
