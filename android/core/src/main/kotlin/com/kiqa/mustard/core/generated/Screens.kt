// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.
@file:Suppress("EnumEntryName", "MagicNumber", "MaxLineLength")

package com.kiqa.mustard.core.generated

data class StateCopy(val title: String, val body: String, val action: String, val second: String, val to: Route?, val code: String)

data class ScreenCopy(val purpose: String, val success: String, val later: String, val loading: StateCopy, val empty: StateCopy, val failure: StateCopy)

val Route.copy: ScreenCopy get() = copies.getValue(this)

private val copies: Map<Route, ScreenCopy> = mapOf(
    Route.home to ScreenCopy(
        "Where you land. Shows the season, starts a chat, and lists what is recent or waiting for you.",
        "Recent chats, things waiting for you, and active projects",
        "",
        StateCopy("Opening your things", "Reading what is saved on this device", "", "", null, ""),
        StateCopy("Nothing here yet", "Your recent chats and anything waiting for your yes will show up here.", "Start a chat", "", Route.chat, ""),
        StateCopy("Your saved data did not open", "Nothing was deleted. Try again, or restore a backup if it keeps happening.", "Try again", "Open Backup", Route.backup, "STORE-01"),
    ),
    Route.chat to ScreenCopy(
        "One conversation: read, write, attach, choose the model and what it may know.",
        "Messages with formatting, code, sources, files and tool steps",
        "",
        StateCopy("Opening the chat", "Loading messages from this device", "", "", null, ""),
        StateCopy("What are you working on", "Write below. You choose which AI answers and what it may see.", "", "", null, ""),
        StateCopy("The answer did not arrive", "Your message is safe and still in the box. Send it again or pick another model.", "Send again", "Choose a model", Route.models, "AI-03"),
    ),
    Route.voice to ScreenCopy(
        "Talk instead of type. The microphone state is always in view.",
        "A live transcript, the microphone state, and a way back to typing",
        "Voice arrives in Phase 3. The microphone is off and the app has not asked for it.",
        StateCopy("Getting ready to listen", "The microphone is still off", "", "", null, ""),
        StateCopy("Ready when you are", "Hold the button to talk, or turn on continuous listening.", "", "", null, ""),
        StateCopy("The microphone is not available", "Mustard has no permission to use it, or another app is holding it.", "Try again", "Type instead", Route.chat, "MIC-01"),
    ),
    Route.search to ScreenCopy(
        "Find words across chats, memories, projects and files. Runs on this device only.",
        "Results grouped by kind with the matching words marked",
        "Memories and projects become searchable in Phase 4.",
        StateCopy("Searching", "Looking through chats, memories and files", "", "", null, ""),
        StateCopy("Search everything you have saved", "Results come from this device. Nothing is sent anywhere.", "", "", null, ""),
        StateCopy("Search is being rebuilt", "The index was damaged. Your chats and files are fine. This takes a minute.", "Try again", "See Problems", Route.problems, "FIND-01"),
    ),
    Route.projects to ScreenCopy(
        "Separate spaces with their own instructions, files, chats and memory.",
        "Projects with their open tasks, files and last change",
        "Projects arrive in Phase 4",
        StateCopy("Loading projects", "Reading what is saved on this device", "", "", null, ""),
        StateCopy("No projects yet", "A project keeps its chats, files and memory to itself. Nothing leaks into another one.", "", "", null, ""),
        StateCopy("Projects did not load", "Nothing was deleted. Try again.", "Try again", "See Problems", Route.problems, "STORE-03"),
    ),
    Route.goals to ScreenCopy(
        "Things you want to get to, with the latest news on each one.",
        "Goals being watched with their latest news, finished goals, and areas to start a new one",
        "Goals arrive in Phase 4, with memory",
        StateCopy("Loading goals", "Reading what is saved on this device", "", "", null, ""),
        StateCopy("No goals yet", "A goal is something you want to get to. Mustard keeps the latest news on it here and asks before it does anything about it.", "", "", null, ""),
        StateCopy("Goals did not load", "Nothing was deleted. Try again.", "Try again", "See Problems", Route.problems, "STORE-04"),
    ),
    Route.memory to ScreenCopy(
        "What Mustard knows about you, where it learned it, and what it wants to add.",
        "Suggestions to review, then memories by file with their source",
        "Memory arrives in Phase 4. This is how the folder will be laid out.",
        StateCopy("Reading your memory folder", "Checking the files for changes", "", "", null, ""),
        StateCopy("Mustard knows nothing about you yet", "Memories are plain files you own. Mustard suggests, you decide.", "", "", null, ""),
        StateCopy("The memory folder cannot be read", "It may have moved, or Mustard lost permission. No memory was changed.", "Try again", "See Problems", Route.problems, "MEM-01"),
    ),
    Route.history to ScreenCopy(
        "Every chat you have had, newest first, with filters.",
        "Chats grouped by day, with project, model and branch count",
        "",
        StateCopy("Loading your chats", "Newest first", "", "", null, ""),
        StateCopy("No chats yet", "Each chat you start is kept here, on this device.", "Start a chat", "", Route.chat, ""),
        StateCopy("The list did not load", "Your chats are still saved. Try again.", "Try again", "See Problems", Route.problems, "STORE-02"),
    ),
    Route.activity to ScreenCopy(
        "What Mustard is doing now, what it did, and what needs your yes.",
        "The running task with its steps, approvals, then finished tasks",
        "Tasks arrive in Phase 6",
        StateCopy("Loading activity", "Newest first", "", "", null, ""),
        StateCopy("No tracks yet", "Every task leaves a trail here: what it did, what it touched, and what you allowed.", "", "", null, ""),
        StateCopy("The task stopped", "It failed at step 3 and changed nothing after that. You can see each step.", "Run again", "See Problems", Route.problems, "RUN-04"),
    ),
    Route.tools to ScreenCopy(
        "What Mustard may use, and whether it must ask first.",
        "Each tool with its state and a choice: allow, ask first, off",
        "Tools arrive in Phase 6",
        StateCopy("Checking your tools", "Asking each one if it is available", "", "", null, ""),
        StateCopy("No tools are switched on", "Mustard can only talk until you allow more. You decide per tool.", "", "", null, ""),
        StateCopy("One tool stopped answering", "The others still work. It was switched off so nothing runs by surprise.", "Try again", "See Problems", Route.problems, "TOOL-02"),
    ),
    Route.notifications to ScreenCopy(
        "Finished tasks, requests for your yes, and important failures. Nothing else.",
        "Notifications by day, with quiet hours at the side",
        "Notifications arrive in Phase 6. The app has not asked for permission.",
        StateCopy("Loading notifications", "Newest first", "", "", null, ""),
        StateCopy("All quiet", "You will only hear from Mustard when a task ends, needs your yes, or fails.", "", "", null, ""),
        StateCopy("Notifications are blocked", "The system does not let Mustard send any. You can still read them here.", "Try again", "Open Settings", Route.settings, "NOTE-01"),
    ),
    Route.settings to ScreenCopy(
        "Appearance, season, text size and the way into every other control.",
        "Working controls for theme, text size, season, sounds and motion",
        "",
        StateCopy("Loading settings", "Reading your choices", "", "", null, ""),
        StateCopy("Default settings", "You have not changed anything yet.", "", "", null, ""),
        StateCopy("Your change was not saved", "The old setting is still in use. Try again.", "Try again", "See Problems", Route.problems, "SET-01"),
    ),
    Route.models to ScreenCopy(
        "Which AI answers. Shows what each can do and where your text goes.",
        "Models by provider, what they can do, and whether text leaves the device",
        "",
        StateCopy("Asking which models are available", "Checking each provider", "", "", null, ""),
        StateCopy("No AI is connected", "Connect a provider and its models appear here.", "", "", null, ""),
        StateCopy("OmniRoute did not answer", "It may not be running on your Mac. Other providers still work.", "Try again", "See Problems", Route.problems, "AI-01"),
    ),
    Route.privacy to ScreenCopy(
        "What stays on the device, what leaves it, and how to delete it.",
        "A table of who gets what, permissions, and delete controls",
        "",
        StateCopy("Checking what is shared", "Reading your permissions", "", "", null, ""),
        StateCopy("You decide what leaves", "Your words go only to the AI you pick. Sync is off and Mustard sends no statistics.", "", "", null, ""),
        StateCopy("Deleting did not finish", "Some files were in use. What is left is listed below and can be deleted again.", "Try again", "See Problems", Route.problems, "PRIV-02"),
    ),
    Route.transfer to ScreenCopy(
        "Bring in ChatGPT and Muse history, and take your own data out.",
        "What was found in the file, what will be added, and past imports",
        "Bringing in ChatGPT and Muse history arrives in Phase 4.",
        StateCopy("Reading the file", "Nothing is saved until you say so", "", "", null, ""),
        StateCopy("Nothing moved in yet", "Ask for your export now. ChatGPT and Muse can take a while to prepare it.", "", "", null, ""),
        StateCopy("This file could not be read", "It is not an export Mustard knows. Nothing was added.", "Choose another file", "See Problems", Route.problems, "IMP-01"),
    ),
    Route.backup to ScreenCopy(
        "Encrypted copies you control, and proof that they can be restored.",
        "The last backup, when it was last tested, and older copies",
        "",
        StateCopy("Making a backup", "Encrypting before it is written", "", "", null, ""),
        StateCopy("No backup yet", "A backup is one encrypted file. Only your recovery code opens it.", "", "", null, ""),
        StateCopy("The backup was not finished", "There was not enough space. The previous backup is still good.", "Try again", "See Problems", Route.problems, "BACK-02"),
    ),
    Route.problems to ScreenCopy(
        "Everything that went wrong, in plain words, with a way to fix it.",
        "Open problems first, then solved ones, each with a code and a fix",
        "",
        StateCopy("Looking for problems", "Checking storage, AI and files", "", "", null, ""),
        StateCopy("No problems", "If something fails, it is explained here with what to do next.", "", "", null, ""),
        StateCopy("The problem list did not load", "Restart the app. If it stays like this, restore a backup.", "Try again", "Open Backup", Route.backup, "LOG-01"),
    ),
    Route.welcome to ScreenCopy(
        "First start: what Mustard is, what it asks for, and how it should look.",
        "Four short steps, then Home",
        "",
        StateCopy("Setting up", "Preparing storage on this device", "", "", null, ""),
        StateCopy("Your AI, on your devices", "Chats and memory stay with you. You choose which AI answers.", "Continue", "", null, ""),
        StateCopy("Setup did not finish", "Mustard could not create its storage. Check that there is free space.", "Try again", "See Problems", Route.problems, "SET-02"),
    ),
)

data class Fact(val icon: Icon?, val title: String, val body: String, val extra: String)

/** True statements about the app, shown while a feature is still to come. */
object Facts {
    val memoryFolder = listOf(
        Fact(null, "identity", "How Mustard should speak and behave", ""),
        Fact(null, "memory", "Profile, preferences, relationships, long-term context", ""),
        Fact(null, "projects", "One file per project", ""),
        Fact(null, "workflows", "How you like things done", ""),
        Fact(null, "capabilities", "What Mustard is able to do", ""),
        Fact(null, "privacy", "What it must never store or share", ""),
        Fact(null, "system", "Kept by the app", ""),
    )
    val projectParts = listOf(
        Fact(Icon.edit, "Instructions", "How to work in this project", ""),
        Fact(Icon.document, "Files", "Only this project sees them", ""),
        Fact(Icon.chat, "Chats", "Grouped, never mixed", ""),
        Fact(Icon.memory, "Memory", "Facts and decisions", ""),
        Fact(Icon.check, "Tasks", "What is still open", ""),
        Fact(Icon.lock, "Permissions", "What tools may do here", ""),
    )
    val goalParts = listOf(
        Fact(Icon.check, "What done looks like", "So it is clear when to stop", ""),
        Fact(Icon.activity, "Latest news", "A short line on where it stands", ""),
        Fact(Icon.memory, "What it knows", "Facts from your chats", ""),
        Fact(Icon.bell, "When to look again", "Daily, weekly or never", ""),
        Fact(Icon.lock, "What it may do", "Nothing without your yes", ""),
    )
    val goalAreas = listOf(
        Fact(Icon.heart, "Health", "", ""),
        Fact(Icon.home, "Home", "", ""),
        Fact(Icon.learn, "Learning", "", ""),
        Fact(Icon.money, "Money", "", ""),
        Fact(Icon.people, "People", "", ""),
        Fact(Icon.projects, "Work", "", ""),
    )
    val tools = listOf(
        Fact(Icon.folder, "Files", "Reads and writes only folders you pick", "ask"),
        Fact(Icon.globe, "Web", "Looks things up and reads pages", "ask"),
        Fact(Icon.computer, "Claude Code", "Starts and follows coding sessions", "ask"),
        Fact(Icon.tools, "MCP connections", "Other apps you connect yourself", "ask"),
        Fact(Icon.bell, "Reminders", "Tasks at a set time", "ask"),
    )
    val providers = listOf(
        Fact(null, "OmniRoute", "Runs on your Mac and passes text to free providers", "Leaves your device"),
        Fact(null, "Gemini", "Google's free models, directly", "Leaves your device"),
        Fact(null, "Apple on this Mac", "Small model built into macOS", "Stays on this Mac"),
    )
    val privacyRows = listOf(
        Fact(Icon.chat, "Chats", "This device", "Nobody"),
        Fact(Icon.memory, "Memory", "This device", "Nobody"),
        Fact(Icon.voice, "Voice", "Not recorded", "Nobody"),
        Fact(Icon.activity, "Statistics", "Not collected", "Nobody"),
    )
    val permissions = listOf(
        Fact(Icon.voice, "Microphone", "Not asked", ""),
        Fact(Icon.folder, "Files", "Only what you pick", ""),
        Fact(Icon.bell, "Notifications", "Not asked", ""),
        Fact(Icon.globe, "Network", "Only to your AI", ""),
    )
    val exports = listOf(
        Fact(null, "ChatGPT", "Settings, Data controls, Export data. A link arrives by email.", ""),
        Fact(null, "Muse", "Settings, Data controls, Download your Muse data.", ""),
    )
    val backupSteps = listOf(
        Fact(Icon.lock, "Encrypted first", "Nothing readable is ever written", ""),
        Fact(Icon.document, "One file", "Keep it where you like", ""),
        Fact(Icon.check, "Tested", "A backup counts once it has been opened again", ""),
    )
    val problemKinds = listOf(
        Fact(null, "STORE", "Saved data", ""),
        Fact(null, "AI", "AI connection", ""),
        Fact(null, "MEM", "Memory files", ""),
        Fact(null, "RUN", "Tasks and tools", ""),
    )
    val welcomeSteps = listOf(
        Fact(Icon.lock, "Your AI, on your devices", "Chats and memory stay with you. You choose which AI answers.", ""),
        Fact(Icon.privacy, "It asks before it acts", "Reading is one thing. Changing, sending or deleting needs your yes, every time.", ""),
        Fact(Icon.welcome, "It follows the season", "The landscape and the crystal change through the year. Pick one yourself if you prefer.", ""),
        Fact(Icon.edit, "Choose who answers", "Connect a free AI when you are ready. Until then, your words stay on this device.", ""),
    )
}
