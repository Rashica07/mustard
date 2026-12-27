package com.kiqa.mustard.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.copy

@Composable fun VoiceScreen(app: AppModel) = Column(Modifier.fillMaxSize()) {
    val look = LocalLook.current
    val copy = Route.voice.copy
    val talking = app.phase == ScreenPhase.success && app.samples != null
    var note by rememberSaveable { mutableStateOf("") }
    val off = if (app.preview == null) "Voice is not built yet, so the microphone stays off" else "This is a preview"
    val (title, line) = when (app.phase) {
        ScreenPhase.loading -> copy.loading.title to copy.loading.body
        ScreenPhase.empty -> copy.empty.title to copy.empty.body
        ScreenPhase.success -> "Listening" to "Stop talking for a moment and Mustard answers"
        ScreenPhase.failure -> "Not listening" to "Nothing was recorded"
    }
    Row(Modifier.fillMaxWidth().underStatusBar(app).padding(horizontal = 4.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) { IconButton(Icon.back, "Back") { app.back() }; T("Voice", Type.head, modifier = Modifier.weight(1f).padding(start = 8.dp)) }
    BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
        val room = maxHeight
        val size = (minOf(room * 0.44f, maxWidth * 0.72f)).coerceIn(150.dp, 340.dp)
        // A phone on its side is too low for the orb above the words, so there it stands beside them.
        val beside = room < LowHeight && maxWidth >= 560.dp
        val orb: @Composable (Dp) -> Unit = { Orb(app.orb, it, if (app.preview == null) "The microphone is off" else app.orbNote) }
        Row(Modifier.fillMaxSize(), Arrangement.Center, Alignment.CenterVertically) {
            if (beside) Box(Modifier.weight(1f).padding(bottom = LocalFloor.current), Alignment.Center) { orb(minOf(room * 0.8f, 260.dp)) }
            Column(Modifier.weight(1f).fillMaxHeight().verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
                Column(Modifier.widthIn(max = 560.dp).fillMaxWidth().heightIn(min = room).padding(horizontal = 20.dp).padding(top = 12.dp, bottom = 12.dp + LocalFloor.current), Arrangement.spacedBy(if (beside) 12.dp else 18.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
                    if (!beside) orb(size)
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) { T(title, Type.display, align = TextAlign.Center, heading = true); T(line, color = look.soft, align = TextAlign.Center) }
                    if (app.phase == ScreenPhase.loading) PixelBar()
                    MicrophoneState(talking)
                    if (app.phase == ScreenPhase.failure) TroubleBlock(app, copy.failure) else Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
                        if (talking) ActionButton("Stop listening", Icon.stop, Kind.primary, Modifier.fillMaxWidth()) { note = "This is a preview" }
                        else if (app.phase != ScreenPhase.loading) ActionButton("Hold to talk", Icon.voice, Kind.primary, Modifier.fillMaxWidth()) { note = off }
                        val more = buildList { if (!talking && app.phase != ScreenPhase.loading) add(true); add(false) }
                        EvenGrid(more, if (more.size == 2) listOf(2, 1) else listOf(1), 150.dp) { keep, m ->
                            if (keep) ActionButton("Keep listening", modifier = m) { note = off } else ActionButton("Type instead", Icon.keyboard, modifier = m) { app.open(Route.chat); app.focusComposer++ }
                        }
                    }
                    if (app.preview == null) LaterNote(copy.later, centred = true)
                    if (note.isNotEmpty()) Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) { LitPixel(); T(note, Type.small, look.soft) }
                    if (talking) Transcript(app.samples!!.transcript)
                }
            }
        }
    }
}

@Composable private fun Transcript(lines: List<Line>) = Section("Transcript", "Saved in the chat") {
    val look = LocalLook.current
    lines.forEachIndexed { i, l ->
        Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) { }.padding(bottom = 6.dp), Arrangement.spacedBy(2.dp)) {
            T(if (l.who == "you") "You" else "Mustard", Type.caption, look.faint)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) { T(l.text, color = if (l.who == "you") look.text else look.soft, modifier = Modifier.weight(1f, fill = false)); if (i == lines.lastIndex) LitPixel() }
        }
    }
}

/** Never leave this to the orb alone: words, an icon and a colour say whether the microphone is on. */
@Composable private fun MicrophoneState(on: Boolean) {
    val look = LocalLook.current
    Row(Modifier.clip(PixelShape()).background(look.raised).padding(horizontal = 14.dp, vertical = 9.dp).semantics(mergeDescendants = true) { }, Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        PixelIcon(if (on) Icon.voice else Icon.voiceOff, if (on) look.accent else look.soft)
        T(if (on) "Microphone on" else "Microphone off", Type.small, medium = true)
        if (on) LitPixel()
    }
}
