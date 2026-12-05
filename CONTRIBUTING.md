# Contributing to Phone Biography

Phone Biography is an Android-only Flutter app. Contributions that keep it
private by default, readable, and honest about what it does are welcome.

## Before you start

- Read [PRIVACY.md](PRIVACY.md) and the current [README](README.md).
- Check open issues before starting large changes. For a new feature, open a
  feature request first so the scope is agreed.
- Do not include a real OpenRouter API key, a story archive, or a signing
  keystore anywhere in an issue, pull request, test, or commit.

## Prerequisites

- Flutter 3.50.1 (stable) with Dart 3.14
- JDK 17
- Android SDK 36 and NDK 28.2.13676358
- A device or emulator running Android 11 (API 30) or newer

## Set up

```bash
git clone https://github.com/MidnightRaven9/phone-biography.git
cd phone-biography
flutter pub get
flutter analyze
flutter test
```

Run on a connected device:

```bash
flutter run
```

## What to check before opening a pull request

```bash
flutter analyze
flutter test
flutter build apk --debug
```

All three must pass. `flutter test` currently runs 159 tests; the screenshot
renderer under `tool/screenshots/` is separate and is not part of that count.

If you change a screen, regenerate the committed screenshots:

```bash
flutter test tool/screenshots/render_screenshots_test.dart
```

The renderer uses the real widgets and bundled fonts. Do not hand-edit the PNGs
in `docs/screenshots/`.

## Code style

- Follow the existing structure: UI in `lib/ui/`, domain types in
  `lib/domain/`, storage and platform seams in `lib/data/`, online narration in
  `lib/llm/`, scheduling in `lib/scheduler/`, and export in `lib/share/`.
- Keep Android-only assumptions explicit.
- Format files you touch with `dart format`; do not reformat unrelated files.
- Add or update tests with behavior changes. Tests belong under `test/` and
  should assert real behavior, not mock calls.
- Preserve the exact user-facing strings covered by the existing tests.

## Privacy rules

- No analytics, telemetry, or crash-reporting SDK.
- No app names, notification content, exact clock times, place names,
  addresses, or routines may enter a prompt, log, screenshot, or story.
- The API key stays in Keystore-encrypted, app-private storage. Never move it
  to plaintext preferences, a file, a log, or a screenshot.
- The only network destination is the OpenRouter chat-completions endpoint.

## Signing and releases

Local release builds read `android/key.properties`, which is untracked.
Maintainers keep the keystore and passwords outside the repository. Never
commit `key.properties`, `*.jks`, or `*.keystore`; never paste their contents
into a pull request. See [docs/RELEASING.md](docs/RELEASING.md).

## Pull requests

Use the pull-request template. Keep changes focused, include the verification
you ran, and add screenshots for visual changes. A maintainer may ask for a
smaller change or a test before merging.
