import MustardCore
import SwiftUI

// MARK: Buttons

enum ButtonKind { case primary, secondary, quiet, danger }

struct PixelButtonStyle: ButtonStyle {
  let kind: ButtonKind
  func makeBody(configuration: Configuration) -> some View { Inner(kind: kind, configuration: configuration) }

  private struct Inner: View {
    @Environment(\.look) private var look
    @Environment(\.isEnabled) private var enabled
    @State private var over = false
    let kind: ButtonKind
    let configuration: Configuration

    var body: some View {
      configuration.label.type(.body, medium: true)
        .foregroundStyle(ink.opacity(enabled ? 1 : 0.5))
        .padding(.horizontal, look.pad(14)).frame(minHeight: look.size(Tokens.Layout.control))
        .background { PixelRect().fill(back) }
        .overlay { if kind == .secondary || kind == .danger { PixelRect().strokeBorder(kind == .danger ? look.danger : look.edge, lineWidth: 1) } }
        .contentShape(Rectangle())
        .offset(y: configuration.isPressed ? 1 : 0)
        .onHover { over = $0 }
        .animation(look.quick, value: over)
    }
    private var ink: Color { kind == .primary ? look.onFill : kind == .danger ? look.danger : look.text }
    private var back: Color {
      let hot = over && enabled
      return switch kind {
      case .primary: hot ? look.soft : look.fill
      case .secondary, .danger: hot ? look.raised : look.surface
      case .quiet: hot ? look.raised : .clear
      }
    }
  }
}

struct ActionButton: View {
  let title: String
  var icon: Icon?
  var kind: ButtonKind = .secondary
  let action: () -> Void
  init(_ title: String, icon: Icon? = nil, kind: ButtonKind = .secondary, action: @escaping () -> Void) { self.title = title; self.icon = icon; self.kind = kind; self.action = action }
  var body: some View {
    Button(action: action) { HStack(spacing: 8) { if let icon { PixelIcon(icon, size: 12 * 1.5) }; Text(title).fixedSize(horizontal: false, vertical: true) } }
      .buttonStyle(PixelButtonStyle(kind: kind))
  }
}

struct IconButton: View {
  @Environment(\.look) private var look
  @State private var over = false
  let icon: Icon, label: String
  var filled = false, selected = false, quiet = false
  let action: () -> Void
  init(_ icon: Icon, _ label: String, filled: Bool = false, selected: Bool = false, quiet: Bool = false, action: @escaping () -> Void) { self.icon = icon; self.label = label; self.filled = filled; self.selected = selected; self.quiet = quiet; self.action = action }
  var body: some View {
    Button(action: action) {
      PixelIcon(icon, size: quiet ? 12 : 18).foregroundStyle(filled ? look.onFill : quiet && !over ? look.faint : look.text)
        .frame(width: look.size(32), height: look.size(32))
        .background { PixelRect(radius: Tokens.Pixel.small).fill(filled ? (over ? look.soft : look.fill) : over || selected ? look.raised : .clear) }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { over = $0 }.help(label)
    .accessibilityLabel(label).accessibilityAddTraits(selected ? .isSelected : [])
  }
}

// MARK: Small pieces

struct Tag: View {
  @Environment(\.look) private var look
  let text: String
  var lit = false
  init(_ text: String, lit: Bool = false) { self.text = text; self.lit = lit }
  var body: some View {
    HStack(spacing: 6) { if lit { LitPixel() }; Text(text).type(.caption).foregroundStyle(look.soft) }
      .padding(.horizontal, 8).padding(.vertical, 3).background { PixelRect(radius: 2).fill(look.raised) }
      .fixedSize()
  }
}

struct KeyCap: View {
  @Environment(\.look) private var look
  let text: String
  var body: some View {
    Text(text).type(.caption).foregroundStyle(look.faint).padding(.horizontal, 5).padding(.vertical, 1)
      .overlay { PixelRect(radius: 1).strokeBorder(look.line, lineWidth: 1) }.decoration()
  }
}

/// A heading with an optional note at the right end, so the row is balanced.
struct SectionTitle: View {
  @Environment(\.look) private var look
  let title: String
  var note = ""
  init(_ title: String, note: String = "") { self.title = title; self.note = note }
  var body: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(title).type(.title).foregroundStyle(look.text).accessibilityAddTraits(.isHeader)
      Spacer(minLength: 12)
      if !note.isEmpty { Text(note).type(.caption).foregroundStyle(look.faint) }
    }
    .padding(.bottom, 8)
  }
}

/// Rows in one block with hairlines between them.
struct RowList<Item, Row: View>: View {
  @Environment(\.look) private var look
  let items: [Item]
  @ViewBuilder let row: (Item) -> Row
  init(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) { self.items = items; self.row = row }
  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(items.enumerated()), id: \.offset) { i, item in
        if i > 0 { Rectangle().fill(look.line).frame(height: 1).padding(.horizontal, 16) }
        row(item).padding(.horizontal, 16).padding(.vertical, look.pad(11)).frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .panel()
  }
}

/// Icon, title, a line below, and something at the end of the row.
struct InfoRow<End: View>: View {
  @Environment(\.look) private var look
  let icon: Icon?
  let title: String, text: String
  @ViewBuilder var end: End
  init(_ icon: Icon?, _ title: String, _ text: String = "", @ViewBuilder end: () -> End) { self.icon = icon; self.title = title; self.text = text; self.end = end() }
  var body: some View {
    HStack(alignment: .center, spacing: 12) {
      if let icon { PixelIcon(icon).foregroundStyle(look.soft) }
      VStack(alignment: .leading, spacing: 2) {
        Text(title).type(.body, medium: true).foregroundStyle(look.text)
        if !text.isEmpty { Text(text).type(.small).foregroundStyle(look.soft) }
      }
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 12)
      end
    }
    .accessibilityElement(children: .combine)
  }
}
extension InfoRow where End == EmptyView { init(_ icon: Icon?, _ title: String, _ text: String = "") { self.init(icon, title, text) { EmptyView() } } }
extension InfoRow where End == RowNote { init(_ icon: Icon?, _ title: String, _ text: String, note: String) { self.init(icon, title, text) { RowNote(note) } } }

struct RowNote: View {
  @Environment(\.look) private var look
  let text: String
  init(_ text: String) { self.text = text }
  var body: some View { Text(text).type(.caption).foregroundStyle(look.faint).multilineTextAlignment(.trailing) }
}

/// Buttons in a row where exactly one is on. Fills the width evenly.
struct Choice<Value: Hashable>: View {
  @Environment(\.look) private var look
  let label: String
  let options: [(Value, String)]
  @Binding var value: Value
  init(_ label: String, _ options: [(Value, String)], value: Binding<Value>) { self.label = label; self.options = options; _value = value }

  var body: some View {
    ViewThatFits(in: .horizontal) { row; column }
      .padding(3).background { PixelRect().fill(look.raised) }
      .accessibilityElement(children: .contain).accessibilityLabel(label)
  }
  private var row: some View { HStack(spacing: 2) { ForEach(options, id: \.0) { cell($0, oneLine: true) } } }
  private var column: some View { VStack(spacing: 2) { ForEach(options, id: \.0) { cell($0, oneLine: false) } } }

  private func cell(_ o: (Value, String), oneLine: Bool) -> some View {
    let on = o.0 == value
    return Button { value = o.0 } label: {
      HStack(spacing: 6) { if on { LitPixel() }; Text(o.1).type(.small, medium: on).lineLimit(1).fixedSize(horizontal: oneLine, vertical: true) }
        .foregroundStyle(on ? look.text : look.soft).padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: look.size(28))
        .background { PixelRect(radius: Tokens.Pixel.small).fill(on ? look.canvas : .clear) }.contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// A switch drawn on the pixel grid.
struct PixelSwitch: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View { Inner(c: configuration) }
  private struct Inner: View {
    @Environment(\.look) private var look
    let c: Configuration
    var body: some View {
      Button { c.isOn.toggle() } label: {
        HStack(spacing: 12) {
          c.label
          Spacer(minLength: 12)
          ZStack(alignment: c.isOn ? .trailing : .leading) {
            PixelRect(radius: 3).fill(c.isOn ? look.fill : look.raised)
            PixelRect(radius: 3).strokeBorder(c.isOn ? look.fill : look.edge, lineWidth: 1)
            PixelRect(radius: 2).fill(c.isOn ? look.onFill : look.faint).frame(width: 16, height: 16).padding(3)
          }
          .frame(width: 42, height: 22)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain).animation(look.quick, value: c.isOn)
      .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
  }
}

// MARK: States

/// What a screen says while something is not built. Always the same shape, so it is recognised at once.
struct LaterNote: View {
  @Environment(\.look) private var look
  let text: String
  var body: some View {
    if !text.isEmpty {
      HStack(alignment: .center, spacing: 12) {
        Text("Not built yet").type(.caption, medium: true).foregroundStyle(look.onFill).padding(.horizontal, 8).padding(.vertical, 3).background { PixelRect(radius: 2).fill(look.fill) }.fixedSize()
        Text(text).type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
      }
      .accessibilityElement(children: .combine)
    }
  }
}

/// Picture beside words when there is room, above them when there is not.
struct EmptyBlock<Extra: View>: View {
  @Environment(\.look) private var look
  let art: String, copy: StateCopy, later: String
  @ViewBuilder var extra: Extra
  init(art: String, copy: StateCopy, later: String = "", @ViewBuilder extra: () -> Extra) { self.art = art; self.copy = copy; self.later = later; self.extra = extra() }

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .center, spacing: 40) { ArtView(name: art, cell: 4); words.frame(minWidth: 320 * look.scale, idealWidth: 380 * look.scale, maxWidth: .infinity, alignment: .leading) }
      VStack(alignment: .leading, spacing: 20) { ArtView(name: art); words.frame(maxWidth: .infinity, alignment: .leading) }
    }
    .padding(.vertical, look.pad(16))
  }
  private var words: some View {
    VStack(alignment: .leading, spacing: look.pad(12)) {
      Text(copy.title).type(.head).foregroundStyle(look.text).accessibilityAddTraits(.isHeader)
      Text(copy.body).type(.body).foregroundStyle(look.soft)
      extra
      LaterNote(text: later).padding(.top, 4)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}
extension EmptyBlock where Extra == EmptyView { init(art: String, copy: StateCopy, later: String = "") { self.init(art: art, copy: copy, later: later) { EmptyView() } } }

/// The start of every loading state: what is happening, and the pixel bar.
struct LoadingBlock: View {
  @Environment(\.look) private var look
  let copy: StateCopy
  var body: some View {
    HStack(alignment: .center, spacing: 20) {
      VStack(alignment: .leading, spacing: 2) { Text(copy.title).type(.body, medium: true).foregroundStyle(look.text); Text(copy.body).type(.small).foregroundStyle(look.soft) }
      Spacer(minLength: 12)
      PixelBar()
    }
    .accessibilityElement(children: .combine)
  }
}

/// What went wrong, what is safe, and what to do. The code is what you quote when asking for help.
struct TroubleBlock: View {
  @Environment(\.look) private var look
  @Environment(AppModel.self) private var app
  let copy: StateCopy
  @State private var tried = false

  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      PixelIcon(.problems, size: 24).foregroundStyle(look.danger)
      VStack(alignment: .leading, spacing: look.pad(12)) {
        HStack(alignment: .firstTextBaseline) {
          Text(copy.title).type(.title).foregroundStyle(look.text).accessibilityAddTraits(.isHeader)
          Spacer(minLength: 12)
          Text(copy.code).type(.caption).foregroundStyle(look.faint).accessibilityLabel("Code \(copy.code)")
        }
        Text(copy.body).type(.body).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) {
          ActionButton(copy.action, icon: .retry, kind: .primary) { tried = true }
          if let to = copy.to, !copy.second.isEmpty { ActionButton(copy.second) { app.open(to) } }
        }
        if tried { Text("This is a preview, so there is nothing to try again").type(.small).foregroundStyle(look.faint) }
      }
    }
    .padding(20).panel(border: \.danger)
  }
}

/// Grey shapes in the layout that is about to appear.
struct Ghost: View {
  enum Kind { case rows(Int), cards(Int), chat, columns }
  @Environment(\.look) private var look
  let kind: Kind
  init(_ kind: Kind) { self.kind = kind }

  var body: some View {
    Group {
      switch kind {
      case .rows(let n): VStack(spacing: 20) { ForEach(0..<n, id: \.self) { i in HStack(spacing: 12) { bar(18, 18); VStack(alignment: .leading, spacing: 8) { bar(160 + CGFloat(i * 47 % 120), 10); bar(260 + CGFloat(i * 83 % 200), 8) }; Spacer(); bar(48, 8) } } }.padding(20).panel()
      case .cards(let n): VStack(spacing: 12) { ForEach(0..<n, id: \.self) { _ in VStack(alignment: .leading, spacing: 12) { bar(180, 14); bar(380, 8); bar(nil, 8) }.padding(20).frame(maxWidth: .infinity, alignment: .leading).panel() } }
      case .chat: VStack(alignment: .leading, spacing: 28) { HStack { Spacer(); bar(320, 44) }; bar(480, 10); bar(520, 10); bar(410, 10); bar(nil, 90); HStack { Spacer(); bar(220, 36) }; bar(460, 10); bar(300, 10) }
      case .columns: HStack(alignment: .top, spacing: 24) { ForEach(0..<2, id: \.self) { _ in VStack(alignment: .leading, spacing: 16) { bar(120, 12); ForEach(0..<4, id: \.self) { _ in bar(nil, 32) } } } }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading).decoration()
  }

  private func bar(_ w: CGFloat?, _ h: CGFloat) -> some View {
    Canvas { c, size in
      var p = Path()
      for y in stride(from: 0, to: size.height, by: 2) { for x in stride(from: (y / 2).truncatingRemainder(dividingBy: 2) * 2, to: size.width, by: 4) { p.addRect(CGRect(x: x, y: y, width: 2, height: 2)) } }
      c.fill(p, with: .color(look.line))
    }
    .frame(width: w, height: h).frame(maxWidth: w == nil ? .infinity : nil)
  }
}

/// Text with bold and code marks.
struct RichText: View {
  @Environment(\.look) private var look
  let runs: [InlineRun]
  var marked = false
  init(_ s: String) { runs = InlineText.parse(s) }
  init(_ s: String, mark: String) { runs = InlineText.mark(s, mark); marked = true }
  var body: some View {
    runs.reduce(Text("")) { t, r in
      var a = AttributedString(r.text)
      if r.bold { a.inlinePresentationIntent = .stronglyEmphasized; if marked { a.foregroundColor = look.accent; a.underlineStyle = .single } }
      if r.code { a.inlinePresentationIntent = .code }
      return Text("\(t)\(Text(a))")
    }
  }
}
