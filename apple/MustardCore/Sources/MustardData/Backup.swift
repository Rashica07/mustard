import Foundation
import GRDB
import MustardCore

/// A backup is one SQLCipher database whose key is the recovery code, with the same tables as the real one.
/// Either app can open it. Keys are not in the database, so they are never in a backup.
public enum Backup {
  public struct Contents: Sendable, Equatable { public let chats, messages, files: Int; public let made: Date }

  /// The tables that travel, parents before children. The search index is rebuilt by the triggers.
  static let tables = ["conversation", "message", "draft", "attachment", "attachment_chunk", "setting", "problem"]

  static func passphrase(_ typed: String) throws -> String {
    guard let code = RecoveryCode.normalise(typed) else { throw StoreError.wrongCode }
    return code
  }

  private static func copy(_ db: Database, from: String, to: String) throws {
    // Messages point at their parent, so the check waits for the commit.
    try db.execute(sql: "PRAGMA defer_foreign_keys = ON")
    for t in tables { try db.execute(sql: "INSERT INTO \(to).\(t) SELECT * FROM \(from).\(t)\(t == "message" ? " ORDER BY created_at, rowid" : "")") }
    try db.execute(sql: "DELETE FROM \(to).change")
    try db.execute(sql: "INSERT INTO \(to).change SELECT * FROM \(from).change")
  }

  /// Writes a backup to a new file, then opens it again to prove it can be restored.
  @discardableResult public static func write(_ store: Store, to url: URL, code: String, migrations: [String] = schema) throws -> Contents {
    let key = try passphrase(code)
    let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".db")
    defer { try? FileManager.default.removeItem(at: temp) }
    do {
      let out = try DatabaseQueue(path: temp.path, configuration: Store.configuration(key))
      try out.writeWithoutTransaction { db in
        for (i, sql) in migrations.enumerated() { try db.execute(sql: sql); try db.execute(sql: "PRAGMA user_version = \(i + 1)") }
      }
      try out.close()
    }
    try store.queue.writeWithoutTransaction { db in
      try db.execute(sql: "ATTACH DATABASE ? AS out KEY ?", arguments: [temp.path, key])
      defer { try? db.execute(sql: "DETACH DATABASE out") }
      try db.inTransaction {
        try copy(db, from: "main", to: "out")
        let made = [("backup.chats", "\(try db.count("main.conversation"))"), ("backup.messages", "\(try db.count("main.message"))"),
                    ("backup.files", "\(try db.count("main.attachment"))"), ("backup.pieces", "\(try db.count("main.attachment_chunk"))"), ("backup.made", "\(Store.now())")]
        for (k, v) in made { try db.execute(sql: "INSERT OR REPLACE INTO out.setting(key, value) VALUES (?, ?)", arguments: [k, v]) }
        return .commit
      }
    }
    let contents = try check(temp, code: code, newest: migrations.count)
    // The old file is only replaced once the new one has proved itself.
    if FileManager.default.fileExists(atPath: url.path) { _ = try FileManager.default.replaceItemAt(url, withItemAt: temp) }
    else { try FileManager.default.copyItem(at: temp, to: url) }
    return contents
  }

  /// Opens a backup and reads every page of it. Nothing is changed. A wrong code and a damaged file both fail.
  @discardableResult public static func check(_ url: URL, code: String, newest: Int = schema.count) throws -> Contents {
    let key = try passphrase(code)
    // A copy, so that the file the person chose is never written to.
    let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".db")
    try FileManager.default.copyItem(at: url, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    do {
      let q = try DatabaseQueue(path: temp.path, configuration: Store.configuration(key))
      defer { try? q.close() }
      return try q.read { db in
        let version = try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
        if version > newest { throw StoreError.tooNew }
        guard try Row.fetchAll(db, sql: "PRAGMA cipher_integrity_check").isEmpty, try String.fetchAll(db, sql: "PRAGMA integrity_check") == ["ok"], version >= 1 else { throw StoreError.damaged }
        func said(_ k: String) throws -> Int { Int(try String.fetchOne(db, sql: "SELECT value FROM setting WHERE key = ?", arguments: ["backup." + k]) ?? "") ?? -1 }
        let c = Contents(chats: try db.count("conversation"), messages: try db.count("message"), files: try db.count("attachment"), made: Date(timeIntervalSince1970: Double(try said("made")) / 1000))
        guard try said("chats") == c.chats, try said("messages") == c.messages, try said("files") == c.files, try said("pieces") == db.count("attachment_chunk") else { throw StoreError.damaged }
        return c
      }
    } catch let e as StoreError { throw e }
    catch let e as DatabaseError where e.resultCode == .SQLITE_NOTADB { throw StoreError.wrongCode }
    catch { throw StoreError.damaged }
  }

  /// Replaces what is stored with what the backup holds. The backup is checked in full first, and the swap is one
  /// transaction, so a failure leaves the old data as it was.
  @discardableResult public static func restore(_ url: URL, code: String, into store: Store) throws -> Contents {
    let contents = try check(url, code: code)
    let key = try passphrase(code)
    let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".db")
    try FileManager.default.copyItem(at: url, to: temp)
    defer { try? FileManager.default.removeItem(at: temp) }
    // An older backup is brought up to date before it is read.
    try Store.upgrade(temp, passphrase: key)
    try store.queue.writeWithoutTransaction { db in
      try db.execute(sql: "ATTACH DATABASE ? AS back KEY ?", arguments: [temp.path, key])
      defer { try? db.execute(sql: "DETACH DATABASE back") }
      try db.inTransaction {
        try Store.empty(db)
        try copy(db, from: "back", to: "main")
        try db.execute(sql: "DELETE FROM main.setting WHERE key LIKE 'backup.%'")
        try db.execute(sql: "UPDATE main.message SET state = 'stopped' WHERE state = 'streaming'")
        return .commit
      }
    }
    return contents
  }
}

/// Everything readable without Mustard: a folder with one Markdown file per chat, the files, and chats.json.
public enum Export {
  public static func write(_ store: Store, into folder: URL, name: String) throws -> URL {
    var root = folder.appending(path: name), n = 2
    while FileManager.default.fileExists(atPath: root.path) { root = folder.appending(path: "\(name) \(n)"); n += 1 }
    let chats = root.appending(path: "chats"), files = root.appending(path: "files")
    try FileManager.default.createDirectory(at: chats, withIntermediateDirectories: true)
    var all: [[String: Any]] = [], used: Set<String> = []
    for summary in try store.chats(limit: .max) {
      let c = summary.chat
      var md = "# \(c.title)\n"
      for m in try store.path(c.id) {
        md += "\n## \(m.fromUser ? "You" : "Mustard" + (m.model.map { " (\($0))" } ?? ""))\n\n\(m.body)\n"
        for f in m.files { md += "\nFile: \(f.name)\n" }
        for s in m.sources { md += "\nSource: \(s.title) \(s.url)\n" }
      }
      try md.write(to: chats.appending(path: free(safe(c.title) + ".md", &used)), atomically: true, encoding: .utf8)
      var messages: [[String: Any]] = []
      for var m in try store.everyMessage(c.id) {
        var attached: [String] = []
        for f in m.files {
          try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
          let file = free(safe(f.name), &used)
          try store.data(file: f.id).write(to: files.appending(path: file))
          attached.append("files/" + file)
        }
        m.files = []
        var row: [String: Any] = ["id": m.id, "role": m.fromUser ? "user" : "assistant", "text": m.body, "state": m.state.rawValue, "createdAt": ISO8601DateFormatter().string(from: m.created), "files": attached]
        for (k, v) in [("parent", m.parent), ("provider", m.provider), ("model", m.model), ("servedBy", m.servedBy)] { if let v { row[k] = v } }
        messages.append(row)
      }
      all.append(["id": c.id, "title": c.title, "messages": messages])
    }
    try JSONSerialization.data(withJSONObject: ["format": "mustard-export", "version": 1, "chats": all], options: [.prettyPrinted, .sortedKeys]).write(to: root.appending(path: "chats.json"))
    return root
  }

  /// A file name that cannot leave the export folder.
  static func safe(_ name: String) -> String {
    let cleaned = String(name.map { "/\\:\0".contains($0) || $0.isNewline ? "-" : $0 }).trimmingCharacters(in: CharacterSet(charactersIn: ". "))
    return cleaned.isEmpty ? "untitled" : String(cleaned.suffix(80))
  }
  private static func free(_ name: String, _ used: inout Set<String>) -> String {
    let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
    var out = name, n = 2
    while used.contains(out.lowercased()) { out = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"; n += 1 }
    used.insert(out.lowercased())
    return out
  }
}
