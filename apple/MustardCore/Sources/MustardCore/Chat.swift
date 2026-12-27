import Foundation

// How Mustard talks to an AI, without any networking: what is sent and how the reply is read.
// Both apps follow the same rules, checked by contracts/fixtures.

public struct FilePart: Sendable, Equatable {
  public let name, mime: String
  public let data: Data
  public init(name: String, mime: String, data: Data) { self.name = name; self.mime = mime; self.data = data }
  public var isImage: Bool { mime.hasPrefix("image/") }
  public var isPDF: Bool { mime == "application/pdf" }
  /// Text and code are put into the message as words, so every model can read them.
  public var asText: String? {
    guard !isImage, !isPDF, !data.contains(0), let s = String(data: data, encoding: .utf8) else { return nil }
    return "File \(name):\n```\n\(s)\n```"
  }
}

public struct ChatTurn: Sendable, Equatable {
  public let fromUser: Bool
  public let text: String
  public let files: [FilePart]
  public init(fromUser: Bool, text: String, files: [FilePart] = []) { self.fromUser = fromUser; self.text = text; self.files = files }
}

/// The few settings a person can change. Nil means the provider's own choice.
public struct ReplySettings: Sendable, Equatable, Codable {
  public var maxTokens: Int?
  /// "low", "medium" or "high". Only Gemini takes it.
  public var thinking: String?
  public init(maxTokens: Int? = nil, thinking: String? = nil) { self.maxTokens = maxTokens; self.thinking = thinking }
}

public enum ReplyEvent: Sendable, Equatable {
  case text(String)
  case servedBy(String)
  case usage(input: Int?, output: Int?)
  case source(title: String, url: String)
  /// The provider said the answer is complete. A reply that ends without it was cut off.
  case finished
}

/// Why an answer failed, as one of the codes in contracts/design/errors.json. It never carries the provider's words,
/// which could repeat what was written.
public struct ReplyError: Error, Equatable, Sendable {
  public let code: String
  public init(_ code: String) { self.code = code }

  public static let unreachable = ReplyError("AI-01"), badKey = ReplyError("AI-02"), cutOff = ReplyError("AI-03"), tooMany = ReplyError("AI-04")
  public static let providerTrouble = ReplyError("AI-05"), tooLarge = ReplyError("AI-06"), noSuchModel = ReplyError("AI-07"), refused = ReplyError("AI-08"), cannotReadFile = ReplyError("AI-09"), needsPayment = ReplyError("AI-10")

  public static func http(_ status: Int, body: String) -> ReplyError {
    let said = body.lowercased()
    if said.contains("api key") || said.contains("api_key") { return .badKey }
    switch status {
    case 401, 403: return .badKey
    case 402: return .needsPayment
    case 404: return .noSuchModel
    case 413: return .tooLarge
    case 429: return .tooMany
    case 400 where said.contains("too large") || said.contains("token count") || said.contains("context length"): return .tooLarge
    default: return .providerTrouble
    }
  }
}

/// Files sent with one request, counted before encoding. Gemini takes 20 MB in all, and encoding adds a third.
public let sendLimit = 12 * 1024 * 1024

public enum Gemini {
  public static func body(model: String, turns: [ChatTurn], settings: ReplySettings) throws -> [String: Any] {
    var input: [[String: Any]] = []
    for t in turns {
      var content: [[String: Any]] = []
      for f in t.files {
        if f.isImage { content.append(["type": "image", "data": f.data.base64EncodedString(), "mime_type": f.mime]) }
        else if f.isPDF { content.append(["type": "document", "data": f.data.base64EncodedString(), "mime_type": f.mime]) }
        else if let s = f.asText { content.append(["type": "text", "text": s]) }
        else { throw ReplyError.cannotReadFile }
      }
      if !t.text.isEmpty { content.append(["type": "text", "text": t.text]) }
      if !content.isEmpty { input.append(["type": t.fromUser ? "user_input" : "model_output", "content": content]) }
    }
    // Google keeps nothing: store is false on every request.
    var body: [String: Any] = ["model": model, "system_instruction": modelInstructions, "input": input, "store": false, "stream": true]
    var config: [String: Any] = [:]
    if let m = settings.maxTokens { config["max_output_tokens"] = m }
    if let t = settings.thinking { config["thinking_level"] = t }
    if !config.isEmpty { body["generation_config"] = config }
    return body
  }
}

/// The OpenAI shape, which OmniRoute speaks.
public enum OpenAI {
  public static func body(model: String, turns: [ChatTurn], settings: ReplySettings, usage: Bool = true) throws -> [String: Any] {
    var messages: [[String: Any]] = [["role": "system", "content": modelInstructions]]
    for t in turns {
      var words: [String] = []
      var images: [[String: Any]] = []
      for f in t.files {
        if f.isImage { images.append(["type": "image_url", "image_url": ["url": "data:\(f.mime);base64,\(f.data.base64EncodedString())"]]) }
        else if let s = f.asText { words.append(s) }
        else { throw ReplyError.cannotReadFile }
      }
      if !t.text.isEmpty { words.append(t.text) }
      let text = words.joined(separator: "\n\n")
      if text.isEmpty && images.isEmpty { continue }
      let content: Any = images.isEmpty ? text : images + (text.isEmpty ? [] : [["type": "text", "text": text]])
      messages.append(["role": t.fromUser ? "user" : "assistant", "content": content])
    }
    var body: [String: Any] = ["model": model, "messages": messages, "stream": true]
    // Some services refuse a field they do not know, so it is only asked of OmniRoute, which does.
    if usage { body["stream_options"] = ["include_usage": true] }
    if let m = settings.maxTokens { body["max_tokens"] = m }
    return body
  }
}

/// Reads a streamed reply one line at a time. Blank lines are not needed.
public struct ReplyReader: Sendable {
  public enum Shape: String, Sendable, Codable { case gemini, openai }
  let shape: Shape
  private var event = ""
  private var finished = false
  public init(_ shape: Shape) { self.shape = shape }

  public mutating func read(_ line: String) throws -> [ReplyEvent] {
    if line.hasPrefix("event:") { event = line.dropFirst(6).trimmingCharacters(in: .whitespaces); return [] }
    guard line.hasPrefix("data:") else { return [] }
    let data = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
    if data == "[DONE]" { return finish() }
    guard let j = (try? JSONSerialization.jsonObject(with: Data(data.utf8))) as? [String: Any] else { throw ReplyError.cutOff }
    return try shape == .gemini ? gemini(j) : openai(j)
  }

  private mutating func finish() -> [ReplyEvent] { if finished { return [] }; finished = true; return [.finished] }

  private mutating func gemini(_ j: [String: Any]) throws -> [ReplyEvent] {
    let kind = j["event_type"] as? String ?? event
    if kind == "error" || j["error"] != nil {
      let e = j["error"] as? [String: Any]
      let code = (e?["code"] as? String) ?? (e?["code"] as? NSNumber)?.stringValue ?? ""
      let said = (code + " " + (e?["message"] as? String ?? "")).lowercased()
      if said.contains("resource_exhausted") || said.contains("rate") && said.contains("limit") || code == "429" { throw ReplyError.tooMany }
      if said.contains("safety") || said.contains("blocked") { throw ReplyError.refused }
      throw ReplyError.providerTrouble
    }
    if let step = j["delta"] as? [String: Any] {
      if step["type"] as? String == "text", let t = step["text"] as? String { return [.text(t)] }
      return []
    }
    guard kind == "interaction.completed", let done = j["interaction"] as? [String: Any] else { return [] }
    if let status = done["status"] as? String, status == "failed" || status == "cancelled" { throw ReplyError.providerTrouble }
    var out: [ReplyEvent] = []
    if let u = done["usage"] as? [String: Any] { out.append(.usage(input: (u["total_input_tokens"] as? NSNumber)?.intValue, output: (u["total_output_tokens"] as? NSNumber)?.intValue)) }
    return out + finish()
  }

  private mutating func openai(_ j: [String: Any]) throws -> [ReplyEvent] {
    if let e = j["error"] as? [String: Any] { throw ReplyError.http((e["code"] as? NSNumber)?.intValue ?? 500, body: e["message"] as? String ?? "") }
    var out: [ReplyEvent] = []
    var done = false
    if let choice = (j["choices"] as? [[String: Any]])?.first {
      if let delta = choice["delta"] as? [String: Any] {
        if let t = delta["content"] as? String, !t.isEmpty { out.append(.text(t)) }
        for a in delta["annotations"] as? [[String: Any]] ?? [] {
          if let c = a["url_citation"] as? [String: Any], let url = c["url"] as? String { out.append(.source(title: c["title"] as? String ?? url, url: url)) }
        }
      }
      if let why = choice["finish_reason"] as? String {
        if why == "content_filter" { throw ReplyError.refused }
        done = true
      }
    }
    if let u = j["usage"] as? [String: Any] { out.append(.usage(input: (u["prompt_tokens"] as? NSNumber)?.intValue, output: (u["completion_tokens"] as? NSNumber)?.intValue)) }
    return done ? out + finish() : out
  }
}
