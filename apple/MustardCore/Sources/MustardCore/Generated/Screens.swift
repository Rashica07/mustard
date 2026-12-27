// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public struct StateCopy: Sendable {
  public let title, body, action, second: String
  public let to: Route?
  public let code: String
}

public struct ScreenCopy: Sendable {
  public let purpose, success, later: String
  public let loading, empty, failure: StateCopy
}

extension Route {
  public var copy: ScreenCopy {
    switch self {
    case .home: ScreenCopy(purpose: "Where you land. Shows the season, starts a chat, and lists what is recent or waiting for you.", success: "Recent chats, things waiting for you, and active projects", later: "",
      loading: StateCopy(title: "Opening your things", body: "Reading what is saved on this device", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Nothing here yet", body: "Your recent chats and anything waiting for your yes will show up here.", action: "Start a chat", second: "", to: .chat, code: ""),
      failure: StateCopy(title: "Your saved data did not open", body: "Nothing was deleted. Try again, or restore a backup if it keeps happening.", action: "Try again", second: "Open Backup", to: .backup, code: "STORE-01"))
    case .chat: ScreenCopy(purpose: "One conversation: read, write, attach, choose the model and what it may know.", success: "Messages with formatting, code, sources, files and tool steps", later: "",
      loading: StateCopy(title: "Opening the chat", body: "Loading messages from this device", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "What are you working on", body: "Write below. You choose which AI answers and what it may see.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "The answer did not arrive", body: "Your message is safe and still in the box. Send it again or pick another model.", action: "Send again", second: "Choose a model", to: .models, code: "AI-03"))
    case .voice: ScreenCopy(purpose: "Talk instead of type. The microphone state is always in view.", success: "A live transcript, the microphone state, and a way back to typing", later: "Voice arrives in Phase 3. The microphone is off and the app has not asked for it.",
      loading: StateCopy(title: "Getting ready to listen", body: "The microphone is still off", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Ready when you are", body: "Hold the button to talk, or turn on continuous listening.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "The microphone is not available", body: "Mustard has no permission to use it, or another app is holding it.", action: "Try again", second: "Type instead", to: .chat, code: "MIC-01"))
    case .search: ScreenCopy(purpose: "Find words across chats, memories, projects and files. Runs on this device only.", success: "Results grouped by kind with the matching words marked", later: "Memories and projects become searchable in Phase 4.",
      loading: StateCopy(title: "Searching", body: "Looking through chats, memories and files", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Search everything you have saved", body: "Results come from this device. Nothing is sent anywhere.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Search is being rebuilt", body: "The index was damaged. Your chats and files are fine. This takes a minute.", action: "Try again", second: "See Problems", to: .problems, code: "FIND-01"))
    case .projects: ScreenCopy(purpose: "Separate spaces with their own instructions, files, chats and memory.", success: "Projects with their open tasks, files and last change", later: "Projects arrive in Phase 4",
      loading: StateCopy(title: "Loading projects", body: "Reading what is saved on this device", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No projects yet", body: "A project keeps its chats, files and memory to itself. Nothing leaks into another one.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Projects did not load", body: "Nothing was deleted. Try again.", action: "Try again", second: "See Problems", to: .problems, code: "STORE-03"))
    case .goals: ScreenCopy(purpose: "Things you want to get to, with the latest news on each one.", success: "Goals being watched with their latest news, finished goals, and areas to start a new one", later: "Goals arrive in Phase 4, with memory",
      loading: StateCopy(title: "Loading goals", body: "Reading what is saved on this device", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No goals yet", body: "A goal is something you want to get to. Mustard keeps the latest news on it here and asks before it does anything about it.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Goals did not load", body: "Nothing was deleted. Try again.", action: "Try again", second: "See Problems", to: .problems, code: "STORE-04"))
    case .memory: ScreenCopy(purpose: "What Mustard knows about you, where it learned it, and what it wants to add.", success: "Suggestions to review, then memories by file with their source", later: "Memory arrives in Phase 4. This is how the folder will be laid out.",
      loading: StateCopy(title: "Reading your memory folder", body: "Checking the files for changes", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Mustard knows nothing about you yet", body: "Memories are plain files you own. Mustard suggests, you decide.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "The memory folder cannot be read", body: "It may have moved, or Mustard lost permission. No memory was changed.", action: "Try again", second: "See Problems", to: .problems, code: "MEM-01"))
    case .history: ScreenCopy(purpose: "Every chat you have had, newest first, with filters.", success: "Chats grouped by day, with project, model and branch count", later: "",
      loading: StateCopy(title: "Loading your chats", body: "Newest first", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No chats yet", body: "Each chat you start is kept here, on this device.", action: "Start a chat", second: "", to: .chat, code: ""),
      failure: StateCopy(title: "The list did not load", body: "Your chats are still saved. Try again.", action: "Try again", second: "See Problems", to: .problems, code: "STORE-02"))
    case .activity: ScreenCopy(purpose: "What Mustard is doing now, what it did, and what needs your yes.", success: "The running task with its steps, approvals, then finished tasks", later: "Tasks arrive in Phase 6",
      loading: StateCopy(title: "Loading activity", body: "Newest first", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No tracks yet", body: "Every task leaves a trail here: what it did, what it touched, and what you allowed.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "The task stopped", body: "It failed at step 3 and changed nothing after that. You can see each step.", action: "Run again", second: "See Problems", to: .problems, code: "RUN-04"))
    case .tools: ScreenCopy(purpose: "What Mustard may use, and whether it must ask first.", success: "Each tool with its state and a choice: allow, ask first, off", later: "Tools arrive in Phase 6",
      loading: StateCopy(title: "Checking your tools", body: "Asking each one if it is available", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No tools are switched on", body: "Mustard can only talk until you allow more. You decide per tool.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "One tool stopped answering", body: "The others still work. It was switched off so nothing runs by surprise.", action: "Try again", second: "See Problems", to: .problems, code: "TOOL-02"))
    case .notifications: ScreenCopy(purpose: "Finished tasks, requests for your yes, and important failures. Nothing else.", success: "Notifications by day, with quiet hours at the side", later: "Notifications arrive in Phase 6. The app has not asked for permission.",
      loading: StateCopy(title: "Loading notifications", body: "Newest first", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "All quiet", body: "You will only hear from Mustard when a task ends, needs your yes, or fails.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Notifications are blocked", body: "The system does not let Mustard send any. You can still read them here.", action: "Try again", second: "Open Settings", to: .settings, code: "NOTE-01"))
    case .settings: ScreenCopy(purpose: "Appearance, season, text size and the way into every other control.", success: "Working controls for theme, text size, season, sounds and motion", later: "",
      loading: StateCopy(title: "Loading settings", body: "Reading your choices", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Default settings", body: "You have not changed anything yet.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Your change was not saved", body: "The old setting is still in use. Try again.", action: "Try again", second: "See Problems", to: .problems, code: "SET-01"))
    case .models: ScreenCopy(purpose: "Which AI answers. Shows what each can do and where your text goes.", success: "Models by provider, what they can do, and whether text leaves the device", later: "",
      loading: StateCopy(title: "Asking which models are available", body: "Checking each provider", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No AI is connected", body: "Connect a provider and its models appear here.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "OmniRoute did not answer", body: "It may not be running on your Mac. Other providers still work.", action: "Try again", second: "See Problems", to: .problems, code: "AI-01"))
    case .privacy: ScreenCopy(purpose: "What stays on the device, what leaves it, and how to delete it.", success: "A table of who gets what, permissions, and delete controls", later: "",
      loading: StateCopy(title: "Checking what is shared", body: "Reading your permissions", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "You decide what leaves", body: "Your words go only to the AI you pick. Sync is off and Mustard sends no statistics.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Deleting did not finish", body: "Some files were in use. What is left is listed below and can be deleted again.", action: "Try again", second: "See Problems", to: .problems, code: "PRIV-02"))
    case .transfer: ScreenCopy(purpose: "Bring in ChatGPT and Muse history, and take your own data out.", success: "What was found in the file, what will be added, and past imports", later: "Bringing in ChatGPT and Muse history arrives in Phase 4.",
      loading: StateCopy(title: "Reading the file", body: "Nothing is saved until you say so", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Nothing moved in yet", body: "Ask for your export now. ChatGPT and Muse can take a while to prepare it.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "This file could not be read", body: "It is not an export Mustard knows. Nothing was added.", action: "Choose another file", second: "See Problems", to: .problems, code: "IMP-01"))
    case .backup: ScreenCopy(purpose: "Encrypted copies you control, and proof that they can be restored.", success: "The last backup, when it was last tested, and older copies", later: "",
      loading: StateCopy(title: "Making a backup", body: "Encrypting before it is written", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No backup yet", body: "A backup is one encrypted file. Only your recovery code opens it.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "The backup was not finished", body: "There was not enough space. The previous backup is still good.", action: "Try again", second: "See Problems", to: .problems, code: "BACK-02"))
    case .problems: ScreenCopy(purpose: "Everything that went wrong, in plain words, with a way to fix it.", success: "Open problems first, then solved ones, each with a code and a fix", later: "",
      loading: StateCopy(title: "Looking for problems", body: "Checking storage, AI and files", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "No problems", body: "If something fails, it is explained here with what to do next.", action: "", second: "", to: nil, code: ""),
      failure: StateCopy(title: "The problem list did not load", body: "Restart the app. If it stays like this, restore a backup.", action: "Try again", second: "Open Backup", to: .backup, code: "LOG-01"))
    case .welcome: ScreenCopy(purpose: "First start: what Mustard is, what it asks for, and how it should look.", success: "Four short steps, then Home", later: "",
      loading: StateCopy(title: "Setting up", body: "Preparing storage on this device", action: "", second: "", to: nil, code: ""),
      empty: StateCopy(title: "Your AI, on your devices", body: "Chats and memory stay with you. You choose which AI answers.", action: "Continue", second: "", to: nil, code: ""),
      failure: StateCopy(title: "Setup did not finish", body: "Mustard could not create its storage. Check that there is free space.", action: "Try again", second: "See Problems", to: .problems, code: "SET-02"))
    }
  }
}

public struct Fact: Sendable {
  public let icon: Icon?
  public let title, body, extra: String
}

/// True statements about the app, shown while a feature is still to come.
public enum Facts {
  public static let memoryFolder: [Fact] = [
    Fact(icon: nil, title: "identity", body: "How Mustard should speak and behave", extra: ""),
    Fact(icon: nil, title: "memory", body: "Profile, preferences, relationships, long-term context", extra: ""),
    Fact(icon: nil, title: "projects", body: "One file per project", extra: ""),
    Fact(icon: nil, title: "workflows", body: "How you like things done", extra: ""),
    Fact(icon: nil, title: "capabilities", body: "What Mustard is able to do", extra: ""),
    Fact(icon: nil, title: "privacy", body: "What it must never store or share", extra: ""),
    Fact(icon: nil, title: "system", body: "Kept by the app", extra: ""),
  ]
  public static let projectParts: [Fact] = [
    Fact(icon: .edit, title: "Instructions", body: "How to work in this project", extra: ""),
    Fact(icon: .document, title: "Files", body: "Only this project sees them", extra: ""),
    Fact(icon: .chat, title: "Chats", body: "Grouped, never mixed", extra: ""),
    Fact(icon: .memory, title: "Memory", body: "Facts and decisions", extra: ""),
    Fact(icon: .check, title: "Tasks", body: "What is still open", extra: ""),
    Fact(icon: .lock, title: "Permissions", body: "What tools may do here", extra: ""),
  ]
  public static let goalParts: [Fact] = [
    Fact(icon: .check, title: "What done looks like", body: "So it is clear when to stop", extra: ""),
    Fact(icon: .activity, title: "Latest news", body: "A short line on where it stands", extra: ""),
    Fact(icon: .memory, title: "What it knows", body: "Facts from your chats", extra: ""),
    Fact(icon: .bell, title: "When to look again", body: "Daily, weekly or never", extra: ""),
    Fact(icon: .lock, title: "What it may do", body: "Nothing without your yes", extra: ""),
  ]
  public static let goalAreas: [Fact] = [
    Fact(icon: .heart, title: "Health", body: "", extra: ""),
    Fact(icon: .home, title: "Home", body: "", extra: ""),
    Fact(icon: .learn, title: "Learning", body: "", extra: ""),
    Fact(icon: .money, title: "Money", body: "", extra: ""),
    Fact(icon: .people, title: "People", body: "", extra: ""),
    Fact(icon: .projects, title: "Work", body: "", extra: ""),
  ]
  public static let tools: [Fact] = [
    Fact(icon: .folder, title: "Files", body: "Reads and writes only folders you pick", extra: "ask"),
    Fact(icon: .globe, title: "Web", body: "Looks things up and reads pages", extra: "ask"),
    Fact(icon: .computer, title: "Claude Code", body: "Starts and follows coding sessions", extra: "ask"),
    Fact(icon: .tools, title: "MCP connections", body: "Other apps you connect yourself", extra: "ask"),
    Fact(icon: .bell, title: "Reminders", body: "Tasks at a set time", extra: "ask"),
  ]
  public static let providers: [Fact] = [
    Fact(icon: nil, title: "OmniRoute", body: "Runs on your Mac and passes text to free providers", extra: "Leaves your device"),
    Fact(icon: nil, title: "Gemini", body: "Google's free models, directly", extra: "Leaves your device"),
    Fact(icon: nil, title: "Apple on this Mac", body: "Small model built into macOS", extra: "Stays on this Mac"),
  ]
  public static let privacyRows: [Fact] = [
    Fact(icon: .chat, title: "Chats", body: "This device", extra: "Nobody"),
    Fact(icon: .memory, title: "Memory", body: "This device", extra: "Nobody"),
    Fact(icon: .voice, title: "Voice", body: "Not recorded", extra: "Nobody"),
    Fact(icon: .activity, title: "Statistics", body: "Not collected", extra: "Nobody"),
  ]
  public static let permissions: [Fact] = [
    Fact(icon: .voice, title: "Microphone", body: "Not asked", extra: ""),
    Fact(icon: .folder, title: "Files", body: "Only what you pick", extra: ""),
    Fact(icon: .bell, title: "Notifications", body: "Not asked", extra: ""),
    Fact(icon: .globe, title: "Network", body: "Only to your AI", extra: ""),
  ]
  public static let exports: [Fact] = [
    Fact(icon: nil, title: "ChatGPT", body: "Settings, Data controls, Export data. A link arrives by email.", extra: ""),
    Fact(icon: nil, title: "Muse", body: "Settings, Data controls, Download your Muse data.", extra: ""),
  ]
  public static let backupSteps: [Fact] = [
    Fact(icon: .lock, title: "Encrypted first", body: "Nothing readable is ever written", extra: ""),
    Fact(icon: .document, title: "One file", body: "Keep it where you like", extra: ""),
    Fact(icon: .check, title: "Tested", body: "A backup counts once it has been opened again", extra: ""),
  ]
  public static let problemKinds: [Fact] = [
    Fact(icon: nil, title: "STORE", body: "Saved data", extra: ""),
    Fact(icon: nil, title: "AI", body: "AI connection", extra: ""),
    Fact(icon: nil, title: "MEM", body: "Memory files", extra: ""),
    Fact(icon: nil, title: "RUN", body: "Tasks and tools", extra: ""),
  ]
  public static let welcomeSteps: [Fact] = [
    Fact(icon: .lock, title: "Your AI, on your devices", body: "Chats and memory stay with you. You choose which AI answers.", extra: ""),
    Fact(icon: .privacy, title: "It asks before it acts", body: "Reading is one thing. Changing, sending or deleting needs your yes, every time.", extra: ""),
    Fact(icon: .welcome, title: "It follows the season", body: "The landscape and the crystal change through the year. Pick one yourself if you prefer.", extra: ""),
    Fact(icon: .edit, title: "Choose who answers", body: "Connect a free AI when you are ready. Until then, your words stay on this device.", extra: ""),
  ]
}
