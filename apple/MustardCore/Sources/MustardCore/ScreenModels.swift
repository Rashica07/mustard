import Foundation

/// The four states every screen can be in.
public enum ScreenPhase: String, CaseIterable, Sendable, Codable { case loading, empty, success, failure }

// What the finished screens show. The shapes come from contracts/design/samples.json, which both apps read.
public struct ChatRow: Codable, Sendable, Identifiable {
  public let id, title, excerpt, when, day, project, model: String; public let branches: Int
  public init(id: String, title: String, excerpt: String, when: String, day: String, project: String, model: String, branches: Int) {
    self.id = id; self.title = title; self.excerpt = excerpt; self.when = when; self.day = day; self.project = project; self.model = model; self.branches = branches
  }
}
public struct Block: Codable, Sendable, Equatable {
  public let kind, text: String; public let extra: String?
  public init(kind: String, text: String, extra: String?) { self.kind = kind; self.text = text; self.extra = extra }
}
public struct Message: Codable, Sendable, Identifiable {
  public let id, role, by, when: String; public let blocks: [Block]
  public init(id: String, role: String, by: String, when: String, blocks: [Block]) { self.id = id; self.role = role; self.by = by; self.when = when; self.blocks = blocks }
}
public struct Waiting: Codable, Sendable, Identifiable { public let id: String; public let icon: Icon; public let title, body, action: String }
/// `state` is watching, needs (your yes) or done.
public struct GoalRow: Codable, Sendable, Identifiable { public let id, title, latest, when, state: String }
public struct ProjectRow: Codable, Sendable, Identifiable { public let id, name, about, changed: String; public let chats, files, open, done: Int }
public struct Proposal: Codable, Sendable, Identifiable { public let id, text, area, source, when, old, why: String }
public struct MemoryRow: Codable, Sendable, Identifiable { public let id, text, area, source, when: String }
public struct Hit: Codable, Sendable, Identifiable { public let id: String; public let kind: Icon; public let title, text, `where`: String }
public struct ToolRow: Codable, Sendable, Identifiable { public let id: String; public let icon: Icon; public let name, about, policy, state: String }
public struct RunStep: Codable, Sendable { public let text, state, extra: String }
public struct Approval: Codable, Sendable { public let title, body: String }
public struct RunNow: Codable, Sendable { public let title, project, started, model: String; public let steps: [RunStep]; public let approval: Approval }
public struct RunRow: Codable, Sendable, Identifiable { public let id, title, state, when, extra: String }
public struct Notice: Codable, Sendable, Identifiable { public let id: String; public let icon: Icon; public let title, body, when, day: String; public let unread: Bool }
public struct ModelRow: Codable, Sendable, Identifiable { public let id, name, provider, about, state: String; public let can: [String]; public let local, chosen: Bool }
public struct ShareRow: Codable, Sendable { public let icon: Icon; public let what, place, who: String }
public struct FoundFile: Codable, Sendable { public let file, source: String; public let rows: [[String]] }
public struct ImportRow: Codable, Sendable { public let name, when, extra: String }
public struct BackupRow: Codable, Sendable { public let when, size, state: String }
public struct ProblemRow: Codable, Sendable, Identifiable { public let id, code, title, body, when, fix, to: String; public let open: Bool }
public struct Leftover: Codable, Sendable { public let icon: Icon; public let title, body: String }
public struct Line: Codable, Sendable { public let who, text: String }

/// Invented content for design previews. The type exists in every build, the content only in debug builds.
public struct Samples: Codable, Sendable {
  public let marker: String
  public let chats: [ChatRow]
  public let chatTitle, chatModel: String
  public let chatContext: [String]
  public let chatProject, chatFiles, chatGoes: String
  public let leftovers: [Leftover]
  public let messages: [Message]
  public let waiting: [Waiting]
  public let goals: [GoalRow]
  public let projects: [ProjectRow]
  public let proposed: [Proposal]
  public let memories: [MemoryRow]
  public let query: String
  public let hits: [Hit]
  public let tools: [ToolRow]
  public let run: RunNow
  public let runs: [RunRow]
  public let notices: [Notice]
  public let models: [ModelRow]
  public let shares: [ShareRow]
  public let found: FoundFile
  public let imports: [ImportRow]
  public let backups: [BackupRow]
  public let problems: [ProblemRow]
  public let transcript: [Line]
}
