import Foundation

/// The small window that opens over other apps: closed, one message box, or a small chat.
public struct QuickBar: Equatable, Sendable {
  public enum Size: Sendable { case hidden, bar, chat }
  public private(set) var size = Size.hidden
  public init() {}
  /// The shortcut opens the message box, and closes whatever is open.
  public mutating func toggle() { size = size == .hidden ? .bar : .hidden }
  public mutating func grow() { if size == .bar { size = .chat } }
  /// Sending something turns the box into the chat. An empty box stays as it is.
  public mutating func send(_ draft: String) { if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { grow() } }
  public mutating func close() { size = .hidden }
}
