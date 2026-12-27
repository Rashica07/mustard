# Contributing to Mustard

Thank you for helping. Small pull requests that do one thing are the easiest to take.

## Start

1. Fork the repository and make a branch.
2. Build as the [README](README.md#build-it) says.
3. Look for an issue, or open one before a big change so we can agree on it first.

## Rules of this project

- **Both apps change together.** A change in behaviour on the Mac also goes to Android, or the pull request says why not.
- **`contracts/` is the shared truth.** The database SQL, colours, words and icons live there. After changing them run `python3 contracts/design/generate.py`. Never edit files that say they are generated.
- **The database SQL and the code that uses it** are written twice (Swift and Kotlin) with the same rules. Keep them the same.
- **Write a test for new logic** and run it.
- **No real keys, tokens or personal data** in code, tests, issues or screenshots. Tests use `tools/fake_provider.py`.
- **Keys stay in the Keychain or Android Keystore.** Never in the database, a backup or a log. Logs hold error codes, never message text.
- **Say what is true.** A screen that is not built says so. A stand-in test is not proof that a real service works.

## Tests

```sh
python3 contracts/design/generate.py --check
(cd apple/MustardCore && swift test)
(cd android && ./gradlew :core:test)
```

If you changed screens, also run the in-use tests. They open the app and press its buttons.

```sh
tools/mac_selftest.sh <path to the debug Mustard.app>
tools/android_tests.sh <emulator id>
```

Use an emulator for the Android test: it changes device settings while it runs.

## Pull requests

Say what changes, why, and how you checked it. Add a picture for anything you can see. Add your name to [CONTRIBUTORS.md](CONTRIBUTORS.md) in your first one.

By contributing, you agree that your work is published under the project's licence, the GNU GPL version 3 or later, and that you have the right to give it.

Be kind and stick to the work.
