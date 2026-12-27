import MustardCore
import MustardData
import SwiftUI

/// The box you write in. The same one on Home, in Chat and in the quick bar.
struct Composer: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @FocusState private var typing: Bool
  @State private var note = ""
  var prompt = "Write to Mustard"
  /// In the quick bar it has its own cursor trigger, and leaving for another screen also brings the main window.
  var inPanel = false
  private var box: Box { inPanel ? .quick : .main }

  var body: some View {
    let sample = app.preview != nil && app.phase != .empty ? app.samples : nil
    let attached = app.preview == nil ? app.session.draftFiles(box) : []
    let said = note.isEmpty ? (app.preview == nil ? app.session.note : "") : note
    VStack(alignment: .leading, spacing: 0) {
      if !attached.isEmpty {
        ScrollView(.horizontal) {
          HStack(spacing: 8) {
            ForEach(attached) { f in
              HStack(spacing: 8) {
                PixelIcon(.document, size: 12).foregroundStyle(look.soft)
                Text(f.name).type(.caption).lineLimit(1).frame(maxWidth: 180)
                IconButton(.close, "Remove \(f.name)", quiet: true) { app.session.detach(box, file: f.id) }
              }
              .padding(.leading, 10).overlay { PixelRect().strokeBorder(look.line, lineWidth: 1) }
            }
          }
          .padding(.horizontal, 12).padding(.top, 10)
        }
        .scrollIndicators(.never)
      }
      TextField(prompt, text: Binding { app.text(box) } set: { app.setText(box, $0) }, prompt: Text(prompt).foregroundStyle(look.faint), axis: .vertical)
        .textFieldStyle(.plain).type(.body).foregroundStyle(look.text).lineLimit(1...8).focused($typing)
        .onSubmit { send() }
        .padding(.horizontal, 16).padding(.top, look.pad(14)).padding(.bottom, look.pad(10))
        .accessibilityLabel("Message")
      HStack(spacing: 4) {
        IconButton(.attach, "Attach a file") { if app.preview == nil { app.pickFiles(box) } else { say("This is a preview") } }
        IconButton(.context, "Choose what it may use") { say("Choosing what a message may use arrives in Phase 4") }
        if let sample, !inPanel { Text(sample.chatContext.joined(separator: " · ")).type(.caption).foregroundStyle(look.faint).lineLimit(1).padding(.leading, 4) }
        Spacer(minLength: 8)
        if let sample { modelLabel(sample.chatModel) } else { ModelMenu(box: box) { go(.models) } }
        IconButton(.voice, "Talk instead") { go(.voice) }
        if app.preview == .loading || app.preview == nil && app.session.isBusy(box) { IconButton(.stop, "Stop", filled: true) { if app.preview == nil { app.session.stop(box) } else { say("Preview only") } } }
        else { IconButton(.send, "Send", filled: true) { send() } }
      }
      .padding(.horizontal, 8).padding(.bottom, 8)
      if !said.isEmpty {
        HStack(spacing: 8) { LitPixel(); Text(said).type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0); IconButton(.close, "Hide this note") { note = ""; app.session.note = "" } }
          .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 4)
          .overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1) }
      }
    }
    .panel(border: \.edge)
    .dropDestination(for: URL.self) { urls, _ in guard app.preview == nil else { return false }; app.session.attach(box, urls: urls); return true }
    .onChange(of: inPanel ? app.quickFocus : app.focusComposer, initial: true) { if inPanel || app.focusComposer > 0 { typing = true } }
  }

  private func modelLabel(_ name: String) -> some View {
    HStack(spacing: 6) { Text(name).type(.small).lineLimit(1); PixelIcon(.down, size: 12) }.foregroundStyle(look.soft)
      .padding(.horizontal, 8).frame(minHeight: look.size(32)).contentShape(Rectangle())
  }

  private func go(_ r: Route) { if inPanel { app.openInMain(r) } else { app.open(r) } }
  private func say(_ s: String) { withAnimation(look.normal) { note = s } }

  private func send() {
    guard app.preview == nil else { say(app.text(box).isEmpty ? "Write something first" : "This is a preview, nothing is sent"); return }
    note = ""
    // From Home, sending goes to the chat where the answer appears.
    switch app.session.send(box) {
    case .sent: if !inPanel && app.nav.current != .chat { app.open(.chat) }
    case .nothing: if !app.session.isBusy(box) { say("Write something first") }
    case .noModel: say("Connect an AI first. Your words stay here."); go(.models)
    }
  }
}

/// Which model answers: for this chat, or just for the next message.
struct ModelMenu: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let box: Box
  let manage: () -> Void

  static func provider(_ id: String) -> String { id == "gemini" ? "Gemini" : id == "omniroute" ? "OmniRoute" : id == "apple" ? "Apple on this Mac" : services.first { $0.id == id }?.name ?? id }

  var body: some View {
    let session = app.session, current = session.choice(box)
    let name = session.connected ? current.map(session.name) ?? "No AI connected" : "No AI connected"
    Group {
      if session.models.isEmpty {
        Button(action: manage) { label(name) }.buttonStyle(.plain)
      } else {
        Menu {
          list(current) { session.use($0, in: box) }
          Divider()
          Menu("Only the next message") { list(session.once) { session.once = $0 } }
          Button("Models…", action: manage)
        } label: { label(session.once == nil ? name : name + " (once)") }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
      }
    }
    .accessibilityLabel("Model: \(name)")
  }

  private func list(_ current: ModelChoice?, pick: @escaping (ModelChoice) -> Void) -> some View {
    ForEach(grouped(app.session.models, by: \.choice.provider), id: \.0) { id, models in
      Section(Self.provider(id)) {
        ForEach(models) { m in Toggle(m.name, isOn: Binding { m.choice == current } set: { _ in pick(m.choice) }) }
      }
    }
  }
  private func label(_ name: String) -> some View {
    HStack(spacing: 6) { Text(name).type(.small).lineLimit(1); PixelIcon(.down, size: 12) }.foregroundStyle(look.soft)
      .padding(.horizontal, 8).frame(minHeight: look.size(32)).frame(maxWidth: 220, alignment: .trailing).contentShape(Rectangle())
  }
}
