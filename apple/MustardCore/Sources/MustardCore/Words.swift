import Foundation

/// The long code that opens a backup: 24 letters and digits, about 120 bits. No I, L, O or U, so it can be copied by hand.
public enum RecoveryCode {
  static let letters = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
  public static func make(_ random: () -> UInt8 = { UInt8.random(in: 0...255) }) -> String {
    let all = (0..<24).map { _ in letters[Int(random()) & 31] }
    return stride(from: 0, to: 24, by: 4).map { String(all[$0..<$0 + 4]) }.joined(separator: "-")
  }
  /// What a person typed, made exact. Nil if it cannot be a code.
  public static func normalise(_ typed: String) -> String? {
    let s = typed.uppercased().replacingOccurrences(of: "O", with: "0").replacingOccurrences(of: "I", with: "1").replacingOccurrences(of: "L", with: "1").filter { !$0.isWhitespace && $0 != "-" }
    return s.count == 24 && s.allSatisfy(letters.contains) ? String(s) : nil
  }
}

public enum SearchWords {
  /// The typed words as a search query: every word must appear, and the start of a word is enough. Nil when there is nothing to look for.
  public static func query(_ typed: String) -> String? {
    let words = typed.split { !$0.isLetter && !$0.isNumber }
    return words.isEmpty ? nil : words.map { "\"\($0)\"*" }.joined(separator: " ")
  }
  /// The first line of a chat's title, short enough for a list.
  public static func title(_ message: String) -> String {
    let line = message.split(whereSeparator: \.isNewline).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
    if line.count <= 48 { return line }
    let cut = line.prefix(48)
    return String(cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut) + "…"
  }
}

/// A reply cut into the pieces the chat screen draws.
public enum Markdown {
  public static func blocks(_ text: String) -> [Block] {
    var out: [Block] = []
    var para: [String] = [], list: [String] = [], code: [String]?, language = ""
    func flush() {
      if !para.isEmpty { out.append(Block(kind: "text", text: para.joined(separator: "\n"), extra: nil)); para = [] }
      if !list.isEmpty { out.append(Block(kind: "list", text: list.joined(separator: "\n"), extra: nil)); list = [] }
    }
    for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
      let bare = line.trimmingCharacters(in: .whitespaces)
      if code != nil {
        if bare.hasPrefix("```") { out.append(Block(kind: "code", text: code!.joined(separator: "\n"), extra: language)); code = nil } else { code!.append(line) }
      } else if bare.hasPrefix("```") { flush(); code = []; language = String(bare.dropFirst(3)).trimmingCharacters(in: .whitespaces) }
      else if bare.isEmpty { flush() }
      else if let h = bare.firstMatch(of: /^#{1,6}\s+(.*)$/) { flush(); out.append(Block(kind: "heading", text: String(h.1), extra: nil)) }
      else if let b = bare.firstMatch(of: /^[-*+]\s+(.*)$/) { if !para.isEmpty { flush() }; list.append(String(b.1)) }
      else if let n = bare.firstMatch(of: /^(\d{1,3})[.)]\s+(.*)$/) { flush(); out.append(Block(kind: "number", text: String(n.2), extra: String(n.1))) }
      else if bare.hasPrefix(">") { flush(); out.append(Block(kind: "quote", text: String(bare.drop { $0 == ">" || $0 == " " }), extra: nil)) }
      else { if !list.isEmpty { flush() }; para.append(line) }
    }
    // A reply that is still arriving may have an open code block.
    if let c = code { out.append(Block(kind: "code", text: c.joined(separator: "\n"), extra: language)) }
    flush()
    return out
  }
}

/// Splits one line of code into comments, values, keywords and the rest, for colouring. Good enough to read by, not a parser.
public enum Highlight {
  public enum Kind: String, Sendable, Codable { case word, keyword, value, comment, mark }
  public struct Piece: Sendable, Equatable { public let text: String; public let kind: Kind }

  static let keywords: Set<String> = ["and", "as", "async", "await", "break", "case", "catch", "class", "const", "continue", "def", "default", "defer", "do", "elif", "else", "enum", "except",
    "export", "false", "False", "final", "finally", "fn", "for", "from", "fun", "func", "function", "guard", "if", "impl", "import", "in", "init", "interface", "let", "match", "mut", "new", "nil", "None",
    "not", "null", "object", "or", "package", "private", "pub", "public", "return", "self", "static", "struct", "super", "switch", "this", "throw", "throws", "true", "True", "try", "type", "use", "val",
    "var", "when", "where", "while", "with", "yield", "SELECT", "FROM", "WHERE", "INSERT", "UPDATE", "DELETE", "CREATE", "TABLE", "JOIN", "ON", "AND", "OR", "NOT", "NULL", "INTO", "VALUES", "ORDER", "BY", "GROUP", "LIMIT"]

  static func commentStarts(_ language: String) -> [String] {
    switch language.lowercased() {
    case "py", "python", "rb", "ruby", "sh", "bash", "zsh", "shell", "yaml", "yml", "toml", "r": ["#"]
    case "swift", "kotlin", "kt", "java", "js", "javascript", "ts", "typescript", "jsx", "tsx", "c", "cpp", "c++", "go", "rust", "rs", "cs", "csharp", "dart", "php", "scala": ["//"]
    case "sql", "lua", "haskell": ["--"]
    default: []
    }
  }

  public static func line(_ line: String, language: String) -> [Piece] {
    let chars = Array(line), starts = commentStarts(language)
    var out: [Piece] = [], i = 0, plain = ""
    func add(_ text: String, _ kind: Kind) { if kind == .mark, let last = out.last, last.kind == .mark { out[out.count - 1] = Piece(text: last.text + text, kind: .mark) } else { out.append(Piece(text: text, kind: kind)) } }
    func flush() {
      guard !plain.isEmpty else { return }
      add(plain, plain.first!.isNumber ? .value : keywords.contains(plain) ? .keyword : .word); plain = ""
    }
    while i < chars.count {
      let c = chars[i]
      if starts.contains(where: { s in i + s.count <= chars.count && String(chars[i..<i + s.count]) == s }) { flush(); add(String(chars[i...]), .comment); return out }
      if c == "\"" || c == "'" {
        // An apostrophe inside a word, or a quote with no end on this line, is just a mark.
        var j = i + 1
        while j < chars.count && chars[j] != c { j += chars[j] == "\\" ? 2 : 1 }
        if j < chars.count { flush(); add(String(chars[i...j]), .value); i = j + 1; continue }
      }
      if c.isLetter || c.isNumber || c == "_" || (c == "." && plain.first?.isNumber == true) { plain.append(c) } else { flush(); add(String(c), .mark) }
      i += 1
    }
    flush()
    return out
  }
}
