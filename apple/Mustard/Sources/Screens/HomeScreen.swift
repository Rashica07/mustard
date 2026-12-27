import MustardCore
import SwiftUI

struct HomeScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  private let copy = Route.home.copy

  var body: some View {
    GeometryReader { g in
      let sky = app.phase == .empty ? min(480, max(250, g.size.height * 0.51)) : min(400, max(220, g.size.height * 0.40))
      ScrollView {
        VStack(spacing: 0) {
          ZStack {
            SceneView()
            DriftView()
            OrbView(state: app.orb, diameter: min(290, sky * 0.68), note: app.orbNote).offset(y: -sky * 0.03)
          }
          .frame(height: sky)
          VStack(alignment: .leading, spacing: look.pad(20)) {
            HStack(alignment: .lastTextBaseline, spacing: 16) {
              Text(app.today.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "en_GB")))).type(.display).accessibilityAddTraits(.isHeader)
              Spacer(minLength: 8)
              Text(app.preview == nil && app.session.connected ? "Ready" : app.aiStatus).type(.small).foregroundStyle(look.soft).multilineTextAlignment(.trailing)
            }
            Composer()
            lists
          }
          .frame(maxWidth: Tokens.Layout.reading * (1 + (look.scale - 1) * 0.35))
          .padding(.horizontal, 32).padding(.top, 20).padding(.bottom, 40)
        }
      }
      .scrollIndicators(Snapshot.running ? .never : .automatic)
    }
  }

  @ViewBuilder private var lists: some View {
    switch app.phase {
    case .loading: LoadingBlock(copy: copy.loading); Ghost(.columns)
    case .failure: TroubleBlock(copy: copy.failure)
    case .empty:
      HStack(alignment: .center, spacing: 16) {
        VStack(alignment: .leading, spacing: 4) { Text(copy.empty.title).type(.body, medium: true); Text(copy.empty.body).type(.body).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        ActionButton(copy.empty.action, icon: .chat) { app.newChat() }
      }
      .padding(.top, 4)
    case .success:
      if app.preview == nil { recent } else if let s = app.samples {
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .top, spacing: 32) { recent.frame(minWidth: 320 * look.scale, idealWidth: 360 * look.scale, maxWidth: .infinity); waiting(s).frame(width: 290 * look.scale) }
          VStack(alignment: .leading, spacing: 28) { waiting(s); recent }
        }
      }
    }
  }

  private var recent: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Recent", note: app.preview == nil ? "Newest first" : "Today and yesterday")
      ForEach(app.chatRows.prefix(4)) { c in
        LineRow(title: c.title, text: c.project.isEmpty ? c.model : "\(c.project) · \(c.model)", end: c.when) { app.openChat(c.id) }
      }
      ActionButton("All chats", icon: .history, kind: .quiet) { app.open(.history) }.padding(.leading, -14).padding(.top, 4)
    }
  }

  private func waiting(_ s: Samples) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Waiting for you", note: "\(s.waiting.count)")
      VStack(spacing: 8) {
        ForEach(s.waiting) { w in
          VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
              PixelIcon(w.icon).foregroundStyle(look.accent).padding(.top, 1)
              VStack(alignment: .leading, spacing: 2) { Text(w.title).type(.body, medium: true); Text(w.body).type(.small).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
            }
            ActionButton(w.action) { app.open(w.icon == .memory ? .memory : .activity) }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 28)
          }
          .padding(14).panel()
        }
      }
    }
  }
}

/// A plain clickable line with a hairline below. Used where a box would be too much.
struct LineRow: View {
  @Environment(\.look) private var look
  @State private var over = false
  let title: String, text: String, end: String
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack(alignment: .firstTextBaseline, spacing: 12) {
        VStack(alignment: .leading, spacing: 1) { Text(title).type(.body, medium: true).foregroundStyle(look.text); if !text.isEmpty { Text(text).type(.small).foregroundStyle(look.faint) } }.lineLimit(2)
        Spacer(minLength: 8)
        Text(end).type(.caption).foregroundStyle(look.faint)
      }
      .padding(.vertical, look.pad(8)).background { if over { PixelRect().fill(look.raised.opacity(0.6)).padding(.horizontal, -10) } }
      .overlay(alignment: .bottom) { Rectangle().fill(look.line).frame(height: 1) }.contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { over = $0 }
  }
}
