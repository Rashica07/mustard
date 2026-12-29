# Mustard

[![License: GPL-3.0-or-later](https://img.shields.io/github/license/Rashica07/mustard)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/Rashica07/mustard?include_prereleases)](https://github.com/Rashica07/mustard/releases)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)](CONTRIBUTING.md)
[![Donate on Patreon](donate.svg)](https://www.patreon.com/Rashica07)

A personal AI app for Mac and Android that keeps your chats on your own devices, encrypted.

**[Releases](https://github.com/Rashica07/mustard/releases)** · **[Contribute](CONTRIBUTING.md)** · **[Report an issue](https://github.com/Rashica07/mustard/issues)**

> [!IMPORTANT]
> **AI-assisted development**
>
> Mustard is built with AI assistance. AI tools help with development, while people guide the project, review changes, test behavior and fix bugs. Pull requests are welcome.

**Early work.** It runs, it is tested against a stand-in AI server, and parts of it have not met a real one yet. Issues and pull requests are welcome.

![Home, Chat and Voice on the Mac](pictures/1-overview/01-home-chat-voice-mac.jpg)
![Home, Chat and Voice on Android](pictures/1-overview/02-home-chat-voice-android.jpg)

*Design pictures with invented sample content.*

## What works today

| | Mac | Android |
|---|---|---|
| Chats saved encrypted, with branches and drafts that survive a restart | yes | yes |
| Attach pictures, PDF and text files | yes | yes |
| Search, delete, readable export, encrypted backup | yes | yes |
| Gemini | yes | yes |
| Apple's on-device model (no key, nothing leaves the Mac) | yes | — |
| OmniRoute | yes | — |
| NVIDIA, Groq, OpenRouter, opencode, OpenAI, Mistral, DeepSeek, or another service with the OpenAI chat format | yes | yes |

## What does not work yet

- **Gemini:** replies failed on a real phone for a reason not yet found. The tests use a stand-in server (`tools/fake_provider.py`).
- **OmniRoute** and the other services above are tested against a stand-in server only, not yet against the real ones.
- **Backups** are meant to open on either app, but a Mac-to-Android restore has not been tested.
- **Voice, memory, projects, sync and tools** are designed screens only. They say so in the app.

Next: a simple picker with icons, Claude, n8n, and a pasted `curl` command. See the issues.

## Build it

**Mac:** macOS 27, Xcode 27.3, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and Python 3.

```sh
git clone https://github.com/Rashica07/mustard.git
cd mustard
tools/get_grdb.sh                     # once: fetches GRDB and patches it to use SQLCipher
(cd apple/MustardCore && swift test)
(cd apple && xcodegen generate && open Mustard.xcodeproj)
```

**Android:** Java 21, Android SDK platform 36 with build tools 37.0.0, and `ANDROID_HOME` set. Android 13 or later to run it.

```sh
cd mustard/android
./gradlew :core:test :app:assembleDebug
```

No accounts or keys are needed to build or test. For replies, paste your own key into the app under **Models**.

**Signing is optional.** Mac builds are signed ad hoc; to keep the same Keychain key from one build to the next, create `apple/Signing.local.xcconfig` with `CODE_SIGN_IDENTITY = Apple Development` and your `DEVELOPMENT_TEAM`. A signed Android release reads `~/.mustard/android-signing.properties`.

## What is where

| Folder | What is in it |
|---|---|
| `contracts/` | What both apps share: database SQL, colours, words, icons, the orb and test cases |
| `apple/` | The Mac app (SwiftUI) and its logic package `MustardCore` |
| `android/` | The Android app (Jetpack Compose) and its logic module `core` |
| `tools/` | The stand-in AI server, the in-use tests and the picture tool |
| `docs/` | [Design](docs/02-architecture.md), [phases](docs/04-phases.md), [security and privacy](docs/05-security-and-privacy.md), [tests](docs/06-tests.md), every screen |

There is no server: both apps talk straight to the AI service you choose.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as [SECURITY.md](SECURITY.md) says.

## Licence

Copyright © 2026 Rashica07 and [contributors](CONTRIBUTORS.md).

Mustard is free software under the **GNU General Public License, version 3 or later**. See [LICENSE](LICENSE). It comes with no warranty. Other people's code and fonts keep their own licences, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
