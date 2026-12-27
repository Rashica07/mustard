import MustardCore
import SwiftUI

struct ToolsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var policy: [String: String] = [:]
  private let copy = Route.tools.copy
  private let levels = [("allow", "Allow"), ("ask", "Ask first"), ("off", "Off")]

  var body: some View {
    Page(.tools) {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(5))
      case .empty:
        EmptyBlock(art: "tools", copy: copy.empty, later: app.preview == nil ? copy.later : "")
        VStack(alignment: .leading, spacing: 0) {
          SectionTitle("Planned", note: "All of them will ask first")
          RowList(Facts.tools) { f in InfoRow(f.icon, f.title, f.body) { RowNote("Off") } }
        }
      case .failure: TroubleBlock(copy: copy.failure); list(failed: "t2")
      case .success: list(failed: ""); rules
      }
    }
  }

  private func list(failed: String) -> some View {
    RowList(app.samples?.tools ?? []) { t in
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 16) { name(t, failed).frame(minWidth: 240, alignment: .leading); Spacer(minLength: 0); choice(t, failed).frame(width: 290 * look.scale) }
        VStack(alignment: .leading, spacing: 10) { name(t, failed); choice(t, failed) }
      }
    }
  }
  private func name(_ t: ToolRow, _ failed: String) -> some View {
    HStack(spacing: 12) {
      PixelIcon(t.id == failed ? .problems : t.icon).foregroundStyle(t.id == failed ? look.danger : look.soft)
      VStack(alignment: .leading, spacing: 1) { Text(t.name).type(.body, medium: true); Text(t.id == failed ? "Stopped answering, switched off" : t.about).type(.small).foregroundStyle(t.id == failed ? look.danger : look.soft) }.fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }
  private func choice(_ t: ToolRow, _ failed: String) -> some View {
    Choice(t.name, levels.map { ($0.0, $0.1) }, value: Binding { t.id == failed ? "off" : policy[t.id] ?? t.policy } set: { policy[t.id] = $0 })
  }

  private var rules: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Always asked, whatever you choose")
      EvenGrid([(Icon.trash, "Deleting", "Files, chats or memories"), (.send, "Sending", "Messages, posts and mail"), (.lock, "Passwords", "Mustard never types them")], columns: [3, 1], cell: 210) { r in
        InfoRow(r.0, r.1, r.2).padding(.vertical, 12).overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1) }
      }
    }
  }
}

struct ActivityScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var answer = ""
  private let copy = Route.activity.copy

  var body: some View {
    Page(.activity) {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.cards(2))
      case .empty: EmptyBlock(art: "activity", copy: copy.empty, later: app.preview == nil ? copy.later : "")
      case .failure: TroubleBlock(copy: copy.failure); if let s = app.samples { finished(s) }
      case .success: if let s = app.samples { now(s.run); finished(s) }
      }
    }
  }

  private func now(_ r: RunNow) -> some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(alignment: .top, spacing: 12) {
        VStack(alignment: .leading, spacing: 3) { Text(r.title).type(.head).accessibilityAddTraits(.isHeader); Text("\(r.project) · \(r.started) · \(r.model)").type(.small).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        ActionButton("Stop", icon: .stop) { app.inert() }
      }
      Columns(first: 320, second: 360) { StepTrack(steps: r.steps) } b: { approval(r.approval) }
    }
    .padding(24).panel()
  }

  private func approval(_ a: Approval) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 8) { LitPixel(); Text(answer.isEmpty ? "Needs your yes" : answer).type(.small, medium: true).foregroundStyle(look.accent) }
      VStack(alignment: .leading, spacing: 4) { Text(a.title).type(.title); Text(a.body).type(.body).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 8) { ActionButton("Allow once", icon: .check, kind: .primary) { answer = "Allowed, in this preview" }; ActionButton("Refuse") { answer = "Refused, in this preview" } }
    }
    .padding(20).frame(maxWidth: .infinity, alignment: .leading).panel(fill: \.canvas, border: \.edge)
  }

  private func finished(_ s: Samples) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Finished", note: "Kept for 30 days")
      RowList(s.runs) { r in
        InfoRow(r.state == "done" ? .check : .problems, r.title, r.extra) { HStack(spacing: 10) { RowNote(r.when); PixelIcon(.next, size: 12).foregroundStyle(look.faint) } }
          .accessibilityValue(r.state == "done" ? "Done" : "Failed")
      }
    }
  }
}

struct NotificationsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var read: Set<String> = []
  private let copy = Route.notifications.copy

  var body: some View {
    Page(.notifications) {
      if app.phase == .success { ActionButton("Mark all as read", icon: .check) { read = Set((app.samples?.notices ?? []).map(\.id)) } }
    } content: {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(4))
      case .empty: EmptyBlock(art: "notifications", copy: copy.empty, later: app.preview == nil ? copy.later : ""); quiet
      case .failure: TroubleBlock(copy: copy.failure); list
      case .success: list; quiet
      }
    }
  }

  private var list: some View {
    ForEach(grouped(app.samples?.notices ?? [], by: \.day), id: \.0) { day, rows in
      VStack(alignment: .leading, spacing: 0) {
        let new = rows.filter { $0.unread && !read.contains($0.id) }.count
        SectionTitle(day, note: new > 0 ? "\(new) new" : "")
        RowList(rows) { n in
          let fresh = n.unread && !read.contains(n.id)
          HStack(alignment: .center, spacing: 12) {
            PixelIcon(n.icon).foregroundStyle(fresh ? look.text : look.faint)
            VStack(alignment: .leading, spacing: 1) { Text(n.title).type(.body, medium: fresh).foregroundStyle(fresh ? look.text : look.soft); Text(n.body).type(.small).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            RowNote(n.when); LitPixel(on: fresh)
          }
          .accessibilityElement(children: .combine).accessibilityValue(fresh ? "New" : "Read")
        }
      }
    }
  }

  private var quiet: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Quiet hours", note: "22:00 to 07:00, at most 6 an hour")
      VStack(alignment: .leading, spacing: 14) {
        HoursBar(from: 22, to: 7)
        Text(app.phase == .success ? "During quiet hours only a failure or a request for your yes gets through." : "This is the planned default. You will be able to change it.").type(.small).foregroundStyle(look.soft)
      }
      .padding(20).panel()
    }
  }
}
