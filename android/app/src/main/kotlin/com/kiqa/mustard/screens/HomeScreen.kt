package com.kiqa.mustard.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Tokens
import com.kiqa.mustard.core.generated.copy
import java.time.format.DateTimeFormatter
import java.util.Locale

@Composable fun HomeScreen(app: AppModel) = BoxWithConstraints(Modifier.fillMaxSize()) {
    val look = LocalLook.current
    val copy = Route.home.copy
    val bar = if (app.preview == null) WindowInsets.statusBars.asPaddingValues().calculateTopPadding() else 0.dp
    // On a phone on its side the landscape gives way, so that the message box fits below it.
    val sky = if (maxHeight < LowHeight) maxHeight * 0.34f else (maxHeight * if (app.phase == ScreenPhase.empty) 0.46f else 0.38f).coerceIn(220.dp, 440.dp)
    val scroll = rememberScrollState()

    Column(Modifier.fillMaxSize().verticalScroll(scroll), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.fillMaxWidth().height(sky), Alignment.Center) {
            Scene(Modifier.fillMaxSize())
            Drift(Modifier.fillMaxSize())
            Orb(app.orb, (sky * 0.62f).coerceAtMost(270.dp), app.orbNote, Modifier.offset(y = bar / 3))
        }
        Column(Modifier.widthIn(max = PageWidth).fillMaxWidth().padding(horizontal = Tokens.Layout.gutter.dp).padding(top = 16.dp, bottom = 28.dp + LocalFloor.current), Arrangement.spacedBy(16.dp)) {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                T(app.today.format(DateTimeFormatter.ofPattern("EEEE d MMMM", Locale.UK)), Type.display, heading = true)
                T(if (app.preview == null && app.session.connected) "Ready" else app.aiStatus, Type.small, look.soft)
            }
            Composer(app)
            Spacer(Modifier.height(2.dp))
            when (app.phase) {
                ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(4) }
                ScreenPhase.failure -> TroubleBlock(app, copy.failure)
                ScreenPhase.empty -> Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(14.dp)) {
                    Words(copy.empty.title, copy.empty.body)
                    ActionButton(copy.empty.action, Icon.chat, modifier = Modifier.fillMaxWidth()) { app.newChat() }
                }
                ScreenPhase.success -> if (app.preview == null) Recent(app) else app.samples?.let { Lists(app, it) }
            }
        }
    }
    // Text that scrolls up must not run into the clock of the phone.
    val gone = with(LocalDensity.current) { (sky - bar).toPx() }
    if (scroll.value > gone) Box(Modifier.fillMaxWidth().height(bar).background(look.canvas))
    Row(Modifier.fillMaxWidth().underStatusBar(app).padding(8.dp), Arrangement.SpaceBetween) {
        IconButton(Icon.history, "All chats", over = true) { app.open(Route.history) }
        IconButton(Icon.voice, "Talk", over = true) { app.open(Route.voice) }
    }
}

@Composable private fun Lists(app: AppModel, s: Samples) = BoxWithConstraints(Modifier.fillMaxWidth()) {
    if (maxWidth >= 620.dp * fontScale()) Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) { Box(Modifier.weight(1.2f)) { Recent(app) }; Box(Modifier.weight(1f)) { Waiting(app, s) } }
    else Column(verticalArrangement = Arrangement.spacedBy(24.dp)) { Waiting(app, s); Recent(app) }
}

@Composable private fun Waiting(app: AppModel, s: Samples) = Section("Waiting for you", "${s.waiting.size}") {
    RowList(s.waiting, { app.open(if (it.icon == Icon.memory) Route.memory else Route.activity) }) { w ->
        PixelIcon(w.icon, LocalLook.current.accent)
        Words(w.title, w.body, Modifier.weight(1f))
        T(w.action, Type.small, medium = true)
        PixelIcon(Icon.next, LocalLook.current.faint, size = 14.dp)
    }
}

@Composable private fun Recent(app: AppModel) = Section("Recent", if (app.preview == null) "Newest first" else "Today and yesterday") {
    RowList(app.chatRows.take(4), { app.openChat(it.id) }) { c -> Body(c.`when`) { Words(c.title, if (c.project.isEmpty()) c.model else "${c.project} · ${c.model}") } }
    ActionButton("All chats", Icon.history, Kind.quiet, Modifier.fillMaxWidth()) { app.open(Route.history) }
}
