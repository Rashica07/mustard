# 8. Tools

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

What Mustard may use, and whether it must ask first.

## Layout

- **With content:** one row per tool with three choices: Allow, Ask first, Off. On a phone the choices sit under the name.
- **Always asked:** deleting, sending and passwords, whatever is chosen above.
- **Empty:** the planned tools, all off.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Checking your tools**<br>Asking each one if it is available | none |
| Empty | **No tools are switched on**<br>Mustard can only talk until you allow more. You decide per tool. | none |
| Failure | **One tool stopped answering**<br>The others still work. It was switched off so nothing runs by surprise. (`TOOL-02`) | Try again · See Problems |
| Success | Each tool with its state and a choice: allow, ask first, off | see layout |

## In this version

Tools arrive in Phase 6
