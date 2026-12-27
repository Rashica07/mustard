# 9. Activity

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

What Mustard is doing now, what it did, and what needs your yes.

## Layout

- **Running task:** a card with the task, its steps as a track of small squares, and Stop. A step that needs a yes opens a box under the steps, with what will happen, whether it can be undone, Allow once and Refuse.
- **Finished:** a list with result, number of steps and time.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Loading activity**<br>Newest first | none |
| Empty | **No tracks yet**<br>Every task leaves a trail here: what it did, what it touched, and what you allowed. | none |
| Failure | **The task stopped**<br>It failed at step 3 and changed nothing after that. You can see each step. (`RUN-04`) | Run again · See Problems |
| Success | The running task with its steps, approvals, then finished tasks | see layout |

## In this version

Tasks arrive in Phase 6
