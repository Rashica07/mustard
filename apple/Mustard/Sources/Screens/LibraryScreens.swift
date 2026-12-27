import MustardCore
import SwiftUI

struct HistoryScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var filter = 0
  @State private var renaming: String?
  @State private var deleting: String?
  @State private var title = ""
  private let copy = Route.history.copy

  var body: some View {
    Page(.history) {
      if app.phase == .success { ActionButton("New chat", icon: .plus) { app.newChat() } }
    } content: {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(6))
      case .empty: EmptyBlock(art: "history", copy: copy.empty, later: copy.later) { ActionButton(copy.empty.action, icon: .chat, kind: .primary) { app.newChat() } }
      case .failure: TroubleBlock(copy: copy.failure); Ghost(.rows(3))
      case .success:
        Choice("Show", [(0, "All chats"), (1, "In a project"), (2, "With branches")], value: $filter)
        let rows = app.chatRows.filter { filter == 0 || (filter == 1 ? !$0.project.isEmpty : $0.branches > 1) }
        ForEach(grouped(rows, by: \.day), id: \.0) { day, chats in
          VStack(alignment: .leading, spacing: 0) {
            SectionTitle(day, note: chats.count == 1 ? "1 chat" : "\(chats.count) chats")
            RowList(chats) { c in
              Button { app.openChat(c.id) } label: {
                HStack(alignment: .top, spacing: 16) {
                  VStack(alignment: .leading, spacing: 3) {
                    Text(c.title).type(.body, medium: true).foregroundStyle(look.text)
                    Text(c.excerpt).type(.small).foregroundStyle(look.soft).lineLimit(1)
                    HStack(spacing: 6) { if !c.project.isEmpty { Tag(c.project) }; Tag(c.model); if c.branches > 1 { Tag("\(c.branches) branches") } }.padding(.top, 5)
                  }
                  Spacer(minLength: 8)
                  RowNote(c.when)
                }
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .contextMenu {
                if app.preview == nil {
                  Button("Rename…") { title = c.title; renaming = c.id }
                  Button("Delete…", role: .destructive) { deleting = c.id }
                }
              }
            }
          }
        }
        if app.preview == nil { Text("Right-click a chat to rename or delete it.").type(.small).foregroundStyle(look.faint) }
      }
    }
    .alert("Rename this chat", isPresented: Binding { renaming != nil } set: { if !$0 { renaming = nil } }) {
      TextField("Name", text: $title)
      Button("Rename") { if let id = renaming { app.session.rename(chat: id, to: title) } }
      Button("Cancel", role: .cancel) {}
    }
    .alert("Delete this chat?", isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }) {
      Button("Delete", role: .destructive) { if let id = deleting { app.session.delete(chat: id) } }
      Button("Keep it", role: .cancel) {}
    } message: { Text("Its messages, files and every branch go with it. This cannot be undone.") }
  }
}

struct MemoryScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var decided: Set<String> = []
  @State private var area = ""
  private let copy = Route.memory.copy

  var body: some View {
    Page(.memory) {
      if app.phase == .success { ActionButton("Open the folder", icon: .folder) { app.inert() } }
    } content: {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(5))
      case .empty:
        EmptyBlock(art: "memory", copy: copy.empty, later: app.preview == nil ? copy.later : "")
        folder
      case .failure: TroubleBlock(copy: copy.failure); folder
      case .success:
        if let s = app.samples { proposals(s.proposed.filter { !decided.contains($0.id) }); saved(s) }
      }
    }
  }

  private var folder: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("mustard-knowledge", note: "Plain files, readable without Mustard")
      RowList(Facts.memoryFolder) { f in
        HStack(alignment: .firstTextBaseline, spacing: 12) {
          PixelIcon(.folder).foregroundStyle(look.soft).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
          Text(f.title).type(.body, medium: true).frame(width: 120 * look.scale, alignment: .leading)
          Text(f.body).type(.small).foregroundStyle(look.soft)
          Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  @ViewBuilder private func proposals(_ items: [Proposal]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("To check", note: items.isEmpty ? "All done" : "\(items.count) suggested")
      if items.isEmpty { Text("Nothing is waiting. New suggestions appear after a chat goes quiet.").type(.body).foregroundStyle(look.soft) }
      VStack(spacing: 8) {
        ForEach(items) { p in
          HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
              if !p.old.isEmpty { Text(p.old).type(.body).strikethrough().foregroundStyle(look.faint).accessibilityLabel("Saved now: \(p.old)") }
              Text(p.text).type(.body, medium: true)
              HStack(alignment: .firstTextBaseline, spacing: 8) { LitPixel().offset(y: -2); Text("\(p.why). From “\(p.source)”").type(.small).foregroundStyle(look.soft) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            HStack(spacing: 4) {
              ActionButton("Keep", icon: .check) { _ = withAnimation(look.normal) { decided.insert(p.id) } }
              IconButton(.edit, "Change the words: \(p.text)") { app.inert() }
              IconButton(.trash, "Do not save: \(p.text)") { _ = withAnimation(look.normal) { decided.insert(p.id) } }
            }
          }
          .padding(16).panel()
        }
      }
    }
  }

  private func saved(_ s: Samples) -> some View {
    let areas = [""] + grouped(s.memories, by: \.area).map(\.0)
    let rows = s.memories.filter { area.isEmpty || $0.area == area }
    return VStack(alignment: .leading, spacing: 0) {
      SectionTitle("What Mustard knows", note: "\(rows.count) entries")
      Choice("Folder", areas.map { ($0, $0.isEmpty ? "Everything" : $0) }, value: $area).padding(.bottom, 12)
      RowList(rows) { m in
        HStack(alignment: .top, spacing: 16) {
          VStack(alignment: .leading, spacing: 3) { Text(m.text).type(.body, medium: true); Text("\(m.source) · \(m.when)").type(.small).foregroundStyle(look.faint) }.fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 8)
          Tag(m.area)
          IconButton(.more, "Edit, history or delete: \(m.text)", quiet: true) { app.inert() }
        }
      }
    }
  }
}

struct ProjectsScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @State private var chosen = "p1"
  private let copy = Route.projects.copy

  var body: some View {
    Page(.projects) {
      if app.phase == .success { ActionButton("New project", icon: .plus) { app.inert() } }
    } content: {
      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.columns)
      case .empty: EmptyBlock(art: "projects", copy: copy.empty, later: app.preview == nil ? copy.later : ""); parts
      case .failure: TroubleBlock(copy: copy.failure); Ghost(.columns)
      case .success: if let s = app.samples { workspace(s) }
      }
    }
  }

  private var parts: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionTitle("What a project holds")
      EvenGrid(Facts.projectParts, columns: [3, 2, 1], cell: 230) { f in InfoRow(f.icon, f.title, f.body).padding(.vertical, 12).overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1) } }
    }
  }

  private func workspace(_ s: Samples) -> some View {
    let p = s.projects.first { $0.id == chosen } ?? s.projects[0]
    return Columns(first: 270, second: 440) {
      VStack(spacing: 4) {
        ForEach(s.projects) { x in
          let on = x.id == p.id
          Button { chosen = x.id } label: {
            HStack(spacing: 12) {
              LitPixel(on: on)
              VStack(alignment: .leading, spacing: 1) { Text(x.name).type(.body, medium: true).foregroundStyle(look.text); Text(x.changed).type(.small).foregroundStyle(look.faint) }
              Spacer(minLength: 4)
              if x.open > 0 { Text("\(x.open) open").type(.caption).foregroundStyle(look.soft) }
            }
            .padding(.horizontal, 12).padding(.vertical, 10).background { PixelRect().fill(on ? look.raised : .clear) }.contentShape(Rectangle())
          }
          .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
        }
      }
    } b: {
      VStack(alignment: .leading, spacing: 20) {
        VStack(alignment: .leading, spacing: 6) { Text(p.name).type(.head).accessibilityAddTraits(.isHeader); Text(p.about).type(.body).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 8) { TaskBlocks(done: p.done, open: p.open); Text("\(p.done) of \(p.done + p.open) tasks done").type(.small).foregroundStyle(look.soft).decoration() }
        RowList([(Icon.check, "Tasks", "\(p.open) open"), (.chat, "Chats", "\(p.chats)"), (.document, "Files", "\(p.files)"), (.memory, "Memory", "Only for this project"), (.edit, "Instructions", "Written by you"), (.lock, "Permissions", "Asks before changing files")]) { r in
          InfoRow(r.0, r.1) { HStack(spacing: 10) { RowNote(r.2); PixelIcon(.next, size: 12).foregroundStyle(look.faint) } }
        }
        ActionButton("Start a chat in \(p.name)", icon: .chat, kind: .primary) { app.newChat() }
      }
    }
  }
}

struct SearchScreen: View {
  @Environment(AppModel.self) private var app
  @Environment(\.look) private var look
  @FocusState private var typing: Bool
  @State private var words = ""
  @State private var kind = ""
  private let copy = Route.search.copy

  var body: some View {
    Page(.search) {
      HStack(spacing: 12) {
        PixelIcon(.search).foregroundStyle(look.soft)
        TextField("Search", text: $words, prompt: Text("Search chats, memories and files").foregroundStyle(look.faint)).textFieldStyle(.plain).type(.body).focused($typing).accessibilityLabel("Search")
        if !words.isEmpty { IconButton(.close, "Clear", quiet: true) { words = "" } }
      }
      .padding(.horizontal, 16).frame(minHeight: look.size(48)).panel(border: \.edge)
      .onChange(of: app.focusSearch, initial: true) { typing = true }
      .onChange(of: app.preview, initial: true) { words = app.preview == .success ? app.samples?.query ?? "" : "" }

      switch app.phase {
      case .loading: LoadingBlock(copy: copy.loading); Ghost(.rows(4))
      case .empty: if app.preview == nil && !words.isEmpty { LiveSearch(words: words) } else { EmptyBlock(art: "search", copy: copy.empty) }
      case .failure: TroubleBlock(copy: copy.failure)
      case .success:
        if app.preview != nil { results }
        else if words.isEmpty { EmptyBlock(art: "search", copy: copy.empty, later: copy.later) }
        else { LiveSearch(words: words) }
      }
    }
  }

  @ViewBuilder private var results: some View {
    let all = (app.samples?.hits ?? []).filter { words.isEmpty || InlineText.mark($0.text + " " + $0.title, words).contains(where: \.bold) }
    Choice("Look in", [("", "Everything"), ("chat", "Chats"), ("memory", "Memory"), ("document", "Files")], value: $kind)
    let hits = all.filter { kind.isEmpty || $0.kind.rawValue == kind }
    if hits.isEmpty {
      VStack(alignment: .leading, spacing: 4) { Text("Nothing found for “\(words)”").type(.title); Text("Try fewer words, or look in everything.").type(.body).foregroundStyle(look.soft) }
    } else {
      ForEach(grouped(hits, by: { $0.kind.rawValue }), id: \.0) { k, rows in
        VStack(alignment: .leading, spacing: 0) {
          SectionTitle(k == "chat" ? "Chats" : k == "memory" ? "Memory" : "Files", note: "\(rows.count)")
          RowList(rows) { h in
            HStack(alignment: .top, spacing: 12) {
              PixelIcon(h.kind).foregroundStyle(look.soft).padding(.top, 1)
              VStack(alignment: .leading, spacing: 2) { Text(h.title).type(.body, medium: true); RichText(h.text, mark: words).type(.small).foregroundStyle(look.soft) }.fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 8)
              RowNote(h.where)
            }
            .accessibilityElement(children: .combine)
          }
        }
      }
    }
  }
}
