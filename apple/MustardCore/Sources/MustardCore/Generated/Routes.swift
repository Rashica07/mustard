// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public enum Route: String, CaseIterable, Sendable, Codable, Hashable {
  case home
  case chat
  case voice
  case search
  case projects
  case goals
  case memory
  case history
  case activity
  case tools
  case notifications
  case settings
  case models
  case privacy
  case transfer
  case backup
  case problems
  case welcome
}

public enum RouteGroup: String, Sendable { case main, library, agent, system, none }
public enum OrbPlace: String, Sendable { case hero, header, bar }

public struct RouteInfo: Sendable {
  public let title, spec: String
  public let icon: Icon
  public let group: RouteGroup
  public let orb: OrbPlace
  public let key: String
  public let phase: Int
}

extension Route {
  public static let tabs: [Route] = [.home, .chat, .projects, .memory]
  public var info: RouteInfo {
    switch self {
    case .home: RouteInfo(title: "Home", spec: "Home", icon: .home, group: .main, orb: .hero, key: "1", phase: 2)
    case .chat: RouteInfo(title: "Chat", spec: "Conversations", icon: .chat, group: .main, orb: .header, key: "2", phase: 2)
    case .voice: RouteInfo(title: "Voice", spec: "Voice interaction", icon: .voice, group: .main, orb: .hero, key: "3", phase: 3)
    case .search: RouteInfo(title: "Search", spec: "Search", icon: .search, group: .main, orb: .bar, key: "f", phase: 2)
    case .projects: RouteInfo(title: "Projects", spec: "Project workspaces", icon: .projects, group: .library, orb: .bar, key: "4", phase: 4)
    case .goals: RouteInfo(title: "Goals", spec: "Not in the spec", icon: .goals, group: .library, orb: .bar, key: "", phase: 4)
    case .memory: RouteInfo(title: "Memory", spec: "Memory centre", icon: .memory, group: .library, orb: .bar, key: "5", phase: 4)
    case .history: RouteInfo(title: "History", spec: "Conversation history", icon: .history, group: .library, orb: .bar, key: "6", phase: 2)
    case .activity: RouteInfo(title: "Activity", spec: "Agent activity", icon: .activity, group: .agent, orb: .bar, key: "7", phase: 6)
    case .tools: RouteInfo(title: "Tools", spec: "Tools and integrations", icon: .tools, group: .agent, orb: .bar, key: "8", phase: 6)
    case .notifications: RouteInfo(title: "Notifications", spec: "Notifications", icon: .bell, group: .agent, orb: .bar, key: "9", phase: 6)
    case .settings: RouteInfo(title: "Settings", spec: "Settings", icon: .settings, group: .system, orb: .bar, key: ",", phase: 1)
    case .models: RouteInfo(title: "Models", spec: "Model selector", icon: .models, group: .system, orb: .bar, key: "", phase: 2)
    case .privacy: RouteInfo(title: "Privacy", spec: "Privacy centre", icon: .privacy, group: .system, orb: .bar, key: "", phase: 2)
    case .transfer: RouteInfo(title: "Import and export", spec: "Import/export", icon: .transfer, group: .system, orb: .bar, key: "", phase: 2)
    case .backup: RouteInfo(title: "Backup", spec: "Backup and recovery", icon: .backup, group: .system, orb: .bar, key: "", phase: 2)
    case .problems: RouteInfo(title: "Problems", spec: "Error centre", icon: .problems, group: .system, orb: .bar, key: "", phase: 2)
    case .welcome: RouteInfo(title: "Welcome", spec: "Onboarding", icon: .welcome, group: .none, orb: .hero, key: "", phase: 1)
    }
  }
}
