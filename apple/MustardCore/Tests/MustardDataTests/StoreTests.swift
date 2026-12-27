import Foundation
import GRDB
import Testing
import MustardCore
@testable import MustardData

let key = String(repeating: "ab", count: 32)
let code = "ABCD-EFGH-JKMN-PQRS-TVWX-YZ01"
let gemini = ModelChoice("gemini", "gemini-test")

func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: "mustard-test-\(UUID().uuidString)") }
func newStore(_ dir: URL = folder()) throws -> Store { try Store(url: dir.appending(path: "mustard.db"), key: key) }

/// Whether the words can be read straight from the bytes of a file.
func readable(_ url: URL, _ words: String) throws -> Bool { try Data(contentsOf: url).range(of: Data(words.utf8)) != nil }

func finish(_ store: Store, _ turn: Turn, _ text: String) throws {
  var m = try #require(try store.message(turn.replyID))
  m.body = text; m.state = .done; try store.save(m)
}

@Suite struct StoreTests {
  @Test func anAnswerThatNeverCameLeavesTheQuestionAsThePreview() throws {
    let store = try newStore()
    _ = try store.send(chat: nil, text: "Is it going to rain?", draft: "new", choice: gemini)
    #expect(try store.chats().first?.excerpt == "Is it going to rain?")
  }

  @Test func theFileIsEncryptedAndNeedsItsKey() throws {
    let dir = folder(), store = try newStore(dir)
    let t = try store.send(chat: nil, text: "a secret about basil", draft: "new", choice: gemini)
    try finish(store, t, "another secret about thyme")
    try store.close()
    let file = dir.appending(path: "mustard.db")
    #expect(try !readable(file, "basil") && !readable(file, "thyme") && !readable(file, "SQLite format"))
    #expect(throws: (any Error).self) { try Store(url: file, key: String(repeating: "cd", count: 32)) }
    let secrets = MemorySecrets()
    #expect(throws: StoreError.keyMissing) { try Store.open(folder: dir, secrets: secrets) }
    #expect(FileManager.default.fileExists(atPath: file.path))
    let again = folder()
    _ = try Store.open(folder: again, secrets: secrets).chats()
    #expect(secrets.get("database-key")?.count == 64)
    _ = try Store.open(folder: again, secrets: secrets).chats()
  }

  @Test func editingAndRetryingNeverOverwrite() throws {
    let store = try newStore()
    let first = try store.send(chat: nil, text: "one", draft: "new", choice: gemini)
    try finish(store, first, "A")
    let again = try store.retry(first.replyID, choice: gemini)
    try finish(store, again, "B")
    #expect(try store.path(first.chatID).map(\.body) == ["one", "B"])
    #expect(try store.path(first.chatID)[1].versions == [first.replyID, again.replyID])
    let follow = try store.send(chat: first.chatID, text: "two", draft: first.chatID, choice: gemini)
    try finish(store, follow, "C")
    try store.show(first.replyID)
    #expect(try store.path(first.chatID).map(\.body) == ["one", "A"])
    let edited = try store.edit(first.userID, text: "uno", choice: gemini)
    try finish(store, edited, "D")
    #expect(try store.path(first.chatID).map(\.body) == ["uno", "D"])
    #expect(try store.path(first.chatID)[0].versions == [first.userID, edited.userID])
    try store.show(first.userID)
    // Going back to the first wording follows its newest branch to the end.
    #expect(try store.path(first.chatID).map(\.body) == ["one", "B", "two", "C"])
    #expect(try store.counts().messages == 7)
    #expect(try store.chats().first?.branches == 3)
    try store.branch(from: follow.replyID)
    #expect(try store.path(first.chatID).map(\.body) == ["one", "B", "two", "C"])
  }

  @Test func draftsAndHalfAnswersSurviveAQuit() throws {
    let dir = folder()
    do {
      let store = try newStore(dir)
      let t = try store.send(chat: nil, text: "hello", draft: "new", choice: gemini)
      var m = try #require(try store.message(t.replyID)); m.body = "half an ans"; try store.save(m)
      try store.saveDraft("new", "not sent yet"); try store.saveDraft(t.chatID, "also not sent")
      try store.attach(draft: "new", name: "a.txt", mime: "text/plain", data: Data("x".utf8))
      // No close: the app was killed.
    }
    let store = try newStore(dir)
    let chat = try #require(try store.chats().first)
    let reply = try store.path(chat.id)[1]
    #expect(reply.body == "half an ans" && reply.state == .stopped)
    #expect(try store.draft("new") == "not sent yet" && store.draft(chat.id) == "also not sent")
    #expect(try store.draftFiles("new").map(\.name) == ["a.txt"])
  }

  @Test func filesAreKeptInPiecesAndSentWithTheirMessage() throws {
    let store = try newStore()
    let big = Data((0..<(chunk * 2 + 100)).map { UInt8($0 % 251) })
    let ref = try store.attach(draft: "new", name: "leaf.png", mime: "image/png", data: big)
    #expect(try store.data(file: ref.id) == big)
    #expect(throws: StoreError.tooLarge) { try store.attach(draft: "new", name: "huge", mime: "text/plain", data: Data(count: sendLimit)) }
    let t = try store.send(chat: nil, text: "", draft: "new", choice: gemini)
    #expect(try store.chat(t.chatID)?.title == "leaf.png")
    #expect(try store.draftFiles("new").isEmpty && store.path(t.chatID)[0].files == [ref])
    let edited = try store.edit(t.userID, text: "what is this", choice: gemini)
    let copy = try #require(try store.path(edited.chatID)[0].files.first)
    #expect(try copy.id != ref.id && store.data(file: copy.id) == big)
  }

  @Test func searchFindsWordsWithoutAccentsAndForgetsWhatIsDeleted() throws {
    let store = try newStore()
    let t = try store.send(chat: nil, text: "Perché il basilico è secco?", draft: "new", choice: gemini)
    try finish(store, t, "Serve più acqua.")
    try store.attach(draft: t.chatID, name: "basil_100%.txt", mime: "text/plain", data: Data("x".utf8))
    let t2 = try store.send(chat: t.chatID, text: "see file", draft: t.chatID, choice: gemini)
    try finish(store, t2, "Seen.")
    #expect(try store.search("perche").contains { $0.messageID == t.userID })
    #expect(try store.search("acq").contains { $0.messageID == t.replyID })
    #expect(try store.search("basil").contains { $0.kind == .file })
    #expect(try store.search("100").contains { $0.kind == .file })
    #expect(try store.search("acqua secco").isEmpty)
    #expect(try store.search("\"' -").isEmpty && store.search("NEAR( OR").isEmpty)
    try store.deleteChat(t.chatID)
    #expect(try store.search("perche").isEmpty && store.search("basil").isEmpty)
    #expect(try store.counts() == (0, 0, 0))
  }

  @Test func deletingEverythingLeavesNothing() throws {
    let dir = folder(), store = try newStore(dir)
    let t = try store.send(chat: nil, text: "zanzibar", draft: "new", choice: gemini)
    try finish(store, t, "ok")
    try store.saveDraft("new", "draft"); try store.set("x", "y"); try store.report("AI-01", provider: "gemini")
    try store.deleteEverything()
    #expect(try store.counts() == (0, 0, 0) && store.search("zanzibar").isEmpty && store.draft("new") == "" && store.setting("x") == nil && store.problems().isEmpty)
    // And it still works afterwards.
    _ = try store.send(chat: nil, text: "fresh start", draft: "new", choice: gemini)
    #expect(try store.search("fresh").count == 2)
  }

  @Test func aLaterSchemaKeepsTheData() throws {
    let dir = folder()
    do { let s = try newStore(dir); _ = try s.send(chat: nil, text: "kept", draft: "new", choice: gemini); try s.close() }
    let url = dir.appending(path: "mustard.db")
    let next = schema + ["ALTER TABLE conversation ADD COLUMN pinned INTEGER NOT NULL DEFAULT 0;"]
    do { let s = try Store(url: url, key: key, migrations: next); #expect(try s.chats().first?.chat.title == "kept"); try s.close() }
    #expect(throws: StoreError.tooNew) { try Store(url: url, key: key) }
  }

  @Test func theChangeListHoldsOnlyIds() throws {
    let store = try newStore()
    let t = try store.send(chat: nil, text: "private words", draft: "new", choice: gemini)
    try store.deleteChat(t.chatID)
    let rows = try store.queue.read { try Row.fetchAll($0, sql: "SELECT * FROM change").map { "\($0["kind"] as String):\($0["op"] as String)" } }
    #expect(rows.sorted() == ["conversation:delete", "message:delete", "message:delete"])
  }

  @Test func problemsAreListedOnceAndSolved() throws {
    let store = try newStore()
    try store.report("AI-04", provider: "gemini"); try store.report("AI-04", provider: "gemini")
    #expect(try store.problems().count == 1)
    try store.solve(provider: "gemini")
    #expect(try store.problems().map(\.solved) == [true])
  }
}

@Suite struct BackupTests {
  func filled() throws -> Store {
    let store = try newStore()
    let t = try store.send(chat: nil, text: "Il rosmarino", draft: "new", choice: gemini)
    try finish(store, t, "Likes sun.")
    let again = try store.retry(t.replyID, choice: gemini); try finish(store, again, "And little water.")
    try store.attach(draft: t.chatID, name: "../escape.txt", mime: "text/plain", data: Data(repeating: 65, count: chunk + 1))
    let t2 = try store.send(chat: t.chatID, text: "file", draft: t.chatID, choice: gemini); try finish(store, t2, "ok")
    try store.saveDraft("new", "half written"); try store.set("model", "gemini")
    return store
  }

  @Test func aBackupRestoresOntoACleanInstall() throws {
    let store = try filled(), file = folder().appendingPathExtension("mustardbackup")
    let made = try Backup.write(store, to: file, code: code)
    #expect((made.chats, made.messages, made.files) == (1, 5, 1))
    #expect(try !readable(file, "rosmarino") && !readable(file, "half written"))
    let clean = try newStore()
    try Backup.restore(file, code: "abcd efgh jkmn pqrs tvwx yzo1", into: clean)
    let chat = try #require(try clean.chats().first)
    #expect(try clean.path(chat.id).map(\.body) == store.path(chat.id).map(\.body))
    #expect(try clean.path(chat.id)[1].versions.count == 2)
    let ref = try #require(try clean.path(chat.id)[2].files.first)
    #expect(try clean.data(file: ref.id).count == chunk + 1)
    #expect(try clean.search("rosmarino").count == 2 && clean.draft("new") == "half written" && clean.setting("model") == "gemini")
    #expect(try clean.setting("backup.made") == nil)
    // Restoring over data replaces it.
    _ = try clean.send(chat: nil, text: "only here", draft: "x", choice: gemini)
    try Backup.restore(file, code: code, into: clean)
    #expect(try clean.counts() == (1, 5, 1) && clean.search("only").isEmpty)
    // A second backup over the first replaces it.
    try Backup.write(clean, to: file, code: code)
    #expect(try Backup.check(file, code: code).messages == 5)
  }

  @Test func aWrongOrBrokenBackupChangesNothing() throws {
    let store = try filled(), dir = folder()
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appending(path: "b.mustardbackup")
    try Backup.write(store, to: file, code: code)
    let good = try Data(contentsOf: file)
    let target = try newStore(); _ = try target.send(chat: nil, text: "mine", draft: "new", choice: gemini)
    func refused(_ bytes: Data, _ typed: String = code, _ what: String) throws {
      let f = dir.appending(path: what); try bytes.write(to: f)
      #expect(throws: StoreError.self, "\(what)") { try Backup.restore(f, code: typed, into: target) }
      #expect(try target.counts() == (1, 2, 0), "\(what)")
    }
    try refused(good, "ZZZZ-ZZZZ-ZZZZ-ZZZZ-ZZZZ-ZZZZ", "wrong code")
    try refused(good, "short", "not a code")
    try refused(good.prefix(good.count / 2), code, "cut in half")
    try refused(good.prefix(good.count - 4096), code, "last page gone")
    var flipped = good; flipped[good.count - 2000] ^= 0xff
    try refused(flipped, code, "one byte changed")
    try refused(Data("not a backup".utf8), code, "another file")
    try refused(Data(), code, "empty")
    #expect(try Data(contentsOf: file) == good)
  }

  @Test func theExportIsReadableAndStaysInItsFolder() throws {
    let store = try filled(), dir = folder()
    let out = try Export.write(store, into: dir, name: "Mustard export")
    let md = try String(contentsOf: out.appending(path: "chats/Il rosmarino.md"), encoding: .utf8)
    #expect(md.contains("Il rosmarino") && md.contains("And little water."))
    let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: out.appending(path: "chats.json"))) as? [String: Any])
    #expect(((json["chats"] as? [[String: Any]])?.first?["messages"] as? [Any])?.count == 5)
    #expect(try FileManager.default.contentsOfDirectory(atPath: out.appending(path: "files").path) == ["-escape.txt"])
    #expect(try Export.write(store, into: dir, name: "Mustard export").lastPathComponent == "Mustard export 2")
  }
}
