import AppKit
import MustardCore
import SwiftUI

@main enum Main {
  @MainActor static func main() {
    if let font = Bundle.main.url(forResource: "GeistPixel-Square", withExtension: "ttf") { CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil) }
    #if DEBUG
    if let folder = Snapshot.requestedFolder { Snapshot.run(into: folder); return }
    #endif
    MustardApp.main()
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  /// Writes what is still in memory before the app ends.
  @MainActor static var onQuit: (() -> Void)?
  func applicationWillTerminate(_ notification: Notification) { MainActor.assumeIsolated { Self.onQuit?() } }
  /// Closing the window keeps Mustard running, so the quick bar still answers. Quit does quit.
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct MustardApp: App {
  @NSApplicationDelegateAdaptor private var delegate: AppDelegate
  #if DEBUG
  @State private var app = AppModel(store: SelfTest.store, setup: SelfTest.setup)
  #else
  @State private var app = AppModel(setup: .standard)
  #endif

  var body: some Scene {
    Window("Mustard", id: "main") {
      RootView().environment(app)
        .frame(minWidth: Tokens.Layout.minWidth, minHeight: Tokens.Layout.minHeight)
        #if DEBUG
        .task { await SelfTest.run(app) }
        #endif
    }
    .windowStyle(.hiddenTitleBar)
    .defaultSize(width: 1240, height: 820)
    .commands { Menus(app: app) }
  }
}

struct RootView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.colorScheme) private var scheme
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.openWindow) private var openWindow
  @State private var awake = true

  var body: some View {
    let s = app.settings
    let light = s.theme == .light || (s.theme == .system && scheme == .light)
    Shell()
      .environment(\.look, Look(light: light, season: app.season, scale: s.textScale, still: reduce || s.stillness))
      .environment(\.screenAwake, awake)
      .preferredColorScheme(s.theme == .system ? nil : light ? .light : .dark)
      .onAppear {
        guard !Snapshot.running else { return }
        AppDelegate.onQuit = { [app] in app.session.flush() }
        app.showMain = { [openWindow] in openWindow(id: "main"); NSApp.activate() }
        #if DEBUG
        // A test run does not take the shortcut away from an app that is really in use.
        QuickBarWindow.shared.attach(app, registersShortcut: SelfTest.part == nil)
        #else
        QuickBarWindow.shared.attach(app, registersShortcut: true)
        #endif
      }
      // Nobody sees a hidden or covered window, so nothing is drawn for it.
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeOcclusionStateNotification)) { _ in checkSight() }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didHideNotification)) { _ in checkSight() }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didUnhideNotification)) { _ in checkSight() }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in checkSight() }
      // An app that starts hidden gets none of these messages, so it looks for itself once the window has settled.
      .task { try? await Task.sleep(for: .seconds(1)); checkSight() }
      // The season changes at midnight, and after the Mac was asleep.
      .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in Task { @MainActor in app.today = Date() } }
  }

  private func checkSight() { awake = !NSApp.isHidden && NSApp.occlusionState.contains(.visible) }
}

struct Menus: Commands {
  let app: AppModel

  var body: some Commands {
    CommandGroup(replacing: .newItem) { Button("New Chat") { app.newChat() }.keyboardShortcut("n") }
    CommandGroup(replacing: .appSettings) { Button("Settings…") { app.open(.settings) }.keyboardShortcut(",") }
    CommandGroup(after: .textEditing) { Button("Search") { app.open(.search) }.keyboardShortcut("f") }
    CommandGroup(replacing: .sidebar) {
      Button(app.settings.sidebarCompact ? "Show Full Sidebar" : "Show Small Sidebar") { app.settings.sidebarCompact.toggle() }.keyboardShortcut("s", modifiers: [.command, .control])
      Button(app.panelOpen ? "Hide Chat Context" : "Show Chat Context") { app.panelOpen.toggle() }.keyboardShortcut("i", modifiers: [.command, .option])
      Divider()
      Button("Larger Text") { app.settings.changeText(by: 1) }.keyboardShortcut("+")
      Button("Smaller Text") { app.settings.changeText(by: -1) }.keyboardShortcut("-")
      Button("Normal Text Size") { app.settings.textScale = 1 }.keyboardShortcut("0")
      Divider()
    }
    CommandMenu("Go") {
      // Never grey: macOS refreshes a menu only when it is opened, so a grey Back would keep its shortcut dead until then.
      Button("Back") { app.back() }.keyboardShortcut("[")
      Button("Stop Answer") { app.session.stop(.main) }.keyboardShortcut(".")
      Button("Quick Bar") { app.toggleQuick() }.keyboardShortcut(.space, modifiers: [.control, .shift])
      Divider()
      ForEach([RouteGroup.main, .library, .agent, .system], id: \.rawValue) { group in
        ForEach(Route.allCases.filter { $0.info.group == group && ![.search, .settings].contains($0) }, id: \.self) { r in
          if let key = r.info.key.first { Button(r.info.title) { app.open(r) }.keyboardShortcut(KeyEquivalent(key)) } else { Button(r.info.title) { app.open(r) } }
        }
        if group != .system { Divider() }
      }
    }
    #if DEBUG
    CommandMenu("Design") {
      Button("Real App") { app.setPreview(nil) }.disabled(app.preview == nil)
      Divider()
      ForEach(ScreenPhase.allCases, id: \.self) { p in Button("Sample: \(p.rawValue.capitalized)") { app.setPreview(p) } }
      Divider()
      Button("Welcome Again") { app.open(.welcome) }
    }
    #endif
  }
}
