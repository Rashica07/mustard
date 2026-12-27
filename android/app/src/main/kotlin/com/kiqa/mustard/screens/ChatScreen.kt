package com.kiqa.mustard.screens

import android.content.ClipData
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalClipboard
import androidx.compose.ui.platform.toClipEntry
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.ui.text.style.TextAlign
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Tokens
import com.kiqa.mustard.core.generated.copy
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlin.math.max
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.font.FontWeight
import com.kiqa.mustard.core.data.ReplyState
import com.kiqa.mustard.core.data.StoredMessage
import com.kiqa.mustard.core.generated.errorCopies

@Composable fun ChatScreen(app: AppModel) {
    val look = LocalLook.current
    val copy = Route.chat.copy
    val s = if (app.preview == null || app.phase == ScreenPhase.empty) null else app.samples
    val session = app.session
    val scroll = rememberScrollState()
    // A real chat follows the newest words.
    val newest = if (app.preview == null) session.messages.lastOrNull() else null
    LaunchedEffect(session.open, session.messages.size, newest?.body?.length) { if (newest != null) scroll.scrollTo(snapshotFlow { scroll.maxValue }.first { it < Int.MAX_VALUE }) }
    // A chat opens at its newest message. An empty one opens at the top, whatever was here before.
    LaunchedEffect(app.phase) { if (app.preview != null) if (app.phase == ScreenPhase.success || app.phase == ScreenPhase.failure) scroll.scrollTo(snapshotFlow { scroll.maxValue }.first { it in 1 until Int.MAX_VALUE }) else scroll.scrollTo(0) }

    // The keyboard and a phone on its side leave a low window. The header then takes one line, so the messages keep their room.
    BoxWithConstraints(Modifier.fillMaxSize()) {
    // Large text needs the room as much as a low window does.
    val tall = maxHeight >= Tokens.Layout.tallChatAbove.dp * max(1f, fontScale())
    Column(Modifier.fillMaxSize()) {
        if (tall) Crown(app, s) else TitleLine(app, s)
        Hairline()
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(scroll), horizontalAlignment = Alignment.CenterHorizontally) {
            Column(Modifier.widthIn(max = PageWidth).fillMaxWidth().padding(horizontal = Tokens.Layout.gutter.dp, vertical = 20.dp), Arrangement.spacedBy(24.dp)) {
                when (app.phase) {
                    ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostChat() }
                    ScreenPhase.empty -> Starters(app)
                    ScreenPhase.failure -> { s?.messages?.take(2)?.forEach { MessageView(app, it) }; TroubleBlock(app, copy.failure) }
                    ScreenPhase.success -> if (app.preview == null) session.messages.forEach { m -> key(m.id) { MessageView(app, app.shownMessage(m), m) } } else s?.messages?.forEach { MessageView(app, it) }
                }
            }
        }
        Composer(app, Modifier.align(Alignment.CenterHorizontally).widthIn(max = PageWidth).padding(start = 12.dp, end = 12.dp, bottom = 10.dp + LocalFloor.current), if (app.phase == ScreenPhase.empty) "Write to Mustard" else "Reply")
    }
    }
}

private fun title(app: AppModel, s: Samples?) = if (app.preview == null) app.session.title else s?.chatTitle ?: "New chat"
private fun status(app: AppModel, s: Samples?, short: Boolean) = if (app.preview == null) app.aiStatus else if (s == null) "No AI is connected yet" else if (short) app.orb.label else "${app.orb.label} · ${s.chatModel}"

/** The orb in the middle, the name on a small plate over its lower edge, and the chat below. All chats and a new one stand at the sides. */
@Composable private fun Crown(app: AppModel, s: Samples?) {
    val look = LocalLook.current
    Box(Modifier.fillMaxWidth().underStatusBar(app).padding(horizontal = 4.dp, vertical = 6.dp)) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 52.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Orb(app.orb, 96.dp, app.orbNote)
            T("Mustard", Type.small, medium = true, modifier = Modifier.offset(y = (-8).dp).clip(PixelShape(3)).background(look.raised).border(1.dp, look.line, PixelShape(3)).padding(horizontal = 12.dp, vertical = 3.dp))
            Headline(title(app, s), type = Type.title, centred = true)
            T(status(app, s, largeText()), Type.small, look.soft, align = TextAlign.Center)
        }
        IconButton(Icon.history, "All chats", Modifier.align(Alignment.TopStart)) { app.open(Route.history) }
        IconButton(Icon.plus, "New chat", Modifier.align(Alignment.TopEnd)) { app.newChat() }
    }
}

/** The same on one line, for a low window. */
@Composable private fun TitleLine(app: AppModel, s: Samples?) {
    val look = LocalLook.current
    Row(Modifier.fillMaxWidth().underStatusBar(app).padding(start = 12.dp, end = 4.dp, top = 6.dp, bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        Orb(app.orb, 48.dp, app.orbNote)
        Column(Modifier.weight(1f).padding(horizontal = 10.dp), Arrangement.spacedBy(2.dp)) {
            Headline(title(app, s))
            T(status(app, s, largeText()), Type.small, look.soft)
        }
        IconButton(Icon.history, "All chats") { app.open(Route.history) }
        IconButton(Icon.plus, "New chat") { app.newChat() }
    }
}

/** These really work: each one starts the sentence in the box below. */
@Composable private fun Starters(app: AppModel) {
    val look = LocalLook.current
    val copy = Route.chat.copy
    val ideas = listOf(
        Triple(Icon.edit, "Write something", "Help me write "), Triple(Icon.computer, "Work on code", "Look at this code and "),
        Triple(Icon.document, "Read a document", "Read this document and tell me "), Triple(Icon.search, "Look something up", "Find out "),
    )
    T(copy.empty.title, Type.display, heading = true)
    T(copy.empty.body, color = look.soft)
    EvenGrid(ideas, listOf(2, 1), 260.dp) { (icon, title, start), m ->
        Row(m.panel(Tokens.Pixel.medium).clickable(role = Role.Button) { app.draft = start; app.focusComposer++ }.heightIn(min = 56.dp).padding(horizontal = 16.dp, vertical = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            PixelIcon(icon, look.soft); T(title, medium = true, modifier = Modifier.weight(1f)); PixelIcon(Icon.next, look.faint, size = 14.dp)
        }
    }
    LaterNote(copy.later)
}

/** What this chat may use. Off means: the AI never sees it. */
@Composable fun ContextList(app: AppModel) {
    val look = LocalLook.current
    val s = if (app.preview == null || app.phase == ScreenPhase.empty) null else app.samples
    val session = app.session
    var asking by rememberSaveable { mutableStateOf(false) }
    val sent = session.messages.sumOf { it.files.size }.let { if (it == 0) "None" else if (it == 1) "1 file" else "$it files" }
    val goes = if (session.connected) "What you write, this chat and its files go to ${session.choice!!.provider.let { if (it == "gemini") "Google" else session.serviceName(it) }}." else "Nowhere. No AI is connected, so nothing leaves this phone."
    Column(Modifier.fillMaxWidth().padding(horizontal = 12.dp), Arrangement.spacedBy(16.dp)) {
        T("For this chat only", Type.small, look.faint)
        listOf(Triple(Icon.projects, "Project", s?.chatProject ?: "None"), Triple(Icon.document, "Files", s?.chatFiles ?: sent), Triple(Icon.memory, "Memory", "Off"), Triple(Icon.globe, "Web", "Off")).forEach { (icon, name, value) ->
            Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) { }, Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { PixelIcon(icon, look.soft); T(name, modifier = Modifier.weight(1f)); T(value, color = look.faint) }
        }
        Hairline()
        Words("Where it goes", s?.chatGoes ?: goes)
        val open = session.open
        if (app.preview == null && open != null && app.nav.current == Route.chat) {
            if (asking) {
                T("Delete this chat, its files and every branch? This cannot be undone.", Type.small)
                ActionButton("Delete", Icon.trash, Kind.danger, Modifier.fillMaxWidth()) { asking = false; app.sheet = Sheet.none; session.delete(open) }
                ActionButton("Keep it", modifier = Modifier.fillMaxWidth()) { asking = false }
            } else ActionButton("Delete this chat", Icon.trash, Kind.danger, Modifier.fillMaxWidth()) { asking = true }
        }
        if (app.preview == null) LaterNote("Choosing what a message may use arrives in Phase 4")
    }
}

/** [saved] is null for the sample messages of the design preview. */
@Composable private fun MessageView(app: AppModel, m: Message, saved: StoredMessage? = null) {
    val look = LocalLook.current
    val session = app.session
    var editing by rememberSaveable { mutableStateOf(false) }
    var words by rememberSaveable { mutableStateOf("") }
    val copy = copier()
    if (m.role == "you") {
        Column(Modifier.fillMaxWidth().padding(start = 48.dp), horizontalAlignment = Alignment.End) {
            Column(Modifier.clip(PixelShape(6)).background(look.raised).padding(horizontal = 16.dp, vertical = 12.dp), Arrangement.spacedBy(10.dp)) {
                if (editing) {
                    BasicTextField(words, { words = it }, Modifier.fillMaxWidth().semantics { contentDescription = "Edit your message" }, textStyle = style(Type.body).copy(color = look.text), cursorBrush = SolidColor(look.accent))
                    ActionButton("Send as new version", kind = Kind.primary, modifier = Modifier.fillMaxWidth()) { editing = false; saved?.let { session.edit(it.id, words) } }
                    ActionButton("Cancel", modifier = Modifier.fillMaxWidth()) { editing = false }
                } else m.blocks.forEach { BlockView(it) }
            }
            if (saved != null && !editing) Row(verticalAlignment = Alignment.CenterVertically) {
                Versions(app, saved)
                IconButton(Icon.copy, "Copy your message", quiet = true) { copy(saved.body) }
                IconButton(Icon.edit, "Edit and send again", quiet = true) { words = saved.body; editing = true }
            }
        }
        return
    }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp)) {
        Row(Modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(8.dp)) { T("Mustard", Type.small, medium = true, modifier = Modifier.alignByBaseline()); T("${m.by} · ${m.`when`}", Type.caption, look.faint, Modifier.alignByBaseline()) }
        m.blocks.forEach { BlockView(it) }
        if (saved != null) State(app, saved)
        if (saved == null) Row(Modifier.offset(x = (-16).dp)) {
            IconButton(Icon.copy, "Copy the answer", quiet = true) { copy(m.blocks.joinToString("\n\n") { it.text }) }
            IconButton(Icon.retry, "Ask again", quiet = true) { app.inert() }
            IconButton(Icon.branch, "Continue in a branch", quiet = true) { app.inert() }
            IconButton(Icon.sound, "Read aloud", quiet = true) { app.inert() }
        } else if (saved.state != ReplyState.streaming) Row(Modifier.offset(x = (-16).dp), verticalAlignment = Alignment.CenterVertically) {
            Versions(app, saved)
            IconButton(Icon.copy, "Copy the answer", quiet = true) { copy(saved.body) }
            IconButton(Icon.retry, "Ask again", quiet = true) { session.retry(saved.id) }
            IconButton(Icon.branch, "Continue in a branch", quiet = true) { session.branch(saved.id); app.focusComposer++ }
        }
    }
}

@Composable private fun Versions(app: AppModel, m: StoredMessage) {
    if (m.versions.size < 2) return
    val i = m.versions.indexOf(m.id)
    IconButton(Icon.back, "Earlier version", quiet = true) { app.session.step(m.id, -1) }
    T("${i + 1} of ${m.versions.size}", Type.caption, LocalLook.current.faint)
    IconButton(Icon.next, "Later version", quiet = true) { app.session.step(m.id, 1) }
}

@Composable private fun State(app: AppModel, m: StoredMessage) {
    val look = LocalLook.current
    when (m.state) {
        ReplyState.streaming -> if (m.body.isEmpty()) Column(Modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(8.dp)) { T("Waiting for the answer", Type.small, look.soft); PixelBar() }
        ReplyState.stopped -> T("Stopped here", Type.caption, look.faint)
        ReplyState.failed -> {
            val e = errorCopies[m.error] ?: errorCopies.getValue("AI-05")
            Column(Modifier.fillMaxWidth().panel(border = look.danger).padding(14.dp), Arrangement.spacedBy(10.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { PixelIcon(Icon.problems, look.danger); T(e.title, medium = true, modifier = Modifier.weight(1f)) }
                T(e.body, Type.small, look.soft)
                val why = app.session.why[m.id]
                if (why != null && why.said.isNotEmpty()) T("Google said: ${why.said}", Type.small)
                T(listOfNotNull(e.code, why?.detail?.ifEmpty { null }).joinToString(" · "), Type.caption, look.faint)
                ActionButton("Try again", Icon.retry, Kind.primary, Modifier.fillMaxWidth()) { app.session.retry(m.id) }
                if (e.to == Route.models) ActionButton("Models", modifier = Modifier.fillMaxWidth()) { app.open(Route.models) }
            }
        }
        ReplyState.done -> {}
    }
}

@Composable private fun copier(): (String) -> Unit {
    val board = LocalClipboard.current
    val scope = rememberCoroutineScope()
    return { text -> scope.launch { board.setClipEntry(ClipData.newPlainText("Mustard", text).toClipEntry()) } }
}

@Composable private fun BlockView(b: Block) {
    val look = LocalLook.current
    when (b.kind) {
        "heading" -> T(rich(b.text), Type.title, heading = true)
        "number" -> Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { T("${b.extra}.", color = look.faint); T(rich(b.text), modifier = Modifier.weight(1f)) }
        "quote" -> Row(Modifier.height(IntrinsicSize.Min), Arrangement.spacedBy(12.dp)) { Box(Modifier.width(2.dp).fillMaxHeight().background(look.edge)); T(rich(b.text), color = look.soft, modifier = Modifier.weight(1f)) }
        "code" -> {
            val copy = copier()
            Column(Modifier.fillMaxWidth().panel()) {
                Row(Modifier.fillMaxWidth().padding(start = 16.dp), verticalAlignment = Alignment.CenterVertically) { T(b.extra ?: "", Type.caption, look.faint, Modifier.weight(1f)); IconButton(Icon.copy, "Copy the code", quiet = true) { copy(b.text) } }
                Hairline()
                SelectionContainer { BasicText(paint(b.text, b.extra ?: "", look), Modifier.horizontalScroll(rememberScrollState()).padding(16.dp), style(Type.small).copy(fontFamily = FontFamily.Monospace), softWrap = false) }
            }
        }
        "list" -> Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            b.text.lines().forEach { Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { Box(Modifier.padding(top = 10.dp).size(4.dp).background(look.faint)); T(rich(it), modifier = Modifier.weight(1f)) } }
        }
        "tool", "file" -> Row(Modifier.clip(PixelShape()).border(1.dp, look.line, PixelShape()).padding(horizontal = 12.dp, vertical = 9.dp).semantics(mergeDescendants = true) { }, Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            if (b.kind == "tool") PixelIcon(Icon.check, look.accent, size = 14.dp) else PixelIcon(Icon.document, look.soft)
            T(b.text, Type.small, medium = true, modifier = Modifier.weight(1f, fill = false)); T(b.extra ?: "", Type.caption, look.faint)
        }
        "cite" -> Row(Modifier.semantics(mergeDescendants = true) { contentDescription = "Source ${b.extra}: ${b.text}" }, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) { Tag(b.extra ?: ""); T(b.text, Type.small, look.soft) }
        else -> SelectionContainer { T(rich(b.text)) }
    }
}

/** Code in three greys and one season colour: comments fade back, numbers and strings light up, keywords are heavier. */
private fun paint(code: String, language: String, look: Look): AnnotatedString = buildAnnotatedString {
    code.lines().forEachIndexed { i, line ->
        if (i > 0) append("\n")
        for (piece in Highlight.line(line, language)) {
            val colour = when (piece.kind) { Highlight.Kind.comment -> look.faint; Highlight.Kind.value -> look.accent; Highlight.Kind.mark -> look.soft; else -> look.text }
            withStyle(SpanStyle(colour, fontWeight = if (piece.kind == Highlight.Kind.keyword) FontWeight.SemiBold else null)) { append(piece.text) }
        }
    }
}
