import Foundation
import GRDB
import MustardCore

public struct FileRef: Sendable, Equatable, Identifiable {
  public let id, name, mime: String
  public let size: Int
}

/// Files are kept in pieces, because Android cannot read more than 2 MB in one row and both apps share the format.
let chunk = 512 * 1024

extension Store {
  public func draft(_ id: String) throws -> String { try queue.read { try String.fetchOne($0, sql: "SELECT body FROM draft WHERE id = ?", arguments: [id]) ?? "" } }
  public func saveDraft(_ id: String, _ body: String) throws {
    try queue.write { db in
      if body.isEmpty { try db.execute(sql: "DELETE FROM draft WHERE id = ?", arguments: [id]) }
      else { try db.execute(sql: "INSERT OR REPLACE INTO draft(id, body, updated_at) VALUES (?, ?, ?)", arguments: [id, body, Self.now()]) }
    }
  }

  @discardableResult public func attach(draft: String, name: String, mime: String, data: Data) throws -> FileRef {
    try queue.write { db in
      let used = try Int.fetchOne(db, sql: "SELECT coalesce(sum(size), 0) FROM attachment WHERE draft_id = ?", arguments: [draft]) ?? 0
      if used + data.count > sendLimit { throw StoreError.tooLarge }
      let id = Self.newID()
      try db.execute(sql: "INSERT INTO attachment(id, draft_id, name, mime, size, created_at) VALUES (?, ?, ?, ?, ?, ?)", arguments: [id, draft, name, mime, data.count, Self.now()])
      for (seq, start) in stride(from: 0, to: data.count, by: chunk).enumerated() {
        try db.execute(sql: "INSERT INTO attachment_chunk(attachment_id, seq, data) VALUES (?, ?, ?)",
          arguments: [id, seq, data.subdata(in: data.startIndex + start ..< data.startIndex + min(start + chunk, data.count))])
      }
      return FileRef(id: id, name: name, mime: mime, size: data.count)
    }
  }

  public func draftFiles(_ draft: String) throws -> [FileRef] {
    try queue.read { try Row.fetchAll($0, sql: "SELECT * FROM attachment WHERE draft_id = ? ORDER BY created_at, rowid", arguments: [draft]).map(Self.ref) }
  }
  static func files(_ db: Database, message: String) throws -> [FileRef] {
    try Row.fetchAll(db, sql: "SELECT * FROM attachment WHERE message_id = ? ORDER BY created_at, rowid", arguments: [message]).map(ref)
  }
  private static func ref(_ r: Row) -> FileRef { FileRef(id: r["id"], name: r["name"], mime: r["mime"], size: r["size"]) }

  public func data(file id: String) throws -> Data {
    try queue.read { db in try Data.fetchAll(db, sql: "SELECT data FROM attachment_chunk WHERE attachment_id = ? ORDER BY seq", arguments: [id]).reduce(into: Data()) { $0.append($1) } }
  }

  public func removeFile(_ id: String) throws { try queue.write { try $0.execute(sql: "DELETE FROM attachment WHERE id = ?", arguments: [id]) } }

  /// Every file that has been sent, newest first.
  public func sentFiles() throws -> [(file: FileRef, chatID: String, chat: String, at: Date)] {
    try queue.read { db in
      try Row.fetchAll(db, sql: """
        SELECT a.*, c.id AS chat_id, c.title AS chat_title FROM attachment a JOIN message m ON m.id = a.message_id JOIN conversation c ON c.id = m.conversation_id
        ORDER BY a.created_at DESC LIMIT 200
        """).map { (Self.ref($0), $0["chat_id"], $0["chat_title"], Date(timeIntervalSince1970: Double($0["created_at"] as Int64) / 1000)) }
    }
  }

  // MARK: search

  public struct Found: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable { case chat, file }
    public let id: String
    public let kind: Kind
    public let chatID, messageID, title, text: String
    public let at: Date
  }

  /// Chat titles, messages and file names. Runs on this device only.
  public func search(_ typed: String) throws -> [Found] {
    guard let q = SearchWords.query(typed) else { return [] }
    let words = typed.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    return try queue.read { db in
      let titles = try Row.fetchAll(db, sql: """
        SELECT c.id AS id, c.id AS chat, '' AS message, c.title AS title, '' AS text, c.updated_at AS at FROM title_fts
        JOIN conversation c ON c.rowid = title_fts.rowid WHERE title_fts MATCH ? ORDER BY c.updated_at DESC LIMIT 30
        """, arguments: [q])
      let messages = try Row.fetchAll(db, sql: """
        SELECT m.id AS id, c.id AS chat, m.id AS message, c.title AS title, snippet(message_fts, 0, '', '', '…', 16) AS text, m.created_at AS at FROM message_fts
        JOIN message m ON m.rowid = message_fts.rowid JOIN conversation c ON c.id = m.conversation_id WHERE message_fts MATCH ? ORDER BY message_fts.rank LIMIT 100
        """, arguments: [q])
      let like = words.map { _ in "a.name LIKE ? ESCAPE '\\'" }.joined(separator: " AND ")
      let files = try Row.fetchAll(db, sql: """
        SELECT a.id AS id, c.id AS chat, m.id AS message, a.name AS title, c.title AS text, a.created_at AS at FROM attachment a
        JOIN message m ON m.id = a.message_id JOIN conversation c ON c.id = m.conversation_id WHERE \(like) ORDER BY a.created_at DESC LIMIT 30
        """, arguments: StatementArguments(words.map { "%\($0)%" }))
      func found(_ kind: Found.Kind) -> (Row) -> Found {
        { r in Found(id: r["id"], kind: kind, chatID: r["chat"], messageID: r["message"], title: r["title"], text: r["text"], at: Date(timeIntervalSince1970: Double(r["at"] as Int64) / 1000)) }
      }
      return titles.map(found(.chat)) + messages.map(found(.chat)) + files.map(found(.file))
    }
  }
}
