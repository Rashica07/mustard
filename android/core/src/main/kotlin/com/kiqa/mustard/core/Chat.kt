package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.MODEL_INSTRUCTIONS
import java.util.Base64
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.put

// How Mustard talks to an AI, without any networking: what is sent and how the reply is read.
// Both apps follow the same rules, checked by contracts/fixtures.

class FilePart(val name: String, val mime: String, val data: ByteArray) {
    val isImage get() = mime.startsWith("image/")
    val isPdf get() = mime == "application/pdf"
    /** Text and code are put into the message as words, so every model can read them. */
    val asText: String? get() {
        if (isImage || isPdf || 0.toByte() in data) return null
        val s = data.decodeToString()
        return if (s.encodeToByteArray().contentEquals(data)) "File $name:\n```\n$s\n```" else null
    }
}

class ChatTurn(val fromUser: Boolean, val text: String, val files: List<FilePart> = emptyList())

/** The few settings a person can change. Null means the provider's own choice. */
@Serializable data class ReplySettings(val maxTokens: Int? = null, val thinking: String? = null)

sealed interface ReplyEvent {
    data class Text(val text: String) : ReplyEvent
    data class Usage(val input: Int?, val output: Int?) : ReplyEvent
    data class Cite(val title: String, val url: String) : ReplyEvent
    /** The provider said the answer is complete. A reply that ends without it was cut off. */
    data object Finished : ReplyEvent
}

/**
 * Why an answer failed, as one of the codes in contracts/design/errors.json.
 * [detail] is the error number and the provider's short name for it, safe for the log. [said] is the provider's own
 * explanation: it may repeat what was written, so it is only shown on screen, never logged or saved.
 */
class ReplyError(val code: String, val detail: String = "", val said: String = "") : Exception(code) {
    override fun equals(other: Any?) = other is ReplyError && other.code == code
    override fun hashCode() = code.hashCode()

    companion object {
        val unreachable get() = ReplyError("AI-01")
        val badKey get() = ReplyError("AI-02")
        val cutOff get() = ReplyError("AI-03")
        val tooMany get() = ReplyError("AI-04")
        val providerTrouble get() = ReplyError("AI-05")
        val tooLarge get() = ReplyError("AI-06")
        val noSuchModel get() = ReplyError("AI-07")
        val refused get() = ReplyError("AI-08")
        val cannotReadFile get() = ReplyError("AI-09")

        /** Only something that looks like the name of an error, so no words of the person can slip into a log. */
        internal fun name(s: String?) = s?.takeIf { Regex("[A-Za-z0-9_./-]{1,60}").matches(it) }

        fun http(status: Int, body: String): ReplyError {
            val words = body.lowercase()
            val parsed = runCatching { Json.parseToJsonElement(body) }.getOrNull()
            val error = (((parsed as? JsonArray)?.firstOrNull() ?: parsed) as? JsonObject)?.obj("error")
            val kind = name(error?.text("status")) ?: name(error?.text("code"))?.takeIf { it != status.toString() }
            val code = when {
                "api key" in words || "api_key" in words -> "AI-02"
                status == 401 || status == 403 -> "AI-02"
                status == 402 -> "AI-10"
                status == 404 -> "AI-07"
                status == 413 -> "AI-06"
                status == 429 -> "AI-04"
                status == 400 && ("too large" in words || "token count" in words || "context length" in words) -> "AI-06"
                else -> "AI-05"
            }
            return ReplyError(code, listOfNotNull("HTTP $status", kind).joinToString(" "), error?.text("message")?.take(300) ?: "")
        }
    }
}

/** Files sent with one request, counted before encoding. Gemini takes 20 MB in all, and encoding adds a third. */
const val SEND_LIMIT = 12 * 1024 * 1024

internal fun JsonObject.obj(key: String) = get(key) as? JsonObject
internal fun JsonObject.list(key: String) = get(key) as? JsonArray
internal fun JsonObject.text(key: String) = (get(key) as? JsonPrimitive)?.takeIf { it !is JsonNull }?.contentOrNull
internal fun JsonObject.number(key: String) = (get(key) as? JsonPrimitive)?.intOrNull

object Gemini {
    fun body(model: String, turns: List<ChatTurn>, settings: ReplySettings): JsonObject {
        val input = buildJsonArray {
            for (t in turns) {
                val content = buildJsonArray {
                    for (f in t.files) add(buildJsonObject {
                        if (f.isImage || f.isPdf) { put("type", if (f.isImage) "image" else "document"); put("data", Base64.getEncoder().encodeToString(f.data)); put("mime_type", f.mime) }
                        else { put("type", "text"); put("text", f.asText ?: throw ReplyError.cannotReadFile) }
                    })
                    if (t.text.isNotEmpty()) add(buildJsonObject { put("type", "text"); put("text", t.text) })
                }
                if (content.isNotEmpty()) add(buildJsonObject { put("type", if (t.fromUser) "user_input" else "model_output"); put("content", content) })
            }
        }
        // Google keeps nothing: store is false on every request.
        return buildJsonObject {
            put("model", model); put("system_instruction", MODEL_INSTRUCTIONS); put("input", input); put("store", false); put("stream", true)
            if (settings.maxTokens != null || settings.thinking != null) put("generation_config", buildJsonObject {
                settings.maxTokens?.let { put("max_output_tokens", it) }
                settings.thinking?.let { put("thinking_level", it) }
            })
        }
    }
}

/** The OpenAI chat format, which most AI services speak. */
object OpenAI {
    fun body(model: String, turns: List<ChatTurn>, settings: ReplySettings): JsonObject {
        val messages = buildJsonArray {
            add(buildJsonObject { put("role", "system"); put("content", MODEL_INSTRUCTIONS) })
            for (t in turns) {
                val words = mutableListOf<String>()
                val images = mutableListOf<JsonObject>()
                for (f in t.files) {
                    if (f.isImage) images += buildJsonObject { put("type", "image_url"); put("image_url", buildJsonObject { put("url", "data:${f.mime};base64,${Base64.getEncoder().encodeToString(f.data)}") }) }
                    else words += f.asText ?: throw ReplyError.cannotReadFile
                }
                if (t.text.isNotEmpty()) words += t.text
                val text = words.joinToString("\n\n")
                if (text.isEmpty() && images.isEmpty()) continue
                add(buildJsonObject {
                    put("role", if (t.fromUser) "user" else "assistant")
                    if (images.isEmpty()) put("content", text)
                    else put("content", buildJsonArray { images.forEach { add(it) }; if (text.isNotEmpty()) add(buildJsonObject { put("type", "text"); put("text", text) }) })
                })
            }
        }
        return buildJsonObject { put("model", model); put("messages", messages); put("stream", true); settings.maxTokens?.let { put("max_tokens", it) } }
    }
}

/** Reads a streamed reply one line at a time. Blank lines are not needed. */
class ReplyReader(private val openai: Boolean = false) {
    private var event = ""
    private var finished = false

    fun read(line: String): List<ReplyEvent> {
        if (line.startsWith("event:")) { event = line.drop(6).trim(); return emptyList() }
        if (!line.startsWith("data:")) return emptyList()
        val data = line.drop(5).trim()
        if (data == "[DONE]") return finish()
        val j = runCatching { Json.parseToJsonElement(data) as JsonObject }.getOrNull() ?: throw ReplyError.cutOff
        if (openai) return chat(j)
        val kind = j.text("event_type") ?: event
        if (kind == "error" || "error" in j) {
            val e = j.obj("error")
            val code = e?.text("code") ?: ""
            val message = e?.text("message") ?: ""
            val said = "$code $message".lowercase()
            val kind = if ("resource_exhausted" in said || ("rate" in said && "limit" in said) || code == "429") "AI-04" else if ("safety" in said || "blocked" in said) "AI-08" else "AI-05"
            throw ReplyError(kind, listOfNotNull("error event", ReplyError.name(code)).joinToString(" "), message.take(300))
        }
        j.obj("delta")?.let { step -> val t = step.text("text"); return if (step.text("type") == "text" && t != null) listOf(ReplyEvent.Text(t)) else emptyList() }
        val done = j.obj("interaction")
        if (kind != "interaction.completed" || done == null) return emptyList()
        done.text("status")?.let { if (it == "failed" || it == "cancelled") throw ReplyError("AI-05", "status $it") }
        val usage = done.obj("usage")?.let { listOf(ReplyEvent.Usage(it.number("total_input_tokens"), it.number("total_output_tokens"))) } ?: emptyList()
        return usage + finish()
    }

    private fun chat(j: JsonObject): List<ReplyEvent> {
        j.obj("error")?.let { e -> throw ReplyError.http(e.number("code") ?: 500, JsonObject(mapOf("error" to e)).toString()) }
        val out = mutableListOf<ReplyEvent>()
        var done = false
        val choice = j.list("choices")?.firstOrNull() as? JsonObject
        if (choice != null) {
            val delta = choice.obj("delta")
            delta?.text("content")?.takeIf { it.isNotEmpty() }?.let { out += ReplyEvent.Text(it) }
            delta?.list("annotations")?.forEach { a ->
                val cite = (a as? JsonObject)?.obj("url_citation")
                val url = cite?.text("url")
                if (url != null) out += ReplyEvent.Cite(cite.text("title") ?: url, url)
            }
            choice.text("finish_reason")?.let { if (it == "content_filter") throw ReplyError.refused; done = true }
        }
        j.obj("usage")?.let { out += ReplyEvent.Usage(it.number("prompt_tokens"), it.number("completion_tokens")) }
        return if (done) out + finish() else out
    }

    private fun finish(): List<ReplyEvent> = if (finished) emptyList() else listOf<ReplyEvent>(ReplyEvent.Finished).also { finished = true }
}
