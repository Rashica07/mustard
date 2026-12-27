// Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.
@file:Suppress("MaxLineLength")

package com.kiqa.mustard.core.generated

data class ErrorCopy(val code: String, val title: String, val body: String, val fix: String, val to: Route)

val errorCopies: Map<String, ErrorCopy> = mapOf(
    "AI-01" to ErrorCopy("AI-01", "The AI could not be reached", "Check your internet, or that OmniRoute is running.", "Try again", Route.models),
    "AI-02" to ErrorCopy("AI-02", "The key was not accepted", "The provider refused your key. Enter it again.", "Open Models", Route.models),
    "AI-03" to ErrorCopy("AI-03", "The answer did not arrive", "It stopped part way or could not be read. Your message is safe.", "Send again", Route.chat),
    "AI-04" to ErrorCopy("AI-04", "Too many requests", "The free limit is used up for now. Wait a little or pick another model.", "Choose a model", Route.models),
    "AI-05" to ErrorCopy("AI-05", "The provider had a problem", "Something went wrong on their side. Try again in a moment.", "Try again", Route.chat),
    "AI-06" to ErrorCopy("AI-06", "Too much to send", "The chat or its files are too large for this model. Start a new chat or remove a file.", "Open Chat", Route.chat),
    "AI-07" to ErrorCopy("AI-07", "That model is not available", "It was removed or renamed. Pick another one.", "Choose a model", Route.models),
    "AI-08" to ErrorCopy("AI-08", "The model would not answer", "The provider blocked this reply. Change the message and try again.", "Open Chat", Route.chat),
    "AI-09" to ErrorCopy("AI-09", "This model cannot read that file", "Remove the file, or pick a model that reads it.", "Choose a model", Route.models),
    "AI-10" to ErrorCopy("AI-10", "Payment is needed", "The service says your account needs credit for this model. Add credit with them, or pick another model or service.", "Choose a model", Route.models),
)
