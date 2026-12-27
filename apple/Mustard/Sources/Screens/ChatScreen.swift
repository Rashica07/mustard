import AppKit
import MustardCore
import MustardData
import SwiftUI

struct ChatScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let wide: Bool
  private let copy = Route.chat.copy

  var body: some View {
    let samples = app.phase == .empty ? nil : app.samples
    GeometryReader { g in columns(samples, tall: g.size.height >= Tokens.Layout.tallChatAbove) }
  }

  private func columns(_ samples: Samples?, tall: Bool) -> some View {
    HStack(spacing: 0) {
      VStack(spacing: 0) {
        if tall { crown(samples) } else { header(samples) }
        ScrollView {
          VStack(alignment: .leading, spacing: look.pad(28)) {
            if app.preview == nil {
              ForEach(app.session.messages(.main)) { m in MessageView(message: app.shown(m), saved: m) }
            } else if let samples {
              ForEach(app.phase == .loading ? samples.messages.prefix(0) : app.phase == .failure ? samples.messages.prefix(2) : samples.messages[...]) { MessageView(message: $0) }
            }
            switch app.phase {
            case .loading: LoadingBlock(copy: copy.loading); Ghost(.chat)
            case .failure: TroubleBlock(copy: copy.failure)
            case .empty: starters
            case .success: EmptyView()
            }
          }
          .frame(maxWidth: reading, alignment: .leading).padding(.horizontal, 32).padding(.vertical, 28).frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(app.phase == .success || app.phase == .failure ? .bottom : .top)
        .id(app.preview == nil ? app.session.mainChat ?? "new" : "sample")
        .scrollIndicators(Snapshot.running ? .never : .automatic)
        Composer(prompt: app.phase == .empty ? "Write to Mustard" : "Reply").frame(maxWidth: reading).padding(.horizontal, 32).padding(.bottom, 24)
      }
      if wide, app.panelOpen {
        Rectangle().fill(look.line).frame(width: 1)
        ContextPanel(samples: samples).frame(width: Tokens.Layout.panel * (1 + (look.scale - 1) * 0.6))
      }
    }
  }

  private var reading: Double { Tokens.Layout.reading * (1 + (look.scale - 1) * 0.35) }

  private func status(_ s: Samples?) -> String {
    if app.preview == nil { return app.session.connected ? app.aiStatus : "No AI is connected yet" }
    return s == nil ? "No AI is connected yet" : "\(app.orb.label) · \(s?.chatModel ?? "")"
  }
  private func title(_ s: Samples?) -> String { app.preview == nil ? app.session.title(.main) : s?.chatTitle ?? "New chat" }

  /// The orb in the middle of the chat column, with the other chats on one side and this chat's buttons on the other.
  private func crown(_ s: Samples?) -> some View {
    ZStack(alignment: .top) {
      OrbCrown(diameter: 112, title: title(s), status: status(s)).padding(.horizontal, look.size(84))
      HStack(spacing: 4) {
        IconButton(.history, "All chats") { app.open(.history) }
        Spacer()
        actions
      }
    }
    .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 10)
    .overlay(alignment: .bottom) { Rectangle().fill(look.line).frame(height: 1) }
  }

  @ViewBuilder private var actions: some View {
    if wide { IconButton(.context, app.panelOpen ? "Hide what it may use" : "Show what it may use", selected: app.panelOpen) { withAnimation(look.normal) { app.panelOpen.toggle() } } }
    IconButton(.plus, "New chat") { app.newChat() }
  }

  /// One line, for a low window.
  private func header(_ s: Samples?) -> some View {
    HStack(spacing: 12) {
      OrbView(state: app.orb, diameter: 64, note: app.orbNote)
      VStack(alignment: .leading, spacing: 1) {
        Text(title(s)).type(.head).lineLimit(1).accessibilityAddTraits(.isHeader)
        Text(status(s)).type(.small).foregroundStyle(look.soft)
      }
      Spacer(minLength: 8)
      IconButton(.history, "All chats") { app.open(.history) }
      actions
    }
    .padding(.leading, 20).padding(.trailing, 20).padding(.top, 16).padding(.bottom, 8)
    .overlay(alignment: .bottom) { Rectangle().fill(look.line).frame(height: 1) }
  }

  private static let ideas: [(Icon, String, String)] = [
    (.edit, "Write something", "Help me write "), (.computer, "Work on code", "Look at this code and "),
    (.document, "Read a document", "Read this document and tell me "), (.search, "Look something up", "Find out "),
  ]

  /// These really work: each one starts the sentence in the box below.
  private var starters: some View {
    VStack(alignment: .leading, spacing: look.pad(20)) {
      VStack(alignment: .leading, spacing: 8) {
        Text(copy.empty.title).type(.display).accessibilityAddTraits(.isHeader)
        Text(copy.empty.body).type(.body).foregroundStyle(look.soft)
      }
      .fixedSize(horizontal: false, vertical: true)
      EvenGrid(Self.ideas, columns: [2, 1], cell: 230, gap: 8, rowGap: 8) { idea in StarterButton(icon: idea.0, title: idea.1) { app.draft = idea.2; app.focusComposer += 1 } }
      LaterNote(text: copy.later)
    }
    .padding(.top, 24)
  }
}

private struct StarterButton: View {
  @Environment(\.look) private var look
  @State private var over = false
  let icon: Icon, title: String
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) { PixelIcon(icon).foregroundStyle(look.soft); Text(title).type(.body, medium: true).foregroundStyle(look.text); Spacer(minLength: 4); PixelIcon(.next, size: 12).foregroundStyle(look.faint) }
        .padding(.horizontal, 16).frame(minHeight: look.size(52)).panel(Tokens.Pixel.medium, fill: over ? \.raised : \.surface).contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { over = $0 }
  }
}

/// What this chat may use. Off means: the AI never sees it.
struct ContextPanel: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var asking = false
  let samples: Samples?

  private var sent: String {
    let n = app.session.messages(.main).reduce(0) { $0 + $1.files.count }
    return n == 0 ? "None" : n == 1 ? "1 file" : "\(n) files"
  }
  private var goes: String {
    guard app.session.connected, let c = app.session.choice(.main) else { return "Nowhere. No AI is connected, so nothing leaves this Mac." }
    switch c.provider {
    case "gemini": return "What you write, this chat and its files go to Google."
    case "omniroute": return "What you write and this chat go through OmniRoute on this Mac to the provider it picks."
    case "apple": return "It stays on this Mac."
    default: return "What you write and this chat go to \(app.session.serviceName(c.provider))."
    }
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        VStack(alignment: .leading, spacing: 4) {
          Text("What it may use").type(.title).accessibilityAddTraits(.isHeader)
          Text("For this chat only").type(.small).foregroundStyle(look.faint)
        }
        VStack(spacing: 14) {
          line(.projects, "Project", samples?.chatProject ?? "None")
          line(.document, "Files", samples?.chatFiles ?? sent)
          line(.memory, "Memory", "Off")
          line(.globe, "Web", "Off")
        }
        VStack(alignment: .leading, spacing: 6) {
          Text("Where it goes").type(.title).accessibilityAddTraits(.isHeader)
          Text(samples?.chatGoes ?? goes).type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
        }
        if app.preview == nil, let id = app.session.mainChat {
          if asking {
            VStack(alignment: .leading, spacing: 8) {
              Text("Delete this chat, its files and every branch? This cannot be undone.").type(.small).fixedSize(horizontal: false, vertical: true)
              HStack(spacing: 8) { ActionButton("Keep it") { asking = false }; ActionButton("Delete", icon: .trash, kind: .danger) { asking = false; app.session.delete(chat: id) } }
            }
          } else { ActionButton("Delete this chat", icon: .trash, kind: .danger) { asking = true } }
        }
      }
      .padding(20).padding(.top, 12)
    }
    .scrollIndicators(.never)
    .background(look.surface)
  }
  private func line(_ icon: Icon, _ name: String, _ value: String) -> some View {
    HStack(spacing: 10) { PixelIcon(icon).foregroundStyle(look.soft); Text(name).type(.body); Spacer(minLength: 8); Text(value).type(.body).foregroundStyle(look.faint) }.accessibilityElement(children: .combine)
  }
}

struct MessageView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var editing = false
  @State private var words = ""
  let message: Message
  /// Nil for the sample messages of the design preview.
  var saved: StoredMessage?

  var body: some View {
    let mine = message.role == "you"
    HStack(alignment: .top, spacing: 0) {
      if mine { Spacer(minLength: 80) }
      VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
        VStack(alignment: .leading, spacing: look.pad(12)) {
          if !mine {
            HStack(spacing: 8) { Text("Mustard").type(.small, medium: true); Text("\(message.by) · \(message.when)").type(.caption).foregroundStyle(look.faint) }.accessibilityElement(children: .combine)
          }
          if editing { editor } else { ForEach(Array(message.blocks.enumerated()), id: \.offset) { BlockView(block: $1) } }
          if let saved, !mine { state(saved) }
        }
        .padding(.horizontal, mine ? 16 : 0).padding(.vertical, mine ? 12 : 0)
        .background { if mine { PixelRect(radius: Tokens.Pixel.large).fill(look.raised) } }
        if !editing { actions(mine) }
      }
      if !mine { Spacer(minLength: 0) }
    }
  }

  @ViewBuilder private func state(_ m: StoredMessage) -> some View {
    switch m.state {
    case .streaming:
      if m.body.isEmpty { HStack(spacing: 12) { PixelBar(); Text("Waiting for the answer").type(.small).foregroundStyle(look.soft) }.accessibilityElement(children: .combine) }
    case .stopped: Text("Stopped here").type(.caption).foregroundStyle(look.faint)
    case .failed:
      let e = errorCopies[m.error ?? ""] ?? errorCopies["AI-05"]!
      HStack(alignment: .top, spacing: 12) {
        PixelIcon(.problems).foregroundStyle(look.danger)
        VStack(alignment: .leading, spacing: 8) {
          Text(e.title).type(.body, medium: true)
          Text(e.body).type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 8) {
            ActionButton("Try again", icon: .retry, kind: .primary) { app.session.retry(m.id) }
            if e.to == .models { ActionButton("Models") { app.open(.models) } }
            Text(e.code).type(.caption).foregroundStyle(look.faint)
          }
        }
      }
      .padding(14).panel(border: \.danger)
    case .done: EmptyView()
    }
  }

  private var editor: some View {
    VStack(alignment: .trailing, spacing: 8) {
      TextField("Message", text: $words, axis: .vertical).textFieldStyle(.plain).type(.body).lineLimit(1...10).frame(minWidth: 320)
      HStack(spacing: 8) {
        ActionButton("Cancel") { editing = false }
        ActionButton("Send as new version", kind: .primary) { editing = false; if let saved { app.session.edit(saved.id, text: words) } }
      }
    }
  }

  @ViewBuilder private func actions(_ mine: Bool) -> some View {
    if let saved {
      if saved.state != .streaming {
        HStack(spacing: 2) {
          if saved.versions.count > 1, let i = saved.versions.firstIndex(of: saved.id) {
            IconButton(.back, "Earlier version", quiet: true) { app.session.step(saved.id, by: -1) }.disabled(i == 0)
            Text("\(i + 1) of \(saved.versions.count)").type(.caption).foregroundStyle(look.faint)
            IconButton(.next, "Later version", quiet: true) { app.session.step(saved.id, by: 1) }.disabled(i == saved.versions.count - 1)
          }
          IconButton(.copy, mine ? "Copy your message" : "Copy the answer", quiet: true) { copy(saved.body) }
          if mine { IconButton(.edit, "Edit and send again", quiet: true) { words = saved.body; editing = true } }
          else {
            IconButton(.retry, "Ask again", quiet: true) { app.session.retry(saved.id) }
            IconButton(.branch, "Continue in a branch", quiet: true) { app.session.branch(from: saved.id); app.focusComposer += 1 }
          }
        }
        .padding(.leading, mine ? 0 : -10)
      }
    } else if !mine {
      HStack(spacing: 2) { IconButton(.copy, "Copy the answer", quiet: true) { copy(message.blocks.map(\.text).joined(separator: "\n\n")) }; IconButton(.retry, "Ask again", quiet: true) { app.inert() }; IconButton(.branch, "Continue in a branch", quiet: true) { app.inert() }; IconButton(.sound, "Read aloud", quiet: true) { app.inert() } }
        .padding(.leading, -10)
    }
  }

  private func copy(_ text: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
}

struct BlockView: View {
  @Environment(\.look) private var look
  let block: Block

  var body: some View {
    switch block.kind {
    case "code":
      VStack(alignment: .leading, spacing: 0) {
        HStack { Text(block.extra ?? "").type(.caption).foregroundStyle(look.faint); Spacer(); IconButton(.copy, "Copy the code", quiet: true) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(block.text, forType: .string) } }
          .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 2)
          .overlay(alignment: .bottom) { Rectangle().fill(look.line).frame(height: 1) }
        ScrollView(.horizontal) { CodeText(code: block.text, language: block.extra ?? "").padding(16) }.scrollIndicators(.never)
      }
      .panel()
    case "list":
      VStack(alignment: .leading, spacing: look.pad(6)) {
        ForEach(block.text.split(separator: "\n"), id: \.self) { l in
          HStack(alignment: .firstTextBaseline, spacing: 12) { Rectangle().fill(look.faint).frame(width: 4, height: 4).offset(y: -3).decoration(); RichText(String(l)).type(.body) }
        }
      }
    case "heading": RichText(block.text).type(.title).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
    case "number":
      HStack(alignment: .firstTextBaseline, spacing: 10) { Text("\(block.extra ?? "").").type(.body).foregroundStyle(look.faint); RichText(block.text).type(.body).textSelection(.enabled) }.fixedSize(horizontal: false, vertical: true)
    case "quote":
      RichText(block.text).type(.body).foregroundStyle(look.soft).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 14).overlay(alignment: .leading) { Rectangle().fill(look.edge).frame(width: 2) }
    case "tool": chip(.document, block.text, block.extra ?? "", done: true)
    case "file": chip(.document, block.text, block.extra ?? "", done: false)
    case "cite":
      HStack(spacing: 8) { Text(block.extra ?? "").type(.caption, medium: true).frame(minWidth: 18, minHeight: 18).background { PixelRect(radius: 2).fill(look.raised) }; Text(block.text).type(.small).foregroundStyle(look.soft) }
        .accessibilityElement(children: .combine).accessibilityLabel("Source \(block.extra ?? ""): \(block.text)")
    default: RichText(block.text).type(.body).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
    }
  }

  private func chip(_ icon: Icon, _ title: String, _ note: String, done: Bool) -> some View {
    HStack(spacing: 10) {
      PixelIcon(done ? .check : icon, size: done ? 12 : 18).foregroundStyle(done ? look.accent : look.soft)
      Text(title).type(.small, medium: true); Text(note).type(.caption).foregroundStyle(look.faint)
    }
    .padding(.horizontal, 12).padding(.vertical, 8).overlay { PixelRect().strokeBorder(look.line, lineWidth: 1) }
    .accessibilityElement(children: .combine)
  }
}

/// Code in three greys and one season colour: comments fade back, numbers and strings light up, keywords are heavier.
struct CodeText: View {
  @Environment(\.look) private var look
  let code: String
  var language = ""
  var body: some View {
    code.split(separator: "\n", omittingEmptySubsequences: false).enumerated().reduce(Text("")) { t, l in
      Text("\(t)\(l.offset == 0 ? "" : "\n")\(Text(paint(String(l.element))))")
    }
    .font(.system(size: look.size(Tokens.TypeSize.small), design: .monospaced)).lineSpacing(look.size(4)).textSelection(.enabled)
  }

  private func paint(_ line: String) -> AttributedString {
    var out = AttributedString()
    for piece in Highlight.line(line, language: language) {
      var a = AttributedString(piece.text)
      a.foregroundColor = switch piece.kind {
      case .comment: look.faint
      case .value: look.accent
      case .mark: look.soft
      case .word, .keyword: look.text
      }
      if piece.kind == .keyword { a.inlinePresentationIntent = .stronglyEmphasized }
      out += a
    }
    return out
  }
}
