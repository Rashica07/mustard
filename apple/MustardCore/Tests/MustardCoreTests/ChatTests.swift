import Foundation
import Testing
@testable import MustardCore

struct ReplyCase: Decodable { let file: String; let shape: ReplyReader.Shape; let text: String; let input, output, sources: Int; let finished: Bool; let error: String }
struct HTTPCase: Decodable { let status: Int; let body, code: String }
struct ProviderFile: Decodable { let cases: [ReplyCase]; let http: [HTTPCase] }
struct TypedCase: Decodable { let typed: String; let expect: String? }
struct TitleCase: Decodable { let message, expect: String }
struct MarkCase: Decodable { let text: String; let blocks: [[String]] }
struct LineCase: Decodable { let line, language: String; let pieces: [[String]] }
struct WordFile: Decodable { let codes, queries: [TypedCase]; let titles: [TitleCase]; let markdown: [MarkCase]; let highlight: [LineCase] }

@Suite struct ChatTests {
  @Test func recordedReplies() throws {
    let f = try fixture("fixtures/providers.json", as: ProviderFile.self)
    #expect(f.cases.count >= 7)
    for c in f.cases {
      var reader = ReplyReader(c.shape), text = "", input = 0, output = 0, sources = 0, finished = 0, error = ""
      let lines = try String(contentsOf: contracts.appending(path: "fixtures/providers/\(c.file).txt"), encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false)
      do {
        for line in lines {
          for e in try reader.read(String(line)) {
            switch e {
            case .text(let t): text += t
            case .usage(let i, let o): input = i ?? 0; output = o ?? 0
            case .source: sources += 1
            case .finished: finished += 1
            case .servedBy: break
            }
          }
        }
      } catch let e as ReplyError { error = e.code }
      #expect(text == c.text, "\(c.file)")
      #expect((input, output, sources, finished) == (c.input, c.output, c.sources, c.finished ? 1 : 0), "\(c.file)")
      #expect(error == c.error, "\(c.file)")
    }
    for h in f.http { #expect(ReplyError.http(h.status, body: h.body).code == h.code, "\(h.status) \(h.body)") }
  }

  @Test func codesQueriesTitlesAndMarkdown() throws {
    let f = try fixture("fixtures/words.json", as: WordFile.self)
    for c in f.codes { #expect(RecoveryCode.normalise(c.typed) == c.expect, "\(c.typed)") }
    for c in f.queries { #expect(SearchWords.query(c.typed) == c.expect, "\(c.typed)") }
    for c in f.titles { #expect(SearchWords.title(c.message) == c.expect) }
    for c in f.markdown { #expect(Markdown.blocks(c.text).map { [$0.kind, $0.text, $0.extra ?? ""] } == c.blocks) }
    for c in f.highlight {
      #expect(Highlight.line(c.line, language: c.language).map { [$0.text, $0.kind.rawValue] } == c.pieces, "\(c.line)")
      #expect(Highlight.line(c.line, language: c.language).map(\.text).joined() == c.line)
    }
    let made = (0..<50).map { _ in RecoveryCode.make() }
    #expect(Set(made).count == 50)
    for m in made { #expect(RecoveryCode.normalise(m) == m.filter { $0 != "-" }) }
  }

  @Test func whatIsSent() throws {
    let photo = FilePart(name: "leaf.png", mime: "image/png", data: Data([1, 2, 3]))
    let notes = FilePart(name: "notes.txt", mime: "text/plain", data: Data("soil".utf8))
    let turns = [ChatTurn(fromUser: true, text: "Look", files: [photo, notes]), ChatTurn(fromUser: false, text: "Seen"), ChatTurn(fromUser: false, text: ""), ChatTurn(fromUser: true, text: "More")]
    let g = try Gemini.body(model: "m", turns: turns, settings: ReplySettings(maxTokens: 100, thinking: "low"))
    #expect(g["store"] as? Bool == false && g["stream"] as? Bool == true)
    #expect(g["system_instruction"] as? String == modelInstructions)
    let steps = try #require(g["input"] as? [[String: Any]])
    #expect(steps.map { $0["type"] as? String } == ["user_input", "model_output", "user_input"])
    #expect((steps[0]["content"] as? [[String: Any]])?.map { $0["type"] as? String } == ["image", "text", "text"])
    #expect((g["generation_config"] as? [String: Any])?["thinking_level"] as? String == "low")
    #expect(try Gemini.body(model: "m", turns: turns, settings: ReplySettings())["generation_config"] == nil)

    let o = try OpenAI.body(model: "m", turns: turns, settings: ReplySettings(maxTokens: 100))
    let messages = try #require(o["messages"] as? [[String: Any]])
    #expect(messages.map { $0["role"] as? String } == ["system", "user", "assistant", "user"])
    // Every model is told who it is and what not to do, ahead of anything the person wrote.
    #expect(messages[0]["content"] as? String == modelInstructions && modelInstructions.contains("You are Mustard"))
    #expect((messages[1]["content"] as? [[String: Any]])?.count == 2)
    #expect(messages[3]["content"] as? String == "More")

    let pdf = [ChatTurn(fromUser: true, text: "", files: [FilePart(name: "a.pdf", mime: "application/pdf", data: Data([37, 80, 0]))])]
    #expect(throws: ReplyError.cannotReadFile) { try OpenAI.body(model: "m", turns: pdf, settings: ReplySettings()) }
    #expect(throws: Never.self) { try Gemini.body(model: "m", turns: pdf, settings: ReplySettings()) }
    let binary = [ChatTurn(fromUser: true, text: "", files: [FilePart(name: "a.bin", mime: "application/octet-stream", data: Data([0, 1]))])]
    #expect(throws: ReplyError.cannotReadFile) { try Gemini.body(model: "m", turns: binary, settings: ReplySettings()) }
  }
}
