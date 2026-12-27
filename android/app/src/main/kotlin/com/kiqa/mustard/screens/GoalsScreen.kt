package com.kiqa.mustard.screens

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
import androidx.compose.foundation.selection.toggleable
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Facts
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Tokens
import com.kiqa.mustard.core.generated.copy

/** Design only: nothing here is saved, and the goals shown are sample content. It starts working with memory, in Phase 4. */
@Composable fun GoalsScreen(app: AppModel) {
    val copy = Route.goals.copy
    /** Boxes ticked or unticked in the preview. */
    var changed by rememberSaveable { mutableStateOf(listOf<String>()) }
    val toggle = { id: String -> changed = if (id in changed) changed - id else changed + id }
    Page(app, Route.goals, if (app.phase == ScreenPhase.success) ({ IconButton(Icon.plus, "New goal") { app.inert() } }) else null) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(4) }
            ScreenPhase.empty -> { EmptyBlock("goals", copy.empty, app.later(Route.goals)); Section("What a goal holds") { RowList(Facts.goalParts) { Info(it.icon, it.title, it.body) } } }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); Goals(app, "Watching", app.samples!!.goals.filter { it.state != "done" }, changed, toggle) }
            ScreenPhase.success -> {
                Goals(app, "Watching", app.samples!!.goals.filter { it.state != "done" }, changed, toggle)
                Goals(app, "Finished", app.samples!!.goals.filter { it.state == "done" }, changed, toggle)
                Section("Start a new goal", "Pick an area") {
                    EvenGrid(Facts.goalAreas, listOf(3, 2, 1), 108.dp) { f, m ->
                        Row(m.panel(Tokens.Pixel.medium).clickable(role = Role.Button) { app.inert() }.heightIn(min = 52.dp).padding(horizontal = 12.dp, vertical = 10.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
                            PixelIcon(f.icon ?: Icon.goals, LocalLook.current.soft); T(f.title, medium = true, modifier = Modifier.weight(1f))
                        }
                    }
                }
            }
        }
    }
}

@Composable private fun Goals(app: AppModel, title: String, rows: List<GoalRow>, changed: List<String>, toggle: (String) -> Unit) = Section(title, "${rows.size}") {
    val look = LocalLook.current
    RowList(rows) { g ->
        val ticked = (g.state == "done") != (g.id in changed)
        val asks = g.state == "needs" && !ticked
        Box(Modifier.align(Alignment.Top).size(48.dp).toggleable(ticked, role = Role.Checkbox) { toggle(g.id) }.semantics { contentDescription = "Finished: ${g.title}" }, Alignment.Center) {
            Box(Modifier.size(22.dp).clip(PixelShape(2)).background(if (ticked) look.fill else Color.Transparent).border(2.dp, if (ticked) look.fill else look.edge, PixelShape(2)), Alignment.Center) {
                if (ticked) PixelIcon(Icon.check, look.onFill, size = 14.dp)
            }
        }
        Column(Modifier.weight(1f).semantics(mergeDescendants = true) { }, Arrangement.spacedBy(2.dp)) {
            T(g.title, color = if (ticked) look.soft else look.text, medium = true)
            T(g.latest, Type.small, look.soft, lines = if (largeText()) 6 else 2)
            T(if (asks) "Needs your yes · ${g.`when`}" else g.`when`, Type.caption, if (asks) look.accent else look.faint)
        }
        IconButton(Icon.more, "More about ${g.title}", Modifier.align(Alignment.Top), quiet = true) { app.inert() }
    }
}
