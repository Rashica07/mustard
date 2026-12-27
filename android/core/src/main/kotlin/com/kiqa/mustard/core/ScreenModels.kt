package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.Icon
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** The four states every screen can be in. */
@Suppress("EnumEntryName") enum class ScreenPhase { loading, empty, success, failure }

// What the finished screens show. The shapes come from contracts/design/samples.json, which both apps read.
@Serializable data class ChatRow(val id: String, val title: String, val excerpt: String, val `when`: String, val day: String, val project: String, val model: String, val branches: Int)
@Serializable data class Block(val kind: String, val text: String, val extra: String? = null)
@Serializable data class Message(val id: String, val role: String, val by: String, val `when`: String, val blocks: List<Block>)
@Serializable data class Waiting(val id: String, val icon: Icon, val title: String, val body: String, val action: String)
/** [state] is watching, needs (your yes) or done. */
@Serializable data class GoalRow(val id: String, val title: String, val latest: String, val `when`: String, val state: String)
@Serializable data class ProjectRow(val id: String, val name: String, val about: String, val changed: String, val chats: Int, val files: Int, val open: Int, val done: Int)
@Serializable data class Proposal(val id: String, val text: String, val area: String, val source: String, val `when`: String, val old: String, val why: String)
@Serializable data class MemoryRow(val id: String, val text: String, val area: String, val source: String, val `when`: String)
@Serializable data class Hit(val id: String, val kind: Icon, val title: String, val text: String, val where: String)
@Serializable data class ToolRow(val id: String, val icon: Icon, val name: String, val about: String, val policy: String, val state: String)
@Serializable data class RunStep(val text: String, val state: String, val extra: String)
@Serializable data class Approval(val title: String, val body: String)
@Serializable data class RunNow(val title: String, val project: String, val started: String, val model: String, val steps: List<RunStep>, val approval: Approval)
@Serializable data class RunRow(val id: String, val title: String, val state: String, val `when`: String, val extra: String)
@Serializable data class Notice(val id: String, val icon: Icon, val title: String, val body: String, val `when`: String, val day: String, val unread: Boolean)
@Serializable data class ModelRow(val id: String, val name: String, val provider: String, val about: String, val state: String, val can: List<String>, val local: Boolean, val chosen: Boolean)
@Serializable data class ShareRow(val icon: Icon, val what: String, val place: String, val who: String)
@Serializable data class FoundFile(val file: String, val source: String, val rows: List<List<String>>)
@Serializable data class ImportRow(val name: String, val `when`: String, val extra: String)
@Serializable data class BackupRow(val `when`: String, val size: String, val state: String)
@Serializable data class ProblemRow(val id: String, val code: String, val title: String, val body: String, val `when`: String, val fix: String, val to: String, val open: Boolean)
@Serializable data class Leftover(val icon: Icon, val title: String, val body: String)
@Serializable data class Line(val who: String, val text: String)

/** Invented content for design previews. The type exists in every build, the content only in debug builds. */
@Serializable data class Samples(
    val marker: String,
    val chats: List<ChatRow>,
    val chatTitle: String,
    val chatModel: String,
    val chatContext: List<String>,
    val chatProject: String,
    val chatFiles: String,
    val chatGoes: String,
    val leftovers: List<Leftover>,
    val messages: List<Message>,
    val waiting: List<Waiting>,
    val goals: List<GoalRow>,
    val projects: List<ProjectRow>,
    val proposed: List<Proposal>,
    val memories: List<MemoryRow>,
    val query: String,
    val hits: List<Hit>,
    val tools: List<ToolRow>,
    val run: RunNow,
    val runs: List<RunRow>,
    val notices: List<Notice>,
    val models: List<ModelRow>,
    val shares: List<ShareRow>,
    val found: FoundFile,
    val imports: List<ImportRow>,
    val backups: List<BackupRow>,
    val problems: List<ProblemRow>,
    val transcript: List<Line>,
) {
    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun read(text: String): Samples = json.decodeFromString(serializer(), text)
    }
}
