import Foundation
import MustardCore

/// Fills an empty answer as the reply arrives, saving as it goes so that a quit loses nothing.
public struct Replier: Sendable {
  let store: Store
  let provider: @Sendable (String) throws -> any Provider
  public init(store: Store, provider: @escaping @Sendable (String) throws -> any Provider) { self.store = store; self.provider = provider }

  static let saveEvery = Duration.milliseconds(150)

  /// `choices` is who to ask: the first, and after it whatever the person allowed as a fallback. Another is only tried
  /// when nothing at all arrived. Cancel the task to stop; what came is kept.
  public func answer(_ turn: Turn, choices: [ModelChoice], settings: ReplySettings, onChange: @Sendable (StoredMessage) -> Void) async {
    guard var reply = try? store.message(turn.replyID), !choices.isEmpty else { return }
    for (i, choice) in choices.enumerated() {
      reply.provider = choice.provider; reply.model = choice.model; reply.body = ""; reply.error = nil; reply.servedBy = nil; reply.sources = []; reply.state = .streaming
      var failure: ReplyError?
      do {
        let source = try provider(choice.provider)
        let turns = try turnsUpTo(turn.userID)
        var finished = false, saved = ContinuousClock.now - Self.saveEvery
        for try await event in source.reply(model: choice.model, turns: turns, settings: settings) {
          switch event {
          case .text(let t): reply.body += t
          case .servedBy(let s): reply.servedBy = s
          case .usage(let input, let output): reply.inputTokens = input; reply.outputTokens = output
          case .source(let title, let url): reply.sources.append(Source(title: title, url: url))
          case .finished: finished = true
          }
          if ContinuousClock.now - saved >= Self.saveEvery { try store.save(reply); onChange(reply); saved = .now }
        }
        if !finished && !Task.isCancelled { throw ReplyError.cutOff }
      }
      catch is CancellationError {}
      catch let e as ReplyError { failure = e }
      catch { failure = .providerTrouble }

      if Task.isCancelled { reply.state = .stopped }
      else if let failure {
        try? store.report(failure.code, provider: choice.provider)
        if reply.body.isEmpty && i < choices.count - 1 { continue }
        reply.state = .failed; reply.error = failure.code
      }
      else { reply.state = .done; try? store.solve(provider: choice.provider) }
      // The chat may have been deleted meanwhile; then this writes nothing.
      try? store.save(reply); onChange(reply)
      return
    }
  }

  /// The conversation up to the message being answered. Answers that never arrived are left out.
  func turnsUpTo(_ userID: String) throws -> [ChatTurn] {
    var total = 0
    return try store.ancestors(of: userID).compactMap { m in
      if !m.fromUser && m.body.isEmpty { return nil }
      let files = try m.files.map { f in
        total += f.size
        if total > sendLimit { throw ReplyError.tooLarge }
        return FilePart(name: f.name, mime: f.mime, data: try store.data(file: f.id))
      }
      return ChatTurn(fromUser: m.fromUser, text: m.body, files: files)
    }
  }
}
