# 3. History

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Every chat you have had, newest first, with filters.

## Layout

- **Top:** title and New chat.
- **With content:** a filter for all chats, chats in a project and chats with branches. Then chats grouped by day, each with its first words, project, model and time. Searching is on the Search page.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Loading your chats**<br>Newest first | none |
| Empty | **No chats yet**<br>Each chat you start is kept here, on this device. | Start a chat |
| Failure | **The list did not load**<br>Your chats are still saved. Try again. (`STORE-02`) | Try again · See Problems |
| Success | Chats grouped by day, with project, model and branch count | see layout |

## In this version

Works as designed, with real information only.
