package com.kiqa.mustard.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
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
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route

/** The box you write in. The same one on Home and in Chat, so a draft follows you. */
@Composable fun Composer(app: AppModel, modifier: Modifier = Modifier, prompt: String = "Write to Mustard") {
    val look = LocalLook.current
    var note by rememberSaveable { mutableStateOf("") }
    val focus = remember { FocusRequester() }
    val real = app.preview == null
    val session = app.session
    val sample = if (!real && app.phase != ScreenPhase.empty) app.samples else null
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { if (it.isNotEmpty()) session.attach(it) }
    // The request is answered once, so opening the screen again does not bring the keyboard up by itself.
    LaunchedEffect(app.focusComposer) { if (app.focusComposer > 0) { focus.requestFocus(); app.focusComposer = 0 } }

    fun send() {
        if (!real) { note = if (app.draft.isBlank()) "Write something first" else "This is a preview, nothing is sent"; return }
        note = ""
        // From Home, sending goes to the chat where the answer appears.
        when (session.send()) {
            SendResult.Sent -> if (app.nav.current != Route.chat) app.open(Route.chat)
            SendResult.Nothing -> if (!session.busy) note = "Write something first"
            SendResult.NoModel -> { session.note = "Connect an AI first. Your words stay here."; app.open(Route.models) }
        }
    }
    val said = note.ifEmpty { if (real) session.note else "" }
    val attached = if (real) session.draftFiles else emptyList()

    Column(modifier.fillMaxWidth().panel(border = look.edge)) {
        if (attached.isNotEmpty()) Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(start = 12.dp, end = 12.dp, top = 8.dp), Arrangement.spacedBy(8.dp)) {
            attached.forEach { f ->
                Row(Modifier.clip(PixelShape()).padding(start = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    PixelIcon(Icon.document, look.soft, size = 14.dp); T(f.name, Type.caption, modifier = Modifier.padding(start = 8.dp).widthIn(max = 180.dp), lines = 1)
                    IconButton(Icon.close, "Remove ${f.name}", quiet = true) { session.detach(f.id) }
                }
            }
        }
        BasicTextField(
            app.draft, { app.draft = it },
            Modifier.fillMaxWidth().focusRequester(focus).semantics { contentDescription = "Message" }, textStyle = style(Type.body).copy(color = look.text), maxLines = 7,
            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences), cursorBrush = SolidColor(look.accent),
            decorationBox = { field -> Box(Modifier.padding(start = 16.dp, end = 16.dp, top = 14.dp, bottom = 6.dp).heightIn(min = 28.dp)) { if (app.draft.isEmpty()) T(prompt, color = look.faint, modifier = Modifier.decoration()); field() } },
        )
        if (sample != null) T(sample.chatContext.joinToString(" · "), Type.caption, look.faint, Modifier.padding(horizontal = 16.dp, vertical = 2.dp), lines = 2)
        Row(Modifier.fillMaxWidth().padding(4.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(Icon.attach, "Attach a file") { if (real) pick.launch(arrayOf("*/*")) else note = "This is a preview" }
            IconButton(Icon.`context`, "Choose what it may use") { app.sheet = Sheet.context }
            val name = sample?.chatModel ?: session.choice?.takeIf { real && session.connected }?.let(session::name)
            Row(
                Modifier.weight(1f).clip(PixelShape()).clickable(role = Role.Button) { if (real && session.models.isNotEmpty()) app.sheet = Sheet.model else app.open(Route.models) }
                    .semantics { contentDescription = "Model: ${name ?: "none connected"}" }.heightIn(min = 48.dp).padding(horizontal = 8.dp),
                Arrangement.spacedBy(6.dp, Alignment.End), Alignment.CenterVertically,
            ) { T((name ?: "No AI") + if (real && session.once != null) " (once)" else "", Type.small, look.soft, Modifier.weight(1f, fill = false), lines = 1); PixelIcon(Icon.down, look.soft, size = 14.dp) }
            IconButton(Icon.voice, "Talk instead") { app.open(Route.voice) }
            if (app.preview == ScreenPhase.loading || real && session.busy) IconButton(Icon.stop, "Stop", filled = true) { if (real) session.stop() else note = "Preview only" }
            else IconButton(Icon.send, "Send", filled = true) { send() }
        }
        if (said.isNotEmpty()) {
            Hairline()
            Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 4.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) { LitPixel(); T(said, Type.small, look.soft, Modifier.weight(1f).padding(vertical = 8.dp)); IconButton(Icon.close, "Hide this note", quiet = true) { note = ""; session.note = "" } }
        }
    }
}
