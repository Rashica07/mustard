# Layout notes

One block per screen. `generate.py` puts each block into `docs/screens/`. Words and states live in `screens.json`.

**Shared by all screens.** Mac: a 248 pt sidebar with the orb, New chat, all pages and Settings at the bottom; below 900 pt it shrinks to icons. Pages are 880 pt wide, centred. Android: a top bar with the orb, the title and the microphone, and a bottom bar with Home, Chat, Projects, Memory and More; from 600 dp the bottom bar becomes a rail. Rows fill the width, grids never leave one item alone. Every target is at least 28 pt on the Mac and 48 dp on Android.

## home
- **Top:** the landscape of the season across the full width, the orb in the middle of it, specks drifting. Then the date as the title, with the state of the AI beside it.
- **Middle:** the message box, the same one as in Chat. Sending opens a new chat.
- **Below, with content:** recent chats on the left, things waiting for a yes on the right. On a phone they stack, waiting things first.
- **Mac:** Return sends, Shift-Return starts a new line.
- **Android:** the landscape runs under the status bar.

## chat
- **Header:** the orb, large and centred, with the name "Mustard" on a small plate over its lower edge and the chat title, state and model on one line below. All chats is on the left; what it may use (Mac) and new chat are on the right. On Android, what it may use sits in the message box.
- **Low windows:** with the keyboard up, on a phone on its side, with very large text on a phone or in a short Mac window, the header becomes one line with a small orb, so the messages keep their room.
- **Middle:** messages, newest at the bottom. Mine sit right in a box, answers use the full width without one. Code has its own box with a copy button. Sources are numbered under the answer.
- **Bottom:** the message box with attachments, what it may use, the model, voice and send. Send becomes Stop while an answer is running.
- **Failure:** the message goes back into the box, and a line above it says what happened and offers the next step. Nothing is switched to another company silently.
- **Mac:** from 1180 pt a 280 pt panel on the right lists what this chat may use and where the text goes. Otherwise a button opens it.
- **Android:** the same list opens as a sheet from below. The box stays above the keyboard.
- **Quick bar (Mac):** ⌃⇧Space, or Quick Bar in the menu, opens a small box over any app: the orb on top, a message field, attach, microphone and send. Send or the grow button turns it into a small chat with close, talk and open in Mustard. Esc closes it. It says that no AI is connected and keeps your text.

## voice
- **Middle:** the large orb, the state in words, one sentence of help, and the microphone state. The microphone line is always visible, on or off.
- **Buttons:** Hold to talk, Keep listening, Type instead. While listening: Stop listening and Type instead.
- **Phone on its side:** the orb stands on the left, words and buttons on the right, so the main button is always visible.
- **Transcript:** Mac on the right from 900 pt, below the buttons otherwise. Android always below.
- **Failure:** stays on the same screen, with Type instead always possible.

## search
- **Top:** one search field, focused when the page opens.
- **Below, with content:** filters for everything, chats, memory and files, then results in groups with the found words marked.
- **Mac:** ⌘F opens the page from anywhere.

## projects
- **Top:** title and New project.
- **With content:** a list of projects with name, last change and open tasks. The chosen one shows its details beside the list, or below it when there is no room: what it is for, tasks done as small squares, then tasks, chats, files, memory, instructions and permissions, and a button to start a chat in it.
- **Empty:** what a project holds, as six short lines.

## memory
- **Top:** title and Open the folder.
- **To check first:** suggested memories with Keep, and icons to change the words or not save it. A suggestion that differs from a saved one shows the old text struck through above the new one.
- **Then:** what Mustard knows, filtered by folder. Each entry says where it came from and when.
- **Empty:** the seven folders and what belongs in each.

## goals
- **Top:** title and New goal (preview only).
- **With content:** the goals being watched, each with a box to tick, its title, the latest news in up to two lines, when that was, and a menu. Then the finished ones, then six areas to start a new goal from.
- **Empty:** what a goal holds, as five short lines.

## history
- **Top:** title and New chat.
- **With content:** a filter for all chats, chats in a project and chats with branches. Then chats grouped by day, each with its first words, project, model and time. Searching is on the Search page.

## activity
- **Running task:** a card with the task, its steps as a track of small squares, and Stop. A step that needs a yes opens a box under the steps, with what will happen, whether it can be undone, Allow once and Refuse.
- **Finished:** a list with result, number of steps and time.

## tools
- **With content:** one row per tool with three choices: Allow, Ask first, Off. On a phone the choices sit under the name.
- **Always asked:** deleting, sending and passwords, whatever is chosen above.
- **Empty:** the planned tools, all off.

## notifications
- **With content:** a list with the unread ones marked by the lit pixel. A button marks them all as read. Rows do not open anything in this version.
- **Quiet hours:** a strip of 24 squares, one per hour.

## models
- **With content:** one row per model with who runs it, what it can do and where the text goes. The chosen one carries the lit pixel. Below, what happens when a model does not answer: Mustard stops and says so, and never switches to another company by itself.
- **Empty:** the three planned providers and whether text leaves the device.

## settings
- **Appearance:** like the device, light or dark. Text size on the Mac in the app (⌘+ and ⌘−), on Android from the system.
- **Season:** six pictures, by date or fixed, then hemisphere, start of seasons and the Christmas look.
- **Sound and motion:** season sounds, off at first, and Keep still.
- **Everything else:** links to Models, Privacy, Import and export, Backup, Problems and Welcome.
- All of it works in this version and is saved.

## privacy
- **Top:** one sentence that is true right now about what leaves the device.
- **What goes where:** a table with what, where it is kept and who gets it.
- **Who may see your memory:** one switch per provider, off at first.
- **Permissions:** four boxes with their real state.
- **Delete:** says exactly what is deleted and asks before doing it.

## transfer
- **With content:** what was found in the chosen file and a choice to add it, pick chats or leave it. Then three ways to take the data out, and earlier imports.
- **Empty:** where to ask ChatGPT and Muse for an export.

## backup
- **With content:** the last backup with its size and whether opening it was tested, with Back up now and Restore. Then older backups, and the recovery code behind a Show button.
- **Restore, when it is built:** asks first and keeps the current data until the new data has opened correctly.
- **Empty:** how it will work, in three steps.

## welcome
- **Four short steps:** what Mustard is, that it asks before it acts, the season with its six pictures to choose from, and what is not finished in this version. A row of four pixels shows the step.
- **Buttons:** Skip and Continue, Back from the second step.
- No sidebar and no bottom bar. It opens once and can be opened again from Settings.

## problems
- **With content:** open problems first, each with its code, what happened and one button that leads to the place where it can be solved. Then the solved ones.
- **Empty:** what the codes mean, so a code can be looked up.
