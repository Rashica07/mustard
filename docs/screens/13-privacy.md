# 13. Privacy

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

What stays on the device, what leaves it, and how to delete it.

## Layout

- **Top:** one sentence that is true right now about what leaves the device.
- **What goes where:** a table with what, where it is kept and who gets it.
- **Who may see your memory:** one switch per provider, off at first.
- **Permissions:** four boxes with their real state.
- **Delete:** says exactly what is deleted and asks before doing it.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Checking what is shared**<br>Reading your permissions | none |
| Empty | **You decide what leaves**<br>Your words go only to the AI you pick. Sync is off and Mustard sends no statistics. | none |
| Failure | **Deleting did not finish**<br>Some files were in use. What is left is listed below and can be deleted again. (`PRIV-02`) | Try again · See Problems |
| Success | A table of who gets what, permissions, and delete controls | see layout |

## In this version

Works as designed, with real information only.
