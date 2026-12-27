# 5. Security and privacy risks

| # | Risk | What we do |
|---|---|---|
| 1 | **OmniRoute's defaults are too open for personal memory.** From the 3.8.52 source; Phase 0 confirmed the chat files, and that it can be limited to this Mac and refuse the model list without a key: it listens on every network interface, accepts requests without a key, and writes chat requests and replies to unencrypted files in `~/.omniroute/call_logs`, kept 7 days. Very long ones are shortened. | Limit it to this Mac, require a key, and give Mustard its own key marked "no log". Phase 0 checks that nothing is written. Mustard warns if the server answers without a key |
| 2 | OmniRoute can route to hundreds of companies | Show who answered on each message. "Sensitive" projects can be limited to named providers |
| 3 | Google's free tier is not meant for personal information | See "Gemini's terms" below |
| 4 | Gemini stores conversations by default | `store: false` on every request, with a test that fails if it is missing |
| 5 | Web pages, files or imported chats contain hidden instructions | Treat that text as data. It can never approve a tool, change memory automatically or widen permissions |
| 6 | A wrong memory quietly shapes every answer | Review list, sources, history and undo |
| 7 | One project leaks into another | Enforced in the database query and covered by tests |
| 8 | Keys or private text end up in logs | Logs hold codes and sizes, never content. A test scans them for planted secrets |
| 9 | Lost phone | Database key in Android Keystore, optional fingerprint lock, revocation from the Mac |
| 10 | All devices and the recovery code are lost | **The data is gone.** That is the price of the server not being able to read it. Setup makes you confirm the code |
| 11 | A broken Mac or lost Keychain entry before sync exists | Encrypted backup file with its own long random code, from Phase 2, with a tested restore |
| 12 | The Markdown memory folder is readable by other apps while you are logged in | Accepted. FileVault covers a switched-off Mac. Keys and passwords are never written there |
| 13 | The always-on computer is broken into | It holds only the tasks given to it and encrypted sync data. It can be unpaired from the Mac |
| 14 | Plain-text exports left lying around | Encrypted export by default, plain export with a warning |

## Sync encryption: proposed design, needs review

Only existing, published building blocks:

1. The first device creates a random account key.
2. Each device has its own key pair. The account key is sealed to each device using HPKE (RFC 9180), available in CryptoKit and Tink.
3. Records are encrypted with standard authenticated encryption, using keys derived from the account key. The record's ID and version are bound in, so the server cannot swap records around.
4. A new device joins by scanning a QR code on one you already trust.
5. The recovery code is long, random and shown once.
6. Removing a device creates a new account key for the remaining ones.

**Even with standard parts, combining them is protocol design.** An independent person with cryptography experience must review it before real data syncs. I cannot be that reviewer.

**Removing a device cannot erase what it already downloaded.** It only stops new data reaching it.

## Gemini's terms

From Google's [terms](https://ai.google.dev/gemini-api/terms), effective 2026-03-23:

- In general, content sent on the free tier can be used to improve Google's products, and people may review it.
- Google tells users not to put sensitive, confidential or personal information into the free tier. **A personal-memory app does exactly that.**
- For users in the EEA, Switzerland or the UK, the stricter paid-tier data rules apply to free use too.
- Separately, an app offered *to users* in those places may only use paid services. Whether that covers an app only you use is not spelled out. I can't settle that for you.

**So for users in Europe the stricter rules apply to free use.** The advice against personal information still stands on the same page, and how the two combine is a legal question I can't answer. Memory therefore goes to Gemini only if you switch it on. If the app is ever offered to other people there, it needs a paid key.

Hosted inference is never called "private" in the app, whichever tier is used.
