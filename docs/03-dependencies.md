# 3. Dependencies and compatibility

Versions were read from the official package indexes on 2026-12-27.

| Need | Mac | Android | Status |
|---|---|---|---|
| Interface | SwiftUI | Compose BOM 2026.06.00, SDK 36 | Proven. 2026.12.00 needs SDK 37.1 or later (not installed) |
| Build | Xcode 27.3, XcodeGen (installed) | Android plugin 9.5.3, Gradle 9.6.0, Kotlin 2.5.0 | Proven together. The plugin also [supports API 37](https://developer.android.com/build/releases/agp-9-5-0-release-notes) |
| Database | GRDB 7.12.1, patched | androidx.sqlite 2.7.1 | In use |
| Encryption at rest | SQLCipher.swift 4.22.0 | sqlcipher-android 4.22.0 | Proven, files open on both sides |
| Sync encryption | CryptoKit (built in) | Tink 1.24.0 | Proven in both directions |
| Network | URLSession | HttpURLConnection | In use |
| JSON | Codable | kotlinx-serialization 1.13.0 | No concern |
| Markdown | own small reader | own small reader | Shared test cases |
| Orb | Metal | Android shaders | In use, one shared source. Speed untested on a phone |
| Heading font | Geist Pixel Square | the same | In use. SIL Open Font License, text in `contracts/design/fonts/` |
| Interface tests | none | androidx.test runner 1.7.0, ext:junit 1.3.0, espresso-core 3.7.0 | In use, only in test builds |
| On-device model | FoundationModels (in the SDK) | none planned | Good enough to suggest, not to save unasked |
| Speech | SpeechAnalyzer | On-device recogniser | Mac languages checked, phone not |
| Background | NSBackgroundActivityScheduler | WorkManager 2.12.0 | No concern |

No analytics or crash-reporting library. Each licence is recorded when the dependency is added.

## Risks tested first

All four passed on 2026-12-27, so no plan B is needed.

1. **GRDB with SQLCipher needs a modified copy of GRDB** when using Swift packages ([GRDB's instructions](https://github.com/groue/GRDB.swift#encryption)). We would maintain that small fork. Plan B: a thin wrapper of our own directly on SQLCipher.
2. **Same full-text search on both sides.** Both SQLCipher builds must offer the same search engine and give the same results.
3. **Room against our own SQL.** It worked, but Android uses plain SQL on the SQLCipher driver anyway, like the Mac.
4. **Encryption between Swift and Kotlin.** Each side must open what the other sealed and pass the published test vectors.

## Models, as of 2026-12-27

Google's [pricing page](https://ai.google.dev/gemini-api/docs/pricing) shows free rows for `gemini-helium` and `gemini-live-1`, and none for `gemini-4-carbon` or `gemini-4-neon`. The line-up changed twice this month, so the app reads the model list live and never hard-codes it.
