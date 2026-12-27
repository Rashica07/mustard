package com.kiqa.mustard.screens

import android.app.KeyguardManager
import android.content.Context
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.data.*
import com.kiqa.mustard.core.generated.Facts
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Tokens
import com.kiqa.mustard.core.generated.copy
import com.kiqa.mustard.core.generated.errorCopies
import com.kiqa.mustard.core.generated.services
import kotlinx.coroutines.launch

// The parts of the screens that work on real data. The design preview keeps its own sample versions.

@Composable fun Field(label: String, value: String, secret: Boolean = false, onChange: (String) -> Unit) {
    val look = LocalLook.current
    BasicTextField(
        value, onChange, Modifier.fillMaxWidth().panel(border = look.edge).semantics { contentDescription = label }, textStyle = style(Type.body).copy(color = look.text), singleLine = true, cursorBrush = SolidColor(look.accent),
        keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, keyboardType = if (secret) KeyboardType.Password else KeyboardType.Ascii),
        visualTransformation = if (secret) PasswordVisualTransformation() else VisualTransformation.None,
        decorationBox = { field -> Box(Modifier.heightIn(min = 52.dp).padding(horizontal = 14.dp, vertical = 8.dp), Alignment.CenterStart) { if (value.isEmpty()) T(label, color = look.faint, modifier = Modifier.decoration()); field() } },
    )
}

@Composable private fun Radio(on: Boolean) {
    val look = LocalLook.current
    Box(Modifier.size(20.dp).clip(PixelShape(2)).border(2.dp, if (on) look.text else look.edge, PixelShape(2)), Alignment.Center) { if (on) Box(Modifier.size(8.dp).background(look.accent)) }
}

@Composable private fun ModelRows(models: List<com.kiqa.mustard.core.ai.ModelInfo>, chosen: ModelChoice?, pick: (ModelChoice) -> Unit) = Column(Modifier.fillMaxWidth().panel()) {
    models.forEachIndexed { i, m ->
        val on = m.choice == chosen
        if (i > 0) Hairline(Modifier.padding(horizontal = 16.dp))
        Row(Modifier.fillMaxWidth().selectable(on, role = Role.RadioButton) { pick(m.choice) }.heightIn(min = 56.dp).padding(horizontal = 16.dp, vertical = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            Radio(on); Words(m.name, if (m.name == m.choice.model) "" else m.choice.model, Modifier.weight(1f))
        }
    }
}

/** Choosing who answers, from the message box. */
@Composable fun ModelPicker(app: AppModel) {
    val session = app.session
    var justOnce by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth().padding(horizontal = 4.dp), Arrangement.spacedBy(12.dp)) {
        Choice("Use it", listOf(false to "For this chat", true to "Next message only"), justOnce) { justOnce = it }
        ModelRows(session.models, if (justOnce) session.once else session.choice) { if (justOnce) session.once = it else session.useHere(it); app.sheet = Sheet.none }
        ActionButton("All model settings", Icon.settings, Kind.quiet, Modifier.fillMaxWidth()) { app.open(Route.models) }
    }
}

/** One AI service: what it is, whether it is connected, and the field for its key. */
@Composable private fun ServiceCard(app: AppModel, id: String, about: String, keyHint: String, publicList: Boolean = false, title: Boolean = true) {
    val look = LocalLook.current
    val session = app.session
    var key by remember { mutableStateOf("") }
    var address by remember { mutableStateOf("") }
    val name = session.serviceName(id)
    Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(12.dp)) {
        if (title) T(name, Type.title, heading = true)
        val link = session.link(id)
        val status = when (link) { Link.NotSetUp -> "Not connected"; Link.Checking -> "Saved, not checked"; Link.Connected -> if (publicList) "Key saved, tried when you send" else "Connected"; is Link.Failed -> "${errorCopies[link.code]?.title ?: "It did not answer"} (${link.code})" }
        Row(Modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(8.dp), Alignment.CenterVertically) { LitPixel(on = link == Link.Connected); T(status, Type.small, medium = true) }
        T(about, Type.small, look.soft)
        if (id in session.ready) {
            EvenGrid(listOf(false, true), listOf(2, 1), 140.dp) { remove, m ->
                if (remove) ActionButton("Remove key", kind = Kind.danger, modifier = m, label = "Remove the $name key") { session.disconnect(id) } else ActionButton("Check again", Icon.retry, modifier = m, label = "Check $name again") { session.check(id) }
            }
        } else {
            if (id == "other") Field("Address, ending in /v1", address) { address = it }
            Field("Paste your $name key", key, secret = true) { key = it }
            ActionButton("Save", Icon.check, Kind.primary, Modifier.fillMaxWidth(), enabled = if (id == "other") address.isNotBlank() else key.isNotBlank(), label = "Save the $name key") { session.connect(id, key, address); key = ""; address = "" }
            T("$keyHint. It is kept encrypted on this phone and goes only to that service.", Type.caption, look.faint)
        }
    }
}

private fun about(name: String) = "What you write goes to $name. On a free plan, do not send personal information."

@Composable fun LiveModels(app: AppModel) {
    val look = LocalLook.current
    val session = app.session
    var adding by rememberSaveable { mutableStateOf("") }
    if (session.note.isNotEmpty()) T(session.note, medium = true)
    ServiceCard(app, "gemini", "Google's free models, directly. What you write goes to Google. On the free tier, do not send personal information. Mustard asks Google not to keep your chats.", "A free key comes from aistudio.google.com")
    services.filter { it.id in session.ready }.forEach { ServiceCard(app, it.id, about(it.name), it.keyHint, it.publicList) }
    val rest = services.filter { it.id !in session.ready }
    if (rest.isNotEmpty()) Section("Add a service", "Tap one") {
        rest.forEach { s ->
            Row(Modifier.fillMaxWidth().panel().clickable(role = Role.Button) { adding = if (adding == s.id) "" else s.id }.heightIn(min = 52.dp).padding(horizontal = 16.dp, vertical = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
                PixelIcon(Icon.plus, look.soft); T(s.name, medium = true, modifier = Modifier.weight(1f)); PixelIcon(if (adding == s.id) Icon.down else Icon.next, look.faint, size = 14.dp)
            }
            if (adding == s.id) ServiceCard(app, s.id, about(s.name), s.keyHint, s.publicList, title = false)
        }
    }
    T("OmniRoute runs on your Mac. The phone can reach it once the always-on computer is set up, in Phase 5.", Type.small, look.soft)
    if (session.models.isEmpty()) return
    session.models.groupBy { it.choice.provider }.forEach { (id, rows) -> Section("${session.serviceName(id)} models", "Your text leaves this phone") { ModelRows(rows, session.choice) { session.use(it) } } }
    Section("How it answers", "For every chat") {
        T("Longest answer", Type.small, look.soft)
        Choice("Longest answer", listOf<Pair<Int?, String>>(null to "Model's own", 1024 to "Short", 4096 to "Medium", 16384 to "Long"), session.reply.maxTokens) { session.changeReply(session.reply.copy(maxTokens = it)) }
        T("Thinking before answering, Gemini only", Type.small, look.soft)
        Choice("Thinking", listOf<Pair<String?, String>>(null to "Model's own", "low" to "Less", "high" to "More"), session.reply.thinking) { session.changeReply(session.reply.copy(thinking = it)) }
    }
    Section("If a model does not answer", if (session.fallback.on) "Tries the next one" else "Stops and tells you") {
        Column(Modifier.fillMaxWidth().panel()) { SwitchRow("Try another model", "Only when nothing has arrived yet", session.fallback.on) { session.setFallbackTo(session.fallback.copy(on = it)) } }
        if (session.fallback.on) {
            val order = session.fallback.order
            if (order.isNotEmpty()) RowList(order) { c -> T("${order.indexOf(c) + 1}. ${session.name(c)}", modifier = Modifier.weight(1f)); IconButton(Icon.close, "Take ${session.name(c)} out") { session.setFallbackTo(session.fallback.copy(order = order - c)) } }
            val others = session.models.filter { it.choice !in order && it.choice != session.choice }
            if (others.isNotEmpty()) Section("Add a model") { RowList(others, { session.setFallbackTo(session.fallback.copy(order = order + it.choice)) }) { PixelIcon(Icon.plus, look.soft); T(it.name, modifier = Modifier.weight(1f)) } }
        }
    }
}

@Composable fun LivePrivacy(app: AppModel) {
    val look = LocalLook.current
    val session = app.session
    var asking by rememberSaveable { mutableStateOf(false) }
    val goes = session.ready.joinToString { if (it == "gemini") "Google" else session.serviceName(it) }.ifEmpty { "Nobody" }
    Flows(listOf(ShareRow(Icon.chat, "Chats", "This phone, encrypted", goes), ShareRow(Icon.document, "Added files", "This phone, encrypted", goes), ShareRow(Icon.lock, "Your keys", "Encrypted on this phone", if (session.ready.isEmpty()) "Nobody" else "Only their own service"), ShareRow(Icon.activity, "Statistics", "Not collected", "Nobody")))
    T("A chat is sent only when you press Send, to the model shown beside the box. Nothing is sent in the background.", Type.small, look.soft)
    val files = session.sentFiles()
    if (files.isNotEmpty()) Section("Files you sent", "${files.size}") {
        RowList(files) { s -> PixelIcon(Icon.document, look.soft); Words(s.file.name, "In ${s.chat}", Modifier.weight(1f)); IconButton(Icon.trash, "Delete ${s.file.name}") { session.deleteFile(s.file.id) } }
    }
    Section("Delete") {
        val n = session.counts()
        Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(14.dp)) {
            Words("Delete everything", if (asking) "${n.chats} chats, ${n.messages} messages, ${n.files} files, your keys and the recovery code. This cannot be undone." else "Chats, files, keys and settings on this phone. Backups you saved are yours and stay.")
            if (asking) EvenGrid(listOf(false, true), listOf(2, 1), 140.dp) { yes, m ->
                if (yes) ActionButton("Yes, delete", Icon.trash, Kind.danger, m) { asking = false; session.deleteEverything { app.change { AppSettings() }; app.open(Route.welcome) } }
                else ActionButton("Keep them", modifier = m) { asking = false }
            } else ActionButton("Delete", Icon.trash, Kind.danger, Modifier.fillMaxWidth()) { asking = true }
        }
    }
}

@Composable fun LiveTransfer(app: AppModel) {
    val look = LocalLook.current
    val session = app.session
    val save = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/zip")) { if (it != null) session.export(it) }
    Section("Take your data out", "Readable without Mustard") {
        Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Words("Chats and files", "One zip with a Markdown file per chat, your files and chats.json. It is not encrypted: anyone who can open it can read it.")
            ActionButton("Export", Icon.folder, Kind.primary, Modifier.fillMaxWidth()) { save.launch("Mustard export ${Session.day()}.zip") }
            ActionButton("Encrypted backup instead", Icon.backup, modifier = Modifier.fillMaxWidth()) { app.open(Route.backup) }
        }
        if (session.note.isNotEmpty()) T(session.note, Type.small, look.soft)
    }
    Section("Bringing history in", "Phase 4") { RowList(Facts.exports) { Info(Icon.document, it.title, it.body) } }
}

@Composable fun LiveBackup(app: AppModel) {
    val look = LocalLook.current
    val context = LocalContext.current
    val session = app.session
    val scope = rememberCoroutineScope()
    var newCode by rememberSaveable { mutableStateOf("") }
    var shown by remember { mutableStateOf("") }
    var from by rememberSaveable { mutableStateOf<android.net.Uri?>(null) }
    var typed by rememberSaveable { mutableStateOf("") }
    var found by remember { mutableStateOf<Backup.Contents?>(null) }
    var said by rememberSaveable { mutableStateOf("") }
    var working by remember { mutableStateOf(false) }
    val name = "Mustard ${Session.day()}.mustardbackup"
    val save = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream")) { uri ->
        if (uri != null) { working = true; session.backUp(uri, name).invokeOnCompletion { working = false; said = session.note; session.note = "" } }
    }
    val choose = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { if (it != null) { from = it; typed = ""; found = null; said = ""; newCode = "" } }
    fun reveal() { shown = session.recoveryCode().first }
    val unlock = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { if (it.resultCode == android.app.Activity.RESULT_OK) reveal() }
    fun close() { from = null; typed = ""; found = null }

    val start = {
        said = ""; close()
        val (code, new) = session.recoveryCode()
        if (new || session.backups.isEmpty()) newCode = code else save.launch(name)
    }
    val buttons = @Composable {
        EvenGrid(listOf(true, false), listOf(2, 1), 150.dp) { back, m ->
            if (back) ActionButton("Back up now", Icon.backup, Kind.primary, m, enabled = !working) { start() } else ActionButton("Restore", Icon.retry, modifier = m, enabled = !working) { choose.launch(arrayOf("*/*")) }
        }
    }
    val last = session.backups.firstOrNull()
    if (last != null) Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(16.dp)) {
        Column(Modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(4.dp)) {
            T("Last backup", Type.small, look.soft); T("${dayWords(last.at)}, ${whenWords(last.at)}", Type.head)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) { PixelIcon(Icon.check, look.good, size = 14.dp); T("Tested · ${sizeWords(last.size)}", color = look.soft) }
        }
        buttons()
    } else { EmptyBlock("backup", Route.backup.copy.empty); buttons() }
    if (working) LoadingBlock(Route.backup.copy.loading)
    if (said.isNotEmpty()) T(said)

    @Composable fun CodeCard(code: String, title: String, text: String, action: @Composable () -> Unit) = Column(Modifier.fillMaxWidth().panel(border = look.edge).padding(16.dp), Arrangement.spacedBy(12.dp)) {
        T(title, Type.title, heading = true)
        // Two lines of three groups, so no group is ever broken in the middle.
        Column(Modifier.semantics(mergeDescendants = true) { contentDescription = code.toList().joinToString(" ") }) {
            code.split("-").chunked(3).forEach { androidx.compose.foundation.text.BasicText(it.joinToString("-"), style = style(Type.title).copy(color = look.text, fontFamily = FontFamily.Monospace)) }
        }
        T(text, Type.small, look.soft)
        action()
    }
    if (newCode.isNotEmpty()) CodeCard(newCode, "Write this code on paper", "Without it nobody can open the backup, not even you.") { ActionButton("I wrote it down", Icon.check, Kind.primary, Modifier.fillMaxWidth()) { newCode = ""; save.launch(name) } }
    from?.let { uri ->
        Column(Modifier.fillMaxWidth().panel(border = look.edge).padding(16.dp), Arrangement.spacedBy(12.dp)) {
            T("Restore from a backup", Type.title, heading = true)
            val there = found
            if (there != null) {
                val now = session.counts()
                T("It holds ${there.chats} chats and ${there.messages} messages, saved ${dayWords(there.made)}. Restoring replaces the ${now.chats} chats and ${now.messages} messages on this phone. This cannot be undone.")
                ActionButton("Replace with the backup", kind = Kind.danger, modifier = Modifier.fillMaxWidth(), enabled = !working) { working = true; scope.launch { said = session.restore(uri, typed); working = false; close() } }
                ActionButton("Keep what is here", modifier = Modifier.fillMaxWidth()) { close() }
            } else {
                Field("Recovery code", typed) { typed = it }
                ActionButton("Open", kind = Kind.primary, modifier = Modifier.fillMaxWidth(), enabled = typed.isNotBlank() && !working) {
                    working = true; said = ""
                    scope.launch { session.checkBackup(uri, typed).fold({ found = it }, { said = it.message ?: "" }); working = false }
                }
                ActionButton("Cancel", modifier = Modifier.fillMaxWidth()) { close() }
            }
        }
    }
    if (session.backups.size > 1) Section("Earlier") { RowList(session.backups.drop(1)) { Info(Icon.check, dayWords(it.at), it.file, sizeWords(it.size)) } }
    if (shown.isNotEmpty()) CodeCard(shown, "Your recovery code", "The same code opens every backup made on this phone.") { ActionButton("Hide", modifier = Modifier.fillMaxWidth()) { shown = "" } }
    else if (session.backups.isNotEmpty()) Section("Recovery code") {
        RowList(listOf(0)) {
            Column(Modifier.weight(1f), Arrangement.spacedBy(12.dp)) {
                Words("Without it nobody can open a backup, not even you", "Mustard shows it again after you unlock this phone.")
                @Suppress("DEPRECATION")
                ActionButton("Show", Icon.lock, modifier = Modifier.fillMaxWidth(), label = "Show the recovery code") {
                    val ask = (context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).createConfirmDeviceCredentialIntent("Mustard", "Show your recovery code")
                    // A phone without a screen lock has nothing to ask for.
                    if (ask == null) reveal() else unlock.launch(ask)
                }
            }
        }
    } else Section("How it works") { EvenGrid(Facts.backupSteps, listOf(3, 1), 210.dp, 24.dp, 0.dp) { f, m -> FactCell(f.icon, f.title, f.body, m) } }
}

@Composable fun LiveProblems(app: AppModel) {
    val look = LocalLook.current
    fun words(code: String) = errorCopies[code]?.let { Triple(it.title, it.body, it.fix to it.to) } ?: Route.backup.copy.failure.let { Triple(it.title, it.body, "Open Backup" to Route.backup) }
    val (solved, open) = app.session.problems.partition { it.solved }
    if (open.isNotEmpty()) Section("Open", "${open.size}") {
        open.forEach { p ->
            val (title, body, fix) = words(p.code)
            Row(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(14.dp)) {
                PixelIcon(Icon.problems, look.danger)
                Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
                    T(title, medium = true); T(body, color = look.soft); T("${p.code} · ${whenWords(p.at)}", Type.caption, look.faint)
                    ActionButton(fix.first, modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) { app.open(fix.second) }
                }
            }
        }
    }
    if (solved.isNotEmpty()) Section("Solved") { RowList(solved) { Info(Icon.check, words(it.code).first, "It works again", "${it.code} · ${whenWords(it.at)}") } }
}

/** Search as it works: what you type is looked for on this phone, and a result opens its chat. */
@Composable fun LiveSearch(app: AppModel, words: String, kind: String, onKind: (String) -> Unit) {
    val look = LocalLook.current
    val all = app.session.search(words)
    Choice("Look in", listOf("" to "All", "chat" to "Chats", "file" to "Files"), kind, onChange = onKind)
    val hits = all.filter { kind.isEmpty() || it.kind.name == kind }
    if (hits.isEmpty()) Words("Nothing found for “$words”", "Try fewer words, or look in everything.")
    hits.groupBy { it.kind }.forEach { (k, rows) ->
        Section(if (k == Found.Kind.chat) "Chats" else "Files", "${rows.size}") {
            RowList(rows, { app.openChat(it.chatId, it.messageId) }) { h ->
                PixelIcon(if (h.kind == Found.Kind.chat) Icon.chat else Icon.document, look.soft)
                Body(whenWords(h.at)) { T(marked(h.title, words, look.accent), medium = true); if (h.text.isNotEmpty()) T(marked(h.text, words, look.accent), Type.small, look.soft) }
            }
        }
    }
}
