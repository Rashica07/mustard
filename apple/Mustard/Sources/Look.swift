import MustardCore
import SwiftUI

/// Everything a view needs to know about the current look. Made once per change, read from the environment.
struct Look: Equatable {
  var light = false
  var season: Season = .winter
  var scale = 1.0
  var still = false

  static func == (a: Look, b: Look) -> Bool { a.light == b.light && a.season == b.season && a.scale == b.scale && a.still == b.still }

  var palette: Palette { light ? Tokens.light : Tokens.dark }
  var seasonLook: SeasonLook { Tokens.look(season) }

  var canvas: Color { Color(hex: palette.canvas) }
  var surface: Color { Color(hex: palette.surface) }
  var raised: Color { Color(hex: palette.raised) }
  var line: Color { Color(hex: palette.line) }
  var edge: Color { Color(hex: palette.edge) }
  var text: Color { Color(hex: palette.text) }
  var soft: Color { Color(hex: palette.soft) }
  var faint: Color { Color(hex: palette.faint) }
  var fill: Color { Color(hex: palette.fill) }
  var onFill: Color { Color(hex: palette.onFill) }
  var danger: Color { Color(hex: palette.danger) }
  var good: Color { Color(hex: palette.good) }
  var accent: Color { Color(hex: light ? seasonLook.light : seasonLook.dark) }

  func size(_ v: Double) -> CGFloat { CGFloat(v * scale) }
  /// For spacing around text: grows, but slower than the text.
  func pad(_ v: Double) -> CGFloat { CGFloat(v * (1 + (scale - 1) * 0.4)) }
  var quick: Animation? { still ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: Tokens.Motion.quick) }
  var normal: Animation? { still ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: Tokens.Motion.normal) }
}

extension Color {
  init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

extension EnvironmentValues { @Entry var look = Look() }

enum TextRole { case caption, small, body, title, head, display }

struct TypeModifier: ViewModifier {
  @Environment(\.look) private var look
  @Environment(\.displayScale) private var screen
  let role: TextRole
  let medium: Bool

  func body(content: Content) -> some View {
    switch role {
    case .head: content.font(pixel(Tokens.TypeSize.head)).lineSpacing(2)
    case .display: content.font(pixel(Tokens.TypeSize.display)).lineSpacing(2)
    case .title: content.font(.system(size: look.size(Tokens.TypeSize.title), weight: .medium))
    case .body: content.font(.system(size: look.size(Tokens.TypeSize.body), weight: medium ? .medium : .regular)).lineSpacing(look.size(3))
    case .small: content.font(.system(size: look.size(Tokens.TypeSize.small), weight: medium ? .medium : .regular)).lineSpacing(look.size(2))
    case .caption: content.font(.system(size: look.size(Tokens.TypeSize.caption), weight: medium ? .medium : .regular)).monospacedDigit()
    }
  }

  private func pixel(_ v: Double) -> Font {
    // Large headings grow a little slower, so they still fit at 200%.
    let grown = v * (1 + (look.scale - 1) * 0.7)
    return .custom("GeistPixel-Square", fixedSize: Pixels.fontSize(grown, scale: max(1, screen)))
  }
}

extension View {
  func type(_ role: TextRole, medium: Bool = false) -> some View { modifier(TypeModifier(role: role, medium: medium)) }
  /// Hides decoration from VoiceOver.
  func decoration() -> some View { accessibilityHidden(true) }
}

/// A rectangle whose corners are cut in steps, like a rounded corner drawn on a pixel grid.
struct PixelRect: InsettableShape {
  var radius: Double = Tokens.Pixel.medium
  var inset: CGFloat = 0

  func path(in full: CGRect) -> Path {
    let r = full.insetBy(dx: inset, dy: inset), cell = CGFloat(Tokens.Pixel.cell)
    let most = Int(min(r.width, r.height) / 2 / cell)
    let steps = Pixels.insets(radius: min(Int(radius), max(most, 0))).map { CGFloat($0) * cell }
    var p = Path()
    guard !steps.isEmpty else { p.addRect(r); return p }
    p.move(to: CGPoint(x: r.minX + steps[0], y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX - steps[0], y: r.minY))
    for (i, s) in steps.enumerated() {
      let next = i + 1 < steps.count ? steps[i + 1] : 0, y = r.minY + CGFloat(i + 1) * cell
      p.addLine(to: CGPoint(x: r.maxX - s, y: y)); p.addLine(to: CGPoint(x: r.maxX - next, y: y))
    }
    for (i, s) in steps.enumerated().reversed() {
      let next = i + 1 < steps.count ? steps[i + 1] : 0, y = r.maxY - CGFloat(i + 1) * cell
      p.addLine(to: CGPoint(x: r.maxX - next, y: y)); p.addLine(to: CGPoint(x: r.maxX - s, y: y))
    }
    p.addLine(to: CGPoint(x: r.maxX - steps[0], y: r.maxY)); p.addLine(to: CGPoint(x: r.minX + steps[0], y: r.maxY))
    for (i, s) in steps.enumerated() {
      let next = i + 1 < steps.count ? steps[i + 1] : 0, y = r.maxY - CGFloat(i + 1) * cell
      p.addLine(to: CGPoint(x: r.minX + s, y: y)); p.addLine(to: CGPoint(x: r.minX + next, y: y))
    }
    for (i, s) in steps.enumerated().reversed() {
      let next = i + 1 < steps.count ? steps[i + 1] : 0, y = r.minY + CGFloat(i + 1) * cell
      p.addLine(to: CGPoint(x: r.minX + next, y: y)); p.addLine(to: CGPoint(x: r.minX + s, y: y))
    }
    p.closeSubpath()
    return p
  }

  func inset(by amount: CGFloat) -> PixelRect { PixelRect(radius: radius, inset: inset + amount) }
}

struct Panel: ViewModifier {
  @Environment(\.look) private var look
  let radius: Double, fill: KeyPath<Look, Color>, border: KeyPath<Look, Color>?
  func body(content: Content) -> some View {
    content.background { PixelRect(radius: radius).fill(look[keyPath: fill]) }
      .overlay { if let border { PixelRect(radius: radius).strokeBorder(look[keyPath: border], lineWidth: 1) } }
  }
}

extension View {
  func panel(_ radius: Double = Tokens.Pixel.large, fill: KeyPath<Look, Color> = \.surface, border: KeyPath<Look, Color>? = \.line) -> some View { modifier(Panel(radius: radius, fill: fill, border: border)) }
}
