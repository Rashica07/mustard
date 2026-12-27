# 4. Implementation plan

Each phase is finished on the Mac first, then on Android, before the next begins. A phase is done when its exit check passes, not when it looks finished.

## Changes from the spec's order, and why

- **The encrypted database and sync-ready records move from Phase 5 to Phase 2.** Adding them later means rewriting your stored conversations.
- **An encrypted backup file moves to Phase 2.** You will be using the app daily by then, and sync is still three phases away.
- **Accessibility and tests run in every phase**, not only in Phase 7.
- **The encryption design is reviewed before sync is built**, not after.
- **Three screens get your yes before all 17 are specified.**

## Phase 0: prove the risky parts

- [x] Create the project folder and local git repository
- [x] Encrypted database on both platforms, with the same full-text search
- [x] Room 3 against our SQL
- [x] Encryption exchange between Swift and Kotlin
- [x] Android hello-world: the newest set failed (needs SDK 37.1), an older Compose passed
- [x] Markdown folder: edits from another app are picked up without losing sources or history
- [x] Apple's on-device model: good enough to suggest, not to save unasked
- [x] Orb shader on the Mac: 60 fps everywhere, 120 fps up to home size
- [ ] Orb shader speed on the phone
- [ ] Gemini: one streamed reply, a cancel and a tool call (needs your key)
- [ ] OmniRoute: the same, with at least one provider connected, and proof that it logs nothing and names who answered

**Exit:** each item has a written pass or fail, and failures have switched to plan B. Test code is thrown away.

**Status:** done, except the live provider checks, which need real keys.

## Phase 1: design system

- [x] Design tokens in one file that generates Swift and Kotlin
- [x] Look and orb direction shown on three screens: Home, Chat, Voice. The look itself is still to be approved
- [x] Written specs for all 17 screens, each with loading, empty, success and failure states
- [x] App shells, navigation, component library
- [x] Mac: sidebar, menus, keyboard shortcuts, resizing. Android: bottom navigation, back gesture, edge-to-edge
- [x] Seasons: automatic by date and hemisphere, Christmas, manual override, optional sounds

**Exit:** both apps run and move between screens, in light and dark, with large text and a screen reader. Unbuilt features say so and show no fake data.

**Status:** built and tested on the Mac and the Android emulator. Open: a verdict on the look, and listening with VoiceOver and TalkBack.

## Phase 2: core chat

**Status:** built on both apps and tested against a stand-in AI server. Real provider replies are not proven yet, so the boxes stay open until they are.

- [ ] Shared contracts and fixtures, then the encrypted database
- [ ] Conversations with branches, drafts that survive a restart, image and document attachments
- [ ] Gemini and OmniRoute: streaming, stop, retry, usage, connection status
- [ ] Models: default, per conversation, one-off switch, parameters, optional fallback order
- [ ] Markdown, code highlighting, citations
- [ ] Onboarding, Settings, Privacy centre, Error centre
- [ ] Local search
- [ ] Plain export, and an encrypted backup file with restore
- [ ] Deleting a chat, a file or everything

**Exit:** you can use it for daily chat on the Mac and the phone, each with its own chats. Quitting mid-reply loses nothing. A backup has been restored onto a clean install.

## Phase 3: orb and voice

- [ ] All 8 orb states driven by real app state, reacting to sound, with seasonal accents
- [ ] Push-to-talk, then continuous conversation with interruption
- [ ] Speech output, voice and audio device choice
- [ ] Live transcript, saved to the conversation; switching between voice and text
- [ ] Decide on Gemini Live

**Exit:** a spoken conversation works in English and Italian, and the microphone state is always visible.

## Phase 4: memory, projects and moving in

- [ ] The live `mustard-knowledge` folder, structured memory, retrieval
- [ ] Automatic extraction with the review list
- [ ] Memory centre: browse, search, edit, sources, relationships, restore, export, delete
- [ ] Importers for ChatGPT and Muse, built against your real exports
- [ ] Projects: instructions, documents, files, tasks, decisions, isolated context
- [ ] Choosing in the composer which context a message may use
- [ ] Goals: make the page work (designed in Phase 1), with news and a yes before it acts

**Exit:** your memory and history are in, and every memory shows its source. Tests prove one project cannot see another.

## Phase 5: always-on computer, sync and backup

- [ ] Choose the always-on computer, with real costs
- [ ] OmniRoute on it, locked down, reachable from the phone over a private link
- [ ] Encryption design written, then **reviewed by an independent person**
- [ ] Sync server with health information, device pairing by QR code, revocation, recovery code
- [ ] Merging the separate Mac and phone data
- [ ] Conflict handling, encrypted attachments, visible sync status, deletes that reach every device
- [ ] Automatic encrypted backup, device replacement

**Exit:** two devices agree after being offline, killed mid-sync and replaced. Real data syncs only after the review.

## Phase 6: tools and agents

- [ ] Task runner on the always-on computer, limited to the tasks handed to it
- [ ] Tool registry, approvals, per-project permissions, cancel, activity timeline
- [ ] Files (only folders you pick), web, MCP connections
- [ ] Starting and following coding-agent sessions
- [ ] Notifications, quiet hours, frequency limits, scheduled tasks

**Exit:** nothing risky runs without a yes, and every run can be read back.

## Phase 7: ready for real use

- [ ] Security review of the whole app
- [ ] Battery, memory and speed measured on your devices
- [ ] Full recovery drill
- [ ] Check against the spec's section 17, line by line

## Where each required screen gets built

| Phase | Screens |
|---|---|
| 1 | Shells and specs for all 17 |
| 2 | Home, Conversations, History, Search, Model selector, Settings, Privacy centre, Import/export (export), Backup and recovery (file), Onboarding, Error centre |
| 3 | Voice interaction |
| 4 | Memory centre, Project workspaces, Import/export (import) |
| 5 | Backup and recovery (complete) |
| 6 | Tools and integrations, Agent activity, Notifications |
