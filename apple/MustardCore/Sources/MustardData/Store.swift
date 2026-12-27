import Foundation
import GRDB
import MustardCore

public enum StoreError: Error, Equatable {
  /// A database is there but its key is not, so it cannot be opened. Nothing is deleted.
  case keyMissing
  /// Written by a newer Mustard.
  case tooNew
  case wrongCode, damaged, tooLarge, missing
}

/// The schema files from contracts/db, in order.
public let schema: [String] = {
  let folder = Bundle.module.url(forResource: "SQL", withExtension: nil)
  let files = folder.flatMap { try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) } ?? []
  return files.filter { $0.pathExtension == "sql" }.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }
}()

/// The one encrypted database. Every method is safe to call from any thread.
public final class Store: Sendable {
  let queue: DatabaseQueue
  let url: URL

  /// `key` is 64 hex characters, used as the raw SQLCipher key.
  public init(url: URL, key: String, migrations: [String] = schema) throws {
    self.url = url
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    queue = try DatabaseQueue(path: url.path, configuration: Self.configuration("x'\(key)'"))
    try Self.migrate(queue, migrations)
    // An answer that was arriving when the app last stopped keeps what came and is marked as stopped.
    try queue.write { try $0.execute(sql: "UPDATE message SET state = 'stopped' WHERE state = 'streaming'") }
  }

  private static func migrate(_ queue: DatabaseQueue, _ migrations: [String]) throws {
    try queue.writeWithoutTransaction { db in
      var version = try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
      if version > migrations.count { throw StoreError.tooNew }
      while version < migrations.count {
        try db.inTransaction { try db.execute(sql: migrations[version]); try db.execute(sql: "PRAGMA user_version = \(version + 1)"); return .commit }
        version += 1
      }
    }
  }

  static func upgrade(_ url: URL, passphrase: String, migrations: [String] = schema) throws {
    let q = try DatabaseQueue(path: url.path, configuration: configuration(passphrase))
    try migrate(q, migrations)
    try q.close()
  }

  static func configuration(_ passphrase: String) -> Configuration {
    var c = Configuration()
    c.prepareDatabase { db in
      try db.usePassphrase(passphrase)
      try db.execute(sql: "PRAGMA secure_delete = ON")
    }
    return c
  }

  /// Opens or creates the database in `folder`. A new key is only made when there is no database yet.
  public static func open(folder: URL, secrets: any Secrets) throws -> Store {
    let url = folder.appending(path: "mustard.db")
    return try Store(url: url, key: secrets.databaseKey(creating: !FileManager.default.fileExists(atPath: url.path)))
  }

  public func close() throws { try queue.close() }

  static func now() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
  static func newID() -> String { UUID().uuidString.lowercased() }

  // MARK: settings and problems

  public func setting(_ key: String) throws -> String? { try queue.read { try String.fetchOne($0, sql: "SELECT value FROM setting WHERE key = ?", arguments: [key]) } }
  public func set(_ key: String, _ value: String?) throws {
    try queue.write { db in
      if let value { try db.execute(sql: "INSERT OR REPLACE INTO setting(key, value) VALUES (?, ?)", arguments: [key, value]) }
      else { try db.execute(sql: "DELETE FROM setting WHERE key = ?", arguments: [key]) }
    }
  }

  public struct Problem: Sendable, Equatable, Identifiable { public let id, code: String; public let provider: String?; public let at: Date; public let solved: Bool }

  /// The same open problem is only listed once, with its latest time.
  public func report(_ code: String, provider: String?) throws {
    try queue.write { db in
      try db.execute(sql: "DELETE FROM problem WHERE solved_at IS NULL AND code = ? AND provider IS ?", arguments: [code, provider])
      try db.execute(sql: "INSERT INTO problem(id, code, provider, created_at) VALUES (?, ?, ?, ?)", arguments: [Self.newID(), code, provider, Self.now()])
      try db.execute(sql: "DELETE FROM problem WHERE solved_at IS NOT NULL AND rowid NOT IN (SELECT rowid FROM problem WHERE solved_at IS NOT NULL ORDER BY solved_at DESC LIMIT 20)")
    }
  }
  /// A provider that answers again has solved what was open for it.
  public func solve(provider: String) throws { try queue.write { try $0.execute(sql: "UPDATE problem SET solved_at = ? WHERE solved_at IS NULL AND provider = ?", arguments: [Self.now(), provider]) } }
  public func problems() throws -> [Problem] {
    try queue.read { db in
      try Row.fetchAll(db, sql: "SELECT * FROM problem ORDER BY solved_at IS NOT NULL, created_at DESC").map {
        Problem(id: $0["id"], code: $0["code"], provider: $0["provider"], at: Date(timeIntervalSince1970: Double($0["created_at"] as Int64) / 1000), solved: $0["solved_at"] != nil)
      }
    }
  }
}
