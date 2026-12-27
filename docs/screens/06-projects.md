# 6. Projects

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Separate spaces with their own instructions, files, chats and memory.

## Layout

- **Top:** title and New project.
- **With content:** a list of projects with name, last change and open tasks. The chosen one shows its details beside the list, or below it when there is no room: what it is for, tasks done as small squares, then tasks, chats, files, memory, instructions and permissions, and a button to start a chat in it.
- **Empty:** what a project holds, as six short lines.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Loading projects**<br>Reading what is saved on this device | none |
| Empty | **No projects yet**<br>A project keeps its chats, files and memory to itself. Nothing leaks into another one. | none |
| Failure | **Projects did not load**<br>Nothing was deleted. Try again. (`STORE-03`) | Try again · See Problems |
| Success | Projects with their open tasks, files and last change | see layout |

## In this version

Projects arrive in Phase 4
