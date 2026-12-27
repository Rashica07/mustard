package com.kiqa.mustard.core.ai

import com.kiqa.mustard.core.*
import com.kiqa.mustard.core.data.*
import java.net.HttpURLConnection
import java.net.URI
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.runInterruptible
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject

@Serializable data class ModelInfo(val choice: ModelChoice, val name: String, val images: Boolean, val documents: Boolean)

interface Provider {
    suspend fun models(): List<ModelInfo>
    /** Hands over the reply as it arrives. Cancelling stops the request. */
    suspend fun reply(model: String, turns: List<ChatTurn>, settings: ReplySettings, event: (ReplyEvent) -> Unit)
}

class GeminiProvider(private val key: String, private val base: String = ADDRESS) : Provider {
    companion object {
        const val ADDRESS = "https://generativelanguage.googleapis.com"
        /** Speech, pictures, video and search-index models do not chat. */
        private val notForChat = listOf("embedding", "tts", "image", "live", "audio", "transcribe", "veo", "imagen", "aqa", "robotics")
    }

    /** Encrypted, or an address on this device. No redirect is followed, so the key cannot be carried to another host. */
    private fun connect(path: String): HttpURLConnection {
        val uri = URI(base.trimEnd('/') + path)
        val local = uri.host in listOf("127.0.0.1", "localhost", "[::1]")
        if (uri.scheme != "https" && !(uri.scheme == "http" && local)) throw ReplyError.unreachable
        return (uri.toURL().openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false; useCaches = false; connectTimeout = 20_000; readTimeout = 90_000
            setRequestProperty("x-goog-api-key", key)
        }
    }

    /** Runs blocking work so that cancelling it closes the connection, which is the only thing that ends a waiting read. */
    private suspend fun <T> using(open: () -> HttpURLConnection, work: (HttpURLConnection) -> T): T = coroutineScope {
        val c = open()
        // Closing the connection makes the read fail. After a cancel that failure is not the provider's doing.
        val job = async(Dispatchers.IO) { try { runInterruptible { work(c) } } catch (e: Exception) { ensureActive(); throw e } }
        try { job.await() } catch (e: CancellationException) { c.disconnect(); throw e }
    }

    private fun failure(c: HttpURLConnection, status: Int) = ReplyError.http(status, runCatching { c.errorStream?.use { String(it.readNBytes(8000)) } }.getOrNull() ?: "")

    override suspend fun models(): List<ModelInfo> = using({ connect("/v1beta/models?pageSize=1000") }) { c ->
        val text = try {
            val status = c.responseCode
            if (status !in 200..299) throw failure(c, status)
            c.inputStream.use { it.readBytes().decodeToString() }
        } catch (e: ReplyError) { throw e } catch (e: Exception) { throw ReplyError("AI-01", e.javaClass.simpleName) }
        val j = runCatching { Json.parseToJsonElement(text) as JsonObject }.getOrNull() ?: throw ReplyError.providerTrouble
        j.list("models").orEmpty().mapNotNull { m ->
            m as? JsonObject ?: return@mapNotNull null
            val full = m.text("name") ?: return@mapNotNull null
            if (m.list("supportedGenerationMethods").orEmpty().none { it.toString() == "\"generateContent\"" }) return@mapNotNull null
            val id = full.removePrefix("models/")
            if (!id.startsWith("gemini") || notForChat.any { it in id }) null else ModelInfo(ModelChoice("gemini", id), m.text("displayName") ?: id, images = true, documents = true)
        }
    }

    override suspend fun reply(model: String, turns: List<ChatTurn>, settings: ReplySettings, event: (ReplyEvent) -> Unit) {
        val body = Gemini.body(model, turns, settings).toString().encodeToByteArray()
        using({ connect("/v1beta/interactions") }) { c ->
            var started = false
            try {
                c.requestMethod = "POST"; c.doOutput = true; c.setRequestProperty("Content-Type", "application/json")
                // A known length stops the request from being sent a second time on its own.
                c.setFixedLengthStreamingMode(body.size)
                c.outputStream.use { it.write(body) }
                val status = c.responseCode
                started = true
                if (status !in 200..299) throw failure(c, status)
                val reader = ReplyReader()
                // Whole lines are decoded, so a letter split between two packets arrives whole.
                c.inputStream.bufferedReader(Charsets.UTF_8).use { lines -> while (true) reader.read(lines.readLine() ?: break).forEach(event) }
            } catch (e: ReplyError) { throw e }
            catch (e: java.io.IOException) { throw ReplyError(if (started) "AI-03" else "AI-01", e.javaClass.simpleName) }
        }
    }
}

/** Fills an empty answer as the reply arrives, saving as it goes so that a quit loses nothing. */
class Replier(private val store: Store, private val provider: (String) -> Provider, private val failed: (ReplyError, ModelChoice) -> Unit = { _, _ -> }) {
    private val saveEvery = 150_000_000L

    /**
     * [choices] is who to ask: the first, and after it whatever the person allowed as a fallback. Another is only tried
     * when nothing at all arrived. Cancel the coroutine to stop; what came is kept.
     */
    suspend fun answer(turn: Turn, choices: List<ModelChoice>, settings: ReplySettings, onChange: (StoredMessage) -> Unit) {
        var reply = store.message(turn.replyId) ?: return
        for ((i, choice) in choices.withIndex()) {
            reply = reply.copy(provider = choice.provider, model = choice.model, body = "", error = null, servedBy = null, sources = emptyList(), state = ReplyState.streaming)
            var failure: ReplyError? = null
            var stopped = false
            try {
                val source = provider(choice.provider)
                val turns = turnsUpTo(turn.userId)
                var finished = false
                var saved = System.nanoTime() - saveEvery
                source.reply(choice.model, turns, settings) { e ->
                    reply = when (e) {
                        is ReplyEvent.Text -> reply.copy(body = reply.body + e.text)
                        is ReplyEvent.Usage -> reply.copy(inputTokens = e.input, outputTokens = e.output)
                        ReplyEvent.Finished -> reply.also { finished = true }
                    }
                    if (System.nanoTime() - saved >= saveEvery) { store.save(reply); onChange(reply); saved = System.nanoTime() }
                }
                if (!finished) throw ReplyError.cutOff
            } catch (e: CancellationException) { stopped = true }
            catch (e: ReplyError) { failure = e }
            catch (e: Exception) { failure = ReplyError("AI-05", e.javaClass.simpleName) }

            if (stopped) reply = reply.copy(state = ReplyState.stopped)
            else if (failure != null) {
                failed(failure, choice)
                store.report(failure.code, choice.provider)
                if (reply.body.isEmpty() && i < choices.lastIndex) continue
                reply = reply.copy(state = ReplyState.failed, error = failure.code)
            } else { reply = reply.copy(state = ReplyState.done); store.solve(choice.provider) }
            // The chat may have been deleted meanwhile; then this writes nothing.
            store.save(reply); onChange(reply)
            return
        }
    }

    /** The conversation up to the message being answered. Answers that never arrived are left out. */
    fun turnsUpTo(userId: String): List<ChatTurn> {
        var total = 0L
        return store.ancestors(userId).mapNotNull { m ->
            if (!m.fromUser && m.body.isEmpty()) return@mapNotNull null
            ChatTurn(m.fromUser, m.body, m.files.map { f ->
                total += f.size
                if (total > SEND_LIMIT) throw ReplyError.tooLarge
                FilePart(f.name, f.mime, store.data(f.id))
            })
        }
    }
}
