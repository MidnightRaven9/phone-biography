<div align="center">

<img src="docs/branding/icon-512.png" width="112" alt="Phone Biography icon">

# Phone Biography

**Your phone writes a first-person story of its day, every night.**

[![CI](https://github.com/MidnightRaven9/phone-biography/actions/workflows/ci.yml/badge.svg)](https://github.com/MidnightRaven9/phone-biography/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/MidnightRaven9/phone-biography)](https://github.com/MidnightRaven9/phone-biography/releases/latest)
[![License: MIT](https://img.shields.io/github/license/MidnightRaven9/phone-biography)](LICENSE)
[![Android 11+](https://img.shields.io/badge/Android-11%2B-3DDC84?logo=android&logoColor=white)](https://developer.android.com/about/versions/11)
[![Flutter 3.50.1](https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

[![Download APK](https://img.shields.io/badge/Download-APK-E6B85C?style=for-the-badge&logo=android&logoColor=111527)](https://github.com/MidnightRaven9/phone-biography/releases/latest)

</div>

## What it is

Phone Biography notices how your phone spent its day — how often it was picked
up and how long the screen stayed on — and turns those dry counts into a short
bedtime story. Every night at 22:00 the phone narrates its
own day in the first person: dramatic, dry, or quietly honest, depending on the
voice you choose.

It is a small, deliberately private Android app. The generator only ever sees
sanitized counts and rough buckets, never app names, notification text, exact
times, or places. When the story is ready it lands in a local archive and can
be exported as a 1080x1920 card made for sharing.

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/story.png" width="250" alt="Tonight's story"><br><sub><b>Tonight's story</b></sub></td>
    <td align="center"><img src="docs/screenshots/card.png" width="250" alt="Exported story card"><br><sub><b>Exported card</b></sub></td>
    <td align="center"><img src="docs/screenshots/settings.png" width="250" alt="Settings"><br><sub><b>Settings</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/welcome-key.png" width="250" alt="Onboarding key step"><br><sub><b>Connect OpenRouter</b></sub></td>
    <td align="center"><img src="docs/screenshots/tonight-empty.png" width="250" alt="Before tonight's story"><br><sub><b>Before tonight's story</b></sub></td>
    <td></td>
  </tr>
</table>

These are the app's own widgets and fonts, rendered by
[`tool/screenshots/render_screenshots_test.dart`](tool/screenshots/render_screenshots_test.dart).
They are not mockups.

## Features

- **A story every night.** A WorkManager job starts at 22:00 local time and
  keeps retrying through the evening while the story is still missing.
- **Four voices.** Funny, sarcastic, honest, and quiet — plus “Rewrite in this
  voice” on the story page.
- **Online narration.** Stories are written by a free model through
  [OpenRouter](https://openrouter.ai) and validated against a word range before
  they are saved.
- **Redacted day facts.** Rounded pickup counts, screen time, movement
  duration, a light bucket, a battery bucket, and a rough time of day are all
  the generator receives.
- **A key that stays put.** The OpenRouter API key lives in Android
  Keystore-encrypted, app-private storage, never in plaintext or logs.
- **A shareable card.** Save or share an exact 1080x1920 PNG with the date,
  story, and app mark.
- **A heads-up when it's ready.** One notification channel, one permission ask,
  no foreground service.
- **A local archive.** Past stories stay on the device; open any entry in
  Settings to reread it, or save and share its card again.
- **A dark editorial look.** Bundled Newsreader and Inter faces, a navy card,
  and a brass accent, with a matching adaptive icon and splash screen.
- **Clean upgrades.** Installs that predate the online-only switch quietly
  remove the old local-model artifacts.

## How a night works

1. Android usage stats are read through a small native MethodChannel plugin.
2. `FactSanitizer` turns them into coarse counts and buckets. App content,
   notification text, exact times, and place names are dropped.
3. `PromptBuilder` combines those facts with the selected voice.
4. `OpenRouterTextEngine` sends one HTTPS request to the chat-completions
   endpoint.
5. `StoryValidator` checks the returned title and body; unusable output is
   retried inside the evening window.
6. The story is archived locally, rendered into a 1080x1920 card, and announced
   with a heads-up notification.

## Privacy

- Only sanitized counts and rough buckets leave the device, and only to
  `https://openrouter.ai/api/v1/chat/completions`.
- No app names, notification text, message content, exact clock times, places,
  addresses, or routines are sent.
- No analytics, telemetry, advertising ID, or crash-reporting SDK.
- No account, contacts, calendar, photos, microphone, or location access.
- The API key is held in Android Keystore-encrypted, app-private storage and
  never written in plaintext to a file, a log, or a screenshot. It travels only
  in the `Authorization` header of the OpenRouter request.

Read [PRIVACY.md](PRIVACY.md) for the full data flow, including what OpenRouter
receives and the app's permissions.

## Install

Phone Biography requires **Android 11 or newer** on a **64-bit ARM** device
(`arm64-v8a`). There is no Play Store listing yet.

1. Download the APK from the [latest release](https://github.com/MidnightRaven9/phone-biography/releases/latest).
2. Allow your browser or file manager to install unknown apps.
3. Open the APK and install it.

> [!WARNING]
> The release APK is signed with a dedicated release key, not the debug key.
> It **cannot update a debug build in place**. If you have a debug or
> locally-built copy installed, uninstall it first. That uninstall erases its
> stored OpenRouter API key and its local stories; re-enter the key after
> installing the release.

On first launch the app asks for usage access, a voice, and an OpenRouter API
key. Create a key at [openrouter.ai/keys](https://openrouter.ai/keys); a free
model is used for narration. Usage access is optional — without it the story
simply has fewer details. The battery-optimization prompt is optional too.

## Build from source

Prerequisites: Flutter 3.50.1 (Dart 3.14), JDK 17, Android SDK 36, and NDK
28.2.13676358.

```bash
git clone https://github.com/MidnightRaven9/phone-biography.git
cd phone-biography
flutter pub get
flutter analyze
flutter test
flutter run
```

A debug build needs no signing setup:

```bash
flutter build apk --debug
```

A release build signs with `android/key.properties` when that file exists and
falls back to debug signing otherwise. Maintainers build releases through the
tag-driven GitHub Actions workflow; local release signing and the four required
secrets are documented in [docs/RELEASING.md](docs/RELEASING.md). The Android
build is restricted to `arm64-v8a` and pins NDK 28.2.13676358.

## Architecture

```text
lib/
  config/     App constants, the 22:00 gate, card size, OpenRouter settings
  domain/     Day facts, sanitizer, story and tone models
  data/       Facts channel, settings, archive, secure key, legacy cleanup
  llm/        Prompt builder, OpenRouter client, generator, validator
  scheduler/  Generation window and WorkManager wiring
  share/      1080x1920 card renderer, gallery save, share sheet
  ui/         Onboarding, story, settings, theme, and shared widgets
native/phone_biography_channels/
              Android plugin for usage stats and notifications
android/      Manifest, permissions, icon, splash, release signing
tool/screenshots/
              Real-widget screenshot renderer for this README
test/         Unit and widget tests
```

The two MethodChannels (`com.phonebiography/facts` and
`com.phonebiography/notifications`) are registered on every Flutter engine,
including the headless engine WorkManager uses for the nightly job.

## Testing

```bash
flutter analyze
flutter test
```

At v1.1.0 the suite is **159 tests**. It covers fact redaction, prompt
construction, the 22:00 generation window and retry decisions, secure key
storage, archive behavior, card rendering, notification wiring, reopening past
stories, and the exact user-facing labels on the story, settings, and onboarding
screens.

The screenshot renderer is separate from that suite:

```bash
flutter test tool/screenshots/render_screenshots_test.dart
```

It writes the PNGs in `docs/screenshots/` and verifies that the real Newsreader,
Inter, and Roboto faces are loaded rather than a test fallback. See
[tool/screenshots/README.md](tool/screenshots/README.md).

## Project status

Version **1.1.0** adds reopening past stories and is the current public
release; **1.0.0** was the first. The app is Android-only. Release APKs are
built and signed by GitHub Actions from the tagged commit; installation on a
physical device is not automated, so the project makes no claim of device-level
verification beyond the automated build, unit, and widget tests.

## Contributing

Bug reports and focused pull requests are welcome. Start with
[CONTRIBUTING.md](CONTRIBUTING.md), use the issue forms, and follow the
[Code of Conduct](CODE_OF_CONDUCT.md). Security issues should go through
[SECURITY.md](SECURITY.md), never a public issue.

## License

Phone Biography is released under the [MIT License](LICENSE).
Copyright (c) 2026 MidnightRaven9.

The bundled Newsreader and Inter fonts are licensed under the SIL Open Font
License 1.1; their license texts are in
[`assets/fonts/OFL-Newsreader.txt`](assets/fonts/OFL-Newsreader.txt) and
[`assets/fonts/OFL-Inter.txt`](assets/fonts/OFL-Inter.txt).

Phone Biography is not affiliated with OpenRouter. OpenRouter and the model
provider it routes to process story prompts under their own terms.
