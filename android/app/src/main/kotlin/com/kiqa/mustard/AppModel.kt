package com.kiqa.mustard

import android.app.Application
import android.content.Context
import android.media.MediaPlayer
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.kiqa.mustard.core.AppSettings
import com.kiqa.mustard.core.Block
import com.kiqa.mustard.core.ChatRow
import com.kiqa.mustard.core.Markdown
import com.kiqa.mustard.core.Message
import com.kiqa.mustard.core.data.ModelChoice
import com.kiqa.mustard.core.data.ReplyState
import com.kiqa.mustard.core.data.StoredMessage
import com.kiqa.mustard.core.Navigator
import com.kiqa.mustard.core.OrbSignals
import com.kiqa.mustard.core.Samples
import com.kiqa.mustard.core.ScreenPhase
import com.kiqa.mustard.core.generated.OrbState
import com.kiqa.mustard.core.generated.Route
import com.kiqa.mustard.core.generated.Season
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

class MustardApp : Application() {
    /** Made on first use. Tests put their own here before the first screen opens. */
    var session: Session? = null
    fun session(): Session = session ?: Session(this).also { session = it }
}

@Suppress("EnumEntryName") enum class Sheet { none, more, context, model }

class AppModel(app: Application) : AndroidViewModel(app) {
    private val store = app.getSharedPreferences("settings", Context.MODE_PRIVATE)

    var settings by mutableStateOf(AppSettings.read(store.getString("settings", null))); private set
    var nav by mutableStateOf(Navigator(listOf(if (settings.welcomed) Route.home else Route.welcome))); private set
    /** The real chats and models. */
    val session: Session = (app as MustardApp).session()
    private var shown by mutableStateOf("")
    /** The unsent message. In the design preview it is the sample's, and nothing is saved. */
    var draft: String
        get() = if (preview != null) shown else session.text
        set(v) { if (preview != null) shown = v else session.setText(v) }
    var sheet by mutableStateOf(Sheet.none)
    var focusSearch by mutableIntStateOf(0)
    var focusComposer by mutableIntStateOf(0)
    /** null is the real app. Anything else is the labelled design preview, which only debug builds can switch on. */
    var preview by mutableStateOf<ScreenPhase?>(null); private set
    var samples by mutableStateOf<Samples?>(null); private set
    /** True for a moment after a preview button without a function was pressed. */
    var inertNote by mutableStateOf(false); private set
    var today by mutableStateOf<LocalDate>(LocalDate.now())
    var region by mutableStateOf(Locale.getDefault().country)
    /** Test runs change the look without touching what the user saved. */
    var saving = true
    var welcomeStep by mutableIntStateOf(0)
    private var inertJob: Job? = null

    val season get() = settings.engine.season(today, region)
    /** What the screen in front has to show. */
    val phase: ScreenPhase get() = preview ?: run {
        val has = when (nav.current) {
            Route.home, Route.history, Route.search -> session.chats.isNotEmpty()
            Route.chat -> session.messages.isNotEmpty()
            Route.problems -> session.problems.isNotEmpty()
            Route.backup -> session.backups.isNotEmpty()
            Route.models -> session.models.isNotEmpty()
            else -> false
        }
        if (has) ScreenPhase.success else ScreenPhase.empty
    }

    // What the screens list, real or sample
    val chatRows: List<ChatRow> get() = if (preview != null) (if (phase == ScreenPhase.empty) emptyList() else samples?.chats.orEmpty()) else session.chats.map { c ->
        val model = c.chat.model?.let { session.name(ModelChoice(c.chat.provider ?: "", it)) } ?: ""
        ChatRow(c.chat.id, c.chat.title, c.excerpt, whenWords(c.chat.updated), dayWords(c.chat.updated), "", model, c.branches)
    }
    /** A saved message as the chat screen draws it. */
    fun shownMessage(m: StoredMessage): Message {
        val blocks = m.files.map { Block("file", it.name, sizeWords(it.size.toLong())) } +
            (if (m.fromUser) listOfNotNull(Block("text", m.body).takeIf { m.body.isNotEmpty() }) else Markdown.blocks(m.body)) +
            m.sources.mapIndexed { i, s -> Block("cite", "${s.title} · ${s.url}", "${i + 1}") }
        return Message(m.id, if (m.fromUser) "you" else "mustard", m.model?.let { session.name(ModelChoice(m.provider ?: "", it)) } ?: "", whenWords(m.created), blocks)
    }
    fun openChat(id: String, at: String = "") { if (preview == null) session.openChat(id, at); open(Route.chat) }

    fun change(f: (AppSettings) -> AppSettings) { settings = f(settings); if (saving) store.edit().putString("settings", settings.data).apply() }

    fun open(r: Route) { sheet = Sheet.none; nav = nav.open(r); if (r == Route.search) focusSearch++ }
    /** False when there is nowhere left to go. */
    fun back(): Boolean { val n = nav.back() ?: return false; nav = n; return true }
    fun newChat() { if (preview != null) shown = "" else session.openChat(null); open(Route.chat); focusComposer++ }
    fun start(stack: List<Route>) { nav = Navigator(stack) }
    fun finishWelcome() { change { it.copy(welcomed = true) }; welcomeStep = 0; nav = Navigator() }

    fun inert() { inertNote = true; inertJob?.cancel(); inertJob = viewModelScope.launch { delay(2000); inertNote = false } }

    /** Only true things: it thinks while a reply is on its way, and shows trouble when the last one failed. */
    val orb: OrbState get() {
        val p = preview ?: return OrbSignals(setOfNotNull(when {
            session.anyBusy -> if (session.messages.lastOrNull()?.body?.isNotEmpty() == true) OrbState.working else OrbState.thinking
            nav.current == Route.chat && session.messages.lastOrNull()?.state == ReplyState.failed -> OrbState.error
            else -> null
        })).state
        val on = when {
            p == ScreenPhase.failure -> OrbState.error
            p == ScreenPhase.loading && nav.current == Route.chat -> OrbState.thinking
            p == ScreenPhase.loading -> OrbState.working
            p == ScreenPhase.success && nav.current == Route.voice -> OrbState.listening
            p == ScreenPhase.success && nav.current == Route.activity -> OrbState.working
            else -> null
        }
        return OrbSignals(setOfNotNull(on)).state
    }
    val orbNote get() = if (preview == null && !session.connected) "No AI is connected yet" else orb.meaning
    /** One line saying who answers. */
    val aiStatus: String get() {
        if (preview != null) return orb.label
        val c = session.choice?.takeIf { session.connected } ?: return "No AI is connected yet"
        return if (session.anyBusy) "Answering" else session.name(c)
    }

    /** [found] comes from a file that only debug builds contain. */
    fun show(p: ScreenPhase?, found: Samples?) {
        samples = found ?: samples
        preview = if (samples == null) null else p
        // A failed message goes back into the box. The real draft is untouched and returns when the preview ends.
        shown = if (preview == ScreenPhase.failure) samples?.messages?.find { it.id == "m3" }?.blocks?.first()?.text ?: "" else ""
    }
}

private val time = DateTimeFormatter.ofPattern("HH:mm", Locale.UK)
private val shortDay = DateTimeFormatter.ofPattern("d MMM", Locale.UK)
private val longDay = DateTimeFormatter.ofPattern("d MMMM", Locale.UK)
private fun local(ms: Long) = Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault())
fun whenWords(ms: Long): String = local(ms).let { if (it.toLocalDate() == LocalDate.now()) it.format(time) else it.format(shortDay) }
fun dayWords(ms: Long): String = local(ms).toLocalDate().let { if (it == LocalDate.now()) "Today" else if (it == LocalDate.now().minusDays(1)) "Yesterday" else it.format(longDay) }
fun sizeWords(bytes: Long): String = when { bytes < 1024 -> "$bytes B"; bytes < 1024 * 1024 -> "${bytes / 1024} KB"; else -> "%.1f MB".format(Locale.UK, bytes / 1048576.0) }

/** Season tones. Off unless switched on in Settings. */
object Tones {
    private var playing: MediaPlayer? = null
    fun play(context: Context, season: Season) {
        playing?.release()
        playing = MediaPlayer.create(
            context.applicationContext,
            when (season) { Season.winter -> R.raw.sound_winter; Season.spring -> R.raw.sound_spring; Season.summer -> R.raw.sound_summer; Season.autumn -> R.raw.sound_autumn; Season.christmas -> R.raw.sound_christmas },
        )?.apply { setOnCompletionListener { it.release(); if (playing === it) playing = null }; start() }
    }
}
