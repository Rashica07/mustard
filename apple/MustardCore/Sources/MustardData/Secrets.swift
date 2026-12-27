import Foundation
import Security

/// Where keys live: never in the database, a backup, an export or a log.
public protocol Secrets: Sendable {
  func get(_ name: String) throws -> String?
  func set(_ name: String, _ value: String?) throws
}

public struct SecretError: Error { public let status: OSStatus }

public struct Keychain: Secrets {
  let service: String
  public init(service: String) { self.service = service }

  private func query(_ name: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: name] }

  public func get(_ name: String) throws -> String? {
    var out: CFTypeRef?
    let status = SecItemCopyMatching(query(name).merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { _, b in b } as CFDictionary, &out)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = out as? Data else { throw SecretError(status: status) }
    return String(data: data, encoding: .utf8)
  }

  public func set(_ name: String, _ value: String?) throws {
    guard let value else {
      let status = SecItemDelete(query(name) as CFDictionary)
      if status != errSecSuccess && status != errSecItemNotFound { throw SecretError(status: status) }
      return
    }
    let data = Data(value.utf8)
    var status = SecItemUpdate(query(name) as CFDictionary, [kSecValueData: data] as CFDictionary)
    if status == errSecItemNotFound { status = SecItemAdd(query(name).merging([kSecValueData: data]) { _, b in b } as CFDictionary, nil) }
    if status != errSecSuccess { throw SecretError(status: status) }
  }
}

/// For tests.
public final class MemorySecrets: Secrets, @unchecked Sendable {
  private var all: [String: String] = [:]
  private let lock = NSLock()
  public init() {}
  public func get(_ name: String) -> String? { lock.withLock { all[name] } }
  public func set(_ name: String, _ value: String?) { lock.withLock { all[name] = value } }
}

extension Secrets {
  /// The database key: 32 random bytes made once, as hex.
  public func databaseKey(creating: Bool) throws -> String {
    if let k = try get("database-key") { return k }
    guard creating else { throw StoreError.keyMissing }
    var bytes = [UInt8](repeating: 0, count: 32)
    guard SecRandomCopyBytes(kSecRandomDefault, 32, &bytes) == errSecSuccess else { throw SecretError(status: errSecAllocate) }
    let key = bytes.map { String(format: "%02x", $0) }.joined()
    try set("database-key", key)
    return key
  }
}
