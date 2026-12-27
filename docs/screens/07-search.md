# 7. Search

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Find words across chats, memories, projects and files. Runs on this device only.

## Layout

- **Top:** one search field, focused when the page opens.
- **Below, with content:** filters for everything, chats, memory and files, then results in groups with the found words marked.
- **Mac:** ⌘F opens the page from anywhere.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Searching**<br>Looking through chats, memories and files | none |
| Empty | **Search everything you have saved**<br>Results come from this device. Nothing is sent anywhere. | none |
| Failure | **Search is being rebuilt**<br>The index was damaged. Your chats and files are fine. This takes a minute. (`FIND-01`) | Try again · See Problems |
| Success | Results grouped by kind with the matching words marked | see layout |

## In this version

Memories and projects become searchable in Phase 4.
