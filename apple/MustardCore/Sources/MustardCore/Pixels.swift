import Foundation

public enum Pixels {
  /// How far each row of a stepped corner is pushed in, from the edge inwards.
  public static func insets(radius n: Int) -> [Int] {
    (0..<max(n, 0)).map { i in
      let r = Double(n), y = r - Double(i) - 0.5
      return n - Int((r * r - y * y).squareRoot().rounded(.toNearestOrEven))
    }
  }

  /// Points that make one art pixel cover a whole number of screen pixels.
  public static func snap(_ size: Double, scale: Double) -> Double { max(1, (size * scale).rounded()) / scale }
}

extension Pixels {
  /// The pixel font is drawn on a grid of 38 thousandths of its size. This picks the nearest size where one font pixel is a whole number of screen pixels.
  public static func fontSize(_ wanted: Double, scale: Double) -> Double { max(1, (wanted * scale * 0.038).rounded()) / 0.038 / scale }
}

public struct InlineRun: Sendable, Equatable {
  public let text: String
  public let bold, code: Bool
  public init(_ text: String, bold: Bool = false, code: Bool = false) { self.text = text; self.bold = bold; self.code = code }
}

/// Bold and inline code, the two marks the chat needs in this phase. An unclosed mark stays as typed.
public enum InlineText {
  public static func parse(_ s: String) -> [InlineRun] {
    var out: [InlineRun] = [], plain = "", rest = s[...]
    func flush() { if !plain.isEmpty { out.append(InlineRun(plain)); plain = "" } }
    while !rest.isEmpty {
      if let (mark, bold) = [("**", true), ("`", false)].first(where: { rest.hasPrefix($0.0) }) {
        let body = rest.dropFirst(mark.count)
        if let end = body.range(of: mark), end.lowerBound > body.startIndex {
          flush(); out.append(InlineRun(String(body[..<end.lowerBound]), bold: bold, code: !bold)); rest = body[end.upperBound...]; continue
        }
        plain += mark; rest = body; continue
      }
      plain.append(rest.removeFirst())
    }
    flush()
    return out
  }

  /// Splits a text around every match, ignoring case and accents, so search can mark the words.
  public static func mark(_ s: String, _ query: String) -> [InlineRun] {
    guard !query.isEmpty else { return [InlineRun(s)] }
    var out: [InlineRun] = [], from = s.startIndex
    while let r = s.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: from..<s.endIndex) {
      if r.lowerBound > from { out.append(InlineRun(String(s[from..<r.lowerBound]))) }
      out.append(InlineRun(String(s[r]), bold: true)); from = r.upperBound
    }
    if from < s.endIndex { out.append(InlineRun(String(s[from...]))) }
    return out
  }
}
