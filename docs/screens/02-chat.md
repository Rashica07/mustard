# 2. Chat

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

One conversation: read, write, attach, choose the model and what it may know.

## Layout

- **Header:** the orb, large and centred, with the name "Mustard" on a small plate over its lower edge and the chat title, state and model on one line below. All chats is on the left; what it may use (Mac) and new chat are on the right. On Android, what it may use sits in the message box.
- **Low windows:** with the keyboard up, on a phone on its side, with very large text on a phone or in a short Mac window, the header becomes one line with a small orb, so the messages keep their room.
- **Middle:** messages, newest at the bottom. Mine sit right in a box, answers use the full width without one. Code has its own box with a copy button. Sources are numbered under the answer.
- **Bottom:** the message box with attachments, what it may use, the model, voice and send. Send becomes Stop while an answer is running.
- **Failure:** the message goes back into the box, and a line above it says what happened and offers the next step. Nothing is switched to another company silently.
- **Mac:** from 1180 pt a 280 pt panel on the right lists what this chat may use and where the text goes. Otherwise a button opens it.
- **Android:** the same list opens as a sheet from below. The box stays above the keyboard.
- **Quick bar (Mac):** ⌃⇧Space, or Quick Bar in the menu, opens a small box over any app: the orb on top, a message field, attach, microphone and send. Send or the grow button turns it into a small chat with close, talk and open in Mustard. Esc closes it. It says that no AI is connected and keeps your text.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Opening the chat**<br>Loading messages from this device | none |
| Empty | **What are you working on**<br>Write below. You choose which AI answers and what it may see. | none |
| Failure | **The answer did not arrive**<br>Your message is safe and still in the box. Send it again or pick another model. (`AI-03`) | Send again · Choose a model |
| Success | Messages with formatting, code, sources, files and tool steps | see layout |

## In this version

Works as designed, with real information only.
