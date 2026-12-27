package com.kiqa.mustard.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Facts
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.copy

@Composable fun HistoryScreen(app: AppModel) {
    val copy = Route.history.copy
    var filter by rememberSaveable { mutableStateOf(0) }
    var managing by rememberSaveable { mutableStateOf<String?>(null) }
    var title by rememberSaveable { mutableStateOf("") }
    var deleting by rememberSaveable { mutableStateOf(false) }
    Page(app, Route.history, { IconButton(Icon.plus, "New chat") { app.newChat() } }) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(6) }
            ScreenPhase.empty -> EmptyBlock("history", copy.empty, app.later(Route.history)) { ActionButton(copy.empty.action, Icon.chat, Kind.primary) { app.newChat() } }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); GhostRows(3) }
            ScreenPhase.success -> {
                Choice("Show", listOf(0 to "All", 1 to "In a project", 2 to "Branched"), filter) { filter = it }
                val rows = app.chatRows.filter { filter == 0 || if (filter == 1) it.project.isNotEmpty() else it.branches > 1 }
                rows.groupBy { it.day }.forEach { (day, chats) ->
                    Section(day, if (chats.size == 1) "1 chat" else "${chats.size} chats") {
                        RowList(chats, { app.openChat(it.id) }) { c ->
                            Body(c.`when`) {
                                T(c.title, medium = true)
                                T(c.excerpt, Type.small, LocalLook.current.soft, lines = 1)
                                Buttons(Modifier.padding(top = 5.dp)) { if (c.project.isNotEmpty()) Tag(c.project); Tag(c.model); if (c.branches > 1) Tag("${c.branches} branches") }
                            }
                            if (app.preview == null) IconButton(Icon.more, "Rename or delete ${c.title}", quiet = true) { managing = c.id; title = c.title; deleting = false }
                        }
                        managing?.let { id ->
                            if (chats.any { it.id == id }) Column(Modifier.fillMaxWidth().panel(border = LocalLook.current.edge).padding(16.dp), Arrangement.spacedBy(12.dp)) {
                                if (deleting) {
                                    T("Delete this chat? Its messages, files and every branch go with it. This cannot be undone.")
                                    ActionButton("Delete", Icon.trash, Kind.danger, Modifier.fillMaxWidth()) { app.session.delete(id); managing = null }
                                } else {
                                    Field("Name of the chat", title) { title = it }
                                    ActionButton("Rename", Icon.edit, Kind.primary, Modifier.fillMaxWidth()) { app.session.rename(id, title); managing = null }
                                    ActionButton("Delete this chat", Icon.trash, Kind.danger, Modifier.fillMaxWidth()) { deleting = true }
                                }
                                ActionButton("Cancel", modifier = Modifier.fillMaxWidth()) { managing = null }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable fun MemoryScreen(app: AppModel) {
    val copy = Route.memory.copy
    val ok = app.phase == ScreenPhase.success
    Page(app, Route.memory, if (ok) ({ IconButton(Icon.folder, "Open the folder") { app.inert() } }) else null) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(5) }
            ScreenPhase.empty -> { EmptyBlock("memory", copy.empty, app.later(Route.memory)); Folder() }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); Folder() }
            ScreenPhase.success -> { Proposals(app, app.samples!!.proposed); Saved(app, app.samples!!.memories) }
        }
    }
}

@Composable private fun Folder() = Section("mustard-knowledge", "Plain files") { RowList(Facts.memoryFolder) { Info(Icon.folder, it.title, it.body) } }

@Composable private fun Proposals(app: AppModel, all: List<Proposal>) {
    val look = LocalLook.current
    var decided by rememberSaveable { mutableStateOf(listOf<String>()) }
    val open = all.filter { it.id !in decided }
    Section("To check", if (open.isEmpty()) "All done" else "${open.size} suggested") {
        if (open.isEmpty()) T("Nothing is waiting. New suggestions appear after a chat goes quiet.", color = look.soft)
        open.forEach { p ->
            Column(Modifier.fillMaxWidth().panel().padding(start = 16.dp, end = 16.dp, top = 14.dp, bottom = 12.dp), Arrangement.spacedBy(4.dp)) {
                if (p.old.isNotEmpty()) T(p.old, color = look.faint, struck = true, modifier = Modifier.semantics { contentDescription = "Saved now: ${p.old}" })
                T(p.text, medium = true)
                T("${p.why}. From “${p.source}”", Type.small, look.soft)
                Row(Modifier.fillMaxWidth().padding(top = 8.dp), Arrangement.spacedBy(4.dp), Alignment.CenterVertically) {
                    ActionButton("Keep", Icon.check, modifier = Modifier.weight(1f)) { decided = decided + p.id }
                    IconButton(Icon.edit, "Change the words: ${p.text}") { app.inert() }
                    IconButton(Icon.trash, "Do not save: ${p.text}") { decided = decided + p.id }
                }
            }
        }
    }
}

@Composable private fun Saved(app: AppModel, all: List<MemoryRow>) {
    var area by rememberSaveable { mutableStateOf("") }
    val rows = all.filter { area.isEmpty() || it.area == area }
    Section("What Mustard knows", "${rows.size} entries") {
        Choice("Folder", listOf("" to "Everything") + all.map { it.area }.distinct().map { it to it }, area) { area = it }
        RowList(rows) { m ->
            Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) { T(m.text, medium = true); T("${m.source} · ${m.`when`}", Type.small, LocalLook.current.faint); Box(Modifier.padding(top = 3.dp)) { Tag(m.area) } }
            IconButton(Icon.more, "Edit, history or delete: ${m.text}", quiet = true) { app.inert() }
        }
    }
}

@Composable fun ProjectsScreen(app: AppModel) {
    val copy = Route.projects.copy
    val ok = app.phase == ScreenPhase.success
    Page(app, Route.projects, if (ok) ({ IconButton(Icon.plus, "New project") { app.inert() } }) else null) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostCards(3) }
            ScreenPhase.empty -> { EmptyBlock("projects", copy.empty, app.later(Route.projects)); Section("What a project holds") { EvenGrid(Facts.projectParts, listOf(3, 2, 1), 210.dp, 24.dp, 0.dp) { f, m -> FactCell(f.icon, f.title, f.body, m) } } }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); GhostCards(2) }
            ScreenPhase.success -> Workspace(app, app.samples!!.projects)
        }
    }
}

@Composable private fun Workspace(app: AppModel, all: List<ProjectRow>) {
    val look = LocalLook.current
    var chosen by rememberSaveable { mutableStateOf("p1") }
    val p = all.find { it.id == chosen } ?: all[0]
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(4.dp)) {
        all.forEach { x ->
            val on = x.id == p.id
            Row(Modifier.fillMaxWidth().clip(PixelShape()).background(if (on) look.raised else Color.Transparent).selectable(on, role = Role.RadioButton) { chosen = x.id }.heightIn(min = 56.dp).padding(horizontal = 14.dp, vertical = 8.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                LitPixel(on = on); Words(x.name, x.changed, Modifier.weight(1f), below = look.faint); if (x.open > 0) T("${x.open} open", Type.caption, look.soft)
            }
        }
    }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) { T(p.name, Type.head, heading = true); T(p.about, color = look.soft) }
        Column(Modifier.semantics(mergeDescendants = true) { contentDescription = "${p.done} of ${p.done + p.open} tasks done" }, Arrangement.spacedBy(8.dp)) {
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(3.dp)) { repeat(p.done + p.open) { Box(Modifier.weight(1f).height(8.dp).background(if (it < p.done) look.text else look.line)) } }
            T("${p.done} of ${p.done + p.open} tasks done", Type.small, look.soft, Modifier.decoration())
        }
        val rows = listOf(Triple(Icon.check, "Tasks", "${p.open} open"), Triple(Icon.chat, "Chats", "${p.chats}"), Triple(Icon.document, "Files", "${p.files}"), Triple(Icon.memory, "Memory", "Only here"), Triple(Icon.edit, "Instructions", "Written by you"), Triple(Icon.lock, "Permissions", "Asks first"))
        RowList(rows, { app.inert() }) { r -> Info(r.first, r.second, note = r.third, next = true) }
        ActionButton("Start a chat in ${p.name}", Icon.chat, Kind.primary, Modifier.fillMaxWidth()) { app.newChat() }
    }
}

@Composable fun SearchScreen(app: AppModel) {
    val look = LocalLook.current
    val copy = Route.search.copy
    val focus = remember { FocusRequester() }
    val keys = LocalFocusManager.current
    var words by rememberSaveable(app.preview) { mutableStateOf(if (app.preview == ScreenPhase.success) app.samples?.query ?: "" else "") }
    var kind by rememberSaveable { mutableStateOf("") }
    LaunchedEffect(app.focusSearch) { if (app.focusSearch > 0) { focus.requestFocus(); app.focusSearch = 0 } }
    Page(app, Route.search) {
        Row(Modifier.fillMaxWidth().panel(border = look.edge).heightIn(min = 52.dp).padding(start = 16.dp, end = 2.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            PixelIcon(Icon.search, look.soft)
            BasicTextField(
                words, { words = it }, Modifier.weight(1f).focusRequester(focus).semantics { contentDescription = "Search" }, textStyle = style(Type.body).copy(color = look.text), singleLine = true, cursorBrush = SolidColor(look.accent),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search), keyboardActions = KeyboardActions(onSearch = { keys.clearFocus() }),
                decorationBox = { field -> Box(Modifier.heightIn(min = 48.dp), Alignment.CenterStart) { if (words.isEmpty()) T(if (largeText()) "Search" else "Chats, memories and files", color = look.faint, lines = 1, modifier = Modifier.decoration()); field() } },
            )
            if (words.isNotEmpty()) IconButton(Icon.close, "Clear", quiet = true) { words = "" }
        }
        if (app.preview == null) {
            if (words.isEmpty()) EmptyBlock("search", copy.empty, app.later(Route.search)) else LiveSearch(app, words, kind) { kind = it }
        } else when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(4) }
            ScreenPhase.empty -> EmptyBlock("search", copy.empty, app.later(Route.search))
            ScreenPhase.failure -> TroubleBlock(app, copy.failure)
            ScreenPhase.success -> {
                val found = app.samples!!.hits.filter { h -> words.isEmpty() || InlineText.mark(h.text + " " + h.title, words).any { it.bold } }
                Choice("Look in", listOf("" to "All", "chat" to "Chats", "memory" to "Memory", "document" to "Files"), kind) { kind = it }
                val hits = found.filter { kind.isEmpty() || it.kind.name == kind }
                if (hits.isEmpty()) Words("Nothing found for “$words”", "Try fewer words, or look in everything.")
                hits.groupBy { it.kind }.forEach { (k, rows) ->
                    Section(when (k) { Icon.chat -> "Chats"; Icon.memory -> "Memory"; else -> "Files" }, "${rows.size}") {
                        RowList(rows) { h -> PixelIcon(h.kind, look.soft); Body(h.where) { T(h.title, medium = true); T(marked(h.text, words, look.accent), Type.small, look.soft) } }
                    }
                }
            }
        }
    }
}
