package com.kiqa.mustard

import android.content.Context
import android.net.Uri
import android.util.Log
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.ai.*
import com.kiqa.mustard.core.data.*
import java.io.File
import java.time.LocalDate
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import kotlinx.coroutines.*
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json

sealed interface Link { data object NotSetUp : Link; data object Checking : Link; data object Connected : Link; data class Failed(val code: String) : Link }
@Serializable data class Fallback(val on: Boolean = false, val order: List<ModelChoice> = emptyList())
@Serializable data class BackupNote(val at: Long, val size: Long, val file: String)
enum class SendResult { Sent, Nothing, NoModel }

/** Where the real data is and where the AI is reached. Tests point both elsewhere. */
data class Setup(val folder: String = "data", val secrets: String = "secrets", val gemini: String = GeminiProvider.ADDRESS)

/**
 * The real chats, models and keys behind the screens. One for the whole app, so that an answer keeps arriving while the
 * screen is turned or closed, and so that there is only ever one open database.
 */
class Session(private val context: Context, val setup: Setup = Setup()) {
    private val secrets = Secrets(context, setup.secrets)
    private val prefs = context.getSharedPreferences(setup.secrets + "-notes", Context.MODE_PRIVATE)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    var store: Store? = null; private set
    /** Why the saved data could not be opened. Nothing is deleted when this happens. */
    var broken by mutableStateOf<String?>(null); private set

    var chats by mutableStateOf(listOf<ChatSummary>()); private set
    var open by mutableStateOf<String?>(null); private set
    var messages by mutableStateOf(listOf<StoredMessage>()); private set
    private val texts = mutableStateMapOf<String, String>()
    private val files = mutableStateMapOf<String, List<FileRef>>()
    private val saving = mutableMapOf<String, Job>()
    private val jobs = mutableStateMapOf<String, Job>()

    var link by mutableStateOf<Link>(Link.NotSetUp); private set
    var models by mutableStateOf(listOf<ModelInfo>()); private set
    var chosen by mutableStateOf<ModelChoice?>(null); private set
    /** Used for the next message only. */
    var once by mutableStateOf<ModelChoice?>(null)
    var reply by mutableStateOf(ReplySettings()); private set
    var fallback by mutableStateOf(Fallback()); private set
    var problems by mutableStateOf(listOf<Problem>()); private set
    var backups by mutableStateOf(listOf<BackupNote>()); private set
    /** A short word about the last thing that was done, shown where it was done. */
    var note by mutableStateOf("")
    var hasKey by mutableStateOf(false); private set
    /** What the provider said about a failed answer, by message. In memory only. */
    val why = mutableStateMapOf<String, ReplyError>()

    private fun log(e: ReplyError, model: String) { Log.w("Mustard", "AI call failed: ${e.code} ${e.detail} model=$model") }

    init {
        try {
            val folder = File(context.filesDir, setup.folder)
            val db = File(folder, "mustard.db")
            store = Store(sqlCipher, db, secrets.databaseKey(creating = !db.exists()), File(context.cacheDir, setup.folder))
        } catch (e: Exception) {
            broken = if ((e as? StoreError)?.kind == StoreError.Kind.KeyMissing) "The key for your saved data is missing." else "Your saved data could not be opened."
        }
        backups = prefs.getString("backups", null)?.let { runCatching { Json.decodeFromString(ListSerializer(BackupNote.serializer()), it) }.getOrNull() } ?: emptyList()
        load()
    }

    private inline fun <reified T> kept(key: String): T? = store?.setting(key)?.let { runCatching { Json.decodeFromString<T>(it) }.getOrNull() }
    private fun attempt(work: (Store) -> Unit) {
        val s = store ?: return
        try { work(s) } catch (e: Exception) { note = if ((e as? StoreError)?.kind == StoreError.Kind.TooLarge) "Files can be at most 12 MB together." else "That could not be saved." }
    }

    /** Reads everything that the screens show. Used at the start and after a restore. */
    private fun load() {
        val s = store ?: return
        chosen = kept("model"); reply = kept("reply") ?: ReplySettings(); fallback = kept("fallback") ?: Fallback()
        models = (kept<List<ModelInfo>>("models") ?: emptyList()).filter { it.choice.provider == "gemini" }
        texts.clear(); files.clear(); once = null
        hasKey = secrets["gemini-key"] != null
        link = if (!hasKey) Link.NotSetUp else if (models.isNotEmpty()) Link.Connected else Link.Checking
        // The chat that was open last comes back.
        open = s.setting("open")?.takeIf { s.chat(it) != null }
        refresh()
    }

    fun refresh() {
        val s = store ?: return
        chats = s.chats()
        problems = s.problems()
        messages = open?.let { s.path(it) } ?: emptyList()
    }

    // Chats

    val title get() = chats.firstOrNull { it.chat.id == open }?.chat?.title ?: "New chat"
    fun message(id: String) = messages.firstOrNull { it.id == id }

    fun openChat(id: String?, at: String = "") {
        once = null; note = ""
        attempt { if (at.isNotEmpty()) it.show(at); it.set("open", id) }
        open = id
        refresh()
    }

    /** Stops the answers and waits until their last words are written, so nothing lands after a delete or restore. */
    private suspend fun halt(ids: Collection<String>) = ids.mapNotNull { jobs[it] }.onEach { it.cancel() }.joinAll()

    fun delete(chat: String) = scope.launch {
        halt(listOf(chat))
        attempt { it.deleteChat(chat); if (open == chat) it.set("open", null) }
        if (open == chat) open = null
        texts.remove(chat); files.remove(chat)
        refresh()
    }
    fun rename(chat: String, title: String) { attempt { it.rename(chat, title) }; refresh() }
    fun deleteFile(id: String) { attempt { it.removeFile(id) }; files.clear(); refresh() }

    // The unsent message

    private val box get() = open ?: "new"
    val text get() = texts[box] ?: store?.draft(box) ?: ""
    /** Kept at once in memory and written shortly after, so typing stays quick. */
    fun setText(value: String) {
        val k = box
        texts[k] = value
        saving[k]?.cancel()
        saving[k] = scope.launch { delay(300); attempt { it.saveDraft(k, value) }; saving.remove(k) }
    }
    /** When the app goes to the background: there may be no later chance. */
    fun flush() {
        saving.forEach { (k, job) -> job.cancel(); attempt { it.saveDraft(k, texts[k] ?: "") } }
        saving.clear()
    }

    val draftFiles get() = files[box] ?: store?.draftFiles(box) ?: emptyList()

    fun attach(uris: List<Uri>) {
        val k = box
        note = ""
        scope.launch {
            for (uri in uris) {
                val name = context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null } ?: uri.lastPathSegment ?: "file"
                val data = withContext(Dispatchers.IO) { runCatching { context.contentResolver.openInputStream(uri)?.use { it.readNBytes(SEND_LIMIT + 1) } }.getOrNull() }
                if (data == null) { note = "$name could not be read."; continue }
                if (data.size > SEND_LIMIT) { note = "$name is larger than 12 MB."; continue }
                var mime = context.contentResolver.getType(uri) ?: MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "")) ?: "application/octet-stream"
                // Source code and other plain text has all sorts of types; what matters is that it reads as text.
                if (!mime.startsWith("image/") && mime != "application/pdf" && FilePart(name, "text/plain", data).asText != null) mime = "text/plain"
                if (!mime.startsWith("image/") && mime != "application/pdf" && mime != "text/plain") { note = "$name: only pictures, PDF and text files can be sent."; continue }
                attempt { it.attach(k, name, mime, data) }
            }
            files[k] = store?.draftFiles(k) ?: emptyList()
        }
    }
    fun detach(file: String) { attempt { it.removeFile(file) }; files[box] = store?.draftFiles(box) ?: emptyList() }

    // Sending

    /** A backup made on the Mac may name a provider this phone does not have. Such a choice is passed over. */
    private fun usable(c: ModelChoice?) = c?.takeIf { it.provider == "gemini" }
    private val standard get() = usable(chosen) ?: (models.firstOrNull { "flash" in it.choice.model } ?: models.firstOrNull())?.choice
    private fun chatChoice(id: String?) = chats.firstOrNull { it.chat.id == id }?.chat?.let { c -> usable(c.provider?.let { p -> c.model?.let { ModelChoice(p, it) } }) }
    /** Who answers in this chat: the one-off choice, then the chat's own, then the standard one. */
    val choice get() = once ?: chatChoice(open) ?: standard
    fun name(c: ModelChoice) = models.firstOrNull { it.choice == c }?.name ?: c.model
    val connected get() = hasKey && choice != null
    val busy get() = open != null && open in jobs
    val anyBusy get() = jobs.isNotEmpty()

    fun send(): SendResult {
        val words = text.trim()
        val k = box
        if (words.isEmpty() && draftFiles.isEmpty()) return SendResult.Nothing
        val c = choice?.takeIf { connected } ?: return SendResult.NoModel
        if (busy) return SendResult.Nothing
        saving.remove(k)?.cancel()
        var turn: Turn? = null
        attempt { turn = it.send(open, words, k, c); it.set("open", turn!!.chatId) }
        val t = turn ?: return SendResult.Nothing
        texts[k] = ""; files[k] = emptyList(); once = null; open = t.chatId
        start(t, c)
        return SendResult.Sent
    }

    fun retry(messageId: String) {
        val c = choice.takeIf { connected } ?: return
        if (busy) return
        var turn: Turn? = null
        attempt { turn = it.retry(messageId, c) }
        turn?.let { once = null; start(it, c) }
    }
    fun edit(messageId: String, words: String) {
        val c = choice.takeIf { connected } ?: return
        if (busy || words.isBlank()) return
        var turn: Turn? = null
        attempt { turn = it.edit(messageId, words, c) }
        turn?.let { start(it, c) }
    }
    /** Another version of a message, one before or one after. */
    fun step(messageId: String, by: Int) {
        val m = message(messageId) ?: return
        val to = m.versions.getOrNull(m.versions.indexOf(messageId) + by) ?: return
        if (busy) return
        attempt { it.show(to) }
        refresh()
    }
    fun branch(messageId: String) {
        if (busy) return
        attempt { it.branch(messageId) }
        refresh()
        note = "What you write next starts a new branch here."
    }

    private fun provider(name: String): Provider {
        if (name != "gemini") throw ReplyError.noSuchModel
        return GeminiProvider(secrets["gemini-key"] ?: throw ReplyError.badKey, setup.gemini)
    }

    private fun start(turn: Turn, choice: ModelChoice) {
        val s = store ?: return
        val id = turn.chatId
        note = ""
        val others = if (fallback.on) fallback.order.filter { it != choice && it.provider == "gemini" } else emptyList()
        val settings = reply
        val job = scope.launch(Dispatchers.Default, CoroutineStart.LAZY) {
            try { Replier(s, ::provider) { e, c -> log(e, c.model); scope.launch { why[turn.replyId] = e } }.answer(turn, listOf(choice) + others, settings) { m -> scope.launch { arrived(m) } } }
            finally { withContext(NonCancellable + Dispatchers.Main) { jobs.remove(id); refresh() } }
        }
        jobs[id] = job
        refresh()
        job.start()
    }
    private fun arrived(m: StoredMessage) {
        if (m.chatId !in jobs) return
        messages = messages.map { if (it.id == m.id) m.copy(files = it.files, versions = it.versions) else it }
    }

    fun stop(chat: String? = open) { jobs[chat]?.cancel() }

    // Provider

    /** The key goes to the keystore and nowhere else. */
    fun setKey(key: String?) {
        val k = key?.trim()?.takeIf { it.isNotEmpty() }
        try { secrets["gemini-key"] = k } catch (_: Exception) { note = "The phone did not take the key."; return }
        hasKey = k != null
        if (k != null) check() else {
            models = emptyList(); keep("models", null); use(null); keep("fallback", null); fallback = Fallback(); link = Link.NotSetUp
            attempt { it.solve("gemini") }; refresh()
        }
    }

    /** Asks which models there are. No chat text is sent. */
    fun check() = scope.launch {
        if (!hasKey) { link = Link.NotSetUp; return@launch }
        link = Link.Checking
        try {
            models = withContext(Dispatchers.IO) { provider("gemini").models() }
            keep("models", Json.encodeToString(ListSerializer(ModelInfo.serializer()), models))
            link = Link.Connected
            attempt { it.solve("gemini") }
            if (chosen == null || models.none { it.choice == chosen }) { chosen = null; use(standard) }
        } catch (e: CancellationException) { throw e }
        catch (e: Exception) {
            val error = e as? ReplyError ?: ReplyError("AI-05", e.javaClass.simpleName)
            log(error, "(model list)")
            val code = error.code
            link = Link.Failed(code)
            attempt { it.report(code, "gemini") }
        }
        refresh()
    }

    private fun keep(key: String, value: String?) = attempt { it.set(key, value) }
    fun use(c: ModelChoice?) { chosen = c; keep("model", c?.let { Json.encodeToString(ModelChoice.serializer(), it) }) }
    /** In an open chat the choice is that chat's; otherwise it becomes the standard one. */
    fun useHere(c: ModelChoice) {
        val id = open
        if (id != null) { attempt { it.setModel(id, c) }; refresh() } else use(c)
        once = null
    }
    fun changeReply(value: ReplySettings) { reply = value; keep("reply", Json.encodeToString(ReplySettings.serializer(), value)) }
    fun setFallbackTo(value: Fallback) { fallback = value; keep("fallback", Json.encodeToString(Fallback.serializer(), value)) }

    // Search, export, backup, delete

    fun search(words: String) = store?.search(words) ?: emptyList()
    fun counts() = store?.counts() ?: Counts(0, 0, 0)
    fun sentFiles() = store?.sentFiles() ?: emptyList()

    fun export(to: Uri) = scope.launch {
        val s = store ?: return@launch
        note = try {
            withContext(Dispatchers.IO) {
                ZipOutputStream(context.contentResolver.openOutputStream(to, "wt")!!).use { zip -> Export.write(s) { path, bytes -> zip.putNextEntry(ZipEntry(path)); zip.write(bytes); zip.closeEntry() } }
            }
            "Saved. It is not encrypted."
        } catch (_: Exception) { "The export could not be written." }
    }

    /** Made once and kept, so every backup opens with the same code. The flag says it has not been shown before. */
    fun recoveryCode(): Pair<String, Boolean> = secrets["recovery-code"]?.let { it to false } ?: (RecoveryCode.make().also { secrets["recovery-code"] = it } to true)

    private fun scratchFile(name: String) = File(context.cacheDir, setup.folder + "/" + name).apply { parentFile!!.mkdirs(); delete() }

    /** Built and checked in private storage, copied out, read back and compared. */
    fun backUp(to: Uri, file: String) = scope.launch {
        val s = store ?: return@launch
        flush()
        note = try {
            val (code, _) = recoveryCode()
            val size = withContext(Dispatchers.IO) {
                val made = scratchFile("out.mustardbackup")
                try {
                    Backup.write(s, made, code)
                    context.contentResolver.openOutputStream(to, "wt")!!.use { out -> made.inputStream().use { it.copyTo(out) } }
                    val back = context.contentResolver.openInputStream(to)!!.use { it.readBytes() }
                    check(back.contentEquals(made.readBytes())) { "the saved file differs" }
                    made.length()
                } finally { made.delete() }
            }
            backups = (listOf(BackupNote(System.currentTimeMillis(), size, file)) + backups).take(7)
            prefs.edit().putString("backups", Json.encodeToString(ListSerializer(BackupNote.serializer()), backups)).apply()
            "Saved and opened again to be sure it works."
        } catch (e: Exception) { attempt { it.report("BACK-02", null) }; refresh(); "The backup was not finished. Check there is free space." }
    }

    private suspend fun <T> withCopy(of: Uri, work: (File) -> T): T = withContext(Dispatchers.IO) {
        val f = scratchFile("in.mustardbackup")
        try { context.contentResolver.openInputStream(of)!!.use { input -> f.outputStream().use { input.copyTo(it) } }; work(f) } finally { f.delete() }
    }
    private fun refusal(e: Exception) = when ((e as? StoreError)?.kind) {
        StoreError.Kind.WrongCode -> "That code does not open this file."
        StoreError.Kind.TooNew -> "This backup was made by a newer Mustard."
        else -> "This file is damaged or is not a Mustard backup. Nothing was changed."
    }

    /** Opens a backup without changing anything. */
    suspend fun checkBackup(of: Uri, code: String): Result<Backup.Contents> {
        val s = store ?: return Result.failure(Exception("Saved data is not open."))
        return try { Result.success(withCopy(of) { Backup.check(s, it, code) }) } catch (e: Exception) { Result.failure(Exception(refusal(e))) }
    }

    suspend fun restore(of: Uri, code: String): String {
        val s = store ?: return "Saved data is not open."
        halt(jobs.keys.toList()); flush()
        return try {
            withCopy(of) { Backup.restore(s, it, code) }
            load()
            "Restored. Your key was not in the backup and has not changed."
        } catch (e: Exception) { refusal(e) }
    }

    fun deleteEverything(then: () -> Unit = {}) = scope.launch {
        halt(jobs.keys.toList())
        saving.values.forEach { it.cancel() }; saving.clear()
        attempt { it.deleteEverything() }
        for (k in listOf("gemini-key", "recovery-code")) secrets[k] = null
        prefs.edit().clear().apply(); backups = emptyList()
        File(context.cacheDir, setup.folder).deleteRecursively()
        load()
        then()
    }

    companion object {
        fun day(at: LocalDate = LocalDate.now()) = at.toString()
    }
}
