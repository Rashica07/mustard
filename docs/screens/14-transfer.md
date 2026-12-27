# 14. Import and export

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Bring in ChatGPT and Muse history, and take your own data out.

## Layout

- **With content:** what was found in the chosen file and a choice to add it, pick chats or leave it. Then three ways to take the data out, and earlier imports.
- **Empty:** where to ask ChatGPT and Muse for an export.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Reading the file**<br>Nothing is saved until you say so | none |
| Empty | **Nothing moved in yet**<br>Ask for your export now. ChatGPT and Muse can take a while to prepare it. | none |
| Failure | **This file could not be read**<br>It is not an export Mustard knows. Nothing was added. (`IMP-01`) | Choose another file · See Problems |
| Success | What was found in the file, what will be added, and past imports | see layout |

## In this version

Bringing in ChatGPT and Muse history arrives in Phase 4.
