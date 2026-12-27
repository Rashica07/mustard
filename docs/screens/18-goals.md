# 18. Goals

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Things you want to get to, with the latest news on each one.

## Layout

- **Top:** title and New goal (preview only).
- **With content:** the goals being watched, each with a box to tick, its title, the latest news in up to two lines, when that was, and a menu. Then the finished ones, then six areas to start a new goal from.
- **Empty:** what a goal holds, as five short lines.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Loading goals**<br>Reading what is saved on this device | none |
| Empty | **No goals yet**<br>A goal is something you want to get to. Mustard keeps the latest news on it here and asks before it does anything about it. | none |
| Failure | **Goals did not load**<br>Nothing was deleted. Try again. (`STORE-04`) | Try again · See Problems |
| Success | Goals being watched with their latest news, finished goals, and areas to start a new one | see layout |

## In this version

Goals arrive in Phase 4, with memory
