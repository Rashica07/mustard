# 5. Memory

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

What Mustard knows about you, where it learned it, and what it wants to add.

## Layout

- **Top:** title and Open the folder.
- **To check first:** suggested memories with Keep, and icons to change the words or not save it. A suggestion that differs from a saved one shows the old text struck through above the new one.
- **Then:** what Mustard knows, filtered by folder. Each entry says where it came from and when.
- **Empty:** the seven folders and what belongs in each.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Reading your memory folder**<br>Checking the files for changes | none |
| Empty | **Mustard knows nothing about you yet**<br>Memories are plain files you own. Mustard suggests, you decide. | none |
| Failure | **The memory folder cannot be read**<br>It may have moved, or Mustard lost permission. No memory was changed. (`MEM-01`) | Try again · See Problems |
| Success | Suggestions to review, then memories by file with their source | see layout |

## In this version

Memory arrives in Phase 4. This is how the folder will be laid out.
