# 10. Notifications

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Finished tasks, requests for your yes, and important failures. Nothing else.

## Layout

- **With content:** a list with the unread ones marked by the lit pixel. A button marks them all as read. Rows do not open anything in this version.
- **Quiet hours:** a strip of 24 squares, one per hour.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Loading notifications**<br>Newest first | none |
| Empty | **All quiet**<br>You will only hear from Mustard when a task ends, needs your yes, or fails. | none |
| Failure | **Notifications are blocked**<br>The system does not let Mustard send any. You can still read them here. (`NOTE-01`) | Try again · Open Settings |
| Success | Notifications by day, with quiet hours at the side | see layout |

## In this version

Notifications arrive in Phase 6. The app has not asked for permission.
