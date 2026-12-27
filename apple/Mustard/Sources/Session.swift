import AppKit
import LocalAuthentication
import MustardCore
import MustardData
import SwiftUI
import UniformTypeIdentifiers

/// Two places to write: the main window and the quick bar. Each has its own chat and its own unsent text.
enum Box: Sendable { case main, quick }

struct ProviderState: Equatable {
  enum Link: Equatable { case notSetUp, checking, connected, failed(String) }
  var link = Link.notSetUp
}

struct Fallback: Codable, Equatable { var on = false; var order: [ModelChoice] = [] }

struct BackupNote: Codable, Equatable { var at: Date; var size: Int; var file: String }

/// Where the real data is and where the AI is reached. Tests point both elsewhere.
struct SessionSetup: Sendable {
  var folder: URL
  var secrets: any Secrets
  var gemini = GeminiProvider.address
  var omniroute: URL?
  /// Tests reach every OpenAI-style service here.
  var services: URL?

  static var standard: SessionSetup {
    let id = Bundle.main.bundleIdentifier ?? "com.kiqa.mustard"
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return SessionSetup(folder: support.appending(path: id.hasSuffix(".dev") ? "Mustard dev" : "Mustard"), secrets: Keychain(service: id))
  }
}

/// The real chats, models and keys behind the screens.
@MainActor @Observable final class Session {
  @ObservationIgnored private let setup: SessionSetup?
  @ObservationIgnored private let defaults: UserDefaults?
  @ObservationIgnored private(set) var store: Store?
  /// Why the saved data could not be opened. Nothing is deleted when this happens.
  private(set) var broken: String?

  private(set) var chats: [ChatSummary] = []
  private(set) var mainChat: String?
  private(set) var quickChat: String?
  private var paths: [String: [StoredMessage]] = [:]
  private var texts: [String: String] = [:]
  private var files: [String: [FileRef]] = [:]
  private(set) var running: Set<String> = []
  @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]
  @ObservationIgnored private var saving: [String: Task<Void, Never>] = [:]

  private(set) var states: [String: ProviderState] = [:]
  private(set) var models: [ModelInfo] = []
  private(set) var chosen: ModelChoice?
  /// Used for the next message only.
  var once: ModelChoice?
  var reply = ReplySettings() { didSet { if reply != oldValue { keep("reply", reply) } } }
  var fallback = Fallback() { didSet { if fallback != oldValue { keep("fallback", fallback) } } }
  private(set) var problems: [Store.Problem] = []
  private(set) var backups: [BackupNote] = []
  /// A short word about the last thing that was done, shown where it was done.
  var note = ""

  init(_ setup: SessionSetup?, defaults: UserDefaults?) {
    self.setup = setup; self.defaults = defaults
    guard let setup else { return }
    do { store = try Store.open(folder: setup.folder, secrets: setup.secrets) }
    catch { broken = error as? StoreError == .keyMissing ? "The key for your saved data is missing from the Keychain." : "Your saved data could not be opened." }
    backups = defaults?.data(forKey: "backups").flatMap { try? JSONDecoder().decode([BackupNote].self, from: $0) } ?? []
    load()
  }

  /// Reads everything that the screens show. Used at the start and after a restore.
  private func load() {
    guard let store else { return }
    chosen = kept("model"); reply = kept("reply") ?? ReplySettings(); fallback = kept("fallback") ?? Fallback(); models = kept("models") ?? []
    paths = [:]; texts = [:]; files = [:]; mainChat = nil; quickChat = nil; once = nil
    for p in ["gemini", "omniroute", "apple"] + services.map(\.id) { states[p] = ProviderState(link: isSetUp(p) ? (models.contains { $0.choice.provider == p } ? .connected : .checking) : .notSetUp) }
    // The chat that was open last comes back.
    mainChat = (try? store.setting("open")).flatMap { id in (try? store.chat(id)) != nil ? id : nil }
    refresh()
  }

  private func kept<T: Decodable>(_ key: String) -> T? { (try? store?.setting(key)).flatMap { try? JSONDecoder().decode(T.self, from: Data($0.utf8)) } }
  private func keep<T: Encodable>(_ key: String, _ value: T?) {
    let json = value.flatMap { try? JSONEncoder().encode($0) }.map { String(decoding: $0, as: UTF8.self) }
    attempt { try $0.set(key, json) }
  }

  private func attempt(_ work: (Store) throws -> Void) {
    guard let store else { return }
    do { try work(store) } catch { note = error as? StoreError == .tooLarge ? "Files can be at most 12 MB together." : "That could not be saved." }
  }

  func refresh() {
    guard let store else { return }
    chats = (try? store.chats()) ?? []
    problems = (try? store.problems()) ?? []
    for id in Set([mainChat, quickChat].compactMap { $0 }) { paths[id] = (try? store.path(id)) ?? [] }
  }

  // MARK: chats

  func chatID(_ box: Box) -> String? { box == .main ? mainChat : quickChat }
  func messages(_ box: Box) -> [StoredMessage] { chatID(box).flatMap { paths[$0] } ?? [] }
  func title(_ box: Box) -> String { chatID(box).flatMap { id in chats.first { $0.id == id }?.chat.title } ?? "New chat" }
  func message(_ id: String) -> StoredMessage? { paths.values.lazy.compactMap { $0.first { $0.id == id } }.first }

  func open(chat id: String?, at messageID: String = "") {
    mainChat = id; once = nil
    keep(open: id)
    if let id { if !messageID.isEmpty { attempt { try $0.show(messageID) } }; paths[id] = (try? store?.path(id)) ?? [] }
  }
  private func keep(open id: String?) { attempt { try $0.set("open", id) } }
  func newChat(_ box: Box = .main) {
    if box == .main { open(chat: nil) } else { quickChat = nil }
    once = nil
  }
  /// The quick bar's chat and unsent words move to the main window.
  func bringQuickToMain() {
    let words = text(.quick)
    let attached = draftFiles(.quick)
    if quickChat != nil { open(chat: quickChat) } else if !words.isEmpty || !attached.isEmpty { open(chat: nil) } else { return }
    if !words.isEmpty { setText(.main, words); setText(.quick, "") }
  }

  /// Stops answers and waits until their last words are written, so nothing lands after a delete or restore.
  private func halt(_ ids: [String]) async {
    let running = ids.compactMap { tasks[$0] }
    running.forEach { $0.cancel() }
    for t in running { await t.value }
  }

  func delete(chat id: String) {
    if tasks[id] == nil { remove(chat: id) } else { Task { await halt([id]); remove(chat: id) } }
  }
  private func remove(chat id: String) {
    attempt { try $0.deleteChat(id) }
    if mainChat == id { mainChat = nil; keep(open: nil) }
    if quickChat == id { quickChat = nil }
    paths[id] = nil; texts[id] = nil; files[id] = nil
    refresh()
  }
  func rename(chat id: String, to title: String) { attempt { try $0.rename(chat: id, to: title) }; refresh() }
  func deleteFile(_ id: String) { attempt { try $0.removeFile(id) }; files = [:]; refresh() }

  // MARK: the unsent message

  func key(_ box: Box) -> String { box == .main ? mainChat ?? "new" : "quick-" + (quickChat ?? "new") }

  func text(_ box: Box) -> String {
    let k = key(box)
    return texts[k] ?? (try? store?.draft(k)) ?? ""
  }
  /// Kept at once in memory and written shortly after, so typing stays quick.
  func setText(_ box: Box, _ value: String) {
    let k = key(box)
    texts[k] = value
    saving[k]?.cancel()
    saving[k] = Task { try? await Task.sleep(for: .milliseconds(300)); if !Task.isCancelled { attempt { try $0.saveDraft(k, value) }; saving[k] = nil } }
  }
  /// Before quitting.
  func flush() {
    for (k, t) in saving { t.cancel(); attempt { try $0.saveDraft(k, texts[k] ?? "") } }
    saving = [:]
  }

  func draftFiles(_ box: Box) -> [FileRef] {
    let k = key(box)
    return files[k] ?? (try? store?.draftFiles(k)) ?? []
  }
  func attach(_ box: Box, urls: [URL]) {
    let k = key(box)
    note = ""
    for url in urls {
      let access = url.startAccessingSecurityScopedResource()
      defer { if access { url.stopAccessingSecurityScopedResource() } }
      let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? nil
      if (size ?? 0) > sendLimit { note = "\(url.lastPathComponent) is larger than 12 MB."; continue }
      guard let data = try? Data(contentsOf: url) else { note = "\(url.lastPathComponent) could not be read."; continue }
      let type = UTType(filenameExtension: url.pathExtension)
      var mime = type?.preferredMIMEType ?? "application/octet-stream"
      // Source code and other plain text has all sorts of types; what matters is that it reads as text.
      if !mime.hasPrefix("image/") && mime != "application/pdf" && !data.contains(0) && String(data: data, encoding: .utf8) != nil { mime = "text/plain" }
      if !mime.hasPrefix("image/") && mime != "application/pdf" && mime != "text/plain" { note = "\(url.lastPathComponent): only pictures, PDF and text files can be sent."; continue }
      attempt { try $0.attach(draft: k, name: url.lastPathComponent, mime: mime, data: data) }
    }
    files[k] = (try? store?.draftFiles(k)) ?? []
  }
  func detach(_ box: Box, file: String) {
    attempt { try $0.removeFile(file) }
    files[key(box)] = (try? store?.draftFiles(key(box))) ?? []
  }

  // MARK: sending

  /// Who answers in this chat: the one-off choice, then the chat's own, then the standard one.
  func choice(_ box: Box) -> ModelChoice? {
    if let once { return once }
    if let id = chatID(box), let c = chats.first(where: { $0.id == id })?.chat, let p = c.provider, let m = c.model { return ModelChoice(p, m) }
    return chosen
  }
  func name(_ c: ModelChoice) -> String { models.first { $0.choice == c }?.name ?? c.model }

  func isBusy(_ box: Box) -> Bool { chatID(box).map(running.contains) ?? false }

  enum SendResult { case sent, nothing, noModel }

  @discardableResult func send(_ box: Box) -> SendResult {
    let words = text(box).trimmingCharacters(in: .whitespacesAndNewlines), k = key(box)
    if words.isEmpty && draftFiles(box).isEmpty { return .nothing }
    guard let choice = choice(box) else { return .noModel }
    if isBusy(box) { return .nothing }
    saving[k]?.cancel(); saving[k] = nil
    var turn: Turn?
    attempt { turn = try $0.send(chat: chatID(box), text: words, draft: k, choice: choice) }
    guard let turn else { return .nothing }
    texts[k] = ""; files[k] = []
    if box == .main { mainChat = turn.chatID; keep(open: turn.chatID) } else { quickChat = turn.chatID }
    once = nil
    start(turn, choice)
    return .sent
  }

  func retry(_ messageID: String) {
    guard let choice = once ?? message(messageID).flatMap({ m in chatChoice(m.chatID) }) ?? chosen, let m = message(messageID), !running.contains(m.chatID) else { return }
    var turn: Turn?
    attempt { turn = try $0.retry(messageID, choice: choice) }
    if let turn { once = nil; start(turn, choice) }
  }
  func edit(_ messageID: String, text: String) {
    guard let m = message(messageID), let choice = chatChoice(m.chatID) ?? chosen, !running.contains(m.chatID), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    var turn: Turn?
    attempt { turn = try $0.edit(messageID, text: text, choice: choice) }
    if let turn { start(turn, choice) }
  }
  private func chatChoice(_ id: String) -> ModelChoice? {
    chats.first { $0.id == id }?.chat.provider.flatMap { p in chats.first { $0.id == id }?.chat.model.map { ModelChoice(p, $0) } }
  }

  /// Another version of a message, one before or one after.
  func step(_ messageID: String, by: Int) {
    guard let m = message(messageID), let i = m.versions.firstIndex(of: messageID), m.versions.indices.contains(i + by), !running.contains(m.chatID) else { return }
    attempt { try $0.show(m.versions[i + by]) }
    refresh()
  }
  func branch(from messageID: String) {
    guard let m = message(messageID), !running.contains(m.chatID) else { return }
    attempt { try $0.branch(from: messageID) }
    refresh()
    note = "What you write next starts a new branch here."
  }

  private func start(_ turn: Turn, _ choice: ModelChoice) {
    guard let store, let setup else { return }
    let id = turn.chatID
    running.insert(id); note = ""
    refresh()
    let replier = Replier(store: store, provider: provider(setup))
    let others = fallback.on ? fallback.order.filter { $0 != choice && isSetUp($0.provider) } : []
    let settings = reply
    tasks[id] = Task.detached { [weak self] in
      await replier.answer(turn, choices: [choice] + others, settings: settings) { m in
        Task { @MainActor in self?.arrived(m) }
      }
      await self?.finished(id)
    }
  }

  private func arrived(_ m: StoredMessage) {
    guard running.contains(m.chatID), let i = paths[m.chatID]?.firstIndex(where: { $0.id == m.id }) else { return }
    var new = m; new.files = paths[m.chatID]![i].files; new.versions = paths[m.chatID]![i].versions
    paths[m.chatID]![i] = new
  }
  private func finished(_ id: String) {
    running.remove(id); tasks[id] = nil
    if paths[id] != nil { paths[id] = (try? store?.path(id)) ?? [] }
    refresh()
  }

  func stop(chat id: String) { tasks[id]?.cancel() }
  func stop(_ box: Box) { if let id = chatID(box) { stop(chat: id) } }
  /// For quitting: what arrived is already saved, and the next start marks it as stopped.
  func stopAll() { for t in tasks.values { t.cancel() } }

  // MARK: providers

  private func provider(_ setup: SessionSetup) -> @Sendable (String) throws -> any Provider {
    let base = omnirouteAddress
    let other = (try? store?.setting("conn.other.url")) ?? ""
    return { [secrets = setup.secrets, gemini = setup.gemini, test = setup.services] name in
      switch name {
      case "gemini":
        guard let key = try secrets.get("gemini-key") else { throw ReplyError.badKey }
        return GeminiProvider(key: key, base: gemini)
      case "omniroute": return OmniRouteProvider(key: try secrets.get("omniroute-key"), base: base)
      case "apple": return AppleProvider()
      default:
        guard let service = services.first(where: { $0.id == name }) else { throw ReplyError.noSuchModel }
        let key = try secrets.get(name + "-key")
        guard let address = test?.appending(path: "keyed/v1") ?? URL(string: name == "other" ? other : service.url) else { throw ReplyError.unreachable }
        if key == nil && name != "other" { throw ReplyError.badKey }
        return ServiceProvider(id: name, key: key, base: address, skip: service.skip)
      }
    }
  }

  var omnirouteAddress: URL { setup?.omniroute ?? (try? store?.setting("omniroute.url")).flatMap { URL(string: $0) } ?? OmniRouteProvider.address }

  func isSetUp(_ name: String) -> Bool {
    switch name {
    case "gemini": (try? setup?.secrets.get("gemini-key")) != nil
    case "omniroute": (try? store?.setting("omniroute.on")) == "1"
    case "apple": (try? store?.setting("apple.on")) == "1" && AppleProvider.unavailable == nil
    case "other": (try? store?.setting("conn.other.url")) != nil
    default: (try? setup?.secrets.get(name + "-key")) != nil
    }
  }

  func serviceName(_ id: String) -> String {
    switch id {
    case "gemini": "Gemini"
    case "omniroute": "OmniRoute"
    case "apple": "Apple on this Mac"
    default: services.first { $0.id == id }?.name ?? id
    }
  }
  /// The key goes to the Keychain and nowhere else. A newly connected service becomes the one that answers.
  func connect(service id: String, key: String, address: String = "") {
    let k = key.trimmingCharacters(in: .whitespacesAndNewlines), a = address.trimmingCharacters(in: .whitespacesAndNewlines)
    if id == "other" ? a.isEmpty : k.isEmpty { return }
    do { try setup?.secrets.set(id + "-key", k.isEmpty ? nil : k) } catch { note = "The Keychain did not take the key."; return }
    if id == "other" { attempt { try $0.set("conn.other.url", a) } }
    Task { await check(id, makeStandard: true) }
  }
  func disconnect(service id: String) {
    do { try setup?.secrets.set(id + "-key", nil) } catch { note = "The key could not be removed."; return }
    if id == "other" { attempt { try $0.set("conn.other.url", nil) } }
    forget(id)
  }
  /// The model a service starts with.
  private func preferred(_ id: String, in list: [ModelInfo]) -> ModelChoice? {
    let want = id == "gemini" ? "flash-latest" : services.first { $0.id == id }?.prefer ?? ""
    return (list.first { !want.isEmpty && $0.choice.model.contains(want) } ?? list.first { id == "gemini" && $0.choice.model.contains("flash") } ?? list.first)?.choice
  }
  /// At least one model can be asked.
  var connected: Bool { chosen.map { isSetUp($0.provider) } ?? false }

  /// The key goes to the Keychain and nowhere else.
  func setGeminiKey(_ key: String?) {
    let k = key?.trimmingCharacters(in: .whitespacesAndNewlines)
    do { try setup?.secrets.set("gemini-key", k?.isEmpty == false ? k : nil) } catch { note = "The Keychain did not take the key."; return }
    if k?.isEmpty == false { Task { await check("gemini") } } else { forget("gemini") }
  }
  func connectOmniRoute(address: String, key: String?) {
    let a = address.trimmingCharacters(in: .whitespacesAndNewlines)
    attempt { try $0.set("omniroute.url", a.isEmpty || a == OmniRouteProvider.address.absoluteString ? nil : a); try $0.set("omniroute.on", "1") }
    if let key, !key.isEmpty { try? setup?.secrets.set("omniroute-key", key) }
    Task { await check("omniroute") }
  }
  func disconnectOmniRoute() {
    attempt { try $0.set("omniroute.on", nil); try $0.set("omniroute.url", nil) }
    try? setup?.secrets.set("omniroute-key", nil)
    forget("omniroute")
  }
  /// Off until chosen, like the others, though nothing leaves this Mac.
  func useApple(_ on: Bool) {
    attempt { try $0.set("apple.on", on ? "1" : nil) }
    if on { Task { await check("apple") } } else { forget("apple") }
  }
  private func forget(_ name: String) {
    models.removeAll { $0.choice.provider == name }
    keep("models", models)
    states[name] = ProviderState()
    fallback.order.removeAll { $0.provider == name }
    if chosen?.provider == name { use(models.first?.choice) }
    try? store?.solve(provider: name)
    refresh()
  }

  /// Asks a provider which models it has. No chat text is sent.
  func check(_ name: String, makeStandard: Bool = false) async {
    guard let setup, isSetUp(name) else { states[name] = ProviderState(); return }
    states[name] = ProviderState(link: .checking)
    do {
      let list = try await provider(setup)(name).models()
      models.removeAll { $0.choice.provider == name }; models += list
      keep("models", models)
      states[name] = ProviderState(link: .connected)
      try? store?.solve(provider: name)
      if makeStandard && !list.isEmpty {
        use(preferred(name, in: list))
        // The open chat follows too, also if a model was picked for it before.
        if let id = mainChat { attempt { try $0.setModel(chat: id, nil) } }
      } else if chosen == nil || !models.contains(where: { $0.choice == chosen }) { use(preferred(name, in: list)) }
    } catch {
      let code = (error as? ReplyError)?.code ?? "AI-05"
      states[name] = ProviderState(link: .failed(code))
      try? store?.report(code, provider: name)
    }
    refresh()
  }

  func use(_ c: ModelChoice?) { chosen = c; keep("model", c) }
  func use(_ c: ModelChoice, in box: Box) {
    if let id = chatID(box) { attempt { try $0.setModel(chat: id, c) }; refresh() } else { use(c) }
    once = nil
  }

  // MARK: search, export, backup, delete

  func search(_ words: String) -> [Store.Found] { (try? store?.search(words)) ?? [] }
  func counts() -> (chats: Int, messages: Int, files: Int) { (try? store?.counts()) ?? (0, 0, 0) }

  func export(into folder: URL) async -> String {
    guard let store else { return "Nothing to export." }
    let access = folder.startAccessingSecurityScopedResource()
    defer { if access { folder.stopAccessingSecurityScopedResource() } }
    let name = "Mustard export \(Self.day(Date()))"
    do { return "Saved as “\(try await Task.detached { try Export.write(store, into: folder, name: name) }.value.lastPathComponent)”. It is not encrypted." }
    catch { return "The export could not be written." }
  }

  static func day(_ d: Date) -> String { d.formatted(.iso8601.year().month().day()) }

  /// Made once and kept in the Keychain, so every backup opens with the same code.
  func recoveryCode() throws -> (code: String, new: Bool) {
    guard let secrets = setup?.secrets else { throw StoreError.missing }
    if let c = try secrets.get("recovery-code") { return (c, false) }
    let c = RecoveryCode.make()
    try secrets.set("recovery-code", c)
    return (c, true)
  }

  /// The person proves it is them before the code is shown again.
  func revealCode() async -> String? {
    let context = LAContext()
    guard (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "show your recovery code")) == true else { return nil }
    return try? recoveryCode().code
  }

  func backUp(to url: URL) async -> Bool {
    guard let store, let code = try? recoveryCode().code else { note = "The backup was not made."; return false }
    flush()
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    do {
      try await Task.detached { _ = try Backup.write(store, to: url, code: code) }.value
      let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? nil
      backups = Array(([BackupNote(at: Date(), size: size ?? 0, file: url.lastPathComponent)] + backups).prefix(7))
      defaults?.set(try? JSONEncoder().encode(backups), forKey: "backups")
      note = "Saved and opened again to be sure it works."
      return true
    } catch { note = "The backup was not finished. Check there is free space."; try? store.report("BACK-02", provider: nil); refresh(); return false }
  }

  /// Opens a backup without changing anything. The words say why when it cannot.
  func check(backup url: URL, code: String) async -> Result<Backup.Contents, BackupRefused> {
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    do { return .success(try await Task.detached { try Backup.check(url, code: code) }.value) }
    catch { return .failure(BackupRefused(error)) }
  }

  func restore(_ url: URL, code: String) async -> String {
    guard let store else { return "Saved data is not open." }
    await halt(Array(tasks.keys)); flush()
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    do {
      try await Task.detached { _ = try Backup.restore(url, code: code, into: store) }.value
      load()
      return "Restored. Your keys were not in the backup and have not changed."
    } catch { return BackupRefused(error).words }
  }

  struct BackupRefused: Error {
    let words: String
    init(_ error: any Error) {
      words = switch error as? StoreError {
      case .wrongCode: "That code does not open this file."
      case .tooNew: "This backup was made by a newer Mustard."
      default: "This file is damaged or is not a Mustard backup. Nothing was changed."
      }
    }
  }

  func deleteEverything() async {
    await halt(Array(tasks.keys))
    saving.values.forEach { $0.cancel() }; saving = [:]
    attempt { try $0.deleteEverything() }
    for k in ["gemini-key", "omniroute-key", "recovery-code"] + services.map({ $0.id + "-key" }) { try? setup?.secrets.set(k, nil) }
    defaults?.removeObject(forKey: "backups"); backups = []
    load()
  }
}
