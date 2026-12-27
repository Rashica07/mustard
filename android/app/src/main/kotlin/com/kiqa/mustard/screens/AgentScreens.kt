package com.kiqa.mustard.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Facts
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.copy

private val levels = listOf("allow" to "Allow", "ask" to "Ask first", "off" to "Off")

@Composable fun ToolsScreen(app: AppModel) {
    val copy = Route.tools.copy
    Page(app, Route.tools) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(5) }
            ScreenPhase.empty -> { EmptyBlock("tools", copy.empty, app.later(Route.tools)); Section("Planned", "All of them will ask first") { RowList(Facts.tools) { Info(it.icon, it.title, it.body, "Off") } } }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); ToolList(app.samples!!.tools, "t2") }
            ScreenPhase.success -> {
                ToolList(app.samples!!.tools, "")
                Section("Always asked, whatever you choose") {
                    EvenGrid(listOf(Triple(Icon.trash, "Deleting", "Files, chats or memories"), Triple(Icon.send, "Sending", "Messages, posts and mail"), Triple(Icon.lock, "Passwords", "Mustard never types them")), listOf(3, 1), 210.dp, 24.dp, 0.dp) { r, m -> FactCell(r.first, r.second, r.third, m) }
                }
            }
        }
    }
}

@Composable private fun ToolList(tools: List<ToolRow>, failed: String) {
    val look = LocalLook.current
    var mine by rememberSaveable { mutableStateOf(mapOf<String, String>()) }
    RowList(tools) { t ->
        val broken = t.id == failed
        Column(Modifier.weight(1f), Arrangement.spacedBy(10.dp)) {
            Row(Modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
                PixelIcon(if (broken) Icon.problems else t.icon, if (broken) look.danger else look.soft)
                Words(t.name, if (broken) "Stopped answering, switched off" else t.about, below = if (broken) look.danger else look.soft)
            }
            Choice(t.name, levels, if (broken) "off" else mine[t.id] ?: t.policy) { mine = mine + (t.id to it) }
        }
    }
}

@Composable fun ActivityScreen(app: AppModel) {
    val copy = Route.activity.copy
    Page(app, Route.activity) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostCards(2) }
            ScreenPhase.empty -> EmptyBlock("activity", copy.empty, app.later(Route.activity))
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); Finished(app) }
            ScreenPhase.success -> { Running(app, app.samples!!.run); Finished(app) }
        }
    }
}

@Composable private fun Running(app: AppModel, r: RunNow) {
    val look = LocalLook.current
    var answer by rememberSaveable { mutableStateOf("") }
    Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(18.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) { T(r.title, Type.head, heading = true); T("${r.project} · ${r.started} · ${r.model}", Type.small, look.soft) }
        StepTrack(r.steps)
        Column(Modifier.fillMaxWidth().panel(fill = look.canvas, border = look.edge).padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) { LitPixel(); T(answer.ifEmpty { "Needs your yes" }, Type.small, look.accent, medium = true) }
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) { T(r.approval.title, Type.title); T(r.approval.body, color = look.soft) }
            EvenGrid(listOf(true, false), listOf(2, 1), 140.dp) { yes, m -> if (yes) ActionButton("Allow once", Icon.check, Kind.primary, m) { answer = "Allowed, in this preview" } else ActionButton("Refuse", modifier = m) { answer = "Refused, in this preview" } }
        }
        ActionButton("Stop the task", Icon.stop, modifier = Modifier.fillMaxWidth()) { app.inert() }
    }
}

/** Steps of a task as a path: filled is done, lit is now, hollow is still to come. */
@Composable private fun StepTrack(steps: List<RunStep>) = Column(Modifier.fillMaxWidth()) {
    val look = LocalLook.current
    steps.forEachIndexed { i, s ->
        Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) { stateDescription = when (s.state) { "done" -> "Done"; "asks" -> "Needs your yes"; else -> "Not started" } }, Arrangement.spacedBy(14.dp)) {
            Column(Modifier.padding(top = 5.dp), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                Box(Modifier.size(12.dp).background(when (s.state) { "done" -> look.text; "asks" -> look.accent; else -> Color.Transparent }).border(2.dp, if (s.state == "next") look.edge else Color.Transparent))
                if (i < steps.lastIndex) repeat(4) { Box(Modifier.size(2.dp).background(look.edge)) }
            }
            Column(Modifier.weight(1f).padding(bottom = 6.dp)) {
                T(s.text, color = if (s.state == "next") look.faint else look.text, medium = s.state == "asks")
                if (s.extra.isNotEmpty()) T(s.extra, Type.small, if (s.state == "asks") look.accent else look.faint)
            }
        }
    }
}

@Composable private fun Finished(app: AppModel) = Section("Finished", "Kept for 30 days") {
    RowList(app.samples!!.runs, { app.inert() }) { r -> Info(if (r.state == "done") Icon.check else Icon.problems, r.title, r.extra, r.`when`, next = true) }
}

@Composable fun NotificationsScreen(app: AppModel) {
    val copy = Route.notifications.copy
    var read by rememberSaveable { mutableStateOf(listOf<String>()) }
    val ok = app.phase == ScreenPhase.success
    Page(app, Route.notifications, if (ok) ({ IconButton(Icon.check, "Mark all as read") { read = app.samples!!.notices.map { it.id } } }) else null) {
        when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(4) }
            ScreenPhase.empty -> { EmptyBlock("notifications", copy.empty, app.later(Route.notifications)); Quiet(app) }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); Notices(app, read) }
            ScreenPhase.success -> { Notices(app, read); Quiet(app) }
        }
    }
}

@Composable private fun Notices(app: AppModel, read: List<String>) {
    val look = LocalLook.current
    app.samples!!.notices.groupBy { it.day }.forEach { (day, rows) ->
        val fresh = { n: Notice -> n.unread && n.id !in read }
        val new = rows.count(fresh)
        Section(day, if (new > 0) "$new new" else "") {
            RowList(rows) { n ->
                val on = fresh(n)
                PixelIcon(n.icon, if (on) look.text else look.faint)
                Body(n.`when`) { Words(n.title, n.body, colour = if (on) look.text else look.soft, medium = on) }
                LitPixel(if (on) Modifier.semantics { contentDescription = "New" } else Modifier, on)
            }
        }
    }
}

/** A day in 24 blocks, with the quiet hours lit. */
@Composable private fun Quiet(app: AppModel) = Section("Quiet hours", "22:00 to 07:00") {
    val look = LocalLook.current
    Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(12.dp)) {
        Column(Modifier.semantics(mergeDescendants = true) { contentDescription = "Quiet from 22:00 to 07:00" }, Arrangement.spacedBy(6.dp)) {
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(2.dp)) { repeat(24) { Box(Modifier.weight(1f).height(20.dp).background(if (it >= 22 || it < 7) look.accent else look.line)) } }
            Row(Modifier.fillMaxWidth().decoration(), Arrangement.SpaceBetween) { listOf("00", "06", "12", "18", "24").forEach { T(it, Type.caption, look.faint) } }
        }
        T(if (app.phase == ScreenPhase.success) "During quiet hours only a failure or a request for your yes gets through. Otherwise at most 6 an hour." else "This is the planned default, with at most 6 an hour. You will be able to change it.", Type.small, look.soft)
    }
}
