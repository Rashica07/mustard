// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

/// An AI service that speaks the OpenAI chat format.
public struct Service: Sendable, Identifiable {
  public let id, name, url, keyHint, prefer, skip: String
  public let publicList: Bool
}

public let notChatModels = "embed|guard|safety|detector|gliner|retriever|clip|riva|decision|decider|calibration|starcoder|rerank|ocr|tts|whisper|transcri|moderation|dall-e|sora|realtime|audio|image"

public let services: [Service] = [
  Service(id: "nvidia", name: "NVIDIA", url: "https://integrate.api.nvidia.com/v1", keyHint: "A key from build.nvidia.com", prefer: "nemotron-3.5-lightning", skip: "", publicList: true),
  Service(id: "groq", name: "Groq", url: "https://api.groq.com/openai/v1", keyHint: "A key from console.groq.com", prefer: "llama", skip: "", publicList: false),
  Service(id: "openrouter", name: "OpenRouter", url: "https://openrouter.ai/api/v1", keyHint: "A key from openrouter.ai", prefer: ":free", skip: "", publicList: true),
  Service(id: "opencode", name: "opencode", url: "https://opencode.ai/inference/openai/v1", keyHint: "A key from opencode.ai", prefer: "flash", skip: "gpt|claude", publicList: true),
  Service(id: "openai", name: "OpenAI", url: "https://api.openai.com/v1", keyHint: "A key from platform.openai.com", prefer: "mini", skip: "", publicList: false),
  Service(id: "mistral", name: "Mistral", url: "https://api.mistral.ai/v1", keyHint: "A key from console.mistral.ai", prefer: "small", skip: "", publicList: false),
  Service(id: "deepseek", name: "DeepSeek", url: "https://api.deepseek.com/v1", keyHint: "A key from platform.deepseek.com", prefer: "chat", skip: "", publicList: false),
  Service(id: "other", name: "Other service", url: "", keyHint: "Its key, if it needs one", prefer: "", skip: "", publicList: false),
]
