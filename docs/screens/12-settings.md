# 12. Settings

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Appearance, season, text size and the way into every other control.

## Layout

- **Appearance:** like the device, light or dark. Text size on the Mac in the app (⌘+ and ⌘−), on Android from the system.
- **Season:** six pictures, by date or fixed, then hemisphere, start of seasons and the Christmas look.
- **Sound and motion:** season sounds, off at first, and Keep still.
- **Everything else:** links to Models, Privacy, Import and export, Backup, Problems and Welcome.
- All of it works in this version and is saved.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Loading settings**<br>Reading your choices | none |
| Empty | **Default settings**<br>You have not changed anything yet. | none |
| Failure | **Your change was not saved**<br>The old setting is still in use. Try again. (`SET-01`) | Try again · See Problems |
| Success | Working controls for theme, text size, season, sounds and motion | see layout |

## In this version

Works as designed, with real information only.
