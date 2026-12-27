import AppKit
import MustardCore
import SwiftUI

/// Draws a 12 x 12 icon as whole squares, so it stays sharp at every size.
struct PixelIcon: View {
  @Environment(\.look) private var look
  @Environment(\.displayScale) private var screen
  let icon: Icon
  var size: Double = 18
  init(_ icon: Icon, size: Double = 18) { self.icon = icon; self.size = size }

  var body: some View {
    let cell = Pixels.snap(size * look.scale / 12, scale: screen)
    Canvas(rendersAsynchronously: false) { c, _ in
      var p = Path()
      for (y, row) in icon.rows.enumerated() {
        var x = 0
        while x < 12 {
          guard row >> (11 - x) & 1 == 1 else { x += 1; continue }
          let from = x
          while x < 12, row >> (11 - x) & 1 == 1 { x += 1 }
          p.addRect(CGRect(x: Double(from) * cell, y: Double(y) * cell, width: Double(x - from) * cell, height: cell))
        }
      }
      c.fill(p, with: .foreground)
    }
    .frame(width: cell * 12, height: cell * 12)
    .decoration()
  }
}

@MainActor enum Pictures {
  private static var cache: [String: CGImage] = [:]
  static func get(_ name: String) -> CGImage? {
    if let hit = cache[name] { return hit }
    guard let url = Bundle.main.url(forResource: name, withExtension: "png"), let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    cache[name] = img
    return img
  }
}

/// The landscape of the season: day in light mode, night in dark mode. Always cut from the middle, resting on the ground.
struct SceneView: View {
  @Environment(\.look) private var look
  @Environment(\.displayScale) private var screen
  var cell = 2.0
  /// How many art pixels to look to the right of the middle.
  var shift = 0.0
  /// How many art pixels to look up from the ground.
  var lift = 0.0

  var body: some View {
    let c = Pixels.snap(cell, scale: screen)
    GeometryReader { g in
      if let img = Pictures.get("scene_\(look.season.rawValue)_\(look.light ? "day" : "night")") {
        let w = Double(img.width) * c, h = Double(img.height) * c
        let far = max(0, ((g.size.width - w) / 2 / c).rounded(.up))
        Image(decorative: img, scale: 1).resizable().interpolation(.none)
          .frame(width: w, height: h)
          .position(x: ((g.size.width / 2 / c).rounded() - shift) * c, y: g.size.height - h / 2 + lift * c)
        // Very wide windows: repeat the edges, mirrored, so the land never stops.
        if far > 0 {
          ForEach([-1.0, 1.0], id: \.self) { side in
            Image(decorative: img, scale: 1).resizable().interpolation(.none).scaleEffect(x: -1)
              .frame(width: w, height: h)
              .position(x: ((g.size.width / 2 / c).rounded() * c) + side * w, y: g.size.height - h / 2 + lift * c)
          }
        }
      }
    }
    .clipped()
    .decoration()
  }
}

/// Snow, petals, leaves or sparks drifting over the landscape. Stops when hidden or when motion is reduced.
struct DriftView: View {
  @Environment(\.look) private var look
  @Environment(\.screenAwake) private var awake
  var count = 34
  @State private var sky = DriftLayerView()
  private struct Key: Equatable { let look: Look, moving: Bool, count: Int }

  var body: some View {
    let moving = awake && !look.still && !Snapshot.running
    Drift(view: sky)
      .task(id: Key(look: look, moving: moving, count: count)) {
        sky.dress(count: count, colour: NSColor(look.accent).cgColor, plain: NSColor(look.soft).cgColor, speck: look.seasonLook.speck)
        sky.step(to: 40)
        while moving, !Task.isCancelled {
          sky.step(to: Date.now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000))
          try? await Task.sleep(for: .milliseconds(100))
        }
      }
      .allowsHitTesting(false).decoration()
  }

  private struct Drift: NSViewRepresentable {
    let view: DriftLayerView
    func makeNSView(context: Context) -> DriftLayerView { view }
    func updateNSView(_ view: DriftLayerView, context: Context) {}
  }
}

/// One tiny layer per speck, moved on the 2 point grid. SwiftUI is not involved while they fall.
final class DriftLayerView: NSView {
  private var specks: [CALayer] = [], speck = Tokens.look(.winter).speck, now = 40.0
  override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer?.masksToBounds = true; setAccessibilityElement(false) }
  required init?(coder: NSCoder) { nil }
  override var isFlipped: Bool { true }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
  override func layout() { super.layout(); step(to: now) }

  func dress(count: Int, colour: CGColor, plain: CGColor, speck: Speck) {
    self.speck = speck
    specks.forEach { $0.removeFromSuperlayer() }
    specks = (0..<count).map { i in let l = CALayer(); l.backgroundColor = i % 3 != 0 && speck.colour > 0.5 ? colour : plain; layer?.addSublayer(l); return l }
  }

  func step(to t: Double) {
    now = t
    let size = bounds.size
    guard size.width > 0, size.height > 0 else { return }
    CATransaction.begin(); CATransaction.setDisableActions(true)
    for (i, l) in specks.enumerated() {
      let a = rnd(i, 1), b = rnd(i, 2), d = rnd(i, 3)
      let speed = (8 + 14 * d) * (speck.fall < 0 ? -0.5 : 1)
      var y = (b * size.height + t * speed).truncatingRemainder(dividingBy: size.height); if y < 0 { y += size.height }
      let x = a * size.width + sin(t * (0.3 + d * 0.5) + Double(i)) * speck.sway * 120, side = d > 0.72 ? 4.0 : 2.0
      l.frame = CGRect(x: (x / 2).rounded() * 2, y: (y / 2).rounded() * 2, width: side, height: side)
      l.opacity = Float(min(1, min(y, size.height - y) / 40) * 0.9)
    }
    CATransaction.commit()
  }

  private func rnd(_ i: Int, _ k: Int) -> Double { let v = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453; return v - v.rounded(.down) }
}

/// The small illustration of a screen, in ink and one season colour.
struct ArtView: View {
  @Environment(\.look) private var look
  @Environment(\.displayScale) private var screen
  let name: String
  var cell = 3.0

  var body: some View {
    let c = Pixels.snap(cell, scale: screen)
    ZStack {
      layer("ink").foregroundStyle(look.soft)
      layer("accent").foregroundStyle(look.accent)
    }
    .frame(width: 64 * c, height: 40 * c).decoration()
  }

  @ViewBuilder private func layer(_ kind: String) -> some View {
    if let img = Pictures.get("art_\(name)_\(kind)") { Image(decorative: img, scale: 1).renderingMode(.template).resizable().interpolation(.none) }
  }
}

/// Loading, as a row of pixels that fills up. With reduced motion it is half full and the words do the work.
struct PixelBar: View {
  @Environment(\.look) private var look
  var blocks = 16

  var body: some View {
    TimelineView(.periodic(from: .now, by: Tokens.Motion.blockStep)) { time in
      let step = look.still || Snapshot.running ? blocks / 2 : Int(time.date.timeIntervalSinceReferenceDate / Tokens.Motion.blockStep) % (blocks + 4)
      HStack(spacing: 2) { ForEach(0..<blocks, id: \.self) { i in Rectangle().fill(i < step ? look.accent : look.line).frame(width: 8, height: 8) } }
    }
    .accessibilityElement().accessibilityLabel("Loading")
  }
}

/// The lit pixel: marks what is selected, unread or live. The one small mark of the season in the controls.
struct LitPixel: View {
  @Environment(\.look) private var look
  var on = true
  var body: some View { Rectangle().fill(on ? look.accent : .clear).frame(width: 6, height: 6).decoration() }
}

/// A strip of dithering that fades one surface into the next.
struct DitherEdge: View {
  @Environment(\.look) private var look
  var body: some View {
    Canvas { c, size in
      let b: [[Double]] = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
      var p = Path(); let rows = Int(size.height / 2)
      for y in 0..<rows { for x in 0..<Int(size.width / 2) + 1 where 1 - Double(y) / Double(rows) > (b[y % 4][x % 4] + 0.5) / 16 { p.addRect(CGRect(x: x * 2, y: y * 2, width: 2, height: 2)) } }
      c.fill(p, with: .color(look.line))
    }
    .frame(height: 12).decoration()
  }
}
