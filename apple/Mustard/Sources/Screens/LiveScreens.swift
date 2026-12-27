import AppKit
import MustardCore
import MustardData
import SwiftUI
import UniformTypeIdentifiers

// The parts of the screens that work on real data. The design preview keeps its own sample versions.

/// A title, a line, and a field to type a key or an address in.
private struct Field: View {
  @Environment(\.look) private var look
  let label: String
  @Binding var text: String
  var secret = false
  var body: some View {
    Group { if secret { SecureField(label, text: $text, prompt: Text(label).foregroundStyle(look.faint)) } else { TextField(label, text: $text, prompt: Text(label).foregroundStyle(look.faint)) } }
      .textFieldStyle(.plain).type(.body).padding(.horizontal, 12).frame(minHeight: look.size(Tokens.Layout.control)).panel(Tokens.Pixel.medium, border: \.edge)
      .accessibilityLabel(label)
  }
}

struct LiveModels: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var key = ""
  @State private var address = ""
  @State private var omniKey = ""

  var body: some View {
    let session = app.session
    if !session.connected { LaterNote(text: "").hidden().frame(height: 0); Text("Connect one of these. Free ones only, and you pick.").type(.body).foregroundStyle(look.soft) }
    gemini
    omniroute
    apple
    OtherServices()
    ForEach(grouped(session.models, by: \.choice.provider), id: \.0) { id, models in
      VStack(alignment: .leading, spacing: 0) {
        SectionTitle("\(ModelMenu.provider(id)) models", note: id == "apple" ? "Stays on this Mac" : "Your text leaves this Mac")
        RowList(models) { m in row(m) }
      }
    }
    if !session.models.isEmpty { answers; fallback }
  }

  private func status(_ name: String) -> some View {
    let link = app.session.states[name]?.link ?? .notSetUp
    let words = switch link {
    case .notSetUp: "Not connected"
    case .checking: "Saved, not checked"
    case .connected: "Connected"
    case .failed(let code): "\(errorCopies[code]?.title ?? "It did not answer") (\(code))"
    }
    return HStack(spacing: 8) { LitPixel(on: link == .connected); Text(words).type(.small, medium: true) }.accessibilityElement(children: .combine)
  }

  private var gemini: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack { Text("Gemini").type(.title).accessibilityAddTraits(.isHeader); Spacer(minLength: 12); status("gemini") }
      Text("Google's free models, directly. What you write goes to Google. On the free tier, do not send personal information. Mustard asks Google not to keep your chats.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
      if app.session.isSetUp("gemini") {
        HStack(spacing: 8) { Text("Your key is in the Keychain.").type(.small).foregroundStyle(look.faint); Spacer(minLength: 8); ActionButton("Check again", icon: .retry) { Task { await app.session.check("gemini") } }; ActionButton("Remove key", kind: .danger) { app.session.setGeminiKey(nil) } }
      } else {
        HStack(spacing: 8) { Field(label: "Paste your Gemini key", text: $key, secret: true); ActionButton("Save", icon: .check, kind: .primary) { app.session.setGeminiKey(key); key = "" }.disabled(key.isEmpty) }
        Text("A free key comes from aistudio.google.com. It is kept in the Keychain and goes only to Google.").type(.caption).foregroundStyle(look.faint)
      }
    }
    .padding(16).panel()
  }

  private var apple: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack { Text("Apple on this Mac").type(.title).accessibilityAddTraits(.isHeader); Spacer(minLength: 12); status("apple") }
      Text("The model built into macOS. No key and no cost, and what you write stays on this Mac. It is small: good for short things, and it reads no pictures or PDF files.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
      if let why = AppleProvider.unavailable { Text(why).type(.small).foregroundStyle(look.faint) }
      else if app.session.isSetUp("apple") { HStack(spacing: 8) { Spacer(minLength: 8); ActionButton("Stop using it") { app.session.useApple(false) } } }
      else { HStack(spacing: 8) { Spacer(minLength: 8); ActionButton("Use it", icon: .check) { app.session.useApple(true) } } }
    }
    .padding(16).panel()
  }

  private var omniroute: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack { Text("OmniRoute").type(.title).accessibilityAddTraits(.isHeader); Spacer(minLength: 12); status("omniroute") }
      Text("Runs on your Mac and passes your text to free providers. Where it goes depends on what you connected in OmniRoute.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
      if app.session.isSetUp("omniroute") {
        HStack(spacing: 8) { Text(app.session.omnirouteAddress.absoluteString).type(.small).foregroundStyle(look.faint); Spacer(minLength: 8); ActionButton("Check again", icon: .retry) { Task { await app.session.check("omniroute") } }; ActionButton("Disconnect", kind: .danger) { app.session.disconnectOmniRoute() } }
      } else {
        HStack(spacing: 8) { Field(label: OmniRouteProvider.address.absoluteString, text: $address); Field(label: "Key, if it asks for one", text: $omniKey, secret: true); ActionButton("Connect", icon: .check) { app.session.connectOmniRoute(address: address, key: omniKey); omniKey = "" } }
      }
    }
    .padding(16).panel()
  }

  private func row(_ m: ModelInfo) -> some View {
    let on = m.choice == app.session.chosen
    return Button { app.session.use(m.choice) } label: {
      HStack(spacing: 14) {
        ZStack { PixelRect(radius: 2).strokeBorder(on ? look.text : look.edge, lineWidth: 2); if on { Rectangle().fill(look.accent).frame(width: 8, height: 8) } }.frame(width: 18, height: 18).decoration()
        VStack(alignment: .leading, spacing: 1) { Text(m.name).type(.body, medium: true).foregroundStyle(look.text); Text(m.choice.model).type(.caption).foregroundStyle(look.faint) }
        Spacer(minLength: 8)
        HStack(spacing: 4) { Tag("Text"); if m.images { Tag("Pictures") }; if m.documents { Tag("PDF") }; if on { Tag("Standard", lit: true) } }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
  }

  private var answers: some View {
    @Bindable var session = app.session
    return VStack(alignment: .leading, spacing: 10) {
      SectionTitle("How it answers", note: "For every chat")
      Text("Longest answer").type(.small).foregroundStyle(look.soft)
      Choice("Longest answer", [(Int?.none, "Model's own"), (1024, "Short"), (4096, "Medium"), (16384, "Long")], value: $session.reply.maxTokens)
      Text("Thinking before answering, Gemini only").type(.small).foregroundStyle(look.soft)
      Choice("Thinking", [(String?.none, "Model's own"), ("low", "Less"), ("high", "More")], value: $session.reply.thinking)
    }
  }

  private var fallback: some View {
    @Bindable var session = app.session
    let others = session.models.filter { !session.fallback.order.contains($0.choice) && $0.choice != session.chosen }
    return VStack(alignment: .leading, spacing: 10) {
      SectionTitle("If a model does not answer", note: session.fallback.on ? "Tries the next one" : "Stops and tells you")
      Toggle(isOn: $session.fallback.on) { VStack(alignment: .leading, spacing: 1) { Text("Try another model").type(.body, medium: true); Text("Your text then goes to that company too. Only when nothing has arrived yet.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(PixelSwitch()).padding(16).panel()
      if session.fallback.on {
        if !session.fallback.order.isEmpty {
          RowList(Array(session.fallback.order.enumerated())) { i, c in
            HStack { Text("\(i + 1). \(session.name(c))").type(.body); Text(ModelMenu.provider(c.provider)).type(.caption).foregroundStyle(look.faint); Spacer(minLength: 8); IconButton(.close, "Take \(session.name(c)) out") { session.fallback.order.removeAll { $0 == c } } }
          }
        }
        Menu("Add a model") { ForEach(others) { m in Button("\(m.name), \(ModelMenu.provider(m.choice.provider))") { session.fallback.order.append(m.choice) } } }.fixedSize().disabled(others.isEmpty)
      }
    }
  }
}

/// Services that speak the OpenAI chat format: the connected ones as cards, the rest as a row each to open.
private struct OtherServices: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var adding = ""
  @State private var key = ""
  @State private var address = ""

  var body: some View {
    let session = app.session
    ForEach(services.filter { session.isSetUp($0.id) }) { card($0, titled: true) }
    let rest = services.filter { !session.isSetUp($0.id) }
    if !rest.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        SectionTitle("Add a service", note: "Your text goes to them")
        ForEach(rest) { s in
          Button { adding = adding == s.id ? "" : s.id; key = ""; address = "" } label: {
            HStack(spacing: 14) { PixelIcon(.plus).foregroundStyle(look.soft); Text(s.name).type(.body, medium: true); Spacer(minLength: 8); PixelIcon(adding == s.id ? .down : .next, size: 12).foregroundStyle(look.faint) }
              .padding(.horizontal, 16).padding(.vertical, 12).panel().contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          if adding == s.id { card(s, titled: false) }
        }
      }
    }
  }

  private func card(_ s: Service, titled: Bool) -> some View {
    let session = app.session
    let link = session.states[s.id]?.link ?? .notSetUp
    let words = switch link {
    case .notSetUp: "Not connected"
    case .checking: "Saved, not checked"
    case .connected: s.publicList ? "Key saved, tried when you send" : "Connected"
    case .failed(let code): "\(errorCopies[code]?.title ?? "It did not answer") (\(code))"
    }
    return VStack(alignment: .leading, spacing: 12) {
      HStack { if titled { Text(s.name).type(.title).accessibilityAddTraits(.isHeader) }; Spacer(minLength: 12); HStack(spacing: 8) { LitPixel(on: link == .connected); Text(words).type(.small, medium: true) }.accessibilityElement(children: .combine) }
      Text("What you write goes to \(s.name). On a free plan, do not send personal information.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
      if session.isSetUp(s.id) {
        HStack(spacing: 8) { Spacer(minLength: 8); ActionButton("Check again", icon: .retry) { Task { await session.check(s.id) } }.accessibilityLabel("Check \(s.name) again"); ActionButton("Remove key", kind: .danger) { session.disconnect(service: s.id) }.accessibilityLabel("Remove the \(s.name) key") }
      } else {
        HStack(spacing: 8) {
          if s.id == "other" { Field(label: "Address, ending in /v1", text: $address) }
          Field(label: "Paste your \(s.name) key", text: $key, secret: true)
          ActionButton("Save", icon: .check, kind: .primary) { session.connect(service: s.id, key: key, address: address); key = ""; address = "" }
            .disabled(s.id == "other" ? address.isEmpty : key.isEmpty).accessibilityLabel("Save the \(s.name) key")
        }
        Text("\(s.keyHint). It is kept in the Keychain and goes only to that service.").type(.caption).foregroundStyle(look.faint)
      }
    }
    .padding(16).panel()
  }
}

struct LivePrivacy: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var asking = false

  var body: some View {
    let session = app.session, count = session.counts()
    // Apple's model is not listed: nothing is sent anywhere for it.
    let goes = ([session.isSetUp("gemini") ? "Google" : nil, session.isSetUp("omniroute") ? "OmniRoute's providers" : nil].compactMap { $0 } + services.filter { session.isSetUp($0.id) }.map(\.name)).joined(separator: ", ")
    PrivacyTable(rows: [(.chat, "Chats", "This Mac, encrypted", goes.isEmpty ? "Nobody" : goes), (.document, "Added files", "This Mac, encrypted", goes.isEmpty ? "Nobody" : goes), (.lock, "Keys", "Keychain", "Only their own provider"), (.activity, "Statistics", "Not collected", "Nobody")])
    Text("A chat is sent only when you press Send, to the model shown beside the box. Nothing is sent in the background.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
    let files = (try? session.store?.sentFiles()) ?? []
    if !files.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        SectionTitle("Files you sent", note: "\(files.count)")
        RowList(files.map { Sent(file: $0.file, chat: $0.chat) }) { s in
          InfoRow(.document, s.file.name, "In \(s.chat)") { ActionButton("Delete", kind: .danger) { session.deleteFile(s.file.id) }.accessibilityLabel("Delete \(s.file.name)") }
        }
      }
    }
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Delete")
      HStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 1) {
          Text("Delete everything").type(.body, medium: true)
          Text(asking ? "\(count.chats) chats, \(count.messages) messages, \(count.files) files, your keys and the recovery code. This cannot be undone." : "Chats, files, keys and settings on this Mac. Backups you saved are yours and stay.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 8)
        if asking {
          ActionButton("Keep them") { asking = false }
          ActionButton("Yes, delete", icon: .trash, kind: .danger) { asking = false; Task { await session.deleteEverything(); app.settings = AppSettings(); app.open(.welcome) } }
        } else { ActionButton("Delete", icon: .trash, kind: .danger) { asking = true } }
      }
      .padding(16).panel()
    }
  }
  private struct Sent { let file: FileRef; let chat: String }
}

struct LiveTransfer: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var said = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Take your data out", note: "Readable without Mustard")
      RowList([0, 1]) { i in
        if i == 0 { InfoRow(.chat, "Chats and files", "A folder with one Markdown file per chat, and chats.json. Not encrypted.") { ActionButton("Export", icon: .folder) { export() } } }
        else { InfoRow(.backup, "Encrypted copy", "One file that only your recovery code opens") { ActionButton("Open Backup") { app.open(.backup) } } }
      }
      if !said.isEmpty { Text(said).type(.small).foregroundStyle(look.soft).padding(.top, 8) }
    }
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Bringing history in", note: "Phase 4")
      RowList(Facts.exports) { f in InfoRow(.document, f.title, f.body) }
    }
  }

  private func export() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.canCreateDirectories = true
    panel.prompt = "Export here"; panel.message = "The export is not encrypted. Anyone who can open this folder can read it."
    if panel.runModal() == .OK, let url = panel.url { Task { said = await app.session.export(into: url) } }
  }
}

struct LiveBackup: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var newCode: String?
  @State private var shown: String?
  @State private var restoring: URL?
  @State private var typed = ""
  @State private var found: Backup.Contents?
  @State private var said = ""
  @State private var working = false

  var body: some View {
    let session = app.session
    if let last = session.backups.first {
      HStack(spacing: 24) {
        VStack(alignment: .leading, spacing: 6) {
          Text("Last backup").type(.small).foregroundStyle(look.soft)
          Text(AppModel.day(last.at) + ", " + last.at.formatted(date: .omitted, time: .shortened)).type(.head)
          HStack(spacing: 8) { PixelIcon(.check, size: 12).foregroundStyle(look.good); Text("Tested · \(ByteCountFormatter.string(fromByteCount: Int64(last.size), countStyle: .file)) · \(last.file)").type(.small).foregroundStyle(look.soft) }
        }
        .accessibilityElement(children: .combine)
        Spacer(minLength: 12)
        VStack(spacing: 8) { backUpButton; restoreButton }.fixedSize()
      }
      .padding(24).panel()
    } else {
      EmptyBlock(art: "backup", copy: Route.backup.copy.empty) { HStack(spacing: 8) { backUpButton; restoreButton } }
    }
    if working { HStack(spacing: 12) { PixelBar(); Text(Route.backup.copy.loading.body).type(.small) } }
    if !said.isEmpty { Text(said).type(.body).fixedSize(horizontal: false, vertical: true) }
    if let code = newCode { codeCard(code, title: "Write this code on paper", text: "Without it nobody can open the backup, not even you.") { ActionButton("I wrote it down", icon: .check, kind: .primary) { newCode = nil; chooseWhere() } } }
    if let url = restoring { restoreCard(url) }
    if session.backups.count > 1 {
      VStack(alignment: .leading, spacing: 0) {
        SectionTitle("Earlier")
        RowList(Array(session.backups.dropFirst())) { b in InfoRow(.check, AppModel.day(b.at), b.file, note: ByteCountFormatter.string(fromByteCount: Int64(b.size), countStyle: .file)) }
      }
    }
    if let code = shown { codeCard(code, title: "Your recovery code", text: "The same code opens every backup made on this Mac.") { ActionButton("Hide") { shown = nil } } }
    else if !session.backups.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        SectionTitle("Recovery code")
        RowList([0]) { _ in InfoRow(.lock, "Without it nobody can open a backup, not even you", "Mustard shows it again after you unlock this Mac.") { ActionButton("Show") { Task { shown = await session.revealCode() } }.accessibilityLabel("Show the recovery code") } }
      }
    } else { steps }
  }

  private var backUpButton: some View { ActionButton("Back up now", icon: .backup, kind: .primary) { start() }.disabled(working) }
  private var restoreButton: some View { ActionButton("Restore", icon: .retry) { chooseFile() }.disabled(working) }

  private var steps: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("How it works")
      EvenGrid(Facts.backupSteps, columns: [3, 1], cell: 210) { f in InfoRow(f.icon, f.title, f.body).padding(.vertical, 12).overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1) } }
    }
  }

  private func codeCard<A: View>(_ code: String, title: String, text: String, @ViewBuilder _ action: () -> A) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title).type(.title).accessibilityAddTraits(.isHeader)
      Text(code).font(.system(size: look.size(22), weight: .medium, design: .monospaced)).textSelection(.enabled).accessibilityLabel(code.map(String.init).joined(separator: " "))
      Text(text).type(.small).foregroundStyle(look.soft)
      action()
    }
    .padding(20).frame(maxWidth: .infinity, alignment: .leading).panel(border: \.edge)
  }

  private func restoreCard(_ url: URL) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Restore from \(url.lastPathComponent)").type(.title).accessibilityAddTraits(.isHeader)
      if let found {
        let now = app.session.counts()
        Text("It holds \(found.chats) chats and \(found.messages) messages, saved \(AppModel.day(found.made)). Restoring replaces the \(now.chats) chats and \(now.messages) messages on this Mac. This cannot be undone.").type(.body).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) { ActionButton("Keep what is here") { close() }; ActionButton("Replace with the backup", kind: .danger) { restore(url) } }
      } else {
        HStack(spacing: 8) { Field(label: "Recovery code", text: $typed); ActionButton("Open", kind: .primary) { open(url) }.disabled(typed.isEmpty || working); ActionButton("Cancel") { close() } }
      }
    }
    .padding(20).panel(border: \.edge)
  }

  private func start() {
    said = ""; restoring = nil
    do { let c = try app.session.recoveryCode(); if c.new || app.session.backups.isEmpty { newCode = c.code } else { chooseWhere() } }
    catch { said = "The Keychain did not give the recovery code." }
  }
  private func chooseWhere() {
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Mustard \(Session.day(Date())).mustardbackup"
    if panel.runModal() == .OK, let url = panel.url { working = true; Task { _ = await app.session.backUp(to: url); said = app.session.note; app.session.note = ""; working = false } }
  }
  private func chooseFile() {
    let panel = NSOpenPanel()
    panel.message = "Choose a Mustard backup"
    if panel.runModal() == .OK { close(); newCode = nil; said = ""; restoring = panel.url }
  }
  private func open(_ url: URL) {
    working = true; said = ""
    Task { switch await app.session.check(backup: url, code: typed) { case .success(let c): found = c; case .failure(let e): said = e.words }; working = false }
  }
  private func restore(_ url: URL) {
    working = true
    Task { said = await app.session.restore(url, code: typed); working = false; close() }
  }
  private func close() { restoring = nil; typed = ""; found = nil }
}

struct LiveProblems: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look

  private func words(_ code: String) -> (title: String, body: String, fix: String, to: Route) {
    if let e = errorCopies[code] { return (e.title, e.body, e.fix, e.to) }
    let c = Route.backup.copy.failure
    return (c.title, c.body, "Open Backup", .backup)
  }

  var body: some View {
    let open = app.session.problems.filter { !$0.solved }, solved = app.session.problems.filter(\.solved)
    if !open.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        SectionTitle("Open", note: "\(open.count)")
        VStack(spacing: 8) {
          ForEach(open) { p in
            let w = words(p.code)
            HStack(alignment: .top, spacing: 16) {
              PixelIcon(.problems).foregroundStyle(look.danger)
              VStack(alignment: .leading, spacing: 4) {
                Text(w.title).type(.body, medium: true); Text(w.body).type(.body).foregroundStyle(look.soft)
                Text([p.code, p.provider.map(ModelMenu.provider), AppModel.when(p.at)].compactMap { $0 }.joined(separator: " · ")).type(.caption).foregroundStyle(look.faint)
              }
              .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 8)
              ActionButton(w.fix) { app.open(w.to) }
            }
            .padding(16).panel()
          }
        }
      }
    }
    if !solved.isEmpty {
      VStack(alignment: .leading, spacing: 0) { SectionTitle("Solved"); RowList(solved) { p in InfoRow(.check, words(p.code).title, "It works again", note: "\(p.code) · \(AppModel.when(p.at))") } }
    }
  }
}

/// Search as it works: what you type is looked for on this Mac, and a result opens its chat.
struct LiveSearch: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let words: String
  @State private var kind = ""

  var body: some View {
    let all = app.session.search(words)
    Choice("Look in", [("", "Everything"), ("chat", "Chats"), ("file", "Files")], value: $kind)
    let hits = all.filter { kind.isEmpty || $0.kind.rawValue == kind }
    if hits.isEmpty {
      VStack(alignment: .leading, spacing: 4) { Text("Nothing found for “\(words)”").type(.title); Text("Try fewer words, or look in everything.").type(.body).foregroundStyle(look.soft) }
    } else {
      ForEach(grouped(hits, by: { $0.kind.rawValue }), id: \.0) { k, rows in
        VStack(alignment: .leading, spacing: 0) {
          SectionTitle(k == "chat" ? "Chats" : "Files", note: "\(rows.count)")
          RowList(rows) { h in
            Button { app.openChat(h.chatID, at: h.messageID) } label: {
              HStack(alignment: .top, spacing: 12) {
                PixelIcon(h.kind == .chat ? .chat : .document).foregroundStyle(look.soft).padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) { RichText(h.title, mark: words).type(.body, medium: true); if !h.text.isEmpty { RichText(h.text, mark: words).type(.small).foregroundStyle(look.soft) } }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                RowNote(AppModel.when(h.at))
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine)
          }
        }
      }
    }
  }
}
