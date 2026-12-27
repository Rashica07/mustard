# 6. Test coverage

Tests are written with each feature and run before anything is called done. Both apps run the same shared fixtures.

| Area | What must be proven | Phase |
|---|---|---|
| Database | Both apps create the same schema; every migration runs on a copy of old data; a wrong key cannot open it | 2 |
| Conversations | Editing and retrying branch without loss; drafts survive a forced quit | 2 |
| Providers | Recorded replies: normal, cut off, malformed, rate-limited, cancelled. A separate live check uses real keys | 2 |
| Streaming | Text split mid-emoji or mid-code-block still renders correctly | 2 |
| Backup | A backup restores onto a clean install; a wrong code or damaged file fails safely | 2 |
| Deletion | Deleted chats and files are gone from the database, search and attachments; later, from every device | 2, 5 |
| Privacy | `store: false` always sent; no planted secret in logs; no unexpected network calls | 2 |
| Orb | Each app state maps to the right orb state; it stops when hidden; Reduce Motion is respected | 3 |
| Voice | Turn-taking and interruption using recorded audio | 3 |
| Memory extraction | A fixed set of conversations with expected proposals; contradictions are never auto-accepted | 4 |
| Markdown folder | Edits, moves, deletes and conflicts made in another app keep the right source and history; a half-written file loses nothing | 0, 4 |
| Retrieval | Questions with known answers; project isolation | 4 |
| Import | Your real exports: counts, dates and order match; importing twice adds nothing | 4 |
| Encryption | Published test vectors; Swift opens Kotlin's data and the reverse; altered data is rejected | 0, 5 |
| Sync | Random edits on several simulated devices in any order always converge; killed mid-sync; duplicate events; deletes | 5 |
| Recovery | New phone from the recovery code; revoked device gets nothing new | 5 |
| Tools | Nothing in the "change" level runs without approval; changing the action after approval cancels it | 6 |
| Notifications | Quiet hours across time zones and clock changes; frequency limits | 6 |
| Interface | Main flows on both platforms, plus screen readers and large text | 1 onward |
| Release builds | No invented sample content inside: `contracts/check_release.py` | 1 onward |

**Only on real devices:** battery use, orb frame rate, microphone quality, background limits on Samsung. I will list these as unverified until they are measured on your phone.

**Mock tests are never reported as proof that a real provider works.**
