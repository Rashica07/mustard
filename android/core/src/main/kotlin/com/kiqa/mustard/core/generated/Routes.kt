// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.
@file:Suppress("EnumEntryName", "MagicNumber", "MaxLineLength")

package com.kiqa.mustard.core.generated

enum class RouteGroup { main, library, agent, system, none }
enum class OrbPlace { hero, header, bar }

enum class Route(val title: String, val spec: String, val icon: Icon, val group: RouteGroup, val orb: OrbPlace, val phase: Int) {
    home("Home", "Home", Icon.home, RouteGroup.main, OrbPlace.hero, 2),
    chat("Chat", "Conversations", Icon.chat, RouteGroup.main, OrbPlace.header, 2),
    voice("Voice", "Voice interaction", Icon.voice, RouteGroup.main, OrbPlace.hero, 3),
    search("Search", "Search", Icon.search, RouteGroup.main, OrbPlace.bar, 2),
    projects("Projects", "Project workspaces", Icon.projects, RouteGroup.library, OrbPlace.bar, 4),
    goals("Goals", "Not in the spec", Icon.goals, RouteGroup.library, OrbPlace.bar, 4),
    memory("Memory", "Memory centre", Icon.memory, RouteGroup.library, OrbPlace.bar, 4),
    history("History", "Conversation history", Icon.history, RouteGroup.library, OrbPlace.bar, 2),
    activity("Activity", "Agent activity", Icon.activity, RouteGroup.agent, OrbPlace.bar, 6),
    tools("Tools", "Tools and integrations", Icon.tools, RouteGroup.agent, OrbPlace.bar, 6),
    notifications("Notifications", "Notifications", Icon.bell, RouteGroup.agent, OrbPlace.bar, 6),
    settings("Settings", "Settings", Icon.settings, RouteGroup.system, OrbPlace.bar, 1),
    models("Models", "Model selector", Icon.models, RouteGroup.system, OrbPlace.bar, 2),
    privacy("Privacy", "Privacy centre", Icon.privacy, RouteGroup.system, OrbPlace.bar, 2),
    transfer("Import and export", "Import/export", Icon.transfer, RouteGroup.system, OrbPlace.bar, 2),
    backup("Backup", "Backup and recovery", Icon.backup, RouteGroup.system, OrbPlace.bar, 2),
    problems("Problems", "Error centre", Icon.problems, RouteGroup.system, OrbPlace.bar, 2),
    welcome("Welcome", "Onboarding", Icon.welcome, RouteGroup.none, OrbPlace.hero, 1),
    ;

    companion object {
        val tabs = listOf(home, chat, projects, memory)
    }
}
