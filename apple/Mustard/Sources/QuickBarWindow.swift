import AppKit
import Carbon.HIToolbox
import MustardCore
import SwiftUI

/// Can be typed in without bringing Mustard forward, and never counts as the main window.
final class QuickPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

/// Puts the quick bar on screen, over whatever app is in front. The window exists only while it is open, so a closed bar draws nothing.
@MainActor final class QuickBarWindow {
  static let shared = QuickBarWindow()
  private(set) var panel: QuickPanel?
  private var hotKey: HotKey?
  private weak var app: AppModel?
  /// Where the lower edge stays, so that a growing box grows upwards.
  private var floor = NSPoint.zero
  private var room = NSSize.zero

  func attach(_ app: AppModel, registersShortcut: Bool) {
    self.app = app
    app.onQuick = { [weak self] size in self?.show(size) }
    if registersShortcut, hotKey == nil { hotKey = HotKey(keyCode: kVK_Space, modifiers: controlKey | shiftKey) { [weak app] in app?.toggleQuick() } }
  }

  private func show(_ size: QuickBar.Size) {
    guard let app else { return }
    guard size != .hidden else { panel?.orderOut(nil); panel?.contentView = nil; panel = nil; return }
    if panel == nil {
      // The screen the pointer is on is the one being looked at.
      let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
      let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
      floor = NSPoint(x: area.midX, y: area.minY + area.height * 0.12); room = NSSize(width: area.width, height: area.maxY - floor.y - 12)
      let p = QuickPanel(contentRect: NSRect(x: floor.x - 260, y: floor.y, width: 520, height: 240), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
      p.level = .floating; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
      p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.isMovableByWindowBackground = true
      p.hidesOnDeactivate = false; p.canHide = false; p.isReleasedWhenClosed = false
      p.setAccessibilityLabel("Quick bar")
      let host = NSHostingView(rootView: QuickBarView(maxHeight: room.height) { [weak self] in self?.fit($0) }.environment(app))
      host.sizingOptions = []
      p.contentView = host
      panel = p
    }
    panel?.makeKeyAndOrderFront(nil)
  }

  private func fit(_ size: CGSize) {
    guard let panel, size.width > 0, size.height > 0 else { return }
    panel.setFrame(NSRect(x: (floor.x - size.width / 2).rounded(), y: floor.y.rounded(), width: size.width, height: size.height), display: true)
  }
}

private struct Floating: ViewModifier {
  @Environment(\.look) private var look
  /// The shadow belongs to the box's shape only. On the whole view it would also shade every letter.
  func body(content: Content) -> some View { content.background { PixelRect(radius: Tokens.Pixel.large).fill(look.surface).shadow(color: .black.opacity(0.35), radius: 14, y: 6) } }
}
private extension View { func floating() -> some View { modifier(Floating()) } }

struct QuickBarView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.colorScheme) private var scheme
  @Environment(\.accessibilityReduceMotion) private var reduce
  var maxHeight: Double = 900
  var resized: (CGSize) -> Void = { _ in }

  var body: some View {
    let s = app.settings
    let light = s.theme == .light || (s.theme == .system && scheme == .light)
    let look = Look(light: light, season: app.season, scale: s.textScale, still: reduce || s.stillness)
    let k = 1 + (s.textScale - 1) * 0.5
    Group {
      if app.quick.size == .chat { QuickChat().frame(width: 440 * k, height: min(580 * k, maxHeight)) }
      else { QuickLine().frame(width: 480 * k) }
    }
    // Room for the shadow, which the window itself cannot draw around a see-through shape.
    .padding(24)
    .fixedSize()
    .onGeometryChange(for: CGSize.self) { $0.size } action: { resized($0) }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    .environment(\.look, look)
    .foregroundStyle(look.text)
    .tint(look.accent)
    .preferredColorScheme(s.theme == .system ? nil : light ? .light : .dark)
    .onExitCommand { app.closeQuick() }
  }
}

/// The box on its own: the orb on top, the message, and four buttons.
private struct QuickLine: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @FocusState private var typing: Bool
  @State private var note = ""

  var body: some View {
    let words = note.isEmpty ? app.preview != nil ? app.orb.label : app.session.connected ? app.session.choice(.quick).map(app.session.name) ?? "" : "No AI is connected yet" : note
    return VStack(spacing: -18) {
      OrbView(state: app.orb, diameter: 88, note: app.orbNote).zIndex(1)
      VStack(alignment: .leading, spacing: 0) {
        TextField("Message", text: Binding { app.text(.quick) } set: { app.setText(.quick, $0) }, prompt: Text("Message").foregroundStyle(look.faint), axis: .vertical)
          .textFieldStyle(.plain).type(.body).foregroundStyle(look.text).lineLimit(1...5).focused($typing)
          .onSubmit { send() }
          .padding(.horizontal, 16).padding(.top, 26).padding(.bottom, 10)
          .accessibilityLabel("Message")
        HStack(spacing: 4) {
          IconButton(.attach, "Attach a file") { app.pickFiles(.quick); app.growQuick() }
          IconButton(.chat, "Open as a chat") { app.growQuick() }
          Spacer(minLength: 8)
          Text(words).type(.caption).foregroundStyle(look.faint).multilineTextAlignment(.center).lineLimit(2)
          Spacer(minLength: 8)
          IconButton(.voice, "Talk instead") { app.openInMain(.voice) }
          IconButton(.send, "Send", filled: true) { send() }
        }
        .padding(.horizontal, 8).padding(.bottom, 8)
      }
      .panel(border: \.edge)
      .floating()
    }
    .onChange(of: app.quickFocus, initial: true) { typing = true }
    // The window may not be ready to take the cursor in the same instant it appears.
    .task { try? await Task.sleep(for: .milliseconds(80)); typing = true }
  }

  private func send() {
    if app.text(.quick).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (app.preview != nil || app.session.draftFiles(.quick).isEmpty) { note = "Write something first" } else { app.sendQuick() }
  }
}

/// The small chat: close, talk and open in Mustard around the orb, then the messages and the message box.
private struct QuickChat: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look

  var body: some View {
    let samples = app.preview == nil || app.phase == .empty ? nil : app.samples
    let live = app.preview == nil ? app.session.messages(.quick) : []
    return VStack(spacing: 0) {
      ZStack(alignment: .top) {
        OrbCrown(diameter: 76, title: app.preview == nil ? app.session.title(.quick) : samples?.chatTitle ?? "New chat").padding(.horizontal, 76)
        HStack(spacing: 4) {
          IconButton(.close, "Close the quick bar") { app.closeQuick() }
          IconButton(.plus, "New quick chat") { app.session.newChat(.quick) }
          Spacer()
          IconButton(.voice, "Talk") { app.openInMain(.voice) }
          IconButton(.sidebar, "Open in Mustard") { app.openInMain(.chat) }
        }
      }
      .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 10)
      .overlay(alignment: .bottom) { Rectangle().fill(look.line).frame(height: 1) }
      ScrollView {
        VStack(alignment: .leading, spacing: look.pad(20)) {
          if let samples { ForEach(samples.messages.prefix(2)) { MessageView(message: $0) } }
          else if live.isEmpty { Text(Route.chat.copy.empty.body).type(.body).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true) }
          else { ForEach(live) { MessageView(message: app.shown($0), saved: $0) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
      }
      .defaultScrollAnchor(samples == nil && live.isEmpty ? .top : .bottom)
      .scrollIndicators(Snapshot.running ? .never : .automatic)
      Composer(prompt: "Message", inPanel: true).padding(.horizontal, 12).padding(.bottom, 12)
    }
    .panel(border: \.edge)
    .floating()
  }
}
