# 16. Welcome

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

First start: what Mustard is, what it asks for, and how it should look.

## Layout

- **Four short steps:** what Mustard is, that it asks before it acts, the season with its six pictures to choose from, and what is not finished in this version. A row of four pixels shows the step.
- **Buttons:** Skip and Continue, Back from the second step.
- No sidebar and no bottom bar. It opens once and can be opened again from Settings.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Setting up**<br>Preparing storage on this device | none |
| Empty | **Your AI, on your devices**<br>Chats and memory stay with you. You choose which AI answers. | Continue |
| Failure | **Setup did not finish**<br>Mustard could not create its storage. Check that there is free space. (`SET-02`) | Try again · See Problems |
| Success | Four short steps, then Home | see layout |

## In this version

Works as designed, with real information only.
