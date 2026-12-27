import Foundation
import Testing
import MustardCore
@testable import MustardData

/// The same stand-in server both apps are tested against.
final class StandIn: Sendable {
  let process = Process(), url: URL
  init() throws {
    let script = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../tools/fake_provider.py").standardizedFileURL
    let pipe = Pipe()
    process.executableURL = URL(filePath: "/usr/bin/env"); process.arguments = ["python3", "-I", script.path]; process.standardOutput = pipe
    try process.run()
    let port = String(decoding: pipe.fileHandleForReading.availableData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    url = try #require(URL(string: "http://127.0.0.1:\(port)"))
  }
  deinit { process.terminate() }
  func last() async throws -> [String: Any] { try #require(try JSONSerialization.jsonObject(with: await URLSession.shared.data(from: url.appending(path: "last")).0) as? [String: Any]) }
}

final class Seen: @unchecked Sendable {
  private var all: [StoredMessage] = []
  private let lock = NSLock()
  func add(_ m: StoredMessage) { lock.withLock { all.append(m) } }
  var messages: [StoredMessage] { lock.withLock { all } }
}

@Suite(.serialized) struct ReplyTests {
  let server: StandIn
  let store: Store
  init() throws { server = try StandIn(); store = try newStore() }

  func replier(key: String = "test-key") -> Replier {
    let url = server.url
    return Replier(store: store) { $0 == "gemini" ? GeminiProvider(key: key, base: url) as any Provider : OmniRouteProvider(base: url) }
  }

  func ask(_ text: String, _ choices: ModelChoice..., settings: ReplySettings = ReplySettings(), key: String = "test-key") async throws -> StoredMessage {
    let turn = try store.send(chat: nil, text: text, draft: "new", choice: choices[0])
    await replier(key: key).answer(turn, choices: choices, settings: settings) { _ in }
    return try #require(try store.message(turn.replyID))
  }

  @Test func bothProvidersAnswer() async throws {
    let g = try await ask("hello", ModelChoice("gemini", "gemini-echo"), settings: ReplySettings(maxTokens: 50))
    #expect(g.state == .done && g.body == "You said: hello 🌿 done." && g.inputTokens == 7 && g.servedBy == nil)
    var last = try await server.last()
    var body = try #require(last["body"] as? [String: Any])
    #expect(body["store"] as? Bool == false && (body["generation_config"] as? [String: Any])?["max_output_tokens"] as? Int == 50)
    #expect((last["headers"] as? [String: String])?["x-goog-api-key"] == "test-key")

    let o = try await ask("ciao è", ModelChoice("omniroute", "free/echo"))
    #expect(o.state == .done && o.body == "You said: ciao è 🌿 done." && o.servedBy == "stand-in · echo" && o.outputTokens != nil)
    last = try await server.last()
    body = try #require(last["body"] as? [String: Any])
    #expect(body["model"] as? String == "free/echo" && (last["headers"] as? [String: String])?["authorization"] == nil)
  }

  @Test func anyOpenAiStyleServiceWorksWithItsKey() async throws {
    let keyed = server.url.appending(path: "keyed/v1")
    let models = try await ServiceProvider(id: "nvidia", key: "test-key", base: keyed).models()
    #expect(models.contains { $0.choice == ModelChoice("nvidia", "maker/echo") && $0.name == "echo" })
    #expect(!models.contains { $0.choice.model.contains("embed") })
    for (key, model, code) in [("test-key", "maker/echo", nil), ("nope", "maker/echo", "AI-02"), ("test-key", "maker/pay", "AI-10")] as [(String, String, String?)] {
      let one = try newStore(), choice = ModelChoice("nvidia", model)
      let turn = try one.send(chat: nil, text: "Water the tomatoes", draft: "new", choice: choice)
      await Replier(store: one) { _ in ServiceProvider(id: "nvidia", key: key, base: keyed) }.answer(turn, choices: [choice], settings: ReplySettings()) { _ in }
      let said = try #require(try one.message(turn.replyID))
      #expect(said.error == code, "\(model) with \(key)")
      if code == nil { #expect(said.body.contains("Water the tomatoes")) }
    }
  }

  @Test func theModelListsLeaveOutWhatCannotChat() async throws {
    let g = try await GeminiProvider(key: "test-key", base: server.url).models()
    #expect(g.count == 7 && g.allSatisfy { !$0.choice.model.contains("embedding") })
    #expect(try await OmniRouteProvider(base: server.url).models().count == 7)
    await #expect(throws: ReplyError.badKey) { try await GeminiProvider(key: "wrong", base: server.url).models() }
    await #expect(throws: ReplyError.unreachable) { try await OmniRouteProvider(base: URL(string: "http://127.0.0.1:1")!).models() }
    // Plain HTTP is only for this Mac.
    await #expect(throws: ReplyError.unreachable) { try await OmniRouteProvider(base: URL(string: "http://example.com")!).models() }
  }

  @Test(arguments: [("gemini-cut", "AI-03", "You said: "), ("gemini-broken", "AI-03", "You said: "), ("gemini-limit", "AI-04", ""), ("gemini-down", "AI-05", ""), ("gemini-nope", "AI-07", "")])
  func failuresKeepWhatCame(model: String, code: String, kept: String) async throws {
    let m = try await ask("hi", ModelChoice("gemini", model))
    #expect(m.state == .failed && m.error == code && m.body == kept)
    #expect(try store.problems().map(\.code) == [code])
    // The message that was sent is still there to try again.
    #expect(try store.path(m.chatID).first?.body == "hi")
  }

  @Test func aCutOpenAIReplyFailsToo() async throws {
    let m = try await ask("hi", ModelChoice("omniroute", "free/cut"))
    #expect(m.state == .failed && m.error == "AI-03" && m.body == "You said: ")
  }

  @Test func aWrongKeyAndNoServer() async throws {
    #expect(try await ask("hi", ModelChoice("gemini", "gemini-echo"), key: "wrong").error == "AI-02")
    let turn = try store.send(chat: nil, text: "hi", draft: "new", choice: ModelChoice("omniroute", "x"))
    await Replier(store: store) { _ in OmniRouteProvider(base: URL(string: "http://127.0.0.1:1")!) }.answer(turn, choices: [ModelChoice("omniroute", "x")], settings: ReplySettings()) { _ in }
    #expect(try store.message(turn.replyID)?.error == "AI-01")
  }

  @Test func anotherModelIsOnlyAskedWhenNothingArrived() async throws {
    let m = try await ask("hi", ModelChoice("gemini", "gemini-limit"), ModelChoice("omniroute", "free/echo"))
    #expect(m.state == .done && m.provider == "omniroute" && m.body.hasPrefix("You said: hi"))
    let partial = try await ask("hi", ModelChoice("gemini", "gemini-cut"), ModelChoice("omniroute", "free/echo"))
    #expect(partial.state == .failed && partial.provider == "gemini")
  }

  @Test func stopKeepsWhatArrived() async throws {
    let turn = try store.send(chat: nil, text: "go", draft: "new", choice: ModelChoice("gemini", "gemini-slow"))
    let seen = Seen(), replier = replier()
    let task = Task { await replier.answer(turn, choices: [ModelChoice("gemini", "gemini-slow")], settings: ReplySettings()) { seen.add($0) } }
    for _ in 0..<200 { if seen.messages.contains(where: { $0.body.contains("word3") }) { break }; try await Task.sleep(for: .milliseconds(50)) }
    // Saved while it is still arriving.
    #expect(try store.message(turn.replyID)?.state == .streaming && store.message(turn.replyID)?.body.isEmpty == false)
    task.cancel(); await task.value
    let m = try #require(try store.message(turn.replyID))
    #expect(m.state == .stopped && m.body.hasPrefix("word0 word1") && !m.body.contains("word199") && m.error == nil)
    #expect(try store.problems().isEmpty)
  }

  @Test func filesGoWithTheMessage() async throws {
    try store.attach(draft: "new", name: "leaf.png", mime: "image/png", data: Data([1, 2, 3]))
    let m = try await ask("see", ModelChoice("gemini", "gemini-echo"))
    #expect(m.body == "You said: see (with 1 file) 🌿 done.")
    try store.attach(draft: "new", name: "doc.pdf", mime: "application/pdf", data: Data([37, 80, 68, 70, 0]))
    let refused = try await ask("read", ModelChoice("omniroute", "free/echo"))
    #expect(refused.state == .failed && refused.error == "AI-09")
  }
}

/// The real model on this Mac, so only on a Mac that has it. What it says is its own; that it answers is what is checked.
@Suite(.enabled(if: AppleProvider.unavailable == nil)) struct AppleModelTests {
  @Test func theModelOnThisMacAnswersAndRemembersTheTurnsBefore() async throws {
    let store = try newStore()
    let replier = Replier(store: store) { _ in AppleProvider() }
    let first = try store.send(chat: nil, text: "My tomato plant is called Nora. Say hello to it in a few words.", draft: "new", choice: AppleProvider.choice)
    await replier.answer(first, choices: [AppleProvider.choice], settings: ReplySettings()) { _ in }
    let hello = try #require(try store.message(first.replyID))
    #expect(hello.state == .done && !hello.body.isEmpty, "\(hello.error ?? "")")
    let next = try store.send(chat: first.chatID, text: "What is my plant called? Answer with the name only.", draft: "x", choice: AppleProvider.choice)
    await replier.answer(next, choices: [AppleProvider.choice], settings: ReplySettings(maxTokens: 40)) { _ in }
    let name = try #require(try store.message(next.replyID))
    print("on-device model said:", hello.body, "|", name.body)
    #expect(name.state == .done && name.body.localizedCaseInsensitiveContains("Nora"))
  }

  @Test func itIsNotGivenPictures() {
    #expect(throws: ReplyError.cannotReadFile) { try AppleProvider.words(ChatTurn(fromUser: true, text: "x", files: [FilePart(name: "a.png", mime: "image/png", data: Data([0, 1]))])) }
  }
}
