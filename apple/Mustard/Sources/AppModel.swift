import AppKit
import MustardCore
import MustardData
import SwiftUI

@MainActor @Observable final class AppModel {
  var settings: AppSettings { didSet { if settings != oldValue { store?.set(settings.data, forKey: "settings") } } }
  private(set) var nav: Navigator
  /// The real chats and models.
  let session: Session
  /// The unsent message of the main window. In the design preview it is the sample's, and nothing is saved.
  var draft: String {
    get { text(.main) }
    set { setText(.main, newValue) }
  }
  private var shownDraft = ""
  func text(_ box: Box) -> String { preview != nil ? shownDraft : session.text(box) }
  func setText(_ box: Box, _ value: String) { if preview != nil { shownDraft = value } else { session.setText(box, value) } }
  var panelOpen = true
  var focusSearch = 0
  var focusComposer = 0
  /// The small window over other apps.
  private(set) var quick = QuickBar() { didSet { if quick != oldValue { onQuick?(quick.size) } } }
  private(set) var quickFocus = 0
  @ObservationIgnored var onQuick: ((QuickBar.Size) -> Void)?
  /// Brings the main window forward, and opens it again if it was closed.
  @ObservationIgnored var showMain: (() -> Void)?
  /// nil is the real app. Anything else is the labelled design preview, which only debug builds can switch on.
  private(set) var preview: ScreenPhase?
  private(set) var samples: Samples?
  /// True for a moment after a preview button without a function was pressed.
  private(set) var inertNote = false
  var today = Date()
  var region = Locale.current.region?.identifier ?? ""

  private let store: UserDefaults?

  /// `setup` is nil for pictures of the design, which touch no saved data.
  init(store: UserDefaults? = .standard, setup: SessionSetup? = nil) {
    self.store = store
    session = Session(setup, defaults: store)
    let saved = AppSettings.read(store?.data(forKey: "settings"))
    settings = saved
    nav = Navigator(start: saved.welcomed ? .home : .welcome)
  }

  var season: Season { settings.engine.season(on: today, region: region) }
  /// What the screen in front has to show.
  var phase: ScreenPhase { preview ?? phase(of: nav.current) }
  private func phase(of r: Route) -> ScreenPhase {
    let has = switch r {
    case .home, .history, .search: !session.chats.isEmpty
    case .chat: !session.messages(.main).isEmpty
    case .problems: !session.problems.isEmpty
    case .backup: !session.backups.isEmpty
    case .models: !session.models.isEmpty
    default: false
    }
    return has ? .success : .empty
  }

  // MARK: what the screens list, real or sample

  var chatRows: [ChatRow] {
    if preview != nil { return phase == .empty ? [] : samples?.chats ?? [] }
    return session.chats.map { c in
      let model = c.chat.model.map { m in session.name(ModelChoice(c.chat.provider ?? "", m)) } ?? ""
      return ChatRow(id: c.id, title: c.chat.title, excerpt: c.excerpt, when: Self.when(c.chat.updated), day: Self.day(c.chat.updated), project: "", model: model, branches: c.branches)
    }
  }

  static func when(_ d: Date) -> String {
    let style = Date.FormatStyle(locale: Locale(identifier: "en_GB"))
    return Calendar.current.isDateInToday(d) ? d.formatted(style.hour(.twoDigits(amPM: .omitted)).minute()) : d.formatted(style.day().month(.abbreviated))
  }
  static func day(_ d: Date) -> String {
    Calendar.current.isDateInToday(d) ? "Today" : Calendar.current.isDateInYesterday(d) ? "Yesterday" : d.formatted(Date.FormatStyle(locale: Locale(identifier: "en_GB")).day().month(.wide))
  }

  /// A saved message as the chat screen draws it.
  func shown(_ m: StoredMessage) -> Message {
    var blocks = m.files.map { Block(kind: "file", text: $0.name, extra: ByteCountFormatter.string(fromByteCount: Int64($0.size), countStyle: .file)) }
    if m.fromUser { if !m.body.isEmpty { blocks.append(Block(kind: "text", text: m.body, extra: nil)) } } else { blocks += Markdown.blocks(m.body) }
    blocks += m.sources.enumerated().map { Block(kind: "cite", text: $1.title + " · " + $1.url, extra: "\($0 + 1)") }
    let by = m.model.map { session.name(ModelChoice(m.provider ?? "", $0)) } ?? ""
    return Message(id: m.id, role: m.fromUser ? "you" : "mustard", by: by, when: Self.when(m.created), blocks: blocks)
  }

  /// Files to send with the next message.
  func pickFiles(_ box: Box) {
    NSApp.activate()
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = true; panel.canChooseDirectories = false
    panel.message = "Pictures, PDF and text files, up to 12 MB together"
    if panel.runModal() == .OK { session.attach(box, urls: panel.urls) }
  }

  func open(_ r: Route) {
    nav.open(r)
    if r == .search { focusSearch += 1 }
  }
  func back() { nav.back() }
  func newChat() {
    if preview != nil { shownDraft = "" } else { session.newChat() }
    open(.chat); focusComposer += 1
  }
  func openChat(_ id: String, at message: String = "") {
    if preview == nil { session.open(chat: id, at: message) }
    open(.chat)
  }

  /// Before Welcome is finished there is no quick bar: the main window comes forward instead.
  func toggleQuick() {
    guard settings.welcomed else { showMain?(); return }
    quick.toggle()
    if quick.size == .bar { quickFocus += 1 }
  }
  func growQuick() { quick.grow(); quickFocus += 1 }
  /// With no AI connected the words stay in the box and the Models screen says what to do.
  func sendQuick() {
    guard preview == nil else { quick.send(shownDraft); quickFocus += 1; return }
    switch session.send(.quick) {
    case .sent: quick.grow(); quickFocus += 1
    case .noModel: openInMain(.models)
    case .nothing: break
    }
  }
  func closeQuick() { quick.close() }
  func openInMain(_ r: Route) { quick.close(); if r == .chat && preview == nil { session.bringQuickToMain() }; open(r); showMain?() }

  func inert() {
    inertNote = true
    Task { try? await Task.sleep(for: .seconds(2)); inertNote = false }
  }

  func finishWelcome() { settings.welcomed = true; nav.open(.home) }

  /// Only true things: it thinks while a reply is on its way, and shows trouble when the last one failed.
  var orb: OrbState {
    var s = OrbSignals()
    guard let preview else {
      if !session.running.isEmpty { if session.messages(.main).last?.body.isEmpty == false { s.working = true } else { s.thinking = true } }
      else if nav.current == .chat && session.messages(.main).last?.state == .failed { s.error = true }
      return s.state
    }
    switch (preview, nav.current) {
    case (.failure, _): s.error = true
    case (.loading, .chat): s.thinking = true
    case (.loading, _): s.working = true
    case (.success, .voice): s.listening = true
    case (.success, .activity): s.working = true
    default: break
    }
    return s.state
  }
  var orbNote: String { preview == nil && !session.connected ? "No AI is connected yet" : orb.meaning }
  /// One line saying who answers.
  var aiStatus: String {
    if preview != nil { return orb.label }
    guard session.connected, let c = session.choice(.main) else { return "No AI connected" }
    return session.running.isEmpty ? session.name(c) : "Answering"
  }

  #if DEBUG
  /// Looks for the file that only debug builds contain.
  func setPreview(_ p: ScreenPhase?) {
    if p != nil, samples == nil, let url = Bundle.main.url(forResource: "samples", withExtension: "json") { samples = try? JSONDecoder().decode(Samples.self, from: Data(contentsOf: url)) }
    preview = samples == nil ? nil : p
    // A failed message goes back into the box. The real draft is untouched and returns when the preview ends.
    shownDraft = preview == .failure ? samples?.messages.first { $0.id == "m3" }?.blocks.first?.text ?? "" : ""
  }
  #endif
}

/// Season tones. Off unless switched on in Settings.
@MainActor enum Tones {
  private static var playing: NSSound?
  static func play(_ season: Season) {
    guard !Snapshot.running, let url = Bundle.main.url(forResource: "sound_\(season.rawValue)", withExtension: "wav") else { return }
    playing?.stop(); playing = NSSound(contentsOf: url, byReference: true); playing?.play()
  }
}
