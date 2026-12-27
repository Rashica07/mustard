# 2. Architecture decision record

Status: **approved**. The interface (Phase 1) and core chat (Phase 2) are built; the rest is not.

## Target systems

| | Choice | Why |
|---|---|---|
| macOS | 27 and later | The only version I can test on |
| Android | Minimum 13 (API 33), built against API 36 | API 33 is the first with the shader support the orb needs; the newest Compose needs API 37.1, so we start on Compose 2026.06.00 |

## Project layout

```
mustard-2/
├── contracts/     the shared truth: database SQL, JSON schemas, error codes, design tokens, test fixtures
├── apple/         Swift 6 + SwiftUI: MustardCore (logic, no UI) and the Mac app
├── android/       Kotlin + Compose: core (logic) and app
├── server/        empty until Phase 5
└── docs/
```

The apps share no code. They share `contracts/`, and both must pass the same fixture files. That is how "same behaviour on both" gets proven rather than assumed.

## Decisions

### A1. Memory is a live folder of Markdown files; everything else is in the encrypted database
Real files were chosen over full encryption, so memory stays readable and editable.
- The folder is `~/Documents/mustard-knowledge`, laid out as in the spec. It can be opened in any Markdown editor.
- The files are the truth for memory. The encrypted database holds chats, plus each memory's source, history and search index.
- Every entry carries a small ID, so an edit made in another editor keeps its source and history. An entry without an ID is treated as new.
- Your edits win over the AI's suggestions. Deleted entries can be restored.
- Protection: FileVault covers the files when the Mac is off. Other apps can read them while you are logged in.
- On Android the files live in the app's private storage, with export on demand.
- Early tests showed: IDs in the form `^m-abc123`; leave a file alone until it has been quiet for one second; all writes through one gate; hold instead of deleting when most entries vanish.

### A2. SQLite everywhere, encrypted with SQLCipher
- Mac: GRDB on SQLCipher. Android: the same SQL on SQLCipher's driver, without an object layer. SwiftData and Room are not used, because the SQL contract has to be ours.
- The database key is random, kept in Keychain or Android Keystore, and never leaves the device.
- `contracts/db/*.sql` is canonical. Both apps run these files and nothing else creates tables.
- Required: a search index with `secure-delete`, an index on `parent_id`, and named unique indexes.

### A3. Sync-ready from the first conversation
Sync ships in Phase 5, but these go into the first schema, because adding them later means rewriting stored data:
- a stable ID and `project_id` on every record
- a change log (outbox) written in the same transaction as the change
- deletion markers instead of silent deletes
- provider, model and who actually answered, on every AI message
- source, version history and confidence on every memory

### A4. Conversations are trees
Editing or retrying creates a branch; nothing is overwritten. ChatGPT's export is a tree too, according to community write-ups (I found no official description), so imports should fit.

### A5. One provider interface, declared capabilities
```
models()  capabilities(model)  stream(request) → events  cancel()
events: text · tool call · usage · served-by · finished · error(normalised code)
```
- **Gemini:** the Interactions API, which Google recommends for new projects. It [stores conversations on Google's servers by default](https://aistudio.google.com/docs/interactions.md), so every request sends `store: false` and we send the history ourselves.
- **OmniRoute:** its OpenAI-compatible `/v1/chat/completions` and `/v1/models`.
- **Free sources only:** OmniRoute with connected free providers, free Gemini, and Apple's on-device model if it passes Phase 0.
- **Each provider has a "may see my memory" switch**, off until you turn it on.
- **Fallback is off by default.** Falling back means sending your text to a different company, so you pick the order, and each message shows who answered.

### A6. One always-on computer, and it hosts OmniRoute for the phone
Mustard should work while the Mac sleeps. One package, runnable on any machine, holds three separate parts:
- **Sync server:** passes encrypted data along and cannot read it.
- **OmniRoute:** reachable only over a private, authenticated link. The phone uses this one.
- **Task runner:** paired like a device, but it receives only the tasks and projects handed to it.

It arrives in Phase 5, tasks in Phase 6. Until then the phone uses free Gemini directly, and OmniRoute serves the Mac only.

Where it runs is open: a spare computer at home, a free cloud server, or the Mac kept awake on power.

### A7. Memory: propose, compare, then decide
1. After a conversation goes quiet, a background job extracts candidate facts.
2. Each is compared with existing memories: new, duplicate, update or contradiction.
3. Auto-accepted only if you said it plainly, it is low-risk and it contradicts nothing.
4. Everything else waits in a review list. Health, money, relationships and identity always wait.
5. Every change keeps the old version and a link to the source message.

Extraction sends that conversation to a model again, so it only uses a provider whose memory switch is on. Apple's on-device model would avoid sending anything. It can be turned off per project.

Retrieval starts with SQLite full-text search plus recency and project filters. Embeddings come only if tests show it misses things. A project request can read that project plus global memory, never another project; the query enforces this, not the prompt.

### A8. Orb: one written spec, two shaders
- Metal on Mac; Android's built-in shader language on Android. Filament is the fallback, since it is a large dependency for one object.
- The motion maths lives in the core as testable logic. Input is the app's real state only, so it cannot pretend to think.
- Frame rate drops when idle; the orb stops when hidden and holds still under Reduce Motion.

### A9. Voice: two paths, one interface
- **Pipeline (default):** speech to text on the device, then any text model, then system speech. Works with every provider.
- **Live (optional):** Gemini's realtime audio, clearly marked because raw audio leaves the device.
- Checked on macOS 27: Apple's on-device speech covers English and Italian. **Albanian is not supported and has no system voice**, so it would need a hosted service.

### A10. Background work
Apple's `BackgroundTasks` scheduler, named in the spec, is not available on macOS (confirmed in the SDK). The Mac uses `NSBackgroundActivityScheduler` while the app runs, plus optional launch at login. Android uses WorkManager.

### A11. Sync (Phase 5)
- The server stores encrypted blobs and an order number. It can still see device IDs, sizes and times, and the privacy centre will say so.
- Every change has an ID, so receiving it twice does nothing.
- Conflicts are handled per field. Two different edits to the same text keep both and ask you.
- Until Phase 5, the Mac and the phone keep separate chats and memories.
- Encryption design is in [05-security-and-privacy.md](05-security-and-privacy.md).

### A12. Tools
Four risk levels: read, reversible, change, never. "Change" needs your yes for that exact action, shown in full. Every run is recorded with the fields in spec section 11. Outside tools connect through MCP.
