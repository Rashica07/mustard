package com.kiqa.mustard.core

import androidx.sqlite.driver.bundled.BundledSQLiteDriver
import com.kiqa.mustard.core.data.*
import java.io.File
import java.nio.file.Files
import kotlin.test.*

// The same cases as apple/MustardCore/Tests/MustardDataTests. Encryption and wrong codes are checked on the emulator.

val desktop: Opener = { path, _ -> BundledSQLiteDriver().open(path) }
val gemini = ModelChoice("gemini", "gemini-test")
const val CODE = "ABCD-EFGH-JKMN-PQRS-TVWX-YZ01"
private val key = "ab".repeat(32)

fun folder(): File = Files.createTempDirectory("mustard-test").toFile()
fun newStore(dir: File = folder()) = Store(desktop, File(dir, "mustard.db"), key, File(dir, "scratch"))

fun finish(store: Store, turn: Turn, text: String) = store.save(store.message(turn.replyId)!!.copy(body = text, state = ReplyState.done))

class StoreTest {
    private fun Store.said(chat: String) = path(chat).map { it.body }

    @Test fun anAnswerThatNeverCameLeavesTheQuestionAsThePreview() {
        val store = newStore()
        store.send(null, "Is it going to rain?", "new", gemini)
        assertEquals("Is it going to rain?", store.chats().first().excerpt)
    }

    @Test fun editingAndRetryingNeverOverwrite() {
        val store = newStore()
        val first = store.send(null, "one", "new", gemini); finish(store, first, "A")
        val again = store.retry(first.replyId, gemini); finish(store, again, "B")
        assertEquals(listOf("one", "B"), store.said(first.chatId))
        assertEquals(listOf(first.replyId, again.replyId), store.path(first.chatId)[1].versions)
        val follow = store.send(first.chatId, "two", first.chatId, gemini); finish(store, follow, "C")
        store.show(first.replyId)
        assertEquals(listOf("one", "A"), store.said(first.chatId))
        val edited = store.edit(first.userId, "uno", gemini); finish(store, edited, "D")
        assertEquals(listOf("uno", "D"), store.said(first.chatId))
        assertEquals(listOf(first.userId, edited.userId), store.path(first.chatId)[0].versions)
        store.show(first.userId)
        assertEquals(listOf("one", "B", "two", "C"), store.said(first.chatId))
        assertEquals(7, store.counts().messages)
        assertEquals(3, store.chats().first().branches)
        store.branch(follow.replyId)
        assertEquals(listOf("one", "B", "two", "C"), store.said(first.chatId))
    }

    @Test fun draftsAndHalfAnswersSurviveAQuit() {
        val dir = folder()
        val before = newStore(dir)
        val t = before.send(null, "hello", "new", gemini)
        before.save(before.message(t.replyId)!!.copy(body = "half an ans"))
        before.saveDraft("new", "not sent yet"); before.saveDraft(t.chatId, "also not sent")
        before.attach("new", "a.txt", "text/plain", "x".toByteArray())
        // No close: the app was killed.
        val store = newStore(dir)
        val chat = store.chats().first().chat
        val reply = store.path(chat.id)[1]
        assertEquals("half an ans" to ReplyState.stopped, reply.body to reply.state)
        assertEquals("not sent yet" to "also not sent", store.draft("new") to store.draft(chat.id))
        assertEquals(listOf("a.txt"), store.draftFiles("new").map { it.name })
    }

    @Test fun filesAreKeptInPiecesAndSentWithTheirMessage() {
        val store = newStore()
        val big = ByteArray(CHUNK * 2 + 100) { (it % 251).toByte() }
        val ref = store.attach("new", "leaf.png", "image/png", big)
        assertContentEquals(big, store.data(ref.id))
        assertEquals(StoreError.Kind.TooLarge, assertFailsWith<StoreError> { store.attach("new", "huge", "text/plain", ByteArray(SEND_LIMIT)) }.kind)
        val t = store.send(null, "", "new", gemini)
        assertEquals("leaf.png", store.chat(t.chatId)!!.title)
        assertEquals(emptyList(), store.draftFiles("new"))
        assertEquals(listOf(ref), store.path(t.chatId)[0].files)
        val edited = store.edit(t.userId, "what is this", gemini)
        val copy = store.path(edited.chatId)[0].files.first()
        assertNotEquals(ref.id, copy.id)
        assertContentEquals(big, store.data(copy.id))
    }

    @Test fun searchFindsWordsWithoutAccentsAndForgetsWhatIsDeleted() {
        val store = newStore()
        val t = store.send(null, "Perché il basilico è secco?", "new", gemini); finish(store, t, "Serve più acqua.")
        store.attach(t.chatId, "basil_100%.txt", "text/plain", "x".toByteArray())
        finish(store, store.send(t.chatId, "see file", t.chatId, gemini), "Seen.")
        assertTrue(store.search("perche").any { it.messageId == t.userId })
        assertTrue(store.search("acq").any { it.messageId == t.replyId })
        assertTrue(store.search("basil").any { it.kind == Found.Kind.file })
        assertTrue(store.search("100").any { it.kind == Found.Kind.file })
        assertEquals(emptyList(), store.search("acqua secco"))
        assertEquals(emptyList(), store.search("\"' -") + store.search("NEAR( OR"))
        store.deleteChat(t.chatId)
        assertEquals(emptyList(), store.search("perche") + store.search("basil"))
        assertEquals(Counts(0, 0, 0), store.counts())
    }

    @Test fun deletingEverythingLeavesNothing() {
        val store = newStore()
        finish(store, store.send(null, "zanzibar", "new", gemini), "ok")
        store.saveDraft("new", "draft"); store.set("x", "y"); store.report("AI-01", "gemini")
        store.deleteEverything()
        assertEquals(Counts(0, 0, 0), store.counts())
        assertEquals(emptyList(), store.search("zanzibar"))
        assertEquals("", store.draft("new")); assertNull(store.setting("x")); assertEquals(emptyList(), store.problems())
        store.send(null, "fresh start", "new", gemini)
        assertEquals(2, store.search("fresh").size)
    }

    @Test fun aLaterSchemaKeepsTheData() {
        val dir = folder()
        newStore(dir).use { it.send(null, "kept", "new", gemini) }
        val file = File(dir, "mustard.db")
        val next = schema + "ALTER TABLE conversation ADD COLUMN pinned INTEGER NOT NULL DEFAULT 0;"
        Store(desktop, file, key, dir, next).use { assertEquals("kept", it.chats().first().chat.title) }
        assertEquals(StoreError.Kind.TooNew, assertFailsWith<StoreError> { Store(desktop, file, key, dir) }.kind)
    }

    @Test fun theChangeListHoldsOnlyIds() {
        val dir = folder()
        val store = newStore(dir)
        store.deleteChat(store.send(null, "private words", "new", gemini).chatId)
        store.close()
        val db = desktop(File(dir, "mustard.db").path, "")
        val rows = db.query("SELECT kind || ':' || op AS what FROM change") { it.text("what") }
        db.close()
        assertEquals(listOf("conversation:delete", "message:delete", "message:delete"), rows.sorted())
    }

    @Test fun problemsAreListedOnceAndSolved() {
        val store = newStore()
        store.report("AI-04", "gemini"); store.report("AI-04", "gemini")
        assertEquals(1, store.problems().size)
        store.solve("gemini")
        assertEquals(listOf(true), store.problems().map { it.solved })
    }

    private fun filled(): Store {
        val store = newStore()
        val t = store.send(null, "Il rosmarino", "new", gemini); finish(store, t, "Likes sun.")
        finish(store, store.retry(t.replyId, gemini), "And little water.")
        store.attach(t.chatId, "../escape.txt", "text/plain", ByteArray(CHUNK + 1) { 65 })
        finish(store, store.send(t.chatId, "file", t.chatId, gemini), "ok")
        store.saveDraft("new", "half written"); store.set("model", "gemini")
        return store
    }

    @Test fun aBackupRestoresOntoACleanInstall() {
        val store = filled()
        val file = File(folder(), "b.mustardbackup")
        val made = Backup.write(store, file, CODE)
        assertEquals(Triple(1, 5, 1), Triple(made.chats, made.messages, made.files))
        val clean = newStore()
        Backup.restore(clean, file, "abcd efgh jkmn pqrs tvwx yzo1")
        val chat = clean.chats().first().chat
        assertEquals(store.said(chat.id), clean.said(chat.id))
        assertEquals(2, clean.path(chat.id)[1].versions.size)
        assertEquals(CHUNK + 1, clean.data(clean.path(chat.id)[2].files.first().id).size)
        assertEquals(2, clean.search("rosmarino").size)
        assertEquals("half written" to "gemini", clean.draft("new") to clean.setting("model"))
        assertNull(clean.setting("backup.made"))
        clean.send(null, "only here", "x", gemini)
        Backup.restore(clean, file, CODE)
        assertEquals(Counts(1, 5, 1), clean.counts()); assertEquals(emptyList(), clean.search("only"))
        Backup.write(clean, file, CODE)
        assertEquals(5, Backup.check(clean, file, CODE).messages)
    }

    @Test fun aBrokenBackupChangesNothing() {
        val store = filled()
        val dir = folder()
        val file = File(dir, "b.mustardbackup")
        Backup.write(store, file, CODE)
        val good = file.readBytes()
        val target = newStore().also { it.send(null, "mine", "new", gemini) }
        for ((what, bytes) in listOf("cut in half" to good.copyOf(good.size / 2), "last page gone" to good.copyOf(good.size - 4096), "another file" to "not a backup".toByteArray(), "empty" to ByteArray(0))) {
            val f = File(dir, what).apply { writeBytes(bytes) }
            assertFailsWith<StoreError>(what) { Backup.restore(target, f, CODE) }
            assertEquals(Counts(1, 2, 0), target.counts(), what)
        }
        assertEquals(StoreError.Kind.WrongCode, assertFailsWith<StoreError> { Backup.restore(target, file, "short") }.kind)
        assertContentEquals(good, file.readBytes())
    }

    @Test fun theExportIsReadableAndStaysInItsFolder() {
        val out = mutableMapOf<String, ByteArray>()
        Export.write(filled()) { path, bytes -> out[path] = bytes }
        val md = out.getValue("chats/Il rosmarino.md").decodeToString()
        assertTrue("Il rosmarino" in md && "And little water." in md)
        assertEquals(setOf("chats/Il rosmarino.md", "files/-escape.txt", "chats.json"), out.keys)
        assertEquals(5, Regex("\"role\"").findAll(out.getValue("chats.json").decodeToString()).count())
    }
}
