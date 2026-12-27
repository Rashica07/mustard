package com.kiqa.mustard.screens

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.kiqa.mustard.*
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.generated.Facts
import com.kiqa.mustard.core.generated.Icon
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Season
import com.kiqa.mustard.core.generated.SeasonCalendar
import com.kiqa.mustard.core.generated.Tokens
import com.kiqa.mustard.core.generated.copy
import kotlin.math.roundToInt

@Composable fun ModelsScreen(app: AppModel) {
    val copy = Route.models.copy
    Page(app, Route.models) {
        if (app.preview == null) { LiveModels(app) } else when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(4) }
            ScreenPhase.empty -> {
                EmptyBlock("models", copy.empty, app.later(Route.models))
                // The model built into macOS does not exist on a phone.
                Section("Planned", "Free ones only, and you pick") { RowList(Facts.providers.filter { !it.extra.startsWith("Stays") }) { Info(Icon.globe, it.title, it.body, "Not connected") } }
                T("Both send your text to another company. That is why each one is off until you switch it on.", Type.small, LocalLook.current.soft)
            }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); ModelList(app, "OmniRoute") }
            ScreenPhase.success -> { ModelList(app, ""); Section("If a model does not answer") { RowList(listOf(0), { app.inert() }) { Info(Icon.branch, "Mustard stops and tells you", "It never switches to another company by itself, because that would send your text there.", next = true) } } }
        }
    }
}

@Composable private fun ModelList(app: AppModel, without: String) {
    val look = LocalLook.current
    var chosen by rememberSaveable { mutableStateOf("g1") }
    app.samples!!.models.filter { it.provider != without && !it.local }.groupBy { it.provider }.forEach { (provider, rows) ->
        Section(provider, "Your text leaves this phone") {
            Column(Modifier.fillMaxWidth().panel()) {
                rows.forEachIndexed { i, m ->
                    val on = m.id == chosen
                    if (i > 0) Hairline(Modifier.padding(horizontal = 16.dp))
                    Row(Modifier.fillMaxWidth().selectable(on, role = Role.RadioButton) { chosen = m.id }.padding(horizontal = 16.dp, vertical = 12.dp), Arrangement.spacedBy(14.dp)) {
                        Box(Modifier.padding(top = 2.dp).size(20.dp).clip(PixelShape(2)).border(2.dp, if (on) look.text else look.edge, PixelShape(2)), Alignment.Center) { if (on) Box(Modifier.size(8.dp).background(look.accent)) }
                        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                            T(m.name, medium = true); T(m.about, Type.small, look.soft)
                            Buttons(Modifier.padding(top = 6.dp)) { m.can.forEach { Tag(it) } }
                            T(m.state, Type.caption, look.faint, Modifier.padding(top = 4.dp))
                        }
                    }
                }
            }
        }
    }
}

@Composable fun SettingsScreen(app: AppModel) {
    val look = LocalLook.current
    val context = LocalContext.current
    val copy = Route.settings.copy
    val s = app.settings
    Page(app, Route.settings) {
        if (app.phase == ScreenPhase.loading) LoadingBlock(copy.loading)
        if (app.phase == ScreenPhase.failure) TroubleBlock(app, copy.failure)
        Section("Appearance") {
            Choice("Theme", listOf(Theme.system to "Automatic", Theme.light to "Light", Theme.dark to "Dark"), s.theme) { v -> app.change { it.copy(theme = v) } }
            RowList(listOf(0), { try { context.startActivity(Intent(Settings.ACTION_DISPLAY_SETTINGS)) } catch (_: ActivityNotFoundException) { } }) { Info(null, "Text size", "${(fontScale() * 100).roundToInt()} %, set in Android", next = true) }
        }
        Section("Season", if (s.season == null) "${app.season.title} now, by date" else "Picked by you") {
            SeasonTiles(app)
            Column(Modifier.fillMaxWidth().panel()) {
                Labelled("Where you live", if (s.hemisphere == Hemisphere.auto) "From this phone's region" else "Set by hand") { Choice("Hemisphere", listOf(Hemisphere.auto to "By region", Hemisphere.north to "North", Hemisphere.south to "South"), s.hemisphere) { v -> app.change { it.copy(hemisphere = v) } } }
                Hairline(Modifier.padding(horizontal = 16.dp))
                Labelled("Seasons start", if (s.calendar == SeasonCalendar.meteorological) "1 March, June, September, December" else "At the equinox and the solstice") { Choice("Seasons start", listOf(SeasonCalendar.meteorological to "On the 1st", SeasonCalendar.astronomical to "By the sun"), s.calendar) { v -> app.change { it.copy(calendar = v) } } }
                Hairline(Modifier.padding(horizontal = 16.dp))
                SwitchRow("Christmas look", "8 December to 6 January", s.christmas) { v -> app.change { it.copy(christmas = v) } }
            }
        }
        Section("Sound and motion") {
            Column(Modifier.fillMaxWidth().panel()) {
                SwitchRow("Season sounds", "One short tone when you pick a season", s.sounds) { v -> app.change { it.copy(sounds = v) } }
                if (s.sounds) ActionButton("Play the sound of ${app.season.title}", Icon.sound, Kind.quiet, Modifier.fillMaxWidth().padding(horizontal = 4.dp)) { Tones.play(context, app.season) }
                Hairline(Modifier.padding(horizontal = 16.dp))
                SwitchRow("Keep still", "The orb and the weather stop moving. Also on when Android removes animations.", s.stillness) { v -> app.change { it.copy(stillness = v) } }
            }
        }
        Section("Everything else") {
            RowList(listOf(Route.models, Route.privacy, Route.transfer, Route.backup, Route.problems, Route.welcome), { app.open(it) }) { Info(it.icon, it.title, it.copy.purpose, next = true) }
            T("Mustard 0.1. It reaches the internet only for the AI you connect.", Type.small, look.faint, Modifier.fillMaxWidth(), align = TextAlign.Center)
        }
    }
}

@Composable private fun Labelled(title: String, text: String, control: @Composable () -> Unit) = Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp), Arrangement.spacedBy(10.dp)) { Words(title, text); control() }

/** A picture of each season to choose from. "By date" shows today's. */
@Composable fun SeasonTiles(app: AppModel) {
    val look = LocalLook.current
    val context = LocalContext.current
    EvenGrid(listOf(null) + Season.entries, listOf(6, 3, 2), 100.dp) { s, m ->
        val on = app.settings.season == s
        val shown = app.settings.engine.copy(choice = s).season(app.today, app.region)
        Column(
            m.clip(PixelShape()).background(look.canvas).border(if (on) 2.dp else 1.dp, if (on) look.text else look.line, PixelShape())
                .selectable(on, role = Role.RadioButton) { app.change { it.copy(season = s) }; if (app.settings.sounds) Tones.play(context, shown) }
                .semantics { contentDescription = if (s == null) "By date, now ${shown.title}" else s.title },
        ) {
            Scene(Modifier.fillMaxWidth().height(88.dp), cell = 1.dp, shift = shown.tileShift, lift = shown.tileLift, season = shown)
            Row(Modifier.fillMaxWidth().heightIn(min = 40.dp).padding(4.dp), Arrangement.spacedBy(5.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) { if (on) LitPixel(); T(s?.title ?: "By date", Type.small, if (on) look.text else look.soft, medium = on, lines = 1) }
        }
    }
}

@Composable fun PrivacyScreen(app: AppModel) {
    val copy = Route.privacy.copy
    Page(app, Route.privacy) {
        if (app.preview == null) { LivePrivacy(app) } else when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(4) }
            ScreenPhase.empty -> {
                EmptyBlock("privacy", copy.empty)
                Flows(Facts.privacyRows.map { ShareRow(it.icon ?: Icon.lock, it.title, it.body, it.extra) })
                Section("Permissions", "Asked only when needed") {
                    EvenGrid(Facts.permissions, listOf(4, 2, 1), 150.dp) { f, m -> Row(m.panel(Tokens.Pixel.medium).padding(12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Info(f.icon, f.title, f.body) } }
                }
                Erase(app)
            }
            ScreenPhase.failure -> {
                TroubleBlock(app, copy.failure)
                Section("Still on this phone") { RowList(app.samples!!.leftovers) { Info(it.icon, it.title, it.body) } }
            }
            ScreenPhase.success -> { Flows(app.samples!!.shares); MayRemember(); Erase(app) }
        }
    }
}

/** What is kept where and who gets it. A table would be too narrow for a phone, so each row says it in words. */
@Composable fun Flows(rows: List<ShareRow>) = Section("What goes where") {
    val look = LocalLook.current
    RowList(rows) { r ->
        val sent = r.who != "Nobody"
        PixelIcon(r.icon, look.soft)
        val to = @Composable { align: TextAlign -> Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) { if (sent) LitPixel(); T(if (sent) "Sent to ${r.who}" else "Sent to nobody", Type.small, if (sent) look.text else look.soft, if (align == TextAlign.End) Modifier.widthIn(max = 130.dp) else Modifier, medium = sent, align = align) } }
        val large = largeText()
        Column(Modifier.weight(1f)) { Words(r.what, r.place); if (large) to(TextAlign.Start) }
        if (!large) to(TextAlign.End)
    }
}

@Composable private fun MayRemember() = Section("Who may see your memory", "Off until you allow it") {
    var on by rememberSaveable { mutableStateOf(listOf<String>()) }
    Column(Modifier.fillMaxWidth().panel()) {
        listOf("Gemini" to "Goes to Google", "OmniRoute" to "Can reach several companies").forEachIndexed { i, (name, text) ->
            if (i > 0) Hairline(Modifier.padding(horizontal = 16.dp))
            SwitchRow(name, text, name in on) { on = if (it) on + name else on - name }
        }
    }
}

@Composable private fun Erase(app: AppModel) = Section("Delete") {
    var asking by rememberSaveable { mutableStateOf(false) }
    val real = app.preview == null
    Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(14.dp)) {
        Words(if (real) "Delete my settings" else "Delete everything", if (real) "They are all this version stores" else "Chats, memory, files and keys on this device")
        if (asking) EvenGrid(listOf(false, true), listOf(2, 1), 140.dp) { yes, m -> if (yes) ActionButton("Yes, delete", Icon.trash, Kind.danger, m) { asking = false; if (real) { app.change { AppSettings() }; app.open(Route.welcome) } } else ActionButton("Keep them", modifier = m) { asking = false } }
        else ActionButton("Delete", Icon.trash, Kind.danger, Modifier.fillMaxWidth()) { asking = true }
    }
}

@Composable fun TransferScreen(app: AppModel) {
    val look = LocalLook.current
    val copy = Route.transfer.copy
    val howto = @Composable { Section("How to ask for your export") { RowList(Facts.exports) { Info(Icon.document, it.title, it.body) } } }
    Page(app, Route.transfer) {
        if (app.preview == null) { LiveTransfer(app) } else when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostCards(1) }
            ScreenPhase.empty -> { EmptyBlock("transfer", copy.empty, app.later(Route.transfer)); howto() }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); howto() }
            ScreenPhase.success -> {
                val f = app.samples!!.found
                Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(18.dp)) {
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) { T("Found in ${f.file}", Type.head, heading = true); T("From ${f.source}. Nothing has been added yet.", color = look.soft) }
                    EvenGrid(f.rows, listOf(4, 2, 1), 120.dp) { r, m -> Column(m.semantics(mergeDescendants = true) { }) { T(r[1], Type.head); T(r[0], Type.small, look.soft) } }
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        ActionButton("Add to Mustard", Icon.check, Kind.primary, Modifier.fillMaxWidth()) { app.inert() }
                        EvenGrid(listOf("Choose chats", "Leave it"), listOf(2, 1), 130.dp) { t, m -> ActionButton(t, modifier = m) { app.inert() } }
                    }
                }
                Section("Take your data out", "Readable without Mustard") {
                    RowList(listOf(Triple(Icon.chat, "Chats", "Markdown, one file per chat"), Triple(Icon.memory, "Memory", "The folder as it is"), Triple(Icon.settings, "Everything", "One zip with files and settings"))) { r -> Info(r.first, r.second, r.third); ActionButton("Export", label = "Export ${r.second}") { app.inert() } }
                }
                Section("Earlier") { RowList(app.samples!!.imports) { Info(Icon.check, it.name, it.extra, it.`when`) } }
            }
        }
    }
}

@Composable fun BackupScreen(app: AppModel) {
    val look = LocalLook.current
    val copy = Route.backup.copy
    val older = @Composable { Section("Older", "The last 7 are kept") { RowList(app.samples!!.backups.drop(1)) { Info(if (it.state == "Not tested") Icon.backup else Icon.check, it.`when`, it.state, it.size) } } }
    Page(app, Route.backup) {
        if (app.preview == null) { LiveBackup(app) } else when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostCards(1) }
            ScreenPhase.empty -> { EmptyBlock("backup", copy.empty, app.later(Route.backup)); Section("How it will work") { EvenGrid(Facts.backupSteps, listOf(3, 1), 210.dp, 24.dp, 0.dp) { f, m -> FactCell(f.icon, f.title, f.body, m) } } }
            ScreenPhase.failure -> { TroubleBlock(app, copy.failure); older() }
            ScreenPhase.success -> {
                val b = app.samples!!.backups.first()
                Column(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(16.dp)) {
                    Column(Modifier.semantics(mergeDescendants = true) { }, Arrangement.spacedBy(4.dp)) {
                        T("Last backup", Type.small, look.soft); T(b.`when`, Type.display)
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) { PixelIcon(Icon.check, look.good, size = 14.dp); T("${b.state} · ${b.size}", color = look.soft) }
                    }
                    EvenGrid(listOf(true, false), listOf(2, 1), 160.dp) { now, m -> if (now) ActionButton("Back up now", Icon.backup, Kind.primary, m) { app.inert() } else ActionButton("Restore", Icon.retry, modifier = m) { app.inert() } }
                }
                older()
                Section("Recovery code") { RowList(listOf(0)) { Column(Modifier.weight(1f), Arrangement.spacedBy(12.dp)) { Words("Without it nobody can open a backup, not even you", "Write it on paper. Mustard shows it once more after you unlock this phone."); ActionButton("Show", Icon.lock, modifier = Modifier.fillMaxWidth(), label = "Show the recovery code") { app.inert() } } } }
            }
        }
    }
}

@Composable fun ProblemsScreen(app: AppModel) {
    val look = LocalLook.current
    val copy = Route.problems.copy
    Page(app, Route.problems) {
        if (app.preview == null && app.session.problems.isNotEmpty()) { LiveProblems(app) } else when (app.phase) {
            ScreenPhase.loading -> { LoadingBlock(copy.loading); GhostRows(3) }
            ScreenPhase.empty -> { EmptyBlock("problems", copy.empty); Section("What the codes mean") { EvenGrid(Facts.problemKinds, listOf(4, 2, 1), 130.dp, 24.dp, 0.dp) { f, m -> FactCell(null, f.title, f.body, m) } } }
            ScreenPhase.failure -> TroubleBlock(app, copy.failure)
            ScreenPhase.success -> {
                val (open, solved) = app.samples!!.problems.partition { it.open }
                Section("Open", "${open.size}") {
                    open.forEach { p ->
                        Row(Modifier.fillMaxWidth().panel().padding(16.dp), Arrangement.spacedBy(14.dp)) {
                            PixelIcon(Icon.problems, look.danger)
                            Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
                                T(p.title, medium = true); T(p.body, color = look.soft); T("${p.code} · ${p.`when`}", Type.caption, look.faint)
                                Route.entries.find { it.name == p.to }?.let { to -> ActionButton(p.fix, modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) { app.open(to) } }
                            }
                        }
                    }
                }
                Section("Solved") { RowList(solved) { Info(Icon.check, it.title, it.body, "${it.code} · ${it.`when`}") } }
            }
        }
    }
}

@Composable fun WelcomeScreen(app: AppModel) = BoxWithConstraints(Modifier.fillMaxSize()) {
    val look = LocalLook.current
    val copy = Route.welcome.copy
    val step = app.welcomeStep.coerceIn(0, Facts.welcomeSteps.lastIndex)
    val sky = if (maxHeight < LowHeight) maxHeight * 0.38f else (maxHeight * if (step == 2) 0.36f else 0.56f).coerceIn(220.dp, 560.dp)
    androidx.activity.compose.BackHandler(step > 0) { app.welcomeStep = step - 1 }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.fillMaxWidth().height(sky), Alignment.Center) { Scene(Modifier.fillMaxSize()); Drift(Modifier.fillMaxSize(), 50); Orb(app.orb, (sky * 0.56f).coerceAtMost(290.dp), "Your assistant") }
        Column(Modifier.widthIn(max = 560.dp).fillMaxWidth().navigationBarsPadding().padding(horizontal = 20.dp).padding(top = 20.dp, bottom = 24.dp), Arrangement.spacedBy(22.dp), Alignment.CenterHorizontally) {
            when (app.phase) {
                ScreenPhase.loading -> LoadingBlock(copy.loading)
                ScreenPhase.failure -> TroubleBlock(app, copy.failure)
                else -> {
                    val now = Facts.welcomeSteps[step]
                    val last = step == Facts.welcomeSteps.lastIndex
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp), horizontalAlignment = Alignment.CenterHorizontally) { T(now.title, Type.display, align = TextAlign.Center, heading = true); T(now.body, color = look.soft, align = TextAlign.Center) }
                    if (step == 2) SeasonTiles(app)
                    if (last && app.preview == null) ActionButton("Connect an AI", kind = Kind.quiet) { app.finishWelcome(); app.open(Route.models) }
                    Row(Modifier.semantics(mergeDescendants = true) { contentDescription = "Step ${step + 1} of ${Facts.welcomeSteps.size}" }, Arrangement.spacedBy(6.dp)) { repeat(Facts.welcomeSteps.size) { Box(Modifier.size(24.dp, 6.dp).background(if (it == step) look.accent else look.line)) } }
                    EvenGrid(listOf(false, true), listOf(2, 1), 140.dp) { next, m ->
                        if (next) ActionButton(if (last) "Open Mustard" else copy.empty.action, kind = Kind.primary, modifier = m) { if (last) app.finishWelcome() else app.welcomeStep = step + 1 }
                        else if (step == 0) ActionButton("Skip", modifier = m) { app.finishWelcome() } else ActionButton("Back", Icon.back, modifier = m) { app.welcomeStep = step - 1 }
                    }
                }
            }
        }
    }
}
