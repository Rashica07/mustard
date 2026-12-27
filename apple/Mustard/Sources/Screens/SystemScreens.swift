import MustardCore
import SwiftUI

struct ModelsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var chosen = "g1"
  private let copy = Route.models.copy

  var body: some View {
    Page(.models) {
      if app.preview == nil { LiveModels() } else { switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(4))
      case .empty:
        EmptyBlock(art: "models", copy: copy.empty, later: app.preview == nil ? copy.later : "")
        VStack(alignment: .leading, spacing: 0) {
          SectionTitle("Planned", note: "Free ones only, and you pick")
          RowList(Facts.providers) { f in InfoRow(f.extra.hasPrefix("Stays") ? .lock : .globe, f.title, f.body) { VStack(alignment: .trailing, spacing: 2) { Text("Not connected").type(.small, medium: true); RowNote(f.extra) } } }
        }
      case .failure: TroubleBlock(copy: copy.failure); list(without: "OmniRoute")
      case .success: list(without: ""); fallback
      } }
    }
  }

  private func list(without: String) -> some View {
    ForEach(grouped((app.samples?.models ?? []).filter { $0.provider != without }, by: \.provider), id: \.0) { provider, rows in
      VStack(alignment: .leading, spacing: 0) {
        SectionTitle(provider, note: rows[0].local ? "Stays on this Mac" : "Your text leaves this Mac")
        RowList(rows) { m in
          let on = m.id == chosen
          Button { chosen = m.id } label: {
            HStack(alignment: .center, spacing: 14) {
              ZStack { PixelRect(radius: 2).strokeBorder(on ? look.text : look.edge, lineWidth: 2); if on { Rectangle().fill(look.accent).frame(width: 8, height: 8) } }.frame(width: 18, height: 18).decoration()
              VStack(alignment: .leading, spacing: 1) { Text(m.name).type(.body, medium: true).foregroundStyle(look.text); Text(m.about).type(.small).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 8)
              VStack(alignment: .trailing, spacing: 6) { HStack(spacing: 4) { ForEach(m.can, id: \.self) { Tag($0) } }; RowNote(m.state) }
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        }
      }
    }
  }

  private var fallback: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("If a model does not answer")
      RowList([0]) { _ in InfoRow(.branch, "Mustard stops and tells you", "It never switches to another company by itself, because that would send your text there.") { RowNote("Change") } }
    }
  }
}

struct SettingsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  private let copy = Route.settings.copy

  var body: some View {
    @Bindable var app = app
    Page(.settings) {
      if app.phase == .loading { LoadingBlock(copy: copy.loading) }
      if app.phase == .failure { TroubleBlock(copy: copy.failure) }
      section("Appearance") {
        Choice("Theme", [(Theme.system, "Like the Mac"), (.light, "Light"), (.dark, "Dark")], value: $app.settings.theme)
        textSize
      }
      section("Season", note: app.settings.season == nil ? "\(look.seasonLook.name) now, changes by date" : "Picked by you") {
        SeasonTiles()
        VStack(spacing: 0) {
          RowList([0, 1, 2]) { i in
            switch i {
            case 0: labelled("Where you live", app.settings.hemisphere == .auto ? "From this Mac's region" : "Set by hand") { Choice("Hemisphere", [(Hemisphere.auto, "By region"), (.north, "North"), (.south, "South")], value: $app.settings.hemisphere) }
            case 1: labelled("Seasons start", app.settings.calendar == .meteorological ? "1 March, June, September, December" : "At the equinox and the solstice") { Choice("Seasons start", [(SeasonCalendar.meteorological, "On the 1st"), (.astronomical, "By the sun")], value: $app.settings.calendar) }
            default: Toggle(isOn: $app.settings.christmas) { VStack(alignment: .leading, spacing: 1) { Text("Christmas look").type(.body, medium: true); Text("8 December to 6 January").type(.small).foregroundStyle(look.soft) } }.toggleStyle(PixelSwitch())
            }
          }
        }
      }
      section("Sound and motion") {
        RowList([0, 1]) { i in
          if i == 0 {
            HStack(spacing: 12) {
              Toggle(isOn: $app.settings.sounds) { VStack(alignment: .leading, spacing: 1) { Text("Season sounds").type(.body, medium: true); Text("One short tone when you pick a season").type(.small).foregroundStyle(look.soft) } }.toggleStyle(PixelSwitch())
              if app.settings.sounds { IconButton(.sound, "Play the sound of \(look.seasonLook.name)") { Tones.play(look.season) } }
            }
          } else {
            Toggle(isOn: $app.settings.stillness) { VStack(alignment: .leading, spacing: 1) { Text("Keep still").type(.body, medium: true); Text("The orb and the weather stop moving. Also on when the Mac reduces motion.").type(.small).foregroundStyle(look.soft).fixedSize(horizontal: false, vertical: true) } }.toggleStyle(PixelSwitch())
          }
        }
      }
      section("Everything else") {
        RowList([Route.models, .privacy, .transfer, .backup, .problems, .welcome]) { r in
          Button { app.open(r) } label: { InfoRow(r.info.icon, r.info.title, r.copy.purpose) { PixelIcon(.next, size: 12).foregroundStyle(look.faint) }.contentShape(Rectangle()) }.buttonStyle(.plain)
        }
        Text("Mustard 0.1. It reaches the internet only for the AI you connect.").type(.small).foregroundStyle(look.faint)
      }
    }
  }

  private var textSize: some View {
    let all = Tokens.textScales, now = all.firstIndex(of: app.settings.textScale) ?? 1
    return HStack(spacing: 16) {
      VStack(alignment: .leading, spacing: 1) { Text("Text size").type(.body, medium: true); Text("\(Int((app.settings.textScale * 100).rounded())) %").type(.small).foregroundStyle(look.soft) }
      Spacer(minLength: 8)
      HStack(spacing: 3) { ForEach(0..<all.count, id: \.self) { i in Rectangle().fill(i <= now ? look.text : look.line).frame(width: 14, height: 8 + CGFloat(i) * 2) } }.decoration()
      ActionButton("Smaller") { app.settings.changeText(by: -1) }.disabled(now == 0)
      ActionButton("Larger") { app.settings.changeText(by: 1) }.disabled(now == all.count - 1)
    }
    .padding(16).panel()
  }

  private func section<C: View>(_ title: String, note: String = "", @ViewBuilder _ content: () -> C) -> some View {
    VStack(alignment: .leading, spacing: 0) { SectionTitle(title, note: note); VStack(alignment: .leading, spacing: 10) { content() } }
  }
  private func labelled<C: View>(_ title: String, _ text: String, @ViewBuilder _ control: () -> C) -> some View {
    let words = VStack(alignment: .leading, spacing: 1) { Text(title).type(.body, medium: true); Text(text).type(.small).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
    let c = control()
    return ViewThatFits(in: .horizontal) {
      HStack(spacing: 16) { words.frame(minWidth: 200, alignment: .leading); Spacer(minLength: 0); c.frame(width: 320 * look.scale) }
      VStack(alignment: .leading, spacing: 10) { words; c }
    }
  }
}

struct PrivacyScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var asking = false
  @State private var memory: [String: Bool] = [:]
  private let copy = Route.privacy.copy

  var body: some View {
    Page(.privacy) {
      if app.preview == nil { LivePrivacy(); permissions } else { switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(4))
      case .empty:
        EmptyBlock(art: "privacy", copy: copy.empty)
        PrivacyTable(rows: Facts.privacyRows.map { ($0.icon ?? .lock, $0.title, $0.body, $0.extra) })
        permissions
        erase
      case .failure:
        TroubleBlock(copy: copy.failure)
        if let left = app.samples?.leftovers { VStack(alignment: .leading, spacing: 0) { SectionTitle("Still on this Mac"); RowList(left) { InfoRow($0.icon, $0.title, $0.body) } } }
      case .success:
        if let s = app.samples {
          PrivacyTable(rows: s.shares.map { ($0.icon, $0.what, $0.place, $0.who) })
          VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Who may see your memory", note: "Off until you allow it")
            RowList(["Gemini", "OmniRoute"]) { name in
              Toggle(isOn: Binding { memory[name] ?? false } set: { memory[name] = $0 }) { VStack(alignment: .leading, spacing: 1) { Text(name).type(.body, medium: true); Text(name == "Gemini" ? "Goes to Google" : "Can reach several companies").type(.small).foregroundStyle(look.soft) } }.toggleStyle(PixelSwitch())
            }
          }
          erase
        }
      } }
    }
  }

  private var permissions: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Permissions", note: "Asked only when you use the feature")
      EvenGrid(Facts.permissions, columns: [4, 2, 1], cell: 170, gap: 8, rowGap: 8) { f in InfoRow(f.icon, f.title, f.body).padding(14).panel(Tokens.Pixel.medium) }
    }
  }

  private var erase: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Delete")
      HStack(alignment: .center, spacing: 16) {
        VStack(alignment: .leading, spacing: 1) { Text(app.preview == nil ? "Delete my settings" : "Delete everything").type(.body, medium: true); Text(app.preview == nil ? "They are all this version stores" : "Chats, memory, files and keys on this device").type(.small).foregroundStyle(look.soft) }
        Spacer(minLength: 8)
        if asking {
          ActionButton("Keep them") { asking = false }
          ActionButton("Yes, delete", icon: .trash, kind: .danger) { asking = false; if app.preview == nil { app.settings = AppSettings(); app.open(.welcome) } }
        } else { ActionButton("Delete", icon: .trash, kind: .danger) { asking = true } }
      }
      .padding(16).panel()
    }
  }
}

/// What is kept, where, and who gets it.
struct PrivacyTable: View {
  @Environment(\.look) private var look
  let rows: [(Icon, String, String, String)]
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("What goes where")
      VStack(spacing: 0) {
        HStack(spacing: 12) { cell("What"); cell("Kept"); cell("Sent to") }.padding(.horizontal, 16).padding(.vertical, 10).decoration()
        ForEach(rows, id: \.1) { r in
          Rectangle().fill(look.line).frame(height: 1)
          HStack(spacing: 12) {
            HStack(spacing: 12) { PixelIcon(r.0).foregroundStyle(look.soft); Text(r.1).type(.body, medium: true) }.frame(maxWidth: .infinity, alignment: .leading)
            Text(r.2).type(.body).foregroundStyle(look.soft).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) { LitPixel(on: r.3 != "Nobody"); Text(r.3).type(.body, medium: r.3 != "Nobody").foregroundStyle(r.3 == "Nobody" ? look.soft : look.text) }.frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(.horizontal, 16).padding(.vertical, look.pad(12))
          .accessibilityElement(children: .ignore).accessibilityLabel("\(r.1). Kept: \(r.2). Sent to: \(r.3)")
        }
      }
      .panel()
    }
  }
  private func cell(_ s: String) -> some View { Text(s).type(.caption).foregroundStyle(look.faint).frame(maxWidth: .infinity, alignment: .leading) }
}

struct TransferScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  private let copy = Route.transfer.copy

  var body: some View {
    Page(.transfer) {
      if app.preview == nil { LiveTransfer() } else { switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.cards(1))
      case .empty:
        EmptyBlock(art: "transfer", copy: copy.empty, later: app.preview == nil ? copy.later : "")
        howto
      case .failure: TroubleBlock(copy: copy.failure); howto
      case .success: if let s = app.samples { found(s.found); out; past(s.imports) }
      } }
    }
  }

  private var howto: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("How to ask for your export")
      RowList(Facts.exports) { f in InfoRow(.document, f.title, f.body) }
    }
  }

  private func found(_ f: FoundFile) -> some View {
    VStack(alignment: .leading, spacing: 20) {
      VStack(alignment: .leading, spacing: 4) { Text("Found in \(f.file)").type(.head).accessibilityAddTraits(.isHeader); Text("From \(f.source). Nothing has been added yet.").type(.body).foregroundStyle(look.soft) }
      HStack(spacing: 0) {
        ForEach(f.rows, id: \.[0]) { r in
          VStack(alignment: .leading, spacing: 2) { Text(r[1]).type(.head); Text(r[0]).type(.small).foregroundStyle(look.soft) }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
        }
      }
      HStack(spacing: 8) { ActionButton("Add to Mustard", icon: .check, kind: .primary) { app.inert() }; ActionButton("Choose chats") { app.inert() }; ActionButton("Leave it", kind: .quiet) { app.inert() } }
    }
    .padding(24).panel()
  }

  private var out: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Take your data out", note: "Readable without Mustard")
      RowList([(Icon.chat, "Chats", "Markdown, one file per chat"), (.memory, "Memory", "The folder as it is"), (.settings, "Everything", "One zip with files and settings")]) { r in InfoRow(r.0, r.1, r.2) { ActionButton("Export") { app.inert() }.accessibilityLabel("Export \(r.1)") } }
    }
  }
  private func past(_ rows: [ImportRow]) -> some View {
    VStack(alignment: .leading, spacing: 0) { SectionTitle("Earlier"); RowList(rows) { InfoRow(.check, $0.name, $0.extra, note: $0.when) } }
  }
}

struct BackupScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  private let copy = Route.backup.copy

  var body: some View {
    Page(.backup) {
      if app.preview == nil { LiveBackup() } else { switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.cards(1))
      case .empty: EmptyBlock(art: "backup", copy: copy.empty, later: app.preview == nil ? copy.later : ""); steps
      case .failure: TroubleBlock(copy: copy.failure); older(1)
      case .success: last; older(1); recovery
      } }
    }
  }

  private var steps: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("How it will work")
      EvenGrid(Facts.backupSteps, columns: [3, 1], cell: 210) { f in InfoRow(f.icon, f.title, f.body).padding(.vertical, 12).overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1) } }
    }
  }

  @ViewBuilder private var last: some View {
    if let b = app.samples?.backups.first {
      HStack(alignment: .center, spacing: 24) {
        VStack(alignment: .leading, spacing: 6) {
          Text("Last backup").type(.small).foregroundStyle(look.soft)
          Text(b.when).type(.display)
          HStack(spacing: 8) { PixelIcon(.check, size: 12).foregroundStyle(look.good); Text("\(b.state) · \(b.size)").type(.body).foregroundStyle(look.soft) }
        }
        .accessibilityElement(children: .combine)
        Spacer(minLength: 12)
        VStack(spacing: 8) { ActionButton("Back up now", icon: .backup, kind: .primary) { app.inert() }; ActionButton("Restore", icon: .retry) { app.inert() } }.fixedSize()
      }
      .padding(24).panel()
    }
  }
  private func older(_ skip: Int) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Older", note: "The last 7 are kept")
      RowList(Array((app.samples?.backups ?? []).dropFirst(skip))) { b in InfoRow(b.state == "Not tested" ? .backup : .check, b.when, b.state, note: b.size) }
    }
  }
  private var recovery: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("Recovery code")
      RowList([0]) { _ in InfoRow(.lock, "Without it nobody can open a backup, not even you", "Write it on paper. Mustard shows it once more after you unlock this Mac.") { ActionButton("Show") { app.inert() }.accessibilityLabel("Show the recovery code") } }
    }
  }
}

struct ProblemsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  private let copy = Route.problems.copy

  var body: some View {
    Page(.problems) {
      if app.preview == nil && !app.session.problems.isEmpty { LiveProblems() } else { switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(3))
      case .empty: EmptyBlock(art: "problems", copy: copy.empty); codes
      case .failure: TroubleBlock(copy: copy.failure)
      case .success:
        let all = app.samples?.problems ?? []
        VStack(alignment: .leading, spacing: 0) {
          SectionTitle("Open", note: "\(all.filter(\.open).count)")
          VStack(spacing: 8) { ForEach(all.filter(\.open)) { p in card(p) } }
        }
        VStack(alignment: .leading, spacing: 0) { SectionTitle("Solved"); RowList(all.filter { !$0.open }) { p in InfoRow(.check, p.title, p.body, note: "\(p.code) · \(p.when)") } }
      } }
    }
  }

  private func card(_ p: ProblemRow) -> some View {
    HStack(alignment: .top, spacing: 16) {
      PixelIcon(.problems).foregroundStyle(look.danger)
      VStack(alignment: .leading, spacing: 4) {
        Text(p.title).type(.body, medium: true); Text(p.body).type(.body).foregroundStyle(look.soft)
        Text("\(p.code) · \(p.when)").type(.caption).foregroundStyle(look.faint)
      }
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 8)
      if let to = Route(rawValue: p.to) { ActionButton(p.fix) { app.open(to) } }
    }
    .padding(16).panel()
  }

  private var codes: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("What the codes mean", note: "Each problem has one, so it can be looked up")
      EvenGrid(Facts.problemKinds, columns: [4, 2, 1], cell: 140) { f in
          VStack(alignment: .leading, spacing: 2) { Text(f.title).type(.body, medium: true); Text(f.body).type(.small).foregroundStyle(look.soft) }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1) }.accessibilityElement(children: .combine)
      }
    }
  }
}

struct WelcomeScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var step = 0
  private let copy = Route.welcome.copy

  var body: some View {
    GeometryReader { g in
      let sky = min(480, max(230, g.size.height * (step == 2 ? 0.42 : 0.60)))
      ScrollView {
        VStack(spacing: 0) {
          ZStack { SceneView(); DriftView(count: 60); OrbView(state: app.orb, diameter: min(320, sky * 0.68), note: "Your assistant").offset(y: -sky * 0.03) }.frame(height: sky)
          VStack(spacing: look.pad(24)) {
            if app.phase == .loading { LoadingBlock(copy: copy.loading) } else if app.phase == .failure { TroubleBlock(copy: copy.failure) } else { words }
          }
          .frame(maxWidth: 640 * (1 + (look.scale - 1) * 0.35)).padding(.horizontal, 32).padding(.top, 28).padding(.bottom, 32)
        }
      }
      .scrollIndicators(Snapshot.running ? .never : .automatic)
    }
    .onAppear { step = Snapshot.startStep }
  }

  private var words: some View {
    let all = Facts.welcomeSteps, now = all[min(step, all.count - 1)]
    return VStack(spacing: look.pad(24)) {
      VStack(spacing: 10) {
        Text(now.title).type(.display).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
        Text(now.body).type(.body).foregroundStyle(look.soft).multilineTextAlignment(.center)
      }
      .fixedSize(horizontal: false, vertical: true)
      if step == 2 { SeasonTiles() }
      HStack(spacing: 6) { ForEach(0..<all.count, id: \.self) { i in Rectangle().fill(i == step ? look.accent : look.line).frame(width: 24, height: 6) } }.accessibilityElement().accessibilityLabel("Step \(step + 1) of \(all.count)")
      HStack(spacing: 8) {
        if step > 0 { ActionButton("Back", icon: .back) { withAnimation(look.normal) { step -= 1 } } } else { ActionButton("Skip") { app.finishWelcome() } }
        if step == all.count - 1 && app.preview == nil { ActionButton("Connect an AI") { app.finishWelcome(); app.open(.models) } }
        ActionButton(step == all.count - 1 ? "Open Mustard" : copy.empty.action, kind: .primary) { if step == all.count - 1 { app.finishWelcome() } else { withAnimation(look.normal) { step += 1 } } }.keyboardShortcut(.defaultAction)
      }
    }
  }
}
