import MustardCore
import SwiftUI

/// Two columns side by side when they fit, one above the other when they do not.
struct Columns<A: View, B: View>: View {
  var spacing = 32.0, first = 260.0, second = 420.0
  @ViewBuilder var a: A
  @ViewBuilder var b: B
  init(spacing: Double = 32, first: Double = 260, second: Double = 420, @ViewBuilder a: () -> A, @ViewBuilder b: () -> B) { self.spacing = spacing; self.first = first; self.second = second; self.a = a(); self.b = b() }
  @Environment(\.look) private var look
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .top, spacing: spacing) { a.frame(width: first * look.scale, alignment: .leading); b.frame(minWidth: second * look.scale, idealWidth: second * look.scale, maxWidth: .infinity, alignment: .leading) }
      VStack(alignment: .leading, spacing: spacing) { a; b }
    }
  }
}

/// A grid that only uses column counts which leave no item alone on the last row.
struct EvenGrid<Item, Cell: View>: View {
  @Environment(\.look) private var look
  let items: [Item], counts: [Int], cell: Double, gap: Double, rowGap: Double
  @ViewBuilder let view: (Item) -> Cell
  init(_ items: [Item], columns counts: [Int], cell: Double, gap: Double = 24, rowGap: Double = 0, @ViewBuilder view: @escaping (Item) -> Cell) { self.items = items; self.counts = counts; self.cell = cell; self.gap = gap; self.rowGap = rowGap; self.view = view }

  var body: some View {
    ViewThatFits(in: .horizontal) {
      ForEach(counts, id: \.self) { n in
        Grid(horizontalSpacing: gap, verticalSpacing: rowGap) {
          ForEach(0..<((items.count + n - 1) / n), id: \.self) { r in
            GridRow(alignment: .top) { ForEach(0..<n, id: \.self) { c in if r * n + c < items.count { view(items[r * n + c]).frame(minWidth: n == counts.last ? 0 : cell * look.scale, idealWidth: cell * look.scale, maxWidth: .infinity, alignment: .leading) } } }
          }
        }
      }
    }
  }
}

/// Progress as pixels: one block per task, filled when done.
struct TaskBlocks: View {
  @Environment(\.look) private var look
  let done: Int, open: Int
  var body: some View {
    HStack(spacing: 3) { ForEach(0..<(done + open), id: \.self) { i in Rectangle().fill(i < done ? look.text : look.line).frame(height: 8).frame(maxWidth: 24) } }
      .accessibilityElement().accessibilityLabel("\(done) of \(done + open) tasks done")
  }
}

/// A day in 24 blocks, with the quiet hours dark.
struct HoursBar: View {
  @Environment(\.look) private var look
  let from: Int, to: Int
  var body: some View {
    VStack(spacing: 6) {
      HStack(spacing: 2) {
        ForEach(0..<24, id: \.self) { h in
          let quiet = from > to ? (h >= from || h < to) : (h >= from && h < to)
          Rectangle().fill(quiet ? look.accent : look.line).frame(height: 20)
        }
      }
      HStack { ForEach([0, 6, 12, 18, 24], id: \.self) { h in Text(String(format: "%02d", h)).type(.caption).foregroundStyle(look.faint); if h < 24 { Spacer(minLength: 0) } } }
    }
    .accessibilityElement().accessibilityLabel("Quiet from \(from):00 to \(to):00")
  }
}

/// A picture of each season to choose from. "By date" shows today's.
struct SeasonTiles: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  var body: some View {
    let all: [Season?] = [nil] + Season.allCases
    EvenGrid(all, columns: [6, 3, 2], cell: 96, gap: 8, rowGap: 8) { s in tile(s, s.map { Tokens.look($0).name } ?? "By date") }
    .accessibilityElement(children: .contain).accessibilityLabel("Season")
  }
  private func tile(_ s: Season?, _ name: String) -> some View {
    let on = app.settings.season == s
    var engine = app.settings.engine; engine.choice = s
    let shown = engine.season(on: app.today, region: app.region)
    var mine = look; mine.season = shown
    return Button {
      app.settings.season = s
      if app.settings.sounds { Tones.play(shown) }
    } label: {
      VStack(spacing: 0) {
        SceneView(cell: 1, shift: Tokens.look(shown).tileShift, lift: Tokens.look(shown).tileLift).frame(height: 96).environment(\.look, mine)
        HStack(spacing: 6) { if on { LitPixel() }; Text(name).type(.small, medium: on).foregroundStyle(on ? look.text : look.soft).lineLimit(1) }.frame(maxWidth: .infinity, minHeight: look.size(32))
      }
      .background(look.canvas).clipShape(PixelRect())
      .overlay { PixelRect().strokeBorder(on ? look.text : look.line, lineWidth: on ? 2 : 1) }.contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityLabel(s == nil ? "By date, now \(Tokens.look(shown).name)" : name).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// Steps of a task as a path: filled is done, lit is now, hollow is still to come.
struct StepTrack: View {
  @Environment(\.look) private var look
  let steps: [RunStep]
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
        HStack(alignment: .top, spacing: 14) {
          VStack(spacing: 0) {
            ZStack {
              Rectangle().fill(s.state == "done" ? look.text : s.state == "asks" ? look.accent : .clear)
              Rectangle().strokeBorder(s.state == "next" ? look.edge : .clear, lineWidth: 2)
            }
            .frame(width: look.size(12).rounded(), height: look.size(12).rounded()).padding(.top, look.size(3))
            if i < steps.count - 1 { VStack(spacing: 4) { ForEach(0..<4, id: \.self) { _ in Rectangle().fill(look.edge).frame(width: 2, height: 2) } }.padding(.vertical, 4) }
          }
          .decoration()
          VStack(alignment: .leading, spacing: 1) {
            Text(s.text).type(.body, medium: s.state == "asks").foregroundStyle(s.state == "next" ? look.faint : look.text)
            if !s.extra.isEmpty { Text(s.extra).type(.small).foregroundStyle(s.state == "asks" ? look.accent : look.faint) }
          }
          .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine).accessibilityValue(s.state == "done" ? "Done" : s.state == "asks" ? "Needs your yes" : "Not started")
      }
    }
  }
}

/// Groups in the order they appear.
func grouped<T>(_ items: [T], by key: (T) -> String) -> [(String, [T])] {
  var out: [(String, [T])] = []
  for i in items { let k = key(i); if let at = out.firstIndex(where: { $0.0 == k }) { out[at].1.append(i) } else { out.append((k, [i])) } }
  return out
}
