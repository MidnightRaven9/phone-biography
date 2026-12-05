# Phone Biography Open-Source Release Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn `MidnightRaven9/phone-biography` into a presentable open-source Android project with a screenshot-rich README, MIT license, community files, CI, a dedicated release key, and a published signed `v1.0.0` APK.

**Architecture:** Documentation and GitHub metadata live at the repository root and under `.github/`. A standalone Flutter test-style renderer under `tool/screenshots/` paints the real pages and card into committed PNGs. Gradle reads an untracked `android/key.properties` for release signing; two GitHub Actions workflows run analyze/tests and build/sign/publish the tagged APK. App behavior is unchanged.

**Tech Stack:** Flutter 3.50.1 / Dart 3.14, Android Gradle Plugin, Java 17, GitHub Actions, `gh` CLI, `keytool`, `rsvg-convert`.

**Spec:** `docs/superpowers/specs/2026-12-05-open-source-release-design.md`

## Global Constraints

- License is **MIT**, copyright **2026 MidnightRaven9**. Owner confirmed.
- Public repo: `https://github.com/MidnightRaven9/phone-biography`, default branch `master`.
- Android only; `minSdkVersion 30` (Android 11+); release APK is `arm64-v8a` only.
- App version stays `1.0.0+1`; release tag is `v1.0.0`.
- Flutter **3.50.1**, Dart **3.14.0**, Java **17**, NDK **28.2.13676358**.
- No app behavior, visual, privacy, or architecture changes.
- Never commit, print, or embed the release keystore or its passwords. Never put a real OpenRouter key in screenshots, fixtures, docs, or logs.
- Screenshots must come from the real widgets and real fonts. No mockups, device frames, fake status bars, or fabricated claims.
- Do not claim a locally built release APK or on-device verification. Release APKs are built only by GitHub Actions.
- Do not touch unrelated untracked paths: `.superpowers/`, older `docs/superpowers/plans/` and `docs/superpowers/specs/` files, or `/home/projects/README.md`.
- Do not delete the already-merged `feat/openrouter-literary-redesign` branch.
- Local Flutter is `/data/user/0/ai.antigem/files/home/flutter/bin/flutter`; use `FLUTTER=...` if it is not on `PATH`.
- Keep `android/local.properties` byte-identical. For any local Android build, append `cmake.dir=/data/user/0/ai.antigem/files/usr`, build, then restore from `/data/user/0/ai.antigem/files/usr/tmp/opencode/android-local.properties.diag-backup`.

## Review Focus

- A README image or document link with wrong case or path renders broken on GitHub; the link check in Task 4 must fail on any missing local target.
- Test fonts fall back to Ahem or boxes, producing screenshots that look nothing like the app; Task 3 must visually inspect every PNG.
- Release secrets with a wrong name or empty value produce an unsigned or debug-signed APK; Task 6 preflights every secret and Task 9 inspects the final certificate.
- The release APK has a different signature from the installed debug build; README and release notes must lead with the uninstall warning.
- `softprops/action-gh-release` silently fails without `contents: write`, and the release body path only exists for the tag name; Task 6 asserts both before tagging.

---

### Task 1: Repository policies, license, and release guide

**Files:**
- Create: `LICENSE`
- Create: `CHANGELOG.md`
- Create: `CONTRIBUTING.md`
- Create: `CODE_OF_CONDUCT.md`
- Create: `SECURITY.md`
- Create: `PRIVACY.md`
- Create: `docs/RELEASING.md`
- Add to git: `docs/superpowers/specs/2026-12-05-open-source-release-design.md`
- Add to git: `docs/superpowers/plans/2026-12-05-open-source-release.md` (this plan)

**Interfaces:**
- Consumes: owner decisions in the spec.
- Produces: policy files linked from README and GitHub community profile.

- [ ] **Step 1: Write `LICENSE`**

Use the canonical MIT text with `Copyright (c) 2026 MidnightRaven9`. No trailing modifications.

- [ ] **Step 2: Write `CHANGELOG.md`**

Keep a Changelog format, SemVer. One release: `## [1.0.0] - 2026-12-05` with Added (nightly story, four voices, OpenRouter service, secure key, 1080x1920 card, dark editorial UI, icon/splash, docs/CI/release), Changed (online-only generation), Removed (local model artifacts), and a note that the signed release requires uninstalling the debug build.

- [ ] **Step 3: Write `CONTRIBUTING.md`**

Cover: Android-only scope; prerequisites (Flutter 3.50.1, Dart 3.14, JDK 17, Android SDK 36, NDK 28.2.13676358); `flutter pub get`, `flutter analyze`, `flutter test`; run with `flutter run`; no real API keys in issues/tests/commits; screenshot regeneration command from Task 3; formatting touched files only; PR checklist; signing files stay local.

- [ ] **Step 4: Write `CODE_OF_CONDUCT.md`**

Contributor Covenant 2.1 verbatim, with enforcement contact `@MidnightRaven9` via GitHub and a statement that reports are handled privately.

- [ ] **Step 5: Write `SECURITY.md`**

Supported version `1.x`; report through GitHub private vulnerability reporting / draft security advisory, never a public issue; do not include OpenRouter keys, story archives, or device identifiers; response expectation without a hard SLA.

- [ ] **Step 6: Write `PRIVACY.md`**

Plain-language data flow: Android usage stats produce pickups, screen-on/off, face-down, movement, light bucket, battery bucket, and rough time-of-day; facts stay on-device; only sanitized counts/buckets and tone are sent to `https://openrouter.ai/api/v1/chat/completions`; no app names/content, exact times, places, addresses, or routines; API key in Android Keystore-backed secure storage; no analytics/telemetry; stories and PNG exports stay local; OpenRouter's own policy applies to the prompt it receives; not affiliated with OpenRouter.

- [ ] **Step 7: Write `docs/RELEASING.md`**

Document: four secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`); keystore backup locations; version bump and `CHANGELOG`; create `docs/releases/vX.Y.Z.md`; green CI; annotated tag; workflow builds/signs/attaches APK and SHA-256; verify certificate and checksum; never rotate the key without accepting that existing installs cannot update.

- [ ] **Step 8: Verify the files**

Run:
```bash
test -s LICENSE && grep -q 'MIT License' LICENSE && grep -q '2026 MidnightRaven9' LICENSE
for f in CHANGELOG.md CONTRIBUTING.md CODE_OF_CONDUCT.md SECURITY.md PRIVACY.md docs/RELEASING.md; do test -s "$f"; done
! grep -RInE 'sk-or-v1-[A-Za-z0-9]{8,}|BEGIN (RSA )?PRIVATE KEY|storePassword *= *[^<]' LICENSE CHANGELOG.md CONTRIBUTING.md CODE_OF_CONDUCT.md SECURITY.md PRIVACY.md docs/RELEASING.md
```
Expected: every command exits 0.

- [ ] **Step 9: Commit**

```bash
git add LICENSE CHANGELOG.md CONTRIBUTING.md CODE_OF_CONDUCT.md SECURITY.md PRIVACY.md docs/RELEASING.md docs/superpowers/specs/2026-12-05-open-source-release-design.md docs/superpowers/plans/2026-12-05-open-source-release.md
git commit -m "docs: add license, policies, and release guide"
```

---

### Task 2: GitHub issue forms, PR template, and dependency updates

**Files:**
- Create: `.github/ISSUE_TEMPLATE/bug_report.yml`
- Create: `.github/ISSUE_TEMPLATE/feature_request.yml`
- Create: `.github/ISSUE_TEMPLATE/config.yml`
- Create: `.github/PULL_REQUEST_TEMPLATE.md`
- Create: `.github/dependabot.yml`
- Create: `.github/CODEOWNERS`

**Interfaces:**
- Consumes: policy files from Task 1.
- Produces: structured GitHub intake and ownership metadata.

- [ ] **Step 1: Write `bug_report.yml`**

YAML issue form with `name: Bug report`, `description`, `title: "[Bug]: "`, labels `[bug, needs triage]`, and required fields: Android version, app/release version, install source (GitHub release / debug build / built from source), device model, what happened, steps to reproduce, expected behavior, redacted logs. Add checkboxes confirming the report contains no OpenRouter key and no personal story content. Mark logs optional.

- [ ] **Step 2: Write `feature_request.yml`**

Fields: problem, proposed behavior, alternatives, scope check (Android-only, privacy-preserving), and confirmation that no secrets are included. Labels `[enhancement]`.

- [ ] **Step 3: Write `config.yml`**

`blank_issues_enabled: false`; contact links for OpenRouter key help (`https://openrouter.ai/keys`), privacy/data flow (`https://github.com/MidnightRaven9/phone-biography/blob/master/PRIVACY.md`), and security reports (Security tab).

- [ ] **Step 4: Write `PULL_REQUEST_TEMPLATE.md`**

Sections: summary, related issue, what changed, verification (`flutter analyze`, `flutter test`, device/build notes), privacy checklist (no key/material, no exact times/places/content), signing checklist (no keystore/key.properties committed), screenshots for UI changes.

- [ ] **Step 5: Write `dependabot.yml` and `CODEOWNERS`**

Dependabot: `package-ecosystem: pub`, directory `/`, weekly, open-pull-requests-limit 5; `github-actions`, directory `/`, weekly. CODEOWNERS: `* @MidnightRaven9`.

- [ ] **Step 6: Validate YAML shape**

Run:
```bash
python3 - <<'PY'
from pathlib import Path
import re
for p in [Path('.github/ISSUE_TEMPLATE/bug_report.yml'), Path('.github/ISSUE_TEMPLATE/feature_request.yml'), Path('.github/ISSUE_TEMPLATE/config.yml'), Path('.github/dependabot.yml')]:
    text = p.read_text()
    assert text.strip(), p
    assert not '\t' in text, f'tab in {p}'
    assert text.count(':') >= 2, p
print('YAML shape checks passed')
PY
```
Expected: `YAML shape checks passed`. GitHub validates the real schema when the branch is pushed; Task 8 checks Actions and Task 9 checks community profile.

- [ ] **Step 7: Commit**

```bash
git add .github
git commit -m "chore: add issue forms and repository templates"
```

---

### Task 3: Real screenshots and README mark

**Files:**
- Create: `tool/screenshots/render_screenshots_test.dart`
- Create: `tool/screenshots/README.md`
- Create: `docs/branding/icon-512.png`
- Create: `docs/screenshots/story.png`, `card.png`, `settings.png`, `welcome.png`, `welcome-key.png`, `tonight-empty.png`

**Interfaces:**
- Consumes: `AppTheme.dark`, `StoryPage`, `SettingsPage`, `OnboardingPage`, `StoryCard`, `renderStoryCard`, `SettingsStore`, `StoryArchive`, `ApiCredentialStore`, `InMemorySecureStore`, `sampleStory()`.
- Produces: committed PNGs referenced by Task 4 and Task 6; a documented regeneration command.

- [ ] **Step 1: Write the renderer**

Create `tool/screenshots/render_screenshots_test.dart` with this structure. It is a normal `flutter_test` file run explicitly, so the default `flutter test` suite (which scans `test/`) stays at 154 tests.

```dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show ByteData;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/onboarding_page.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/fact_fixtures.dart';
import '../../test/helpers/in_memory_secure_store.dart';

const _ratio = 3.0;
const _phone = Size(360, 800); // 1080x2400

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  }
  await loader.load();
}

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null || root.isEmpty) {
    throw StateError('FLUTTER_ROOT is not set; run through flutter test.');
  }
  final sdkFonts = '$root/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts';
  await _loadFont('Newsreader', [
    'assets/fonts/Newsreader-Regular.ttf',
    'assets/fonts/Newsreader-Medium.ttf',
    'assets/fonts/Newsreader-SemiBold.ttf',
  ]);
  await _loadFont('Inter', [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
  ]);
  await _loadFont('Roboto', [
    '$sdkFonts/Roboto/Roboto-Regular.ttf',
    '$sdkFonts/Roboto/Roboto-Medium.ttf',
    '$sdkFonts/Roboto/Roboto-Bold.ttf',
  ]);
  await _loadFont('MaterialIcons', ['$sdkFonts/MaterialIcons-Regular.otf']);
}

Future<void> _capture(
  WidgetTester tester,
  String name,
  Widget page, {
  Future<void> Function()? prepare,
}) async {
  tester.view.physicalSize = Size(_phone.width * _ratio, _phone.height * _ratio);
  tester.view.devicePixelRatio = _ratio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: page,
    ),
  ));
  await tester.pumpAndSettle();
  if (prepare != null) {
    await prepare();
    await tester.pumpAndSettle();
  }

  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: _ratio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('docs/screenshots/$name').writeAsBytes(data!.buffer.asUint8List());
}
```

In `main()`, call `TestWidgetsFlutterBinding.ensureInitialized()`, load fonts, then use `testWidgets` for each capture. Use `SharedPreferences.setMockInitialValues({})` and one `SharedPreferences.getInstance()` per test. Seed `StoryArchive` with three real `Story` values (dates `2026-12-04`, `2026-12-03`, `2026-12-02`) and the key with `ApiCredentialStore(store: InMemorySecureStore())` then `.saveKey('sk-or-v1-example-not-a-real-key')`.

Capture pages:
- `story.png`: `StoryPage(story: sampleStory(), onRetry/onSave/onShare: no-op, onSettings: () {}, currentTone: Tone.sarcastic, onToneChanged: (_) {}, onRewrite: no-op)`.
- `tonight-empty.png`: same with `story: null`.
- `settings.png`: `SettingsPage` with usage granted, seeded key and archive; pass `prepare: () => tester.drag(find.byType(ListView), const Offset(0, -520))` so Story service and Past stories show.
- `welcome.png`: `OnboardingPage` with `MethodChannelFactSource()`, settings, credentials, no-op finish; capture top.
- `welcome-key.png`: same page, with `prepare` that first calls `tester.enterText(find.byType(TextField), 'sk-or-v1-example-not-a-real-key')`, pumps, then drags `find.byType(SingleChildScrollView)` by `Offset(0, -620)` and captures the key/Continue step.
- `card.png`: after fonts load, `await File('docs/screenshots/card.png').writeAsBytes(await renderStoryCard(sampleStory()))`; do not go through `_capture`.

- [ ] **Step 2: Render and check dimensions**

```bash
FLUTTER=/data/user/0/ai.antigem/files/home/flutter/bin/flutter
$FLUTTER test tool/screenshots/render_screenshots_test.dart
file docs/screenshots/*.png
```
Expected: `story.png`, `settings.png`, `welcome.png`, `welcome-key.png`, `tonight-empty.png` are 1080x2400; `card.png` is 1080x1920.

- [ ] **Step 3: Visually inspect every PNG**

Open each file with the image reader. Confirm: Newsreader serif headings, Inter body text, Material icons (not boxes), brass accent `#E6B85C`, navy card `#111527`, no overflow stripes, no clipped card, no Ahem squares. If fonts are wrong, fix loading before continuing. Do not accept a screenshot that does not look like the app.

- [ ] **Step 4: Render the README mark**

```bash
mkdir -p docs/branding
rsvg-convert -w 512 -h 512 assets/branding/icon.svg -o docs/branding/icon-512.png
file docs/branding/icon-512.png
```
Expected: 512x512 PNG. Inspect it once.

- [ ] **Step 5: Write `tool/screenshots/README.md`**

Document: why screenshots are real; run command; font source (`$FLUTTER_ROOT` devtools fonts + bundled OFL faces); output sizes; never edit PNGs by hand; re-run after UI changes; Roboto is loaded only for the card preview/export.

- [ ] **Step 6: Confirm the default suite still ignores the renderer**

```bash
$FLUTTER test --reporter compact
```
Expected: `All tests passed!` and the same 154 tests; no screenshot test runs.

- [ ] **Step 7: Commit**

```bash
git add tool/screenshots docs/screenshots docs/branding/icon-512.png
git commit -m "docs: render real app screenshots for the README"
```

---

### Task 4: Official README

**Files:**
- Create: `README.md`

**Interfaces:**
- Consumes: screenshots and icon from Task 3, policies from Task 1.
- Produces: the repository landing page and download path.

- [ ] **Step 1: Write the README**

Exact structure:
1. Centered hero: `docs/branding/icon-512.png` at 112px; `# Phone Biography`; pitch “Your phone writes a first-person story of its day, every night.”; badges for CI, latest release, MIT license, Android 11+, Flutter 3.50.1; a brass Download APK badge linking to `/releases/latest`.
2. `## What it is` — 2 short paragraphs: nightly story, four voices, private by design, 1080x1920 card.
3. `## Screenshots` — HTML table using `story.png`, `card.png`, `settings.png` at width 250/250/250; second row `welcome-key.png` and `tonight-empty.png`. Captions name the screen.
4. `## Features` — nightly 22:00 generation with retries; four voices and rewrite; OpenRouter online narration; redacted facts; secure key; 1080x1920 PNG save/share; heads-up notification; dark editorial UI; archive; legacy cleanup.
5. `## How a night works` — numbered flow from usage stats → sanitizer → prompt → OpenRouter → validator → archive/card/notification.
6. `## Privacy` — short bullets, link `PRIVACY.md`; state no analytics, no app content, no exact times/places, key in Android Keystore.
7. `## Install` — Android 11+ / arm64; link latest release; **bold warning** that the signed release has a different signature from debug builds, so uninstall the debug app first and re-enter the key; OpenRouter key needed; no Play Store.
8. `## Build from source` — clone, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run`; release build requires `android/key.properties` and points to `docs/RELEASING.md`; mention arm64 filter and NDK.
9. `## Architecture` — compact tree with one line per folder; name the MethodChannel plugin.
10. `## Testing` — 154 tests, analyze, screenshot renderer, what is covered (redaction, scheduler gate, secure storage, UI labels).
11. `## Project status` — v1.0.0, Android only, honest “release APK built by CI; device install not automated.”
12. `## Contributing` / `## License` — link files; MIT; font OFL acknowledgements (Newsreader, Inter); OpenRouter disclaimer.

Use relative links for repo docs and absolute links for external sites. Keep lines readable; no fake badges, stars, testimonials, or device claims.

- [ ] **Step 2: Check every local link and image**

```bash
python3 - <<'PY'
from pathlib import Path
import re, sys
root = Path('.')
text = Path('README.md').read_text()
missing = []
for target in re.findall(r'!?\[[^\]]*\]\(([^)]+)\)', text):
    target = target.split('#')[0].split('?')[0]
    if not target or target.startswith(('http://', 'https://', 'mailto:')):
        continue
    if not (root / target).exists():
        missing.append(target)
for target in re.findall(r'(?:src|href)="([^"]+)"', text):
    if target.startswith(('http://', 'https://')):
        continue
    if not (root / target).exists():
        missing.append(target)
if missing:
    print('missing:', *sorted(set(missing)), sep='\n  ')
    sys.exit(1)
print('README local links OK')
PY
```
Expected: `README local links OK`.

- [ ] **Step 3: Check the external badges resolve**

```bash
for url in \
  "https://github.com/MidnightRaven9/phone-biography/actions/workflows/ci.yml/badge.svg" \
  "https://img.shields.io/github/v/release/MidnightRaven9/phone-biography" \
  "https://img.shields.io/github/license/MidnightRaven9/phone-biography"; do
  code=$(curl -L -s -o /dev/null -w '%{http_code}' "$url")
  printf '%s %s\n' "$code" "$url"
  test "$code" = 200
done
```
Expected: three `200` lines. The release badge may 404 until Task 9 publishes; if so, re-check after Task 9 and do not claim it early.

- [ ] **Step 4: Commit**

```bash
git add README.md
git commit -m "docs: add the project README"
```

---

### Task 5: Release signing configuration

**Files:**
- Modify: `android/app/build.gradle`
- Modify: `.gitignore`

**Interfaces:**
- Produces: `signingConfigs.release` that Gradle selects when `android/key.properties` exists; debug fallback otherwise.

- [ ] **Step 1: Add the signing loader**

At the top of `android/app/build.gradle`, load `rootProject.file('key.properties')` into a `Properties` object. In `android {}`, add:

```groovy
signingConfigs {
    release {
        if (keystorePropertiesFile.exists()) {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile file(keystoreProperties['storeFile'])
            storePassword keystoreProperties['storePassword']
        }
    }
}
```

Change the release build type to:

```groovy
signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug
```

Keep the existing comment honest: debug fallback is for local builds only; CI sets the properties.

- [ ] **Step 2: Ignore signing material**

Append to `.gitignore`:

```gitignore
# Release signing material
android/key.properties
android/app/*.jks
android/app/*.keystore
*.jks
*.keystore
```

- [ ] **Step 3: Verify the fallback still configures**

Run a debug build with the temporary `cmake.dir` workaround:

```bash
cp android/local.properties /data/user/0/ai.antigem/files/usr/tmp/opencode/local.properties.before-task5
printf '\ncmake.dir=/data/user/0/ai.antigem/files/usr\n' >> android/local.properties
$FLUTTER build apk --debug
status=$?
cp /data/user/0/ai.antigem/files/usr/tmp/opencode/android-local.properties.diag-backup android/local.properties
sha256sum android/local.properties
test "$status" = 0
```
Expected: build succeeds; restored SHA-256 is `c72e41606b3b582e9ba9dcdaad6d318b521b6873217d6a0787661a1411d00b79`.

- [ ] **Step 4: Commit**

```bash
git add android/app/build.gradle .gitignore
git commit -m "build: support a dedicated release signing key"
```

---

### Task 6: CI and signed release workflows

**Files:**
- Create: `.github/workflows/ci.yml`
- Create: `.github/workflows/release.yml`
- Create: `docs/releases/v1.0.0.md`

**Interfaces:**
- Consumes: `android/key.properties` contract from Task 5; screenshots from Task 3.
- Produces: required check `CI`, tag-triggered `Release` workflow, release notes body.

- [ ] **Step 1: Write `ci.yml`**

Triggers: `push` to `master`, `pull_request`. Permissions `contents: read`. Concurrency `ci-${{ github.ref }}` with cancel-in-progress. One `ubuntu-latest` job:
- `actions/checkout@v4`
- `actions/setup-java@v4` (`distribution: temurin`, `java-version: '17'`)
- `subosito/flutter-action@v2` (`channel: stable`, `flutter-version: 3.50.1`, `cache: true`)
- `android-actions/setup-android@v3`
- `sdkmanager "ndk;28.2.13676358"` (accept licenses)
- `flutter pub get`
- `flutter analyze`
- `flutter test`
- `flutter build apk --debug` (validates Gradle and resources; do not upload the 132 MB artifact)

- [ ] **Step 2: Write `release.yml`**

Trigger: `push` tags `v*`. Permissions `contents: write`. Concurrency `release-${{ github.ref }}`. `ubuntu-latest` job:
- Checkout, Java 17, Flutter 3.50.1, Android setup, NDK as in CI.
- Preflight: fail with `::error::` if any of `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` is empty.
- `test -f "docs/releases/${GITHUB_REF_NAME}.md"` before building.
- Decode the keystore to `android/app/release.keystore`; write `android/key.properties` with `storeFile=release.keystore` and the four values.
- `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --release`.
- Verify the APK is signed with a non-debug certificate using `apksigner verify --print-certs`; fail if the SHA-256 equals the debug certificate `0bbc237067cbd6ffb0dd54ff2cee9acb66efa98db4dee91cbc93c0608ba8dba8`.
- Copy to `dist/PhoneBiography-${GITHUB_REF_NAME}.apk`; write `dist/PhoneBiography-${GITHUB_REF_NAME}.apk.sha256` from inside `dist` so the filename is relative.
- `actions/upload-artifact@v4` for `dist/*`.
- `softprops/action-gh-release@v2` with `body_path: docs/releases/${{ github.ref_name }}.md`, `files: dist/*`, `draft: false`, `prerelease: false`.
- An `if: always()` cleanup step removing `android/key.properties` and `android/app/release.keystore`.

- [ ] **Step 3: Write `docs/releases/v1.0.0.md`**

Sections: title and one-paragraph pitch; two screenshot images using absolute `https://raw.githubusercontent.com/MidnightRaven9/phone-biography/v1.0.0/docs/screenshots/...` URLs; highlights; **Install** with the uninstall-debug warning and Android 11+/arm64 requirement; **Requirements** (OpenRouter key, internet); **Verification** (built and signed by GitHub Actions from the tag; SHA-256 attached); links to README/PRIVACY. Do not claim physical-device testing.

- [ ] **Step 4: Check workflow invariants**

```bash
grep -q 'contents: write' .github/workflows/release.yml
grep -q 'ANDROID_KEYSTORE_BASE64' .github/workflows/release.yml
grep -q 'android/app/release.keystore' .github/workflows/release.yml
grep -q 'body_path: docs/releases/\${{ github.ref_name }}.md' .github/workflows/release.yml
grep -q 'flutter-version: 3.50.1' .github/workflows/ci.yml .github/workflows/release.yml
test -s docs/releases/v1.0.0.md
```
Expected: all pass. GitHub validates the YAML schema when pushed; Task 8 confirms both workflows appear and CI is green.

- [ ] **Step 5: Commit**

```bash
git add .github/workflows docs/releases/v1.0.0.md
git commit -m "ci: test pull requests and publish signed releases"
```

---

### Task 7: Release keystore and GitHub secrets

**Files:**
- Create outside the repo: `~/.phone-biography-signing/phone-biography-release.jks`
- Create outside the repo: `~/.phone-biography-signing/credentials.txt`
- Create for the owner: `/sdcard/Download/PhoneBiography-signing/` with the same keystore and credentials.

**Interfaces:**
- Consumes: secret names from Task 6.
- Produces: four repository secrets and a recoverable owner backup.

- [ ] **Step 1: Generate the keystore and passwords**

Use `python3` for random 32-character alphanumeric passwords; do not use `openssl` (not installed). Create the private directory, then:

```bash
keytool -genkeypair -v \
  -keystore "$HOME/.phone-biography-signing/phone-biography-release.jks" \
  -alias phonebiography -keyalg RSA -keysize 4096 -validity 10000 \
  -storepass "$STORE_PASS" -keypass "$KEY_PASS" \
  -dname "CN=Phone Biography, O=MidnightRaven9, C=US"
```

Write `credentials.txt` with alias, store password, key password, keystore filename, creation date, certificate SHA-256 fingerprint, and a warning that losing the key prevents updates. Never write these values to the repo, plan, chat, or shell history; use variables and redirection.

- [ ] **Step 2: Back up for the owner**

Copy the keystore and credentials into `/sdcard/Download/PhoneBiography-signing/`. Tell the owner in the final report to move both into a password manager and delete the Downloads copy. Do not put a copy inside the repository or any synced project directory.

- [ ] **Step 3: Set the four GitHub secrets**

Use `gh secret set NAME < tempfile` for each name so values never appear on the command line. For the keystore, base64-encode with `base64 -w0` into a temp file. Then:

```bash
gh secret list --repo MidnightRaven9/phone-biography
```
Expected: exactly the four `ANDROID_*` names, with recent timestamps. Never print values.

- [ ] **Step 4: Validate Gradle signing without building a release**

Copy the real keystore to `android/app/release.keystore`, create a temporary `android/key.properties` with `storeFile=release.keystore` and the four values, then run `cd android && ./gradlew :app:signingReport`. Confirm the `release` variant shows the new certificate SHA-256, not the debug `0bbc...`. Remove `android/key.properties` and `android/app/release.keystore` afterward. If Gradle needs the local `cmake.dir` workaround, apply and restore it as in Task 5.

- [ ] **Step 5: No commit**

This task only creates secrets and untracked local files. Confirm `git status --short` shows no keystore, `key.properties`, or credentials file.

---

### Task 8: Push, review, and merge

**Files:**
- Git branch: `feat/open-source-release` from `origin/master`.

**Interfaces:**
- Consumes: all commits from Tasks 1-6.
- Produces: merged `master` with CI proven green.

- [ ] **Step 1: Create the branch from the real default branch**

```bash
git fetch origin
git switch -c feat/open-source-release origin/master
git log --oneline -1
git status -sb
```
Expected: HEAD is `e97dfb6` (or newer `origin/master`); only the unrelated untracked docs remain.

- [ ] **Step 2: Confirm the complete diff**

```bash
git log --oneline origin/master..HEAD
git diff --stat origin/master..HEAD
git status --short
```
Expected: policy docs, templates, screenshots, README, Gradle signing, workflows, release notes. No `.superpowers/`, no old plans/specs, no secrets.

- [ ] **Step 3: Push and open the PR**

```bash
git push -u origin feat/open-source-release
gh pr create --repo MidnightRaven9/phone-biography \
  --base master --head feat/open-source-release \
  --title "Open-source project setup and v1.0.0 release" \
  --body "Adds the README, MIT license, community files, real screenshots, CI, dedicated release signing, and v1.0.0 release notes. App behavior is unchanged."
```
Expected: PR URL created.

- [ ] **Step 4: Wait for CI and inspect failures**

```bash
gh pr checks --repo MidnightRaven9/phone-biography --watch
gh run list --repo MidnightRaven9/phone-biography --limit 5
```
Expected: `CI` passes. If it fails, read `gh run view --log-failed`, fix on the branch, run analyze/tests locally, and push again. Do not merge red.

- [ ] **Step 5: Merge**

```bash
gh pr merge --repo MidnightRaven9/phone-biography --merge --delete-branch=false
```
Expected: PR merged. Do not delete the branch.

- [ ] **Step 6: Update the local master worktree**

```bash
git fetch origin
git -C /data/user/0/ai.antigem/files/home/projects pull --ff-only
git -C /data/user/0/ai.antigem/files/home/projects log --oneline -1
```
Expected: `/home/projects` HEAD equals the merge commit on `origin/master`.

- [ ] **Step 7: Verify GitHub sees the workflows and community files**

```bash
gh api repos/MidnightRaven9/phone-biography/actions/workflows --jq '.workflows[] | {name,path,state}'
gh api repos/MidnightRaven9/phone-biography/community/profile --jq '{health_percentage, files}'
```
Expected: `CI` and `Release` active; license, readme, code of conduct, contributing, issue template, pull request template present; health percentage rises substantially.

---

### Task 9: Tag, publish, verify, and finish repository metadata

**Files:**
- Git tag: `v1.0.0` on the merged `master` commit.
- Remote: GitHub Release `v1.0.0`.
- Repo settings: topics, description, homepage.

**Interfaces:**
- Consumes: merged workflows and secrets.
- Produces: public signed release, verified asset, official repository metadata.

- [ ] **Step 1: Create and push the annotated tag**

```bash
git -C /data/user/0/ai.antigem/files/home/projects fetch origin
git -C /data/user/0/ai.antigem/files/home/projects tag -a v1.0.0 -m "Phone Biography v1.0.0"
git -C /data/user/0/ai.antigem/files/home/projects push origin v1.0.0
```
Expected: tag pushed; `Release` workflow starts.

- [ ] **Step 2: Watch the release workflow**

```bash
gh run list --repo MidnightRaven9/phone-biography --workflow release.yml --limit 3
gh run watch --repo MidnightRaven9/phone-biography "$(gh run list --repo MidnightRaven9/phone-biography --workflow release.yml --limit 1 --json databaseId --jq '.[0].databaseId')"
```
Expected: success. On failure, read the failed log; do not delete the tag without asking, because the tag is public. Fix forward with a new commit and a new tag only after the owner agrees, or re-run if the failure is transient.

- [ ] **Step 3: Verify the published assets**

```bash
DEST=/data/user/0/ai.antigem/files/usr/tmp/opencode/phone-biography-v1.0.0
rm -rf "$DEST" && mkdir -p "$DEST"
gh release download v1.0.0 --repo MidnightRaven9/phone-biography --dir "$DEST"
ls -lh "$DEST"
cd "$DEST" && sha256sum -c ./*.sha256
```
Expected: APK and `.sha256` exist; checksum passes.

- [ ] **Step 4: Verify signature, package, version, and assets**

```bash
APK="$DEST/PhoneBiography-v1.0.0.apk"
java -jar /data/user/0/ai.antigem/files/home/android-sdk/build-tools/36.0.0/lib/apksigner.jar verify --print-certs "$APK"
ANALYZER=/data/user/0/ai.antigem/files/home/android-sdk/cmdline-tools/latest/bin/apkanalyzer
"$ANALYZER" manifest application-id "$APK"
"$ANALYZER" manifest version-name "$APK"
"$ANALYZER" manifest version-code "$APK"
unzip -l "$APK" | grep -E 'Newsreader|Inter-|ic_launcher|splash_icon'
```
Expected: certificate SHA-256 equals the Task 7 release cert (not `0bbc...`); package `com.phonebiography.phone_biography`; version `1.0.0`/`1`; fonts and branding assets present.

- [ ] **Step 5: Confirm the release page and notes**

```bash
gh release view v1.0.0 --repo MidnightRaven9/phone-biography --json name,tagName,isDraft,isPrerelease,url,assets
```
Expected: `v1.0.0`, not draft, not prerelease, two assets, notes render, screenshots resolve.

- [ ] **Step 6: Set official repository metadata**

```bash
gh repo edit MidnightRaven9/phone-biography \
  --description "Phone Biography — a nightly first-person story of your phone's day, rendered as a shareable card." \
  --homepage "https://github.com/MidnightRaven9/phone-biography/releases/latest" \
  --add-topic android --add-topic flutter --add-topic dart --add-topic openrouter \
  --add-topic llm --add-topic journaling --add-topic privacy --add-topic material-design \
  --add-topic android-app --add-topic storytelling
gh api -X PUT repos/MidnightRaven9/phone-biography/private-vulnerability-reporting
gh api repos/MidnightRaven9/phone-biography --jq '{description,homepage,topics,license:.license.spdx_id,visibility}'
gh api repos/MidnightRaven9/phone-biography/community/profile --jq '.health_percentage'
```
Expected: description, homepage, topics, MIT license, public; private vulnerability reporting enabled if the API accepts it; health percentage high.

- [ ] **Step 7: Final verification**

```bash
FLUTTER=/data/user/0/ai.antigem/files/home/flutter/bin/flutter
$FLUTTER analyze
$FLUTTER test
git status -sb
```
Expected: analyze clean; 154/154 tests pass; no new tracked changes beyond the intended merge. Then report the release URL, tag, merge commit, CI run, APK SHA-256, certificate fingerprint, and the honest limitation that the APK was not installed on a physical device from this environment.
