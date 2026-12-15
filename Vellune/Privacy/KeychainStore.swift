import Foundation
import Security

/// One nonsynchronizing service per store. On macOS the login Keychain
/// applies its application access control to each generic password. No
/// biometric constraint is attached to stored history.
nonisolated struct KeychainStore: SecretStore {
  nonisolated struct Failure: Error {
    let status: OSStatus
  }

  let id: UUID

  private var base: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "io.github.zacharyhuo.Vellune.history." + id.uuidString,
      kSecAttrSynchronizable as String: false
    ]
  }

  private func query(_ account: String) -> [String: Any] {
    var query = base
    query[kSecAttrAccount as String] = account
    return query
  }

  func get(_ account: String) throws -> Data? {
    var request = query(account)
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &result)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let bytes = result as? Data else { throw Failure(status: status) }
    return bytes
  }

  func put(_ data: Data, for account: String) throws {
    var attributes = query(account)
    attributes[kSecValueData as String] = data
    attributes[kSecAttrLabel as String] = "Vellune"
    let status = SecItemAdd(attributes as CFDictionary, nil)
    if status == errSecDuplicateItem {
      let update = [kSecValueData as String: data]
      let result = SecItemUpdate(query(account) as CFDictionary, update as CFDictionary)
      guard result == errSecSuccess else { throw Failure(status: result) }
    } else if status != errSecSuccess {
      throw Failure(status: status)
    }
  }

  func remove(_ account: String) throws {
    let status = SecItemDelete(query(account) as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
  }

  func accounts() throws -> [String] {
    var request = base
    request[kSecReturnAttributes as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitAll
    var result: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &result)
    if status == errSecItemNotFound { return [] }
    guard status == errSecSuccess, let rows = result as? [[String: Any]] else {
      throw Failure(status: status)
    }
    return try rows.map {
      guard let name = $0[kSecAttrAccount as String] as? String else {
        throw Failure(status: errSecDecode)
      }
      return name
    }
  }
}
