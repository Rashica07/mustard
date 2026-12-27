import MustardCore
import SwiftUI

struct Shell: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look

  var body: some View {
    GeometryReader { g in
      let compact = app.settings.sidebarCompact || g.size.width < Tokens.Layout.compactBelow * (1 + (look.scale - 1) * 0.5)
      HStack(spacing: 0) {
        if app.nav.current != .welcome {
          Sidebar(compact: compact).frame(width: compact ? Tokens.Layout.sidebarCompact + 8 : Tokens.Layout.sidebar * (1 + (look.scale - 1) * 0.35))
          Rectangle().fill(look.line).frame(width: 1)
        }
        VStack(spacing: 0) {
          #if DEBUG
          if app.preview != nil { PreviewBar().environment(\.look, Look(light: look.light, season: look.season, scale: 1, still: look.still)) }
          #endif
          if let broken = app.session.broken, app.preview == nil { Broken(why: broken).frame(maxWidth: .infinity, maxHeight: .infinity) }
          else { ScreenHost(width: g.size.width).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
      }
    }
    .background(look.canvas)
    .foregroundStyle(look.text)
    .tint(look.accent)
    .ignoresSafeArea()
  }
}

struct ScreenHost: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let width: Double
  var body: some View {
    switch app.nav.current {
    case .home: HomeScreen()
    case .chat: ChatScreen(wide: width >= Tokens.Layout.panelAbove * (1 + (look.scale - 1) * 0.8))
    case .voice: VoiceScreen(wide: width >= Tokens.Layout.compactBelow * (1 + (look.scale - 1) * 0.8))
    case .history: HistoryScreen()
    case .memory: MemoryScreen()
    case .projects: ProjectsScreen()
    case .goals: GoalsScreen()
    case .search: SearchScreen()
    case .tools: ToolsScreen()
    case .activity: ActivityScreen()
    case .notifications: NotificationsScreen()
    case .models: ModelsScreen()
    case .settings: SettingsScreen()
    case .privacy: PrivacyScreen()
    case .transfer: TransferScreen()
    case .backup: BackupScreen()
    case .problems: ProblemsScreen()
    case .welcome: WelcomeScreen()
    }
  }
}

/// The saved data is there but cannot be read. Nothing is offered that would destroy it.
struct Broken: View {
  @Environment(\.look) private var look
  let why: String
  var body: some View {
    VStack(spacing: 12) {
      PixelIcon(.problems, size: 36).foregroundStyle(look.danger)
      Text(Route.home.copy.failure.title).type(.head).accessibilityAddTraits(.isHeader)
      Text(why + " Nothing was deleted. Quit Mustard and open it again.").type(.body).foregroundStyle(look.soft).multilineTextAlignment(.center)
      Text(Route.home.copy.failure.code).type(.caption).foregroundStyle(look.faint)
    }
    .frame(maxWidth: 440).padding(32)
  }
}

struct Sidebar: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let compact: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      brand.padding(.top, 44).padding(.bottom, 16)
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          NavRow(icon: .plus, title: "New chat", key: "N", selected: false, compact: compact) { app.newChat() }.padding(.bottom, 14)
          ForEach([RouteGroup.main, .library, .agent], id: \.rawValue) { group in
            ForEach(Route.allCases.filter { $0.info.group == group }, id: \.self) { r in row(r) }
            if group != .agent { Spacer().frame(height: 14) }
          }
          if !compact { recent }
        }
      }
      .scrollIndicators(.never)
      Spacer(minLength: 8)
      row(.settings).padding(.bottom, 12)
    }
    .padding(.horizontal, 12)
    .frame(maxHeight: .infinity)
    .background(look.surface)
    .accessibilityElement(children: .contain).accessibilityLabel("Sidebar")
  }

  /// The orb sits here, unless the screen itself shows it. Then its place stays marked, so nothing jumps.
  private var brand: some View {
    let here = app.nav.current.info.orb == .bar
    return HStack(spacing: 8) {
      ZStack {
        if here { OrbView(state: app.orb, diameter: 48, note: app.orbNote) } else { Socket().frame(width: 34, height: 34) }
      }
      .frame(width: 48, height: 48)
      if !compact {
        VStack(alignment: .leading, spacing: 2) {
          Text("Mustard").type(.head)
          Text(app.aiStatus).type(.caption).foregroundStyle(look.faint).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
      }
    }
    .frame(maxWidth: .infinity, alignment: compact ? .center : .leading)
  }

  private var recent: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("Recent chats").type(.caption).foregroundStyle(look.faint).padding(.horizontal, 10).padding(.top, 24).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
      if !app.chatRows.isEmpty {
        ForEach(app.chatRows.prefix(4)) { c in
          Button { app.openChat(c.id) } label: { Text(c.title).type(.small).foregroundStyle(look.soft).lineLimit(1).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: look.size(30), alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain)
        }
      } else {
        Text("None yet").type(.small).foregroundStyle(look.faint).padding(.horizontal, 10).frame(minHeight: look.size(30))
      }
    }
  }

  private func row(_ r: Route) -> some View {
    let unread = r == .notifications && app.phase == .success ? app.samples?.notices.filter(\.unread).count ?? 0 : 0
    return NavRow(icon: r.info.icon, title: r.info.title, key: r.info.key.uppercased(), selected: app.nav.current == r || (r == .settings && app.nav.current.info.group == .system), compact: compact, count: unread) { app.open(r) }
  }
}

/// A dotted ring where the orb usually sits.
struct Socket: View {
  @Environment(\.look) private var look
  var body: some View {
    Canvas { c, s in
      for i in 0..<20 { let a = Double(i) / 20 * 2 * .pi, r = s.width / 2 - 2; c.fill(Path(CGRect(x: ((s.width / 2 + cos(a) * r) / 2).rounded() * 2 - 1, y: ((s.height / 2 + sin(a) * r) / 2).rounded() * 2 - 1, width: 2, height: 2)), with: .color(look.edge)) }
    }
    .decoration()
  }
}

struct NavRow: View {
  @Environment(\.look) private var look
  @State private var over = false
  let icon: Icon, title: String, key: String, selected: Bool, compact: Bool
  var count = 0
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        PixelIcon(icon).foregroundStyle(selected ? look.text : look.soft)
          .overlay(alignment: .topTrailing) { if compact, count > 0 { LitPixel().offset(x: 5, y: -3) } }
        if !compact {
          Text(title).type(.body, medium: selected).foregroundStyle(selected ? look.text : look.soft).lineLimit(1)
          Spacer(minLength: 4)
          if count > 0 { Text("\(count)").type(.caption).foregroundStyle(look.accent) } else if over, !key.isEmpty { KeyCap(text: "⌘\(key)") }
        }
      }
      .padding(.horizontal, 10)
      .frame(maxWidth: .infinity, minHeight: look.size(32), alignment: compact ? .center : .leading)
      .background { PixelRect().fill(selected ? look.raised : over ? look.raised.opacity(0.5) : .clear) }
      .overlay(alignment: .leading) { if selected { LitPixel().offset(x: compact ? 2 : 0) } }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { over = $0 }.help(compact ? title : "")
    .accessibilityLabel(count > 0 ? "\(title), \(count) unread" : title).accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// Title row and scrolling content, centred and never wider than is comfortable to read.
struct Page<Actions: View, Content: View>: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  let route: Route
  let width: Double
  @ViewBuilder var actions: Actions
  @ViewBuilder var content: Content

  init(_ route: Route, width: Double = Tokens.Layout.page, @ViewBuilder actions: () -> Actions, @ViewBuilder content: () -> Content) { self.route = route; self.width = width; self.actions = actions(); self.content = content() }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: look.pad(24)) {
        HStack(alignment: .center, spacing: 12) {
          if app.nav.canGoBack, route.info.group == .system, route != .settings { IconButton(.back, "Back") { app.back() }.padding(.leading, -7) }
          Text(route.info.title).type(.display).accessibilityAddTraits(.isHeader)
          Spacer(minLength: 12)
          actions
        }
        content
      }
      .frame(maxWidth: width * (1 + (look.scale - 1) * 0.35), alignment: .leading)
      .padding(.horizontal, 40).padding(.top, 40).padding(.bottom, 48)
      .frame(maxWidth: .infinity)
    }
    .scrollIndicators(Snapshot.running ? .never : .automatic)
  }
}
extension Page where Actions == EmptyView { init(_ route: Route, width: Double = Tokens.Layout.page, @ViewBuilder content: () -> Content) { self.init(route, width: width, actions: { EmptyView() }, content: content) } }

#if DEBUG
struct PreviewBar: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  var body: some View {
    HStack(spacing: 16) {
      HStack(spacing: 8) { LitPixel(); Text("Sample").type(.small, medium: true); Text(app.inertNote ? "That button does nothing in the preview" : "Invented content").type(.small).foregroundStyle(look.soft) }.lineLimit(1)
      Spacer(minLength: 8)
      Choice("State", ScreenPhase.allCases.map { ($0, $0.rawValue.capitalized) }, value: Binding { app.phase } set: { app.setPreview($0) }).frame(maxWidth: 380)
      IconButton(.close, "Leave the preview") { app.setPreview(nil) }
    }
    .padding(.trailing, 16).padding(.leading, app.nav.current == .welcome ? 88 : 16).frame(minHeight: 52).background(look.surface)
    .overlay(alignment: .bottom) { Rectangle().fill(look.line).frame(height: 1) }
  }
}
#endif
