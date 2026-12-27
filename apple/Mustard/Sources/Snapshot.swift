import AppKit
import MustardCore
import SwiftUI

/// Draws screens into PNG files without showing a window. Used to check the design, and only in debug builds.
@MainActor enum Snapshot {
  private(set) static var running = false
  private(set) static var startStep = 0

  #if DEBUG
  struct Shot: Decodable {
    let name, route: String
    var phase, theme, season: String?
    var scale, width, height: Double?
    var step: Int?
    /// "bar" or "chat" draws the quick bar instead of the main window.
    var quick, text: String?
  }

  static var requestedFolder: URL? {
    let a = CommandLine.arguments
    guard let i = a.firstIndex(of: "--snapshots"), a.count > i + 1 else { return nil }
    return URL(filePath: a[i + 1])
  }

  /// Reads shots.json from the folder and writes one picture for each entry, plus labels.txt with what VoiceOver would read.
  static func run(into folder: URL) {
    running = true
    let ns = NSApplication.shared
    ns.setActivationPolicy(.prohibited)
    // Asks SwiftUI to build the tree that VoiceOver reads, so the labels can be checked.
    ns.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    ns.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXManualAccessibility"))
    Task { @MainActor in
      do {
        let shots = try JSONDecoder().decode([Shot].self, from: Data(contentsOf: folder.appending(path: "shots.json")))
        var report = ""
        for s in shots { report += try await take(s, into: folder) }
        try report.write(to: folder.appending(path: "labels.txt"), atomically: true, encoding: .utf8)
        exit(0)
      } catch { print("Snapshots failed: \(error)"); exit(1) }
    }
    ns.run()
  }

  private static func take(_ s: Shot, into folder: URL) async throws -> String {
    let app = AppModel(store: nil)
    app.settings.welcomed = true
    app.settings.theme = Theme(rawValue: s.theme ?? "dark") ?? .dark
    app.settings.season = s.season.flatMap(Season.init)
    app.settings.textScale = s.scale ?? 1
    app.today = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 10)) ?? app.today
    app.region = "IT"
    startStep = s.step ?? 0
    app.open(.home)
    if let r = Route(rawValue: s.route) { app.open(r) }
    if let p = s.phase.flatMap(ScreenPhase.init) { app.setPreview(p) }
    app.draft = s.text ?? app.draft
    if let q = s.quick { app.toggleQuick(); if q == "chat" { app.growQuick() } }
    let size = NSSize(width: s.width ?? (s.quick == nil ? 1240 : 560), height: s.height ?? (s.quick == nil ? 820 : s.quick == "chat" ? 660 : 260))
    let w = NSWindow(contentRect: NSRect(origin: NSPoint(x: -6000, y: 0), size: size), styleMask: s.quick == nil ? [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView] : [.borderless], backing: .buffered, defer: false)
    w.isReleasedWhenClosed = false; w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
    w.appearance = NSAppearance(named: app.settings.theme == .light ? .aqua : .darkAqua)
    // The quick bar floats over other apps, so its picture gets a plain grey desk behind it.
    let host = s.quick == nil ? NSHostingView(rootView: AnyView(RootView().environment(app))) : NSHostingView(rootView: AnyView(QuickBarView().environment(app).background(Color(hex: 0x6B6B6B))))
    host.sizingOptions = []
    w.contentView = host
    w.setContentSize(size)
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(260))
    guard let frame = w.contentView?.superview ?? w.contentView, let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return "" }
    rep.size = size
    frame.cacheDisplay(in: frame.bounds, to: rep)
    try rep.representation(using: .png, properties: [:])?.write(to: folder.appending(path: s.name + ".png"))
    let labels = Labels.read(host)
    w.contentView = nil; w.close()
    return "## \(s.name)\n\(labels)\n"
  }
  #endif
}

#if DEBUG
/// Walks the accessibility tree the way VoiceOver does and lists every control. A control without a name is marked MISSING.
@MainActor enum Labels {
  static func read(_ root: NSView) -> String {
    let controls: Set<String> = ["AXButton", "AXTextField", "AXTextArea", "AXCheckBox", "AXImage", "AXSwitch", "AXLink", "AXMenuButton", "AXRadioButton"]
    var out: [String] = [], seen = 0
    func walk(_ e: Any, _ depth: Int) {
      guard depth < 80, seen < 6000 else { return }
      seen += 1
      let o = e as AnyObject
      let role = (o.accessibilityRole?() as NSAccessibility.Role?)?.rawValue ?? ""
      let name = [o.accessibilityLabel?() ?? nil, o.accessibilityTitle?() ?? nil, o.accessibilityPlaceholderValue?() ?? nil].compactMap { $0 }.first { !$0.isEmpty } ?? ""
      let ask = Selector(("accessibilityValue"))
      let raw: Any? = (e as? NSObject).flatMap { $0.responds(to: ask) ? $0.perform(ask)?.takeUnretainedValue() : nil }
      let value = (raw as? String) ?? (raw as? NSNumber)?.stringValue ?? ""
      if controls.contains(role) { out.append("\(name.isEmpty ? "MISSING" : "ok") \(role) \(name)\(value.isEmpty ? "" : " = \(value)")") }
      else if role == "AXStaticText" || role == "AXHeading" { out.append("   \(role == "AXHeading" ? "heading" : "text") \(value.isEmpty ? name : value)") }
      for c in (o.accessibilityChildren?() ?? nil) ?? [] { walk(c, depth + 1) }
    }
    walk(root, 0)
    return out.joined(separator: "\n")
  }
}
#endif
