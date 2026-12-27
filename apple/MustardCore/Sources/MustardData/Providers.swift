import Foundation
import MustardCore

public struct ModelInfo: Sendable, Equatable, Hashable, Codable, Identifiable {
  public let choice: ModelChoice
  public let name: String
  public let images, documents: Bool
  public var id: ModelChoice { choice }
  public init(_ choice: ModelChoice, name: String, images: Bool, documents: Bool) { self.choice = choice; self.name = name; self.images = images; self.documents = documents }
}

public protocol Provider: Sendable {
  func models() async throws -> [ModelInfo]
  /// The reply as it arrives. Ending the task that reads it stops the request.
  func reply(model: String, turns: [ChatTurn], settings: ReplySettings) -> AsyncThrowingStream<ReplyEvent, any Error>
}

/// Keys travel in headers that a redirect would carry along to another host, so no redirect is followed.
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

enum HTTP {
  static let session: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.timeoutIntervalForRequest = 90
    c.httpShouldSetCookies = false
    return URLSession(configuration: c, delegate: NoRedirect(), delegateQueue: nil)
  }()

  /// Encrypted, or an address on this Mac.
  static func request(_ base: URL, _ path: String, headers: [String: String], body: [String: Any]? = nil) throws -> URLRequest {
    let local = ["127.0.0.1", "localhost", "::1"].contains(base.host() ?? "")
    guard base.scheme == "https" || (base.scheme == "http" && local), let url = URL(string: base.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + path) else { throw ReplyError.unreachable }
    var r = URLRequest(url: url)
    for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
    if let body {
      r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
      r.httpBody = try JSONSerialization.data(withJSONObject: body)
    }
    return r
  }

  static func json(_ request: URLRequest) async throws -> [String: Any] {
    let data: Data, response: URLResponse
    do { (data, response) = try await session.data(for: request) } catch { throw ReplyError.unreachable }
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard (200..<300).contains(status) else { throw ReplyError.http(status, body: String(decoding: data.prefix(2000), as: UTF8.self)) }
    guard let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw ReplyError.providerTrouble }
    return j
  }

  static func stream(_ shape: ReplyReader.Shape, _ make: @escaping @Sendable () throws -> URLRequest) -> AsyncThrowingStream<ReplyEvent, any Error> {
    AsyncThrowingStream { out in
      let task = Task {
        var started = false
        do {
          let (bytes, response) = try await session.bytes(for: make())
          started = true
          let http = response as? HTTPURLResponse
          let status = http?.statusCode ?? 0
          if !(200..<300).contains(status) {
            var said = Data()
            for try await byte in bytes { said.append(byte); if said.count > 2000 { break } }
            throw ReplyError.http(status, body: String(decoding: said, as: UTF8.self))
          }
          if let p = http?.value(forHTTPHeaderField: "x-omniroute-provider") {
            out.yield(.servedBy([p, http?.value(forHTTPHeaderField: "x-omniroute-model")].compactMap { $0 }.joined(separator: " · ")))
          }
          var reader = ReplyReader(shape)
          // Whole lines are decoded, so a letter split between two packets arrives whole.
          for try await line in bytes.lines { for event in try reader.read(line) { out.yield(event) } }
          out.finish()
        }
        catch let e as ReplyError { out.finish(throwing: e) }
        catch { out.finish(throwing: Task.isCancelled ? CancellationError() : started ? ReplyError.cutOff : ReplyError.unreachable) }
      }
      out.onTermination = { _ in task.cancel() }
    }
  }
}

public struct GeminiProvider: Provider {
  public static let address = URL(string: "https://generativelanguage.googleapis.com")!
  let key: String, base: URL
  public init(key: String, base: URL = address) { self.key = key; self.base = base }

  /// Speech, pictures, video and search-index models do not chat.
  static let notForChat = ["embedding", "tts", "image", "live", "audio", "transcribe", "veo", "imagen", "aqa", "robotics"]

  public func models() async throws -> [ModelInfo] {
    let j = try await HTTP.json(HTTP.request(base, "/v1beta/models?pageSize=1000", headers: ["x-goog-api-key": key]))
    return (j["models"] as? [[String: Any]] ?? []).compactMap { m in
      guard let full = m["name"] as? String, (m["supportedGenerationMethods"] as? [String] ?? []).contains("generateContent") else { return nil }
      let id = full.replacingOccurrences(of: "models/", with: "")
      guard id.hasPrefix("gemini"), !Self.notForChat.contains(where: id.contains) else { return nil }
      return ModelInfo(ModelChoice("gemini", id), name: m["displayName"] as? String ?? id, images: true, documents: true)
    }
  }

  public func reply(model: String, turns: [ChatTurn], settings: ReplySettings) -> AsyncThrowingStream<ReplyEvent, any Error> {
    HTTP.stream(.gemini) { [key, base] in try HTTP.request(base, "/v1beta/interactions", headers: ["x-goog-api-key": key], body: Gemini.body(model: model, turns: turns, settings: settings)) }
  }
}

public struct OmniRouteProvider: Provider {
  public static let address = URL(string: "http://127.0.0.1:20128")!
  let key: String?, base: URL
  public init(key: String? = nil, base: URL = address) { self.key = key; self.base = base }

  private var headers: [String: String] { key.map { ["Authorization": "Bearer \($0)"] } ?? [:] }

  public func models() async throws -> [ModelInfo] {
    let j = try await HTTP.json(HTTP.request(base, "/v1/models", headers: headers))
    return (j["data"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }.map { ModelInfo(ModelChoice("omniroute", $0), name: $0, images: true, documents: false) }
  }

  public func reply(model: String, turns: [ChatTurn], settings: ReplySettings) -> AsyncThrowingStream<ReplyEvent, any Error> {
    HTTP.stream(.openai) { [headers, base] in try HTTP.request(base, "/v1/chat/completions", headers: headers, body: OpenAI.body(model: model, turns: turns, settings: settings)) }
  }
}

/// Any service that speaks the OpenAI chat format. `base` ends before /models and /chat/completions.
public struct ServiceProvider: Provider {
  let id: String, key: String?, base: URL, skip: String
  public init(id: String, key: String?, base: URL, skip: String = "") { self.id = id; self.key = key; self.base = base; self.skip = skip }

  private var headers: [String: String] { key.map { ["Authorization": "Bearer \($0)"] } ?? [:] }

  public func models() async throws -> [ModelInfo] {
    let left = try Regex([notChatModels, skip].filter { !$0.isEmpty }.joined(separator: "|")).ignoresCase()
    let j = try await HTTP.json(HTTP.request(base, "/models", headers: headers))
    return (j["data"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }.filter { $0.firstMatch(of: left) == nil }.sorted()
      .map { ModelInfo(ModelChoice(id, $0), name: String($0.split(separator: "/").last ?? Substring($0)), images: true, documents: false) }
  }

  public func reply(model: String, turns: [ChatTurn], settings: ReplySettings) -> AsyncThrowingStream<ReplyEvent, any Error> {
    HTTP.stream(.openai) { [headers, base] in try HTTP.request(base, "/chat/completions", headers: headers, body: OpenAI.body(model: model, turns: turns, settings: settings, usage: false)) }
  }
}
