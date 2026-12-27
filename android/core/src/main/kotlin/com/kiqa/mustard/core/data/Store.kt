package com.kiqa.mustard.core.data

import androidx.sqlite.SQLiteConnection
import com.kiqa.mustard.core.SEND_LIMIT
import com.kiqa.mustard.core.SearchWords
import java.io.File
import java.util.UUID
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json

// The same rules and the same SQL as apple/MustardCore/Sources/MustardData. Change both together.

class StoreError(val kind: Kind) : Exception(kind.name) {
    /** keyMissing: a database is there but its key is not, so it cannot be opened. Nothing is deleted. tooNew: written by a newer Mustard. */
    enum class Kind { KeyMissing, TooNew, WrongCode, Damaged, TooLarge, Missing }
}

/** The schema files from contracts/db, in order. */
val schema: List<String> by lazy {
    listOf("001.sql").map { StoreError::class.java.getResourceAsStream("/db/$it")?.use { s -> s.readBytes().decodeToString() } ?: error("missing schema $it") }
}

data class Chat(val id: String, val title: String, val head: String?, val provider: String?, val model: String?, val updated: Long)
/** [branches] is the number of ways the chat continues. One means it never branched. */
data class ChatSummary(val chat: Chat, val excerpt: String, val branches: Int)
@Suppress("EnumEntryName") enum class ReplyState { done, streaming, stopped, failed }
@Serializable data class Source(val title: String, val url: String)
/** Who should answer. */
@Serializable data class ModelChoice(val provider: String, val model: String)
/** Where a new message went: the ids of what was made. */
data class Turn(val chatId: String, val userId: String, val replyId: String)
data class FileRef(val id: String, val name: String, val mime: String, val size: Int)

/** [versions] are the other ways this turn went, oldest first, this one included. */
data class StoredMessage(
    val id: String, val chatId: String, val parent: String?, val fromUser: Boolean, val body: String, val state: ReplyState,
    val error: String?, val provider: String?, val model: String?, val servedBy: String?, val inputTokens: Int?, val outputTokens: Int?,
    val sources: List<Source>, val created: Long, val files: List<FileRef>, val versions: List<String>,
)

data class Found(val id: String, val kind: Kind, val chatId: String, val messageId: String, val title: String, val text: String, val at: Long) {
    @Suppress("EnumEntryName") enum class Kind { chat, file }
}
data class SentFile(val file: FileRef, val chatId: String, val chat: String, val at: Long)
data class Problem(val id: String, val code: String, val provider: String?, val at: Long, val solved: Boolean)
data class Counts(val chats: Int, val messages: Int, val files: Int)

/** Files are kept in pieces, because Android cannot read more than 2 MB in one row and both apps share the format. */
const val CHUNK = 512 * 1024

internal fun now() = System.currentTimeMillis()
internal fun newId() = UUID.randomUUID().toString()

/**
 * The one encrypted database, over a single connection. Every method is safe to call from any thread.
 * [key] is 64 hex characters, used as the raw SQLCipher key. [scratch] is a private folder for backup work.
 */
class Store(val opener: Opener, val file: File, key: String, val scratch: File, migrations: List<String> = schema) : AutoCloseable {
    private val db: SQLiteConnection

    init {
        file.parentFile?.mkdirs()
        db = open(opener, file, "x'$key'")
        try {
            migrate(db, migrations)
            // An answer that was arriving when the app last stopped keeps what came and is marked as stopped.
            db.run("UPDATE message SET state = 'stopped' WHERE state = 'streaming'")
        } catch (e: Throwable) { db.close(); throw e }
    }

    @Synchronized override fun close() = db.close()

    @Synchronized internal fun <T> read(work: (SQLiteConnection) -> T): T = work(db)
    @Synchronized internal fun <T> write(work: (SQLiteConnection) -> T): T = db.transaction { work(db) }

    companion object {
        internal fun open(opener: Opener, file: File, passphrase: String): SQLiteConnection = opener(file.path, passphrase).also {
            try { it.run("PRAGMA foreign_keys = ON"); it.run("PRAGMA secure_delete = ON") } catch (e: Throwable) { it.close(); throw e }
        }

        internal fun migrate(db: SQLiteConnection, migrations: List<String>) {
            var version = db.number("PRAGMA user_version").toInt()
            if (version > migrations.size) throw StoreError(StoreError.Kind.TooNew)
            while (version < migrations.size) {
                db.transaction { db.script(migrations[version]); db.run("PRAGMA user_version = ${version + 1}") }
                version++
            }
        }

        /** Clears every table. For this many rows the search index is rebuilt afterwards, which is far quicker than removing words one by one. */
        internal fun empty(db: SQLiteConnection) {
            val index = listOf("message_fts", "title_fts")
            for (t in index) db.run("INSERT INTO $t($t, rank) VALUES ('secure-delete', 0)")
            for (t in listOf("attachment_chunk", "attachment", "draft", "conversation", "message", "setting", "problem")) db.run("DELETE FROM $t")
            for (t in index) { db.run("INSERT INTO $t($t) VALUES ('rebuild')"); db.run("INSERT INTO $t($t, rank) VALUES ('secure-delete', 1)") }
        }
    }

    // Settings and problems

    fun setting(key: String): String? = read { it.textValue("SELECT value FROM setting WHERE key = ?", key) }
    fun set(key: String, value: String?) = write {
        if (value != null) it.run("INSERT OR REPLACE INTO setting(key, value) VALUES (?, ?)", key, value) else it.run("DELETE FROM setting WHERE key = ?", key)
    }

    /** The same open problem is only listed once, with its latest time. */
    fun report(code: String, provider: String?) = write {
        it.run("DELETE FROM problem WHERE solved_at IS NULL AND code = ? AND provider IS ?", code, provider)
        it.run("INSERT INTO problem(id, code, provider, created_at) VALUES (?, ?, ?, ?)", newId(), code, provider, now())
        it.run("DELETE FROM problem WHERE solved_at IS NOT NULL AND rowid NOT IN (SELECT rowid FROM problem WHERE solved_at IS NOT NULL ORDER BY solved_at DESC LIMIT 20)")
    }
    /** A provider that answers again has solved what was open for it. */
    fun solve(provider: String) = write { it.run("UPDATE problem SET solved_at = ? WHERE solved_at IS NULL AND provider = ?", now(), provider) }
    fun problems(): List<Problem> = read {
        it.query("SELECT * FROM problem ORDER BY solved_at IS NOT NULL, created_at DESC") { r -> Problem(r.text("id"), r.text("code"), r.textOrNull("provider"), r.long("created_at"), r.longOrNull("solved_at") != null) }
    }

    // Chats

    private fun chatOf(r: Row) = Chat(r.text("id"), r.text("title"), r.textOrNull("head_id"), r.textOrNull("provider"), r.textOrNull("model"), r.long("updated_at"))
    fun chat(id: String): Chat? = read { it.query("SELECT * FROM conversation WHERE id = ?", id, map = ::chatOf).firstOrNull() }

    /** Newest first. */
    fun chats(limit: Int = 500): List<ChatSummary> = read {
        it.query(
            """
            SELECT c.*, substr(coalesce(nullif(h.body, ''), p.body, ''), 1, 160) AS excerpt,
              (SELECT count(*) FROM message m WHERE m.conversation_id = c.id AND NOT EXISTS (SELECT 1 FROM message k WHERE k.parent_id = m.id)) AS leaves
            FROM conversation c LEFT JOIN message h ON h.id = c.head_id LEFT JOIN message p ON p.id = h.parent_id ORDER BY c.updated_at DESC, c.rowid DESC LIMIT ?
            """, limit,
        ) { r -> ChatSummary(chatOf(r), r.text("excerpt"), r.long("leaves").toInt()) }
    }

    /** The chat as it reads now: from the first message to the one at its head. */
    fun path(chatId: String): List<StoredMessage> = read { db -> db.textValue("SELECT head_id FROM conversation WHERE id = ?", chatId)?.let { ancestors(db, it) } ?: emptyList() }

    /** A message and everything before it, first to last. */
    fun ancestors(messageId: String): List<StoredMessage> = read { ancestors(it, messageId) }

    private fun ancestors(db: SQLiteConnection, messageId: String) = messages(
        db,
        """
        WITH RECURSIVE up(id, depth) AS (
          SELECT ?, 0
          UNION ALL SELECT m.parent_id, up.depth + 1 FROM message m JOIN up ON m.id = up.id)
        SELECT m.* FROM up JOIN message m ON m.id = up.id ORDER BY up.depth DESC
        """, messageId,
    )

    /** Every message of a chat, all branches, oldest first. */
    fun everyMessage(chatId: String): List<StoredMessage> = read { messages(it, "SELECT * FROM message WHERE conversation_id = ? ORDER BY created_at, rowid", chatId) }

    fun message(id: String): StoredMessage? = read { messages(it, "SELECT * FROM message WHERE id = ?", id).firstOrNull() }

    private fun messages(db: SQLiteConnection, sql: String, arg: String): List<StoredMessage> = db.query(sql, arg) { r ->
        val role = r.text("role")
        StoredMessage(
            r.text("id"), r.text("conversation_id"), r.textOrNull("parent_id"), role == "user", r.text("body"),
            ReplyState.entries.firstOrNull { it.name == r.text("state") } ?: ReplyState.failed,
            r.textOrNull("error_code"), r.textOrNull("provider"), r.textOrNull("model"), r.textOrNull("served_by"),
            r.longOrNull("input_tokens")?.toInt(), r.longOrNull("output_tokens")?.toInt(),
            r.textOrNull("citations")?.let { runCatching { Json.decodeFromString(ListSerializer(Source.serializer()), it) }.getOrNull() } ?: emptyList(),
            r.long("created_at"), emptyList(), emptyList(),
        ) to role
    }.map { (m, role) ->
        m.copy(
            files = files(db, m.id),
            versions = db.query("SELECT id FROM message WHERE conversation_id = ? AND parent_id IS ? AND role = ? ORDER BY created_at, rowid", m.chatId, m.parent, role) { it.text("id") },
        )
    }

    private fun add(db: SQLiteConnection, chat: String, parent: String?, role: String, body: String, state: ReplyState, choice: ModelChoice?): String {
        val id = newId()
        val at = now()
        db.run("INSERT INTO message(id, conversation_id, parent_id, role, body, state, provider, model, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            id, chat, parent, role, body, state.name, choice?.provider, choice?.model, at)
        db.run("UPDATE conversation SET head_id = ?, updated_at = ? WHERE id = ?", id, at, chat)
        return id
    }

    /**
     * Saves what was written, moves the files waiting in its box onto it, empties the box and makes room for the answer.
     * All of it happens together, so a crash leaves either the draft or the message, never neither.
     */
    fun send(chat: String?, text: String, draft: String, choice: ModelChoice): Turn = write { db ->
        val id = chat ?: newId().also {
            val name = db.textValue("SELECT name FROM attachment WHERE draft_id = ? ORDER BY created_at LIMIT 1", draft)
            val at = now()
            db.run("INSERT INTO conversation(id, title, created_at, updated_at) VALUES (?, ?, ?, ?)", it, SearchWords.title(text.ifEmpty { name ?: "New chat" }), at, at)
        }
        val head = db.textValue("SELECT head_id FROM conversation WHERE id = ?", id)
        val user = add(db, id, head, "user", text, ReplyState.done, null)
        db.run("UPDATE attachment SET message_id = ?, draft_id = NULL WHERE draft_id = ?", user, draft)
        db.run("DELETE FROM draft WHERE id = ?", draft)
        Turn(id, user, add(db, id, user, "assistant", "", ReplyState.streaming, choice))
    }

    private data class Place(val chat: String, val parent: String?, val role: String)
    private fun place(db: SQLiteConnection, messageId: String) =
        db.query("SELECT * FROM message WHERE id = ?", messageId) { Place(it.text("conversation_id"), it.textOrNull("parent_id"), it.text("role")) }.firstOrNull() ?: throw StoreError(StoreError.Kind.Missing)

    /** Asks again: a second answer beside the first. Given a message of yours, it answers that one once more. */
    fun retry(messageId: String, choice: ModelChoice): Turn = write { db ->
        val p = place(db, messageId)
        val user = (if (p.role == "user") messageId else p.parent) ?: throw StoreError(StoreError.Kind.Missing)
        Turn(p.chat, user, add(db, p.chat, user, "assistant", "", ReplyState.streaming, choice))
    }

    /** Changes a message by writing a new one beside it. The old one and everything after it stay. */
    fun edit(messageId: String, text: String, choice: ModelChoice): Turn = write { db ->
        val p = place(db, messageId)
        val user = add(db, p.chat, p.parent, "user", text, ReplyState.done, null)
        // The same files go with the new wording.
        for (f in files(db, messageId)) {
            val copy = newId()
            db.run("INSERT INTO attachment(id, message_id, name, mime, size, created_at) VALUES (?, ?, ?, ?, ?, ?)", copy, user, f.name, f.mime, f.size, now())
            db.run("INSERT INTO attachment_chunk(attachment_id, seq, data) SELECT ?, seq, data FROM attachment_chunk WHERE attachment_id = ?", copy, f.id)
        }
        Turn(p.chat, user, add(db, p.chat, user, "assistant", "", ReplyState.streaming, choice))
    }

    /** Shows another version of a turn, following it to the newest end. */
    fun show(messageId: String) = write { db ->
        var leaf = messageId
        while (true) leaf = db.textValue("SELECT id FROM message WHERE parent_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 1", leaf) ?: break
        db.run("UPDATE conversation SET head_id = ? WHERE id = (SELECT conversation_id FROM message WHERE id = ?)", leaf, messageId)
    }

    /** Continue from this answer: the next message starts a new branch here. */
    fun branch(messageId: String) = write { it.run("UPDATE conversation SET head_id = ? WHERE id = (SELECT conversation_id FROM message WHERE id = ?)", messageId, messageId) }

    fun save(m: StoredMessage) = write {
        it.run(
            "UPDATE message SET body = ?, state = ?, error_code = ?, provider = ?, model = ?, served_by = ?, input_tokens = ?, output_tokens = ?, citations = ? WHERE id = ?",
            m.body, m.state.name, m.error, m.provider, m.model, m.servedBy, m.inputTokens, m.outputTokens,
            m.sources.takeIf { s -> s.isNotEmpty() }?.let { s -> Json.encodeToString(ListSerializer(Source.serializer()), s) }, m.id,
        )
    }

    fun setModel(chat: String, choice: ModelChoice?) = write { it.run("UPDATE conversation SET provider = ?, model = ? WHERE id = ?", choice?.provider, choice?.model, chat) }
    fun rename(chat: String, title: String) { val t = title.trim(); if (t.isNotEmpty()) write { it.run("UPDATE conversation SET title = ? WHERE id = ?", t, chat) } }

    /** Removes the chat, its messages, files, draft and search entries. */
    fun deleteChat(id: String) = write {
        it.run("DELETE FROM attachment WHERE draft_id = ?", id)
        it.run("DELETE FROM draft WHERE id = ?", id)
        it.run("DELETE FROM conversation WHERE id = ?", id)
    }

    fun counts(): Counts = read { Counts(it.number("SELECT count(*) FROM conversation").toInt(), it.number("SELECT count(*) FROM message").toInt(), it.number("SELECT count(*) FROM attachment").toInt()) }

    @Synchronized fun deleteEverything() {
        write { empty(it); it.run("DELETE FROM change") }
        db.run("VACUUM")
    }

    // Drafts and files

    fun draft(id: String): String = read { it.textValue("SELECT body FROM draft WHERE id = ?", id) ?: "" }
    fun saveDraft(id: String, body: String) = write {
        if (body.isEmpty()) it.run("DELETE FROM draft WHERE id = ?", id) else it.run("INSERT OR REPLACE INTO draft(id, body, updated_at) VALUES (?, ?, ?)", id, body, now())
    }

    fun attach(draft: String, name: String, mime: String, data: ByteArray): FileRef = write { db ->
        if (db.number("SELECT coalesce(sum(size), 0) FROM attachment WHERE draft_id = ?", draft) + data.size > SEND_LIMIT) throw StoreError(StoreError.Kind.TooLarge)
        val id = newId()
        db.run("INSERT INTO attachment(id, draft_id, name, mime, size, created_at) VALUES (?, ?, ?, ?, ?, ?)", id, draft, name, mime, data.size, now())
        for (seq in 0 until (data.size + CHUNK - 1) / CHUNK) db.run("INSERT INTO attachment_chunk(attachment_id, seq, data) VALUES (?, ?, ?)", id, seq, data.copyOfRange(seq * CHUNK, minOf((seq + 1) * CHUNK, data.size)))
        FileRef(id, name, mime, data.size)
    }

    private fun ref(r: Row) = FileRef(r.text("id"), r.text("name"), r.text("mime"), r.long("size").toInt())
    fun draftFiles(draft: String): List<FileRef> = read { it.query("SELECT * FROM attachment WHERE draft_id = ? ORDER BY created_at, rowid", draft, map = ::ref) }
    private fun files(db: SQLiteConnection, message: String) = db.query("SELECT * FROM attachment WHERE message_id = ? ORDER BY created_at, rowid", message, map = ::ref)

    fun data(file: String): ByteArray = read { db ->
        val out = java.io.ByteArrayOutputStream()
        db.query("SELECT data FROM attachment_chunk WHERE attachment_id = ? ORDER BY seq", file) { out.write(it.blob("data")) }
        out.toByteArray()
    }
    fun removeFile(id: String) = write { it.run("DELETE FROM attachment WHERE id = ?", id) }

    /** Every file that has been sent, newest first. */
    fun sentFiles(): List<SentFile> = read {
        it.query(
            "SELECT a.*, c.id AS chat_id, c.title AS chat_title FROM attachment a JOIN message m ON m.id = a.message_id JOIN conversation c ON c.id = m.conversation_id ORDER BY a.created_at DESC LIMIT 200",
        ) { r -> SentFile(ref(r), r.text("chat_id"), r.text("chat_title"), r.long("created_at")) }
    }

    /** Chat titles, messages and file names. Runs on this device only. */
    fun search(typed: String): List<Found> {
        val q = SearchWords.query(typed) ?: return emptyList()
        val words = SearchWords.words(typed)
        return read { db ->
            fun found(kind: Found.Kind) = { r: Row -> Found(r.text("id"), kind, r.text("chat"), r.text("message"), r.text("title"), r.text("text"), r.long("at")) }
            val titles = db.query(
                "SELECT c.id AS id, c.id AS chat, '' AS message, c.title AS title, '' AS text, c.updated_at AS at FROM title_fts " +
                    "JOIN conversation c ON c.rowid = title_fts.rowid WHERE title_fts MATCH ? ORDER BY c.updated_at DESC LIMIT 30", q, map = found(Found.Kind.chat),
            )
            val messages = db.query(
                "SELECT m.id AS id, c.id AS chat, m.id AS message, c.title AS title, snippet(message_fts, 0, '', '', '…', 16) AS text, m.created_at AS at FROM message_fts " +
                    "JOIN message m ON m.rowid = message_fts.rowid JOIN conversation c ON c.id = m.conversation_id WHERE message_fts MATCH ? ORDER BY message_fts.rank LIMIT 100", q, map = found(Found.Kind.chat),
            )
            val like = words.joinToString(" AND ") { "a.name LIKE ? ESCAPE '\\'" }
            val files = db.query(
                "SELECT a.id AS id, c.id AS chat, m.id AS message, a.name AS title, c.title AS text, a.created_at AS at FROM attachment a " +
                    "JOIN message m ON m.id = a.message_id JOIN conversation c ON c.id = m.conversation_id WHERE $like ORDER BY a.created_at DESC LIMIT 30",
                *words.map { "%$it%" }.toTypedArray(), map = found(Found.Kind.file),
            )
            titles + messages + files
        }
    }
}
