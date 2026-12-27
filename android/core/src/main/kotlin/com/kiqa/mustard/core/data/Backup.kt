package com.kiqa.mustard.core.data

import androidx.sqlite.SQLiteConnection
import com.kiqa.mustard.core.RecoveryCode
import java.io.File
import java.time.Instant
import java.time.temporal.ChronoUnit
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.add
import kotlinx.serialization.json.addJsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray

/**
 * A backup is one SQLCipher database whose key is the recovery code, with the same tables as the real one.
 * Either app can open it. Keys are not in the database, so they are never in a backup.
 */
object Backup {
    data class Contents(val chats: Int, val messages: Int, val files: Int, val made: Long)

    /** The tables that travel, parents before children. The search index is rebuilt by the triggers. */
    private val tables = listOf("conversation", "message", "draft", "attachment", "attachment_chunk", "setting", "problem")

    private fun passphrase(typed: String) = RecoveryCode.normalise(typed) ?: throw StoreError(StoreError.Kind.WrongCode)

    private fun copy(db: SQLiteConnection, from: String, to: String) {
        // Messages point at their parent, so the check waits for the commit.
        db.run("PRAGMA defer_foreign_keys = ON")
        for (t in tables) db.run("INSERT INTO $to.$t SELECT * FROM $from.$t" + if (t == "message") " ORDER BY created_at, rowid" else "")
        db.run("DELETE FROM $to.change")
        db.run("INSERT INTO $to.change SELECT * FROM $from.change")
    }

    private fun <T> Store.withScratch(work: (File) -> T): T {
        scratch.mkdirs()
        val temp = File(scratch, newId() + ".db")
        try { return work(temp) } finally { scratch.listFiles()?.filter { it.name.startsWith(temp.name) }?.forEach { it.delete() } }
    }

    /** Writes a backup to [target], then opens it again to prove it can be restored. An older file there is only replaced once the new one has. */
    fun write(store: Store, target: File, code: String, migrations: List<String> = schema): Contents {
        val key = passphrase(code)
        return store.withScratch { temp ->
            Store.open(store.opener, temp, key).use { out -> migrations.forEachIndexed { i, sql -> out.script(sql); out.run("PRAGMA user_version = ${i + 1}") } }
            synchronized(store) {
                store.read { db ->
                    db.run("ATTACH DATABASE ? AS out KEY ?", temp.path, key)
                    try {
                        db.transaction {
                            copy(db, "main", "out")
                            fun count(t: String) = db.number("SELECT count(*) FROM main.$t")
                            listOf("chats" to count("conversation"), "messages" to count("message"), "files" to count("attachment"), "pieces" to count("attachment_chunk"), "made" to now())
                                .forEach { (k, v) -> db.run("INSERT OR REPLACE INTO out.setting(key, value) VALUES (?, ?)", "backup.$k", v.toString()) }
                        }
                    } finally { runCatching { db.run("DETACH DATABASE out") } }
                }
            }
            val contents = check(store, temp, code, migrations.size)
            temp.copyTo(target, overwrite = true)
            contents
        }
    }

    /** Opens a backup and reads every page of it. Nothing is changed. A wrong code and a damaged file both fail. */
    fun check(store: Store, file: File, code: String, newest: Int = schema.size): Contents {
        val key = passphrase(code)
        // A copy, so that the file the person chose is never written to.
        return store.withScratch { temp ->
            file.copyTo(temp)
            if (temp.length() == 0L) throw StoreError(StoreError.Kind.Damaged)
            try {
                Store.open(store.opener, temp, key).use { db ->
                    val version = db.number("PRAGMA user_version").toInt()
                    if (version > newest) throw StoreError(StoreError.Kind.TooNew)
                    val pages = db.query("PRAGMA cipher_integrity_check") { }
                    val whole = db.query("PRAGMA integrity_check") { it.text("integrity_check") }
                    if (pages.isNotEmpty() || whole != listOf("ok") || version < 1) throw StoreError(StoreError.Kind.Damaged)
                    fun said(k: String) = db.textValue("SELECT value FROM setting WHERE key = ?", "backup.$k")?.toLongOrNull() ?: -1
                    fun count(t: String) = db.number("SELECT count(*) FROM $t")
                    if (said("chats") != count("conversation") || said("messages") != count("message") || said("files") != count("attachment") || said("pieces") != count("attachment_chunk")) throw StoreError(StoreError.Kind.Damaged)
                    Contents(said("chats").toInt(), said("messages").toInt(), said("files").toInt(), said("made"))
                }
            } catch (e: StoreError) { throw e }
            catch (e: Exception) { throw StoreError(if (e.message?.contains("not a database") == true) StoreError.Kind.WrongCode else StoreError.Kind.Damaged) }
        }
    }

    /**
     * Replaces what is stored with what the backup holds. The backup is checked in full first, and the swap is one
     * transaction, so a failure leaves the old data as it was.
     */
    fun restore(store: Store, file: File, code: String): Contents {
        val contents = check(store, file, code)
        val key = passphrase(code)
        store.withScratch { temp ->
            file.copyTo(temp)
            // An older backup is brought up to date before it is read.
            Store.open(store.opener, temp, key).use { Store.migrate(it, schema) }
            synchronized(store) {
                store.read { db ->
                    db.run("ATTACH DATABASE ? AS back KEY ?", temp.path, key)
                    try {
                        db.transaction {
                            Store.empty(db)
                            copy(db, "back", "main")
                            db.run("DELETE FROM main.setting WHERE key LIKE 'backup.%'")
                            db.run("UPDATE main.message SET state = 'stopped' WHERE state = 'streaming'")
                        }
                    } finally { runCatching { db.run("DETACH DATABASE back") } }
                }
            }
        }
        return contents
    }
}

/** Everything readable without Mustard: one Markdown file per chat, the files, and chats.json. */
object Export {
    fun write(store: Store, put: (path: String, bytes: ByteArray) -> Unit) {
        val used = mutableSetOf<String>()
        val json = Json { prettyPrint = true }
        val all = buildJsonObject {
            put("format", "mustard-export"); put("version", 1)
            putJsonArray("chats") {
                for (summary in store.chats(Int.MAX_VALUE)) {
                    val c = summary.chat
                    val md = StringBuilder("# ${c.title}\n")
                    for (m in store.path(c.id)) {
                        md.append("\n## ${if (m.fromUser) "You" else "Mustard" + (m.model?.let { " ($it)" } ?: "")}\n\n${m.body}\n")
                        m.files.forEach { md.append("\nFile: ${it.name}\n") }
                        m.sources.forEach { md.append("\nSource: ${it.title} ${it.url}\n") }
                    }
                    put("chats/" + free(safe(c.title) + ".md", used), md.toString().encodeToByteArray())
                    addJsonObject {
                        put("id", c.id); put("title", c.title)
                        putJsonArray("messages") {
                            for (m in store.everyMessage(c.id)) {
                                val attached = m.files.map { f -> "files/" + free(safe(f.name), used).also { put("files/$it", store.data(f.id)) } }
                                addJsonObject {
                                    put("id", m.id); put("role", if (m.fromUser) "user" else "assistant"); put("text", m.body); put("state", m.state.name)
                                    put("createdAt", Instant.ofEpochMilli(m.created).truncatedTo(ChronoUnit.SECONDS).toString())
                                    putJsonArray("files") { attached.forEach { add(it) } }
                                    m.parent?.let { put("parent", it) }; m.provider?.let { put("provider", it) }; m.model?.let { put("model", it) }; m.servedBy?.let { put("servedBy", it) }
                                }
                            }
                        }
                    }
                }
            }
        }
        put("chats.json", json.encodeToString(JsonObject.serializer(), all).encodeToByteArray())
    }

    /** A file name that cannot leave the export folder. */
    fun safe(name: String): String = name.map { if (it in "/\\:\u0000\r\n") '-' else it }.joinToString("").trim('.', ' ').takeLast(80).ifEmpty { "untitled" }

    private fun free(name: String, used: MutableSet<String>): String {
        val dot = name.lastIndexOf('.')
        val base = if (dot > 0) name.substring(0, dot) else name
        val ext = if (dot > 0) name.substring(dot) else ""
        var out = name
        var n = 2
        while (!used.add(out.lowercase())) out = "$base ${n++}$ext"
        return out
    }
}
