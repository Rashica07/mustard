# 15. Backup

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Encrypted copies you control, and proof that they can be restored.

## Layout

- **With content:** the last backup with its size and whether opening it was tested, with Back up now and Restore. Then older backups, and the recovery code behind a Show button.
- **Restore, when it is built:** asks first and keeps the current data until the new data has opened correctly.
- **Empty:** how it will work, in three steps.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Making a backup**<br>Encrypting before it is written | none |
| Empty | **No backup yet**<br>A backup is one encrypted file. Only your recovery code opens it. | none |
| Failure | **The backup was not finished**<br>There was not enough space. The previous backup is still good. (`BACK-02`) | Try again · See Problems |
| Success | The last backup, when it was last tested, and older copies | see layout |

## In this version

Works as designed, with real information only.
