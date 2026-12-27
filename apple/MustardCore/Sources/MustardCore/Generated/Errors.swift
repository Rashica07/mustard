// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.

public struct ErrorCopy: Sendable {
  public let code, title, body, fix: String
  public let to: Route
}

public let errorCopies: [String: ErrorCopy] = [
  "AI-01": ErrorCopy(code: "AI-01", title: "The AI could not be reached", body: "Check your internet, or that OmniRoute is running.", fix: "Try again", to: .models),
  "AI-02": ErrorCopy(code: "AI-02", title: "The key was not accepted", body: "The provider refused your key. Enter it again.", fix: "Open Models", to: .models),
  "AI-03": ErrorCopy(code: "AI-03", title: "The answer did not arrive", body: "It stopped part way or could not be read. Your message is safe.", fix: "Send again", to: .chat),
  "AI-04": ErrorCopy(code: "AI-04", title: "Too many requests", body: "The free limit is used up for now. Wait a little or pick another model.", fix: "Choose a model", to: .models),
  "AI-05": ErrorCopy(code: "AI-05", title: "The provider had a problem", body: "Something went wrong on their side. Try again in a moment.", fix: "Try again", to: .chat),
  "AI-06": ErrorCopy(code: "AI-06", title: "Too much to send", body: "The chat or its files are too large for this model. Start a new chat or remove a file.", fix: "Open Chat", to: .chat),
  "AI-07": ErrorCopy(code: "AI-07", title: "That model is not available", body: "It was removed or renamed. Pick another one.", fix: "Choose a model", to: .models),
  "AI-08": ErrorCopy(code: "AI-08", title: "The model would not answer", body: "The provider blocked this reply. Change the message and try again.", fix: "Open Chat", to: .chat),
  "AI-09": ErrorCopy(code: "AI-09", title: "This model cannot read that file", body: "Remove the file, or pick a model that reads it.", fix: "Choose a model", to: .models),
  "AI-10": ErrorCopy(code: "AI-10", title: "Payment is needed", body: "The service says your account needs credit for this model. Add credit with them, or pick another model or service.", fix: "Choose a model", to: .models),
]
