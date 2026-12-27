# 17. Problems

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Everything that went wrong, in plain words, with a way to fix it.

## Layout

- **With content:** open problems first, each with its code, what happened and one button that leads to the place where it can be solved. Then the solved ones.
- **Empty:** what the codes mean, so a code can be looked up.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Looking for problems**<br>Checking storage, AI and files | none |
| Empty | **No problems**<br>If something fails, it is explained here with what to do next. | none |
| Failure | **The problem list did not load**<br>Restart the app. If it stays like this, restore a backup. (`LOG-01`) | Try again · Open Backup |
| Success | Open problems first, then solved ones, each with a code and a fix | see layout |

## In this version

Works as designed, with real information only.
