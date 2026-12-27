#if DEBUG
import AppKit
import MustardCore
import MustardData
import SwiftUI

/// Uses the running app the way a person does: presses its buttons, menus and shortcuts, and checks where that leads.
/// Started by tools/mac_selftest.sh with `--selftest 1`, then again with `--selftest 2` to see what survived the restart.
/// It has its own settings, chats and keys, so the real ones are never touched, and it talks to the stand-in server only.
@MainActor enum SelfTest {
  static let suite = "com.kiqa.mustard.selftest"
  static var part: Int? { value("--selftest").flatMap(Int.init) }
  private static func value(_ name: String) -> String? { CommandLine.arguments.firstIndex(of: name).flatMap { CommandLine.arguments.dropFirst($0 + 1).first } }
  /// A sandboxed build can only write inside its own container, so without --data it uses its own temporary folder.
  private static var folder: URL { URL(filePath: value("--data") ?? NSTemporaryDirectory() + "mustard-selftest") }
  static let setup: SessionSetup = {
    guard part != nil else { return .standard }
    if part == 1 { try? FileManager.default.removeItem(at: folder) }
    let server = value("--provider-url").flatMap(URL.init(string:)) ?? URL(string: "http://127.0.0.1:1")!
    return SessionSetup(folder: folder, secrets: Keychain(service: suite), gemini: server, omniroute: server, services: server)
  }()
  static var store: UserDefaults? { part == nil ? .standard : UserDefaults(suiteName: suite) }
  private static var failed = 0, passed = 0

  static func run(_ app: AppModel) async {
    guard let part else { return }
    NSApp.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    NSApp.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXManualAccessibility"))
    await settle(1200)
    setbuf(stdout, nil)  // a crash must not swallow what was already checked
    if part == 1 { await first(app) } else { await second(app) }
    print("\(passed) passed, \(failed) failed"); exit(failed == 0 ? 0 : 1)
  }

  private static func first(_ app: AppModel) async {
    check("a new install starts with Welcome", app.nav.current == .welcome)
    await keys(" ", [.control, .shift]); check("the quick bar waits until Welcome is done", app.quick.size == .hidden && bar == nil)
    for _ in 0..<3 { await press("Continue") }
    await press("Open Mustard")
    check("Welcome ends on Home", app.nav.current == .home)

    for r in [Route.projects, .goals, .memory, .history, .activity, .tools, .notifications, .voice, .search, .chat, .settings, .home] {
      await press(r.info.title); check("sidebar: \(r.info.title)", app.nav.current == r)
    }
    await press("Settings"); await press("Backup", starts: true)
    check("Settings opens Backup", app.nav.current == .backup)
    await press("Back"); check("the back button returns to Settings", app.nav.current == .settings)

    for r in Route.allCases { if let k = r.info.key.first { await keys(String(k)); check("⌘\(k) opens \(r.info.title)", app.nav.current == r) } }
    app.open(.home); await settle(); await keys("["); check("⌘[ on Home does nothing", app.nav.current == .home)
    app.open(.memory); await settle(); await keys("["); check("⌘[ goes back", app.nav.current == .home)
    await keys("f"); check("⌘F opens Search", app.nav.current == .search)
    check("⌘F puts the cursor in the search field", typing != nil)
    await keys(","); check("⌘, opens Settings", app.nav.current == .settings)
    await keys("+"); check("⌘+ makes the text larger", app.settings.textScale > 1)
    await keys("0"); check("⌘0 makes it normal", app.settings.textScale == 1)
    await keys("-"); check("⌘- makes it smaller", app.settings.textScale < 1)
    await keys("0")
    let small = app.settings.sidebarCompact; await keys("s", [.command, .control]); check("⌃⌘S changes the sidebar", app.settings.sidebarCompact != small); check("and the menu says what comes next", item(small ? "Show Small Sidebar" : "Show Full Sidebar") != nil); await keys("s", [.command, .control])
    let panel = app.panelOpen; await keys("i", [.command, .option]); check("⌥⌘I changes the chat panel", app.panelOpen != panel); check("and the menu says so", item(panel ? "Show Chat Context" : "Hide Chat Context") != nil); await keys("i", [.command, .option])

    await keys("n"); check("⌘N opens a new chat", app.nav.current == .chat)
    check("⌘N puts the cursor in the message box", typing != nil)
    await write("Water the tomatoes")
    check("typing reaches the message box", app.draft == "Water the tomatoes")
    await press("Send"); check("with no AI, Send opens Models and keeps the words", app.nav.current == .models && app.draft == "Water the tomatoes")
    app.open(.memory); await settle(); app.open(.chat); await settle(); check("the words are still there after another page", app.draft == "Water the tomatoes")
    await shot("chat-not-connected")

    app.open(.models); await settle()
    app.session.setGeminiKey("test-key")
    await until { app.session.connected }
    check("a key connects Gemini and picks a standard model", app.session.states["gemini"]?.link == .connected && app.session.chosen?.provider == "gemini")
    app.session.use(ModelChoice("gemini", "gemini-echo"))
    await shot("models")

    app.open(.chat); await settle()
    await press("Send")
    await until { app.session.messages(.main).last?.state == .done }
    check("the reply streams in", app.session.messages(.main).last?.body == "You said: Water the tomatoes 🌿 done.")
    check("the box is empty after sending", app.draft.isEmpty)
    check("the chat is named after the first message", app.session.title(.main) == "Water the tomatoes")

    await write("Explain **soil**"); await press("Send")
    await until { app.session.messages(.main).count == 4 && app.session.running.isEmpty }
    check("a second turn follows", app.session.messages(.main).count == 4)
    let reply = app.session.messages(.main).last!
    await press("Ask again"); await until { app.session.running.isEmpty }
    check("Ask again keeps the first answer beside the new one", app.session.messages(.main).last?.versions.count == 2 && app.session.message(reply.id) == nil)
    await press("Earlier version"); check("and the first answer can be read again", app.session.messages(.main).last?.id == reply.id)
    await shot("chat")

    app.session.use(ModelChoice("gemini", "gemini-slow"), in: .main)
    await write("count slowly"); await press("Send")
    await until { app.session.messages(.main).last?.body.contains("word3") == true }
    check("a reply can be watched arriving", app.session.isBusy(.main) && app.orb == .working)
    await press("Stop"); await until { app.session.running.isEmpty }
    let stopped = app.session.messages(.main).last
    check("Stop keeps what arrived", stopped?.state == .stopped && stopped?.body.hasPrefix("word0") == true && stopped?.body.contains("word199") == false)

    app.session.use(ModelChoice("gemini", "gemini-echo"), in: .main)
    let note = folder.appending(path: "shopping.txt")
    try? Data("seeds and twine".utf8).write(to: note)
    app.session.attach(.main, urls: [note]); await settle()
    check("a text file can be attached", app.session.draftFiles(.main).map(\.name) == ["shopping.txt"])
    await write("read the list"); await press("Send")
    await until { app.session.running.isEmpty && app.session.messages(.main).last?.state == .done }
    check("the file's words go with the message", app.session.messages(.main).last?.body.contains("seeds and twine") == true)
    check("and is found by search", app.session.search("shopping").contains { $0.kind == .file })

    if AppleProvider.unavailable == nil {
      app.session.useApple(true); await until { app.session.isSetUp("apple") && app.session.states["apple"]?.link == .connected }
      app.session.use(AppleProvider.choice, in: .main)
      await write("Say hello in three words."); await press("Send")
      await until { app.session.running.isEmpty && app.session.messages(.main).last?.state != .streaming }
      let said = app.session.messages(.main).last
      check("Apple's model on this Mac answers", said?.state == .done && said?.model == "on-device" && said?.body.isEmpty == false)
      app.session.useApple(false); await settle()
      check("and can be switched off again", !app.session.isSetUp("apple"))
    }

    app.session.connect(service: "nvidia", key: "test-key")
    await until { app.session.chosen?.provider == "nvidia" }
    check("another service connects with its key and takes over", app.session.states["nvidia"]?.link == .connected)
    app.session.use(ModelChoice("nvidia", "maker/echo"), in: .main)
    await write("ask the other one"); await press("Send")
    await until { app.session.running.isEmpty && app.session.messages(.main).last?.state == .done }
    check("and it answers", app.session.messages(.main).last?.provider == "nvidia" && app.session.messages(.main).last?.body.contains("ask the other one") == true)
    app.session.disconnect(service: "nvidia"); await settle()
    check("and can be removed again", !app.session.isSetUp("nvidia") && app.session.chosen?.provider != "nvidia")

    app.session.use(ModelChoice("gemini", "gemini-limit"), in: .main)
    await write("too much"); await press("Send"); await until { app.session.running.isEmpty }
    check("a refusal is shown and listed", app.session.messages(.main).last?.error == "AI-04" && app.session.problems.contains { !$0.solved && $0.code == "AI-04" })
    await shot("chat-failed")
    app.open(.problems); await settle(); await shot("problems")

    app.open(.search); await settle()
    await keys("f"); await write("tomato"); await settle(500)
    check("search finds the chat", !app.session.search("tomato").isEmpty)
    await shot("search")
    app.open(.history); await settle(); await shot("history")
    app.open(.privacy); await settle(); await shot("privacy")
    app.open(.backup); await settle(); await shot("backup")
    app.open(.home); await settle(); await shot("home")
    app.open(.chat); await settle()
    await write("kept for later")

    app.open(.settings); await settle()
    await press("Dark"); check("Dark is chosen", app.settings.theme == .dark)
    await press("Autumn"); check("Autumn is chosen", app.settings.season == .autumn && app.season == .autumn)
    if let w = window { w.setContentSize(NSSize(width: 720, height: 600)); await settle(); w.setContentSize(NSSize(width: 1500, height: 950)); await settle(); check("the window can be made small and large", w.isVisible) }
    await quickBar(app)
  }

  private static func quickBar(_ app: AppModel) async {
    app.open(.home); await settle()
    let mainWords = app.draft
    await keys(" ", [.control, .shift])
    check("⌃⇧Space opens the quick bar", app.quick.size == .bar && bar?.isVisible == true)
    let barHeight = bar?.frame.height ?? 0
    check("it never becomes the main window", bar?.canBecomeMain == false)
    check("the cursor is in its message box", bar?.firstResponder is NSTextView)
    await press("Send", in: bar); check("an empty box stays small", app.quick.size == .bar)
    (bar?.firstResponder as? NSTextView)?.insertText("Call the plumber", replacementRange: NSRange(location: NSNotFound, length: 0)); await settle()
    check("typing reaches the quick bar", app.text(.quick) == "Call the plumber")
    check("and leaves the main window's words alone", app.draft == mainWords)
    app.session.use(ModelChoice("gemini", "gemini-echo"))
    await press("Send", in: bar)
    await until { app.session.messages(.quick).last?.state == .done }
    check("Send grows it into a chat", app.quick.size == .chat && (bar?.frame.height ?? 0) > barHeight + 100)
    check("the quick bar gets its own answer", app.session.messages(.quick).last?.body.hasPrefix("You said: Call the plumber") == true)
    await shot("quick-bar", of: bar)
    await press("Close the quick bar", in: bar); check("Close closes it", app.quick.size == .hidden && bar == nil)
    await keys(" ", [.control, .shift]); bar?.cancelOperation(nil); bar?.firstResponder?.doCommand(by: #selector(NSResponder.cancelOperation(_:))); await settle()
    check("Esc closes it", app.quick.size == .hidden)
    window?.performClose(nil); await settle(600)
    check("closing the window leaves Mustard running", window?.isVisible != true)
    await keys(" ", [.control, .shift]); check("the quick bar still opens", app.quick.size == .bar)
    await press("Open as a chat", in: bar); check("it can grow without sending", app.quick.size == .chat)
    await press("Open in Mustard", in: bar); await settle(800)
    check("Open in Mustard brings the window back on Chat", window?.isVisible == true && app.nav.current == .chat && app.quick.size == .hidden)
    check("showing the quick chat", app.session.title(.main) == "Call the plumber")
    app.openChat(app.session.chats.first { $0.chat.title == "Water the tomatoes" }?.id ?? "")
    await settle()
  }

  private static func second(_ app: AppModel) async {
    check("after a restart Welcome does not come back", app.nav.current == .home)
    check("Dark survived the restart", app.settings.theme == .dark)
    check("Autumn survived the restart", app.season == .autumn)
    check("the chats survived", app.session.chats.count == 2)
    check("the open chat came back", app.session.title(.main) == "Water the tomatoes")
    check("the unsent words survived", app.draft == "kept for later")
    check("the key is still there", app.session.connected)

    let said = await app.session.export(into: folder)
    check("export writes a readable folder", said.hasPrefix("Saved") && (try? FileManager.default.contentsOfDirectory(atPath: folder.path()))?.contains { $0.hasPrefix("Mustard export") } == true)
    let backup = folder.appending(path: "test.mustardbackup")
    let made = await app.session.backUp(to: backup)
    check("a backup is made and tested", made && app.session.backups.count == 1)
    let code = (try? app.session.recoveryCode().code) ?? ""
    app.open(.chat); await settle()
    if !app.panelOpen { await keys("i", [.command, .option]) }
    await press("Delete this chat"); await press("Delete")
    check("Delete this chat removes it", app.session.chats.count == 1 && app.session.search("tomato").isEmpty)
    let wrong = await app.session.restore(backup, code: RecoveryCode.make())
    check("a wrong code changes nothing", wrong == "That code does not open this file." && app.session.chats.count == 1)
    let right = await app.session.restore(backup, code: code)
    check("restoring brings the chat back", right.hasPrefix("Restored") && app.session.chats.count == 2 && !app.session.search("tomato").isEmpty)
    try? FileManager.default.removeItem(at: backup)

    // Deleting while an answer is still arriving must leave nothing behind, also after its last words.
    app.session.use(ModelChoice("gemini", "gemini-slow"), in: .main)
    await write("still arriving"); await press("Send")
    await until { app.session.messages(.main).last?.body.contains("word3") == true }
    await app.session.deleteEverything(); await settle(800)
    check("Delete everything empties it", app.session.chats.isEmpty && !app.session.isSetUp("gemini"))
    UserDefaults.standard.removePersistentDomain(forName: suite)
  }

  // MARK: hands and eyes

  private static var window: NSWindow? { NSApp.windows.first { $0.contentView != nil && $0.canBecomeMain && $0.isVisible } ?? NSApp.windows.first { $0.contentView != nil && $0.canBecomeMain } }
  private static var bar: NSWindow? { QuickBarWindow.shared.panel }
  private static var typing: NSTextView? { window?.firstResponder as? NSTextView }
  private static func settle(_ ms: Int = 350) async { try? await Task.sleep(for: .milliseconds(ms)) }
  private static func until(_ done: () -> Bool) async {
    for _ in 0..<100 { if done() { break }; await settle(100) }
    await settle(250)
  }
  private static func write(_ words: String) async {
    typing?.insertText(words, replacementRange: NSRange(location: 0, length: typing?.string.utf16.count ?? 0)); await settle()
  }
  /// A picture of the window as it is now, when a folder was given with --shots.
  private static func shot(_ name: String, of other: NSWindow? = nil) async {
    guard let folder = value("--shots"), let w = other ?? window else { return }
    await settle(400)
    guard let view = w.contentView?.superview ?? w.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
    view.cacheDisplay(in: view.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: name + ".png"))
  }
  private static func check(_ what: String, _ ok: Bool) { if ok { passed += 1 } else { failed += 1 }; print(ok ? "ok    \(what)" : "WRONG \(what)") }

  private static func item(_ title: String) -> NSMenuItem? {
    for m in NSApp.mainMenu?.items ?? [] {
      // What macOS does when the menu is opened.
      if let s = m.submenu { s.delegate?.menuNeedsUpdate?(s) }
      if let i = m.submenu?.items.first(where: { $0.title == title }) { return i }
    }
    return nil
  }

  /// Through the menu bar, exactly like a key press.
  private static func keys(_ k: String, _ flags: NSEvent.ModifierFlags = .command) async {
    NSApp.mainMenu?.update()
    let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window?.windowNumber ?? 0, context: nil, characters: k, charactersIgnoringModifiers: k, isARepeat: false, keyCode: 0)
    if let e, NSApp.mainMenu?.performKeyEquivalent(with: e) != true { print("      no menu item took \(k)") }
    await settle()
  }

  /// SwiftUI sometimes hands back styled text where plain text is promised, so ask for the object and look.
  private static func text(_ o: AnyObject, _ name: String) -> String {
    let selector = NSSelectorFromString(name)
    guard let n = o as? NSObject, n.responds(to: selector) else { return "" }
    let value = n.perform(selector)?.takeUnretainedValue()
    return (value as? NSAttributedString)?.string ?? value as? String ?? ""
  }

  /// Presses what VoiceOver would press.
  private static func press(_ name: String, starts: Bool = false, in other: NSWindow? = nil) async {
    var found: AnyObject?, seen = 0
    func walk(_ e: Any) {
      guard found == nil, seen < 6000 else { return }
      seen += 1
      let o = e as AnyObject
      let role = (o.accessibilityRole?() as NSAccessibility.Role?)?.rawValue ?? ""
      let said = [text(o, "accessibilityLabel"), text(o, "accessibilityTitle")].first { !$0.isEmpty } ?? ""
      if ["AXButton", "AXRadioButton", "AXCheckBox"].contains(role), said == name || (starts && said.hasPrefix(name)) { found = o; return }
      for c in (o.accessibilityChildren?() ?? nil) ?? [] { walk(c) }
    }
    if let root = (other ?? window)?.contentView { walk(root) }
    if found?.accessibilityPerformPress?() != true { print("      could not press \(name)") }
    await settle()
  }
}
#endif
