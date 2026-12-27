import Foundation
import FoundationModels
import MustardCore

/// The language model built into macOS. It needs no key, and nothing leaves this Mac.
public struct AppleProvider: Provider {
  public init() {}
  public static let choice = ModelChoice("apple", "on-device")

  /// Why it cannot be used, in words for a person. Nil when it can.
  public static var unavailable: String? {
    switch SystemLanguageModel.default.availability {
    case .available: nil
    case .unavailable(.appleIntelligenceNotEnabled): "Turn on Apple Intelligence in System Settings first."
    case .unavailable(.modelNotReady): "macOS is still downloading the model. Try again later."
    case .unavailable(.deviceNotEligible): "This Mac cannot run it."
    @unknown default: "macOS says it is not available."
    }
  }

  public func models() async throws -> [ModelInfo] {
    guard Self.unavailable == nil else { throw ReplyError.noSuchModel }
    return [ModelInfo(Self.choice, name: "Apple on this Mac", images: false, documents: false)]
  }

  /// A turn as words. Text files go in as words; this model is not given pictures or PDF files.
  static func words(_ turn: ChatTurn) throws -> String {
    let files = try turn.files.map { f in
      guard let s = f.asText else { throw ReplyError.cannotReadFile }
      return s
    }
    return (files + (turn.text.isEmpty ? [] : [turn.text])).joined(separator: "\n\n")
  }

  public func reply(model: String, turns: [ChatTurn], settings: ReplySettings) -> AsyncThrowingStream<ReplyEvent, any Error> {
    AsyncThrowingStream { out in
      let task = Task {
        do {
          guard Self.unavailable == nil, let last = turns.last else { throw ReplyError.noSuchModel }
          let before: [Transcript.Entry] = try turns.dropLast().map { turn in
            let segments = [Transcript.Segment.text(.init(content: try Self.words(turn)))]
            return turn.fromUser ? .prompt(.init(segments: segments)) : .response(.init(assetIDs: [], segments: segments))
          }
          let rules = Transcript.Entry.instructions(.init(segments: [.text(.init(content: modelInstructions))], toolDefinitions: []))
          let session = LanguageModelSession(model: SystemLanguageModel.default, transcript: Transcript(entries: [rules] + before))
          var sent = ""
          // Each snapshot holds the whole answer so far; only what is new is passed on.
          for try await snapshot in session.streamResponse(to: try Self.words(last), options: GenerationOptions(maximumResponseTokens: settings.maxTokens)) {
            let all = snapshot.content
            if all.count > sent.count, all.hasPrefix(sent) { out.yield(.text(String(all.dropFirst(sent.count)))); sent = all }
          }
          try Task.checkCancellation()
          out.yield(.finished)
          out.finish()
        }
        catch is CancellationError { out.finish(throwing: CancellationError()) }
        catch let e as ReplyError { out.finish(throwing: e) }
        catch { out.finish(throwing: Task.isCancelled ? CancellationError() : Self.code(error)) }
      }
      out.onTermination = { _ in task.cancel() }
    }
  }

  private static func code(_ error: any Error) -> ReplyError {
    guard let e = error as? LanguageModelError else { return .providerTrouble }
    switch e {
    case .contextSizeExceeded: return .tooLarge
    case .rateLimited: return .tooMany
    case .guardrailViolation, .refusal: return .refused
    default: return .providerTrouble
    }
  }
}
