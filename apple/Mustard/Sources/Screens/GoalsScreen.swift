import MustardCore
import SwiftUI

/// Design only: nothing here is saved, and the goals shown are sample content. It starts working with memory, in Phase 4.
struct GoalsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  /// Boxes ticked or unticked in the preview.
  @State private var changed: Set<String> = []
  private let copy = Route.goals.copy

  var body: some View {
    Page(.goals, actions: { if app.phase == .success { ActionButton("New goal", icon: .plus) { app.inert() } } }) {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(4))
      case .empty:
        EmptyBlock(art: "goals", copy: copy.empty, later: app.preview == nil ? copy.later : "")
        VStack(alignment: .leading, spacing: 0) {
          SectionTitle("What a goal holds")
          RowList(Facts.goalParts) { f in InfoRow(f.icon, f.title, f.body) }
        }
      case .failure: TroubleBlock(copy: copy.failure); watching
      case .success: watching; finished; areas
      }
    }
  }

  private var goals: [GoalRow] { app.samples?.goals ?? [] }
  private func done(_ g: GoalRow) -> Bool { (g.state == "done") != changed.contains(g.id) }

  private var watching: some View { list("Watching", goals.filter { $0.state != "done" }) }
  private var finished: some View { list("Finished", goals.filter { $0.state == "done" }) }

  private func list(_ title: String, _ rows: [GoalRow]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle(title, note: "\(rows.count)")
      RowList(rows) { row($0) }
    }
  }

  private func row(_ g: GoalRow) -> some View {
    let ticked = done(g), asks = g.state == "needs" && !ticked
    return HStack(alignment: .top, spacing: 14) {
      Button { changed.formSymmetricDifference([g.id]) } label: {
        ZStack {
          PixelRect(radius: 2).fill(ticked ? look.fill : .clear)
          PixelRect(radius: 2).strokeBorder(ticked ? look.fill : look.edge, lineWidth: 2)
          if ticked { PixelIcon(.check, size: 12).foregroundStyle(look.onFill) }
        }
        .frame(width: look.size(20), height: look.size(20)).padding(4).contentShape(Rectangle())
      }
      .buttonStyle(.plain).accessibilityLabel("Finished: \(g.title)").accessibilityAddTraits(ticked ? .isSelected : [])
      VStack(alignment: .leading, spacing: 2) {
        Text(g.title).type(.body, medium: true).foregroundStyle(ticked ? look.soft : look.text)
        Text(g.latest).type(.small).foregroundStyle(look.soft).lineLimit(2)
        Text(asks ? "Needs your yes · \(g.when)" : g.when).type(.caption).foregroundStyle(asks ? look.accent : look.faint)
      }
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityElement(children: .combine)
      Spacer(minLength: 8)
      IconButton(.more, "More about \(g.title)", quiet: true) { app.inert() }
    }
  }

  private var areas: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Start a new goal", note: "Pick an area")
      EvenGrid(Facts.goalAreas, columns: [3, 2, 1], cell: 200, gap: 8, rowGap: 8) { f in
        Button { app.inert() } label: {
          HStack(spacing: 12) { PixelIcon(f.icon ?? .goals).foregroundStyle(look.soft); Text(f.title).type(.body, medium: true).foregroundStyle(look.text); Spacer(minLength: 4); PixelIcon(.plus, size: 12).foregroundStyle(look.faint) }
            .padding(.horizontal, 16).frame(minHeight: look.size(48)).panel(Tokens.Pixel.medium).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
  }
}
