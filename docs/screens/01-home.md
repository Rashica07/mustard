# 1. Home

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Where you land. Shows the season, starts a chat, and lists what is recent or waiting for you.

## Layout

- **Top:** the landscape of the season across the full width, the orb in the middle of it, specks drifting. Then the date as the title, with the state of the AI beside it.
- **Middle:** the message box, the same one as in Chat. Sending opens a new chat.
- **Below, with content:** recent chats on the left, things waiting for a yes on the right. On a phone they stack, waiting things first.
- **Mac:** Return sends, Shift-Return starts a new line.
- **Android:** the landscape runs under the status bar.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Opening your things**<br>Reading what is saved on this device | none |
| Empty | **Nothing here yet**<br>Your recent chats and anything waiting for your yes will show up here. | Start a chat |
| Failure | **Your saved data did not open**<br>Nothing was deleted. Try again, or restore a backup if it keeps happening. (`STORE-01`) | Try again · Open Backup |
| Success | Recent chats, things waiting for you, and active projects | see layout |

## In this version

Works as designed, with real information only.
