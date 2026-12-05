# Open-source repository and v1.0.0 release — design

Date: 2026-12-05
Status: approved by the owner on 2026-12-05; implementation in progress
Owner choices: MIT license; release APK signed with a dedicated keystore
built in GitHub Actions.

## Intent

`MidnightRaven9/phone-biography` currently looks like a private experiment:
no README of its own, no license, no issue or PR templates, no screenshots,
no CI, and GitHub's community profile sits at 14%. The app itself is finished
enough to present: a nightly first-person story, four voices, an online
OpenRouter narrator with a device-held key, redacted day facts, a 1080x1920
share card, and a deliberately designed dark editorial UI.

This work makes the repository read like a real, maintained Android app and
publishes a properly signed `v1.0.0` release. It does not change app behavior.

## Deliverables

### Repository presence

- `README.md` — hero mark, one-line pitch, badges (CI, release, license,
  Android), screenshot gallery, feature list, how a night works, privacy and
  data flow, install path, build/test instructions, architecture map,
  project status, contributing and license.
- `LICENSE` — MIT, copyright 2026 MidnightRaven9. Confirmed by the owner.
- `CHANGELOG.md` — Keep a Changelog format, with `1.0.0` as the first entry.
- `CONTRIBUTING.md` — setup, code style, test expectations, PR flow, and the
  rule that secrets/keys never enter the repo.
- `CODE_OF_CONDUCT.md` — Contributor Covenant 2.1.
- `SECURITY.md` — private vulnerability reporting, supported versions, and
  the fact that the API key is the owner's own OpenRouter credential.
- `PRIVACY.md` — plain-language data flow: facts stay on-device until
  sanitized counts/buckets are sent to OpenRouter; no analytics; key in
  platform secure storage; exports are local files.
- `.github/ISSUE_TEMPLATE/bug_report.yml`, `feature_request.yml`,
  `config.yml` — structured forms asking for Android version, app version,
  install source, and redacted logs.
- `.github/dependabot.yml` — weekly dependency and Actions update checks.
- `docs/RELEASING.md` — tag flow, required secrets, keystore backup rules.
- `.github/pull_request_template.md` — what changed, tests run, privacy and
  signing checklist.
- Repository topics and description set from the CLI; no fake stars,
  screenshots, testimonials, or "as seen on" claims.

### Screenshots

Screenshots are rendered from the app's own widgets and real bundled fonts,
not mocked up in a design tool. A repeatable renderer under
`tool/screenshots/` builds:

- Story page with a representative entry and voice selector.
- Settings page with usage access, battery reliability, voice, story service,
  and key controls.
- Onboarding / OpenRouter key setup.
- Past stories / empty archive state.
- The exported 1080x1920 story card, produced by the real `renderStoryCard`.

Phone screens are captured at 360x800 logical pixels with a 3.0 pixel ratio,
which yields 1080x2400 PNGs. The exported card stays exactly 1080x1920. The
renderer loads `Newsreader`, `Inter`, and the Material icon font; the card
renderer loads Roboto so the export matches the device. Resulting images live
in `docs/screenshots/` and are committed.
The renderer is excluded from the default test suite by living outside
`test/`; docs explain how to regenerate the images.

### Release signing

- Generate a dedicated 4096-bit RSA keystore (`phonebiography` alias,
  long validity) locally with `keytool`.
- Store it in GitHub Actions secrets: `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD`.
- Keep the only local backup outside the repository, with a copy the owner
  can move into a password manager. The repo, logs, and chat never contain
  the keystore or passwords; `.gitignore` excludes `android/key.properties`
  and keystore files.
- `android/app/build.gradle` reads `android/key.properties` when present and
  signs the release build with it; otherwise it keeps the existing debug
  fallback so local debug work is unchanged. CI fails if the release secrets
  are missing.
- Consequence, documented in README and release notes: the released APK has
  a different signature from the current debug install. Installing it
  requires uninstalling the debug build, which erases its local API key and
  archived stories. The owner already accepted this.

### CI and release automation

- `.github/workflows/ci.yml` on pull requests and `master`: Flutter stable,
  `flutter pub get`, `flutter analyze`, `flutter test`.
- `.github/workflows/release.yml` on `v*` tags: verify signing secrets,
  decode the keystore inside the checkout, build `flutter build apk
  --release`, compute SHA-256, and attach `PhoneBiography-v1.0.0.apk` plus
  `.sha256` to a GitHub Release using notes from
  `docs/releases/v1.0.0.md`. Upload the APK as a workflow artifact too.
- No release build is claimed from this phone; the local arm64 toolchain
  cannot produce a release APK. The workflow builds on x86_64 runners.

### Version

`pubspec.yaml` stays `1.0.0+1`; tag `v1.0.0` matches it. The first release is
the online-only literary build that is already on `master`.

## Non-goals

- No app behavior, visual, privacy, or architecture changes.
- No iOS, web, or desktop targets.
- No Play Store listing, code signing for Play App Signing, or F-Droid.
- No claim of on-device verification of the release APK, which this
  environment cannot install.
- No fabricated screenshots: if a screen cannot be rendered faithfully, it
  is left out rather than mocked.

## Risks

- Screenshot rendering needs real Roboto and Material Icons in the test
  process; the renderer resolves them from the Flutter SDK cache and falls
  back to a pinned download, never from the running app.
- A release keystore is unrecoverable if lost. GitHub Secrets plus an owner
  backup are mandatory before tagging.
- The debug-to-release signature change forces one uninstall. Release notes
  lead with that warning.
- GitHub Actions runners can be unavailable or rate-limited; the tag is only
  pushed after CI is green, and a failed release run can be re-run.

## Acceptance criteria

1. README renders with working badges and committed 1080x2400 phone
   screenshots plus the real 1080x1920 card.
2. MIT license is detected by GitHub; community profile reports the new
   files; issue forms and PR template are usable.
3. `flutter analyze` is clean and all existing tests pass.
4. The release keystore is created, backed up, and present as four GitHub
   secrets; no secret is committed or echoed.
5. `ci.yml` passes on the branch before merge.
6. Tag `v1.0.0` produces a signed release APK, checksum, and release notes,
   and the APK installs on Android 11+ after removing the debug build.
7. No unrelated untracked files are touched.
