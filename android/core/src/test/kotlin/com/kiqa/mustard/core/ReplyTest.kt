package com.kiqa.mustard.core

import com.kiqa.mustard.core.ai.*
import com.kiqa.mustard.core.data.*
import java.io.File
import java.net.ServerSocket
import kotlinx.coroutines.*
import kotlin.test.*

/** Real requests against tools/fake_provider.py, the stand-in the Mac tests use. */
class ReplyTest {
    private val server: Process = ProcessBuilder("python3", "-I", File(System.getProperty("contracts"), "../tools/fake_provider.py").canonicalPath).start()
    private val base = "http://127.0.0.1:" + server.inputStream.bufferedReader().readLine()
    @AfterTest fun stop() { server.destroy() }

    private fun replier(store: Store, key: String = "test-key", at: String = base) = Replier(store, { GeminiProvider(key, at) })
    private fun choice(model: String) = ModelChoice("gemini", model)
    private fun ask(store: Store, model: String, words: String = "hello", replier: Replier = replier(store), choices: List<ModelChoice> = listOf(choice(model))): StoredMessage {
        val t = store.send(null, words, "new", choices.first())
        runBlocking { replier.answer(t, choices, ReplySettings()) {} }
        return store.message(t.replyId)!!
    }

    @Test fun modelsAreListedAndPlainHttpElsewhereIsRefused() = runBlocking {
        val found = GeminiProvider("test-key", base).models()
        assertTrue(found.any { it.choice.model == "gemini-echo" && it.name == "Stand-in echo" }, found.toString())
        assertEquals("AI-02", assertFailsWith<ReplyError> { GeminiProvider("wrong", base).models() }.code)
        assertEquals("AI-01", assertFailsWith<ReplyError> { GeminiProvider("test-key", "http://example.com").models() }.code)
    }

    @Test fun aReplyStreamsInWholeAndIsSaved() {
        val store = newStore()
        val m = ask(store, "gemini-echo", "Water the tomatoes")
        assertEquals("You said: Water the tomatoes 🌿 done.", m.body)
        assertEquals(ReplyState.done, m.state)
        assertNotNull(m.inputTokens)
    }

    @Test fun failuresKeepWhatArrived() {
        for ((model, code) in listOf("gemini-cut" to "AI-03", "gemini-broken" to "AI-03", "gemini-limit" to "AI-04", "gemini-down" to "AI-05", "gemini-none" to "AI-07")) {
            val store = newStore()
            val m = ask(store, model)
            assertEquals(ReplyState.failed to code, m.state to m.error, model)
            if (model == "gemini-cut") assertTrue(m.body.isNotEmpty())
            assertEquals(listOf(code), store.problems().map { it.code })
        }
    }

    @Test fun anyOpenAiStyleServiceWorksWithItsKey() {
        val keyed = "$base/keyed/v1"
        fun with(key: String?, store: Store) = Replier(store, { OpenAIProvider("nvidia", key, keyed) })
        val models = runBlocking { OpenAIProvider("nvidia", "test-key", keyed).models() }
        assertTrue(models.any { it.choice == ModelChoice("nvidia", "maker/echo") })
        assertTrue(models.none { "embed" in it.name }, models.toString())
        val store = newStore()
        store.attach("new", "list.txt", "text/plain", "seeds".toByteArray())
        val m = ask(store, "maker/echo", "Water the tomatoes", with("test-key", store), listOf(ModelChoice("nvidia", "maker/echo")))
        assertEquals(ReplyState.done, m.state)
        assertTrue("seeds" in m.body && "Water the tomatoes" in m.body, m.body)
        val wrong = newStore()
        assertEquals("AI-02", ask(wrong, "maker/echo", replier = with("nope", wrong), choices = listOf(ModelChoice("nvidia", "maker/echo"))).error)
        val pay = newStore()
        assertEquals("AI-10", ask(pay, "maker/pay", replier = with("test-key", pay), choices = listOf(ModelChoice("nvidia", "maker/pay"))).error)
    }

    @Test fun aFailureSaysWhyWithoutPuttingWordsInTheLog() {
        var why: ReplyError? = null
        val store = newStore()
        ask(store, "gemini-down", replier = Replier(store, { GeminiProvider("test-key", base) }) { e, _ -> why = e })
        assertEquals("HTTP 503" to "Unavailable", why!!.detail to why!!.said)
        val named = ReplyError.http(400, """[{"error":{"code":400,"status":"INVALID_ARGUMENT","message":"bad field for tomatoes"}}]""")
        assertEquals("HTTP 400 INVALID_ARGUMENT", named.detail)
        assertEquals("HTTP 400", ReplyError.http(400, """{"error":{"code":"my secret tomatoes","message":"x"}}""").detail)
        assertEquals("", ReplyError.http(500, "not json").said)
    }

    @Test fun aWrongKeyAndNoServerAreToldApart() {
        val store = newStore()
        assertEquals("AI-02", ask(store, "gemini-echo", replier = replier(store, key = "wrong")).error)
        val free = ServerSocket(0).use { it.localPort }
        val other = newStore()
        assertEquals("AI-01", ask(other, "gemini-echo", replier = replier(other, at = "http://127.0.0.1:$free")).error)
    }

    @Test fun theNextModelIsOnlyTriedWhenNothingArrived() {
        val store = newStore()
        val fell = ask(store, "gemini-limit", choices = listOf(choice("gemini-limit"), choice("gemini-echo")))
        assertEquals("gemini-echo" to ReplyState.done, fell.model to fell.state)
        val other = newStore()
        val kept = ask(other, "gemini-cut", choices = listOf(choice("gemini-cut"), choice("gemini-echo")))
        assertEquals("gemini-cut" to ReplyState.failed, kept.model to kept.state)
    }

    @Test fun stopKeepsTheWordsAndEndsAtOnce() = runBlocking {
        val store = newStore()
        val t = store.send(null, "count", "new", choice("gemini-slow"))
        val job = launch(Dispatchers.Default) { replier(store).answer(t, listOf(choice("gemini-slow")), ReplySettings()) {} }
        withTimeout(10_000) { while (!store.message(t.replyId)!!.body.contains("word3")) delay(50) }
        val started = System.currentTimeMillis()
        job.cancelAndJoin()
        assertTrue(System.currentTimeMillis() - started < 5_000, "stop waited for the reply to end")
        val m = store.message(t.replyId)!!
        assertEquals(ReplyState.stopped, m.state)
        assertTrue(m.body.startsWith("word0") && !m.body.contains("word199"), m.body.take(80))
        assertEquals(emptyList(), store.problems())
    }

    @Test fun filesGoWithTheMessage() {
        val store = newStore()
        store.attach("new", "a.png", "image/png", byteArrayOf(1, 2, 3))
        assertTrue("with 1 file" in ask(store, "gemini-echo").body)
    }
}
