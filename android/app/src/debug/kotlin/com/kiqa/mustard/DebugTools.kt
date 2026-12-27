package com.kiqa.mustard

import android.content.Context
import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.core.Samples
import com.kiqa.mustard.core.ScreenPhase
import com.kiqa.mustard.core.Theme
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Season

/** The labelled design preview, and a way to open any screen from the command line for pictures and tests. */
object DebugTools {
    private fun samples(context: Context) = runCatching { Samples.read(context.assets.open("samples.json").bufferedReader().readText()) }.getOrNull()

    /** Example: am start -n com.kiqa.mustard/.MainActivity --es route chat --es phase success --es theme dark --ez still true */
    fun read(context: Context, intent: Intent, app: AppModel) {
        val route = Route.entries.find { it.name == intent.getStringExtra("route") } ?: return
        app.saving = false
        val theme = Theme.entries.find { it.name == intent.getStringExtra("theme") }
        val season = Season.entries.find { it.name == intent.getStringExtra("season") }
        app.change { it.copy(theme = theme ?: it.theme, season = season, stillness = intent.getBooleanExtra("still", false), welcomed = true) }
        val phase = ScreenPhase.entries.find { it.name == intent.getStringExtra("phase") }
        app.show(null, null)
        app.start(if (route == Route.home || route == Route.welcome) listOf(route) else listOf(Route.home, route))
        app.show(phase, samples(context))
        app.welcomeStep = intent.getIntExtra("step", 0)
        app.sheet = Sheet.entries.find { it.name == intent.getStringExtra("sheet") } ?: Sheet.none
    }

    @Composable fun PreviewBar(app: AppModel) {
        val phase = app.preview ?: return
        val look = LocalLook.current
        val context = LocalContext.current
        val density = LocalDensity.current
        CompositionLocalProvider(LocalDensity provides Density(density.density, 1f)) {
            Column(Modifier.fillMaxWidth().background(look.surface).statusBarsPadding()) {
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 4.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                    LitPixel()
                    T("Sample", Type.small, medium = true)
                    T(if (app.inertNote) "That button does nothing in the preview" else "Invented content", Type.small, look.soft, Modifier.weight(1f), lines = 1)
                    IconButton(Icon.close, "Leave the preview") { app.show(null, null) }
                }
                Choice("State", ScreenPhase.entries.map { it to it.name.replaceFirstChar(Char::uppercase) }, phase, Modifier.padding(start = 12.dp, end = 12.dp, bottom = 8.dp)) { app.show(it, samples(context)) }
                Hairline()
            }
        }
    }

    @Composable fun MoreRow(app: AppModel) {
        val context = LocalContext.current
        Row(
            Modifier.fillMaxWidth().clickable(role = Role.Button) { app.sheet = Sheet.none; app.show(if (app.preview == null) ScreenPhase.success else null, samples(context)) }.heightIn(min = 52.dp).padding(horizontal = 12.dp, vertical = 8.dp),
            Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
        ) { PixelIcon(Icon.image, LocalLook.current.soft); T(if (app.preview == null) "Design preview with sample content" else "Leave the design preview", color = LocalLook.current.soft) }
    }
}
