# 4. Voice

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Talk instead of type. The microphone state is always in view.

## Layout

- **Middle:** the large orb, the state in words, one sentence of help, and the microphone state. The microphone line is always visible, on or off.
- **Buttons:** Hold to talk, Keep listening, Type instead. While listening: Stop listening and Type instead.
- **Phone on its side:** the orb stands on the left, words and buttons on the right, so the main button is always visible.
- **Transcript:** Mac on the right from 900 pt, below the buttons otherwise. Android always below.
- **Failure:** stays on the same screen, with Type instead always possible.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Getting ready to listen**<br>The microphone is still off | none |
| Empty | **Ready when you are**<br>Hold the button to talk, or turn on continuous listening. | none |
| Failure | **The microphone is not available**<br>Mustard has no permission to use it, or another app is holding it. (`MIC-01`) | Try again · Type instead |
| Success | A live transcript, the microphone state, and a way back to typing | see layout |

## In this version

Voice arrives in Phase 3. The microphone is off and the app has not asked for it.
