// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.
@file:Suppress("MaxLineLength")

package com.kiqa.mustard.core.generated

/** An AI service that speaks the OpenAI chat format. */
data class Service(val id: String, val name: String, val url: String, val keyHint: String, val prefer: String, val skip: String, val publicList: Boolean)

const val NOT_CHAT_MODELS = "embed|guard|safety|detector|gliner|retriever|clip|riva|decision|decider|calibration|starcoder|rerank|ocr|tts|whisper|transcri|moderation|dall-e|sora|realtime|audio|image"

val services: List<Service> = listOf(
    Service("nvidia", "NVIDIA", "https://integrate.api.nvidia.com/v1", "A key from build.nvidia.com", "nemotron-3.5-lightning", "", true),
    Service("groq", "Groq", "https://api.groq.com/openai/v1", "A key from console.groq.com", "llama", "", false),
    Service("openrouter", "OpenRouter", "https://openrouter.ai/api/v1", "A key from openrouter.ai", ":free", "", true),
    Service("opencode", "opencode", "https://opencode.ai/inference/openai/v1", "A key from opencode.ai", "flash", "gpt|claude", true),
    Service("openai", "OpenAI", "https://api.openai.com/v1", "A key from platform.openai.com", "mini", "", false),
    Service("mistral", "Mistral", "https://api.mistral.ai/v1", "A key from console.mistral.ai", "small", "", false),
    Service("deepseek", "DeepSeek", "https://api.deepseek.com/v1", "A key from platform.deepseek.com", "chat", "", false),
    Service("other", "Other service", "", "Its key, if it needs one", "", "", false),
)
