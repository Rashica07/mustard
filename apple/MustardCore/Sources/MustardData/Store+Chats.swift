import Foundation
import GRDB
import MustardCore

public struct Chat: Sendable, Equatable, Identifiable {
  public let id, title: String
  public let head, provider, model: String?
  public let updated: Date
}

public struct ChatSummary: Sendable, Equatable, Identifiable {
  public let chat: Chat
  public let excerpt: String
  /// Ways the chat continues. One means it never branched.
  public let branches: Int
  public var id: String { chat.id }
}

public enum ReplyState: String, Sendable { case done, streaming, stopped, failed }

public struct StoredMessage: Sendable, Equatable, Identifiable {
  public let id, chatID: String
  public let parent: String?
  public let fromUser: Bool
  public var body: String
  public var state: ReplyState
  public var error, provider, model, servedBy: String?
  public var inputTokens, outputTokens: Int?
  public var sources: [Source]
  public let created: Date
  public var files: [FileRef]
  /// The other ways this turn went, oldest first, this one included.
  public var versions: [String]
}

public struct Source: Sendable, Equatable, Codable { public let title, url: String; public init(title: String, url: String) { self.title = title; self.url = url } }

/// Who should answer.
public struct ModelChoice: Sendable, Equatable, Hashable, Codable {
  public let provider, model: String
  public init(_ provider: String, _ model: String) { self.provider = provider; self.model = model }
}

/// Where a new message goes: the ids of what was made.
public struct Turn: Sendable, Equatable { public let chatID, userID, replyID: String }

private func date(_ ms: Int64) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }

private extension Chat {
  init(_ r: Row) { self.init(id: r["id"], title: r["title"], head: r["head_id"], provider: r["provider"], model: r["model"], updated: date(r["updated_at"])) }
}

extension Store {
  public func chat(_ id: String) throws -> Chat? { try queue.read { try Row.fetchOne($0, sql: "SELECT * FROM conversation WHERE id = ?", arguments: [id]).map(Chat.init) } }

  /// Newest first.
  public func chats(limit: Int = 500) throws -> [ChatSummary] {
    try queue.read { db in
      try Row.fetchAll(db, sql: """
        SELECT c.*, substr(coalesce(nullif(h.body, ''), p.body, ''), 1, 160) AS excerpt,
          (SELECT count(*) FROM message m WHERE m.conversation_id = c.id AND NOT EXISTS (SELECT 1 FROM message k WHERE k.parent_id = m.id)) AS leaves
        FROM conversation c LEFT JOIN message h ON h.id = c.head_id LEFT JOIN message p ON p.id = h.parent_id ORDER BY c.updated_at DESC, c.rowid DESC LIMIT ?
        """, arguments: [limit]).map { ChatSummary(chat: Chat($0), excerpt: $0["excerpt"], branches: $0["leaves"]) }
    }
  }

  /// The chat as it reads now: from the first message to the one at its head.
  public func path(_ chatID: String) throws -> [StoredMessage] { try queue.read { try Self.path($0, chatID) } }

  static func path(_ db: Database, _ chatID: String) throws -> [StoredMessage] {
    let head = try String.fetchOne(db, sql: "SELECT head_id FROM conversation WHERE id = ?", arguments: [chatID])
    return try head.map { try ancestors(db, $0) } ?? []
  }

  /// A message and everything before it, first to last.
  public func ancestors(of messageID: String) throws -> [StoredMessage] { try queue.read { try Self.ancestors($0, messageID) } }

  static func ancestors(_ db: Database, _ messageID: String) throws -> [StoredMessage] {
    let rows = try Row.fetchAll(db, sql: """
      WITH RECURSIVE up(id, depth) AS (
        SELECT ?, 0
        UNION ALL SELECT m.parent_id, up.depth + 1 FROM message m JOIN up ON m.id = up.id)
      SELECT m.* FROM up JOIN message m ON m.id = up.id ORDER BY up.depth DESC
      """, arguments: [messageID])
    return try rows.map { try message(db, $0) }
  }

  /// Every message of a chat, all branches, oldest first.
  public func everyMessage(_ chatID: String) throws -> [StoredMessage] {
    try queue.read { db in try Row.fetchAll(db, sql: "SELECT * FROM message WHERE conversation_id = ? ORDER BY created_at, rowid", arguments: [chatID]).map { try Self.message(db, $0) } }
  }

  private static func message(_ db: Database, _ r: Row) throws -> StoredMessage {
    let id: String = r["id"], parent: String? = r["parent_id"], chat: String = r["conversation_id"], role: String = r["role"]
    let versions = try String.fetchAll(db, sql: "SELECT id FROM message WHERE conversation_id = ? AND parent_id IS ? AND role = ? ORDER BY created_at, rowid", arguments: [chat, parent, role])
    let sources = (r["citations"] as String?).flatMap { try? JSONDecoder().decode([Source].self, from: Data($0.utf8)) } ?? []
    return StoredMessage(id: id, chatID: chat, parent: parent, fromUser: role == "user", body: r["body"], state: ReplyState(rawValue: r["state"]) ?? .failed,
      error: r["error_code"], provider: r["provider"], model: r["model"], servedBy: r["served_by"], inputTokens: r["input_tokens"], outputTokens: r["output_tokens"],
      sources: sources, created: date(r["created_at"]), files: try files(db, message: id), versions: versions)
  }

  private static func add(_ db: Database, chat: String, parent: String?, role: String, body: String, state: ReplyState, choice: ModelChoice?) throws -> String {
    let id = newID(), at = now()
    try db.execute(sql: "INSERT INTO message(id, conversation_id, parent_id, role, body, state, provider, model, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
      arguments: [id, chat, parent, role, body, state.rawValue, choice?.provider, choice?.model, at])
    try db.execute(sql: "UPDATE conversation SET head_id = ?, updated_at = ? WHERE id = ?", arguments: [id, at, chat])
    return id
  }

  /// Saves what was written, moves the files waiting in its box onto it, empties the box and makes room for the answer.
  /// All of it happens together, so a crash leaves either the draft or the message, never neither.
  public func send(chat chatID: String?, text: String, draft: String, choice: ModelChoice) throws -> Turn {
    try queue.write { db in
      let id: String
      if let chatID { id = chatID } else {
        id = Self.newID()
        let name = try String.fetchOne(db, sql: "SELECT name FROM attachment WHERE draft_id = ? ORDER BY created_at LIMIT 1", arguments: [draft])
        let at = Self.now()
        try db.execute(sql: "INSERT INTO conversation(id, title, created_at, updated_at) VALUES (?, ?, ?, ?)",
          arguments: [id, SearchWords.title(text.isEmpty ? name ?? "New chat" : text), at, at])
      }
      let head = try String.fetchOne(db, sql: "SELECT head_id FROM conversation WHERE id = ?", arguments: [id])
      let user = try Self.add(db, chat: id, parent: head, role: "user", body: text, state: .done, choice: nil)
      try db.execute(sql: "UPDATE attachment SET message_id = ?, draft_id = NULL WHERE draft_id = ?", arguments: [user, draft])
      try db.execute(sql: "DELETE FROM draft WHERE id = ?", arguments: [draft])
      let reply = try Self.add(db, chat: id, parent: user, role: "assistant", body: "", state: .streaming, choice: choice)
      return Turn(chatID: id, userID: user, replyID: reply)
    }
  }

  /// Asks again: a second answer beside the first. Given a message of yours, it answers that one once more.
  public func retry(_ messageID: String, choice: ModelChoice) throws -> Turn {
    try queue.write { db in
      guard let r = try Row.fetchOne(db, sql: "SELECT * FROM message WHERE id = ?", arguments: [messageID]) else { throw StoreError.missing }
      let chat: String = r["conversation_id"], user: String? = (r["role"] as String) == "user" ? messageID : r["parent_id"]
      guard let user else { throw StoreError.missing }
      let reply = try Self.add(db, chat: chat, parent: user, role: "assistant", body: "", state: .streaming, choice: choice)
      return Turn(chatID: chat, userID: user, replyID: reply)
    }
  }

  /// Changes a message by writing a new one beside it. The old one and everything after it stay.
  public func edit(_ messageID: String, text: String, choice: ModelChoice) throws -> Turn {
    try queue.write { db in
      guard let r = try Row.fetchOne(db, sql: "SELECT * FROM message WHERE id = ?", arguments: [messageID]) else { throw StoreError.missing }
      let chat: String = r["conversation_id"]
      let user = try Self.add(db, chat: chat, parent: r["parent_id"], role: "user", body: text, state: .done, choice: nil)
      // The same files go with the new wording.
      for f in try Self.files(db, message: messageID) {
        let copy = Self.newID()
        try db.execute(sql: "INSERT INTO attachment(id, message_id, name, mime, size, created_at) VALUES (?, ?, ?, ?, ?, ?)", arguments: [copy, user, f.name, f.mime, f.size, Self.now()])
        try db.execute(sql: "INSERT INTO attachment_chunk(attachment_id, seq, data) SELECT ?, seq, data FROM attachment_chunk WHERE attachment_id = ?", arguments: [copy, f.id])
      }
      let reply = try Self.add(db, chat: chat, parent: user, role: "assistant", body: "", state: .streaming, choice: choice)
      return Turn(chatID: chat, userID: user, replyID: reply)
    }
  }

  /// Shows another version of a turn, following it to the newest end.
  public func show(_ messageID: String) throws {
    try queue.write { db in
      var leaf = messageID
      while let next = try String.fetchOne(db, sql: "SELECT id FROM message WHERE parent_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 1", arguments: [leaf]) { leaf = next }
      try db.execute(sql: "UPDATE conversation SET head_id = ? WHERE id = (SELECT conversation_id FROM message WHERE id = ?)", arguments: [leaf, messageID])
    }
  }

  /// Continue from this answer: the next message starts a new branch here.
  public func branch(from messageID: String) throws {
    try queue.write { try $0.execute(sql: "UPDATE conversation SET head_id = ? WHERE id = (SELECT conversation_id FROM message WHERE id = ?)", arguments: [messageID, messageID]) }
  }

  public func save(_ m: StoredMessage) throws {
    let sources = m.sources.isEmpty ? nil : (try? JSONEncoder().encode(m.sources)).map { String(decoding: $0, as: UTF8.self) }
    try queue.write { db in
      try db.execute(sql: "UPDATE message SET body = ?, state = ?, error_code = ?, provider = ?, model = ?, served_by = ?, input_tokens = ?, output_tokens = ?, citations = ? WHERE id = ?",
        arguments: [m.body, m.state.rawValue, m.error, m.provider, m.model, m.servedBy, m.inputTokens, m.outputTokens, sources, m.id])
    }
  }

  public func message(_ id: String) throws -> StoredMessage? {
    try queue.read { db in try Row.fetchOne(db, sql: "SELECT * FROM message WHERE id = ?", arguments: [id]).map { try Self.message(db, $0) } }
  }

  public func setModel(chat: String, _ choice: ModelChoice?) throws {
    try queue.write { try $0.execute(sql: "UPDATE conversation SET provider = ?, model = ? WHERE id = ?", arguments: [choice?.provider, choice?.model, chat]) }
  }

  public func rename(chat: String, to title: String) throws {
    let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
    if !t.isEmpty { try queue.write { try $0.execute(sql: "UPDATE conversation SET title = ? WHERE id = ?", arguments: [t, chat]) } }
  }

  /// Removes the chat, its messages, files, draft and search entries.
  public func deleteChat(_ id: String) throws {
    try queue.write { db in
      try db.execute(sql: "DELETE FROM attachment WHERE draft_id = ?", arguments: [id])
      try db.execute(sql: "DELETE FROM draft WHERE id = ?", arguments: [id])
      try db.execute(sql: "DELETE FROM conversation WHERE id = ?", arguments: [id])
    }
  }

  /// How many of each thing is stored.
  public func counts() throws -> (chats: Int, messages: Int, files: Int) {
    try queue.read { try ($0.count("conversation"), $0.count("message"), $0.count("attachment")) }
  }

  public func deleteEverything() throws {
    try queue.write { db in
      try Self.empty(db)
      try db.execute(sql: "DELETE FROM change")
    }
    try queue.vacuum()
  }

  /// Clears every table. For this many rows the search index is rebuilt afterwards, which is far quicker than
  /// removing words one by one.
  static func empty(_ db: Database) throws {
    for t in ["message_fts", "title_fts"] { try db.execute(sql: "INSERT INTO \(t)(\(t), rank) VALUES ('secure-delete', 0)") }
    for t in ["attachment_chunk", "attachment", "draft", "conversation", "message", "setting", "problem"] { try db.execute(sql: "DELETE FROM \(t)") }
    for t in ["message_fts", "title_fts"] {
      try db.execute(sql: "INSERT INTO \(t)(\(t)) VALUES ('rebuild')")
      try db.execute(sql: "INSERT INTO \(t)(\(t), rank) VALUES ('secure-delete', 1)")
    }
  }
}

extension Database {
  func count(_ table: String) throws -> Int { try Int.fetchOne(self, sql: "SELECT count(*) FROM \(table)") ?? 0 }
}
