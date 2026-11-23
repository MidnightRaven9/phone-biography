# Phone Biography Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native Android Flutter app that writes a nightly first-person story of the phone's day and exports it as a shareable image card.

**Architecture:** Pure Dart domain and sanitizer code turns Android-collected day facts into a prompt; an on-device Qwen3-0.6B model via LiteRT-LM writes the story; a WorkManager-backed scheduler runs generation in a nightly window; a Flutter-rendered 1080×1920 card is saved or shared. All inference, storage and rendering stay on the device.

**Tech Stack:** Flutter/Dart, LiteRT-LM (`flutter_edge_ai_litertlm`), `workmanager`, `shared_preferences`, `share_plus`, `gal`, Kotlin `MethodChannel`, JUnit, Qwen3-0.6B `.litertlm`.

**Spec:** `docs/superpowers/specs/2026-11-23-phone-biography-design.md`

## Global Constraints

- Android only, Flutter, compiled natively. No web-to-app packaging.
- All inference and story assembly happen on the device; the only network activity is the one-time model download, over Wi-Fi, with consent.
- minSdk 30 and arm64-v8a only (LiteRT-LM requirement on Android).
- Roughly 150 words per story; 1080×1920 share image.
- Model: Qwen3-0.6B LiteRT-LM quantized build, public `litert-community` artifact, pinned SHA-256 digest.
- Tones in v1: funny, sarcastic, honest, quiet. English only in v1.
- No all-day foreground service, no AccessibilityService, no microphone permission in v1.
- A day is the local calendar day. Raw timed events are discarded after the nightly reduction; only sanitized counts and buckets remain.
- Generation window: after 9pm, wait for charging and idle until 11pm, then generate anyway; missed nights are skipped, not made up.
- If a night has too few facts or validation fails twice, skip it quietly and offer manual retry.
- No accounts, cloud sync, analytics, or upload of personal data.

## Review Focus

These are the failure modes the spec implies but no feature-level test naturally covers. Each is pinned by the test named in the owning task.

1. A generated story leaks a clock time or a place despite sanitization — expected: rejected and regenerated, never shown. Test: `validateStory` clock/location cases in Task 7 and retry in Task 8.
2. Usage access is denied, or model consent is declined — expected: no crash, degraded facts or a clear unsupported state, never a blocking permission loop. Test: `FactRepository` error propagation in Task 3 and settings/store tests in Task 11.
3. A quiet day yields too few facts — expected: skip with no error notification, empty state with retry. Test: `hasEnoughFacts` cases in Task 2 and `StoryGenerator` skip case in Task 8.
4. Model artifact is corrupt or device is unsupported — expected: never loaded, clear state, no hang. Test: checksum and support cases in Task 6.
5. Midnight boundary or already-generated day causes a duplicate story — expected: exactly one story per local day. Test: window boundary cases in Task 9 and archive keying in Task 5.

---

## File Structure

| File | Responsibility |
| --- | --- |
| `lib/main.dart` | App entry and dependency wiring only. |
| `lib/config/app_config.dart` | Exact constants: word limits, card size, window times, channel name. |
| `lib/config/model_config.dart` | Model artifact URL, size, pinned SHA-256. |
| `lib/domain/tone.dart` | `Tone` enum and labels. |
| `lib/domain/day_facts.dart` | `DayFacts`, `TimePhase`, enough-facts rule, JSON. |
| `lib/domain/story.dart` | `Story`, word count, JSON. |
| `lib/domain/fact_sanitizer.dart` | Pure sanitizer from `DayFacts` to `SanitizedFacts`. |
| `lib/data/fact_source.dart` | `FactSource` contract and `FactRepository`. |
| `lib/data/method_channel_fact_source.dart` | Dart side of the Kotlin facts channel. |
| `lib/data/story_archive.dart` | Local per-day story storage. |
| `lib/data/settings_store.dart` | Tone, model consent, onboarding flags. |
| `lib/llm/model_manager.dart` | Support check, consented Wi-Fi download, checksum, deletion. |
| `lib/llm/prompt_builder.dart` | Pure prompt construction. |
| `lib/llm/story_validator.dart` | Pure output validation. |
| `lib/llm/story_generator.dart` | Orchestration: timeout, one retry, skip behavior. |
| `lib/scheduler/generation_window.dart` | Pure window decision. |
| `lib/scheduler/nightly_scheduler.dart` | WorkManager initialization and daily scheduling. |
| `lib/share/story_card.dart` | Card widget and PNG rendering. |
| `lib/share/card_sharer.dart` | Save-to-gallery and system share. |
| `lib/ui/onboarding_page.dart` | Consent, tone choice, usage-access explanation. |
| `lib/ui/story_page.dart` | Story, empty state, retry, save/share. |
| `lib/ui/settings_page.dart` | Tone change, model deletion, archive list. |
| `android/app/src/main/kotlin/.../FactCollectorPlugin.kt` | Android facts collection and MethodChannel. |
| `android/app/src/main/kotlin/.../UsageEventAggregator.kt` | Pure aggregation of usage events into pickups. |
| `android/app/src/test/kotlin/.../UsageEventAggregatorTest.kt` | JUnit tests for aggregation. |

---

### Task 1: Toolchain and Flutter project scaffold

**Files:**
- Create: `pubspec.yaml`, `lib/main.dart`, `test/smoke_test.dart`, `android/app/build.gradle`, `.gitignore`

**Interfaces:**
- Produces: a runnable Flutter Android project in the workspace root; `flutter test` and `flutter build apk --debug` both succeed.

- [ ] **Step 1: Install the toolchain and initialise git**

```bash
git clone https://github.com/flutter/flutter.git -b stable "$HOME/flutter"
export PATH="$HOME/flutter/bin:$PATH"
flutter doctor
git init
```

Expected: `flutter doctor` reports the Android toolchain and a connected device or emulator. Install the Android cmdline-tools and accept SDK licenses if the doctor reports them missing.

- [ ] **Step 2: Create the project with the required platform bounds**

Run: `flutter create --org com.phonebiography --project-name phone_biography --platforms android .`
Then set `minSdkVersion 30` and `ndk { abiFilters 'arm64-v8a' }` in `android/app/build.gradle`.
Add `flutter_edge_ai_litertlm`, `workmanager`, `shared_preferences`, `share_plus` and `gal` to
`pubspec.yaml` and run `flutter pub get`.
Expected: `android/app/build.gradle` contains both values; `pubspec.lock` resolves without conflicts.

- [ ] **Step 3: Write the smoke widget test**

```dart
testWidgets('app shell renders', (tester) async {
  await tester.pumpWidget(const PhoneBiographyApp());
  expect(find.byType(MaterialApp), findsOneWidget);
});
```

- [ ] **Step 4: Run the test to verify it fails**

Run: `flutter test test/smoke_test.dart`
Expected: FAIL with undefined `PhoneBiographyApp`.

- [ ] **Step 5: Implement the minimal app shell in `lib/main.dart`**

Define `class PhoneBiographyApp extends StatelessWidget` whose `build` returns a `MaterialApp` with a home `Scaffold`. No other behavior.

- [ ] **Step 6: Run the test and a debug build**

Run: `flutter test test/smoke_test.dart && flutter build apk --debug`
Expected: test PASS; APK produced under `build/app/outputs/flutter-apk/`.

- [ ] **Step 7: Commit**

```bash
git add . && git commit -m "chore: scaffold Flutter Android project"
```

### Task 2: Domain models, facts rule and sanitizer

**Files:**
- Create: `lib/config/app_config.dart`, `lib/domain/tone.dart`, `lib/domain/day_facts.dart`, `lib/domain/story.dart`, `lib/domain/fact_sanitizer.dart`, `test/domain/fact_sanitizer_test.dart`, `test/helpers/fact_fixtures.dart`

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: `enum Tone { funny, sarcastic, honest, quiet }`; `enum TimePhase { early, afternoon, evening, afterDark }`; `DayFacts` with fields `dayKey, pickups, screenOnMinutes, screenOffMinutes, faceDownMinutes, movingMinutes, lightBucket, batteryLevel, wasCharging, busiestPhase`, `factCount`, `hasEnoughFacts`, `toJson()`, `fromJson()`; `SanitizedFacts` with `pickups, screenOnMinutes, screenOffMinutes, faceDownMinutes, movingMinutes, lightBucket, busiestPhase, batteryBucket`; `sanitizeFacts(DayFacts) -> SanitizedFacts`; `Story` with `dayKey, tone, title, body, createdAt`, `wordCount`, `toJson()`, `fromJson()`. Shared fixtures in `test/helpers/fact_fixtures.dart`: `facts({...})`, `sampleFacts()`, `enoughFacts()`, `sparseFacts()`, `sanitized({int pickups = 0})`, `story(String dayKey, String body)`, `sampleStory()`.

- [ ] **Step 1: Write the failing tests**

```dart
test('sanitizer drops the day key and raw battery level', () {
  final result = sanitizeFacts(facts(dayKey: '2026-11-23', batteryLevel: 87));
  expect(result.toJson().containsKey('dayKey'), isFalse);
  expect(result.toJson().containsKey('batteryLevel'), isFalse);
  expect(result.batteryBucket, 3);
});

test('sanitizer preserves counts, durations and rough phase', () {
  final result = sanitizeFacts(facts(pickups: 11, faceDownMinutes: 42, busiestPhase: TimePhase.early));
  expect(result.pickups, 11);
  expect(result.faceDownMinutes, 42);
  expect(result.busiestPhase, TimePhase.early);
});

test('enough facts requires at least three non-zero narrative facts', () {
  expect(facts(pickups: 1).hasEnoughFacts, isFalse);
  expect(facts(pickups: 1, movingMinutes: 20, faceDownMinutes: 10).hasEnoughFacts, isTrue);
});

test('story word count trims and splits on whitespace', () {
  expect(Story(dayKey: 'd', tone: Tone.honest, title: 't', body: 'one  two\nthree', createdAt: DateTime(2026)).wordCount, 3);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/domain/fact_sanitizer_test.dart`
Expected: FAIL with undefined `sanitizeFacts` / `DayFacts`.

- [ ] **Step 3: Implement the models and sanitizer**

Define the exact signatures in the Interfaces block. `batteryBucket` is `(batteryLevel / 25).floor().clamp(0, 3)`. `factCount` counts non-zero values among `pickups, screenOnMinutes, faceDownMinutes, movingMinutes, lightBucket`. Put constants `storyMinWords = 100`, `storyMaxWords = 180`, `cardWidthPx = 1080`, `cardHeightPx = 1920`, `windowStartHour = 21`, `windowDeadlineHour = 23`, `factsChannelName = 'com.phonebiography/facts'` in `lib/config/app_config.dart`. Create the shared fixtures listed in Interfaces so later tasks import them unchanged.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/domain/fact_sanitizer_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/config lib/domain test/domain && git commit -m "feat: add day facts and sanitizer"
```

### Task 3: Fact source contract and repository

**Files:**
- Create: `lib/data/fact_source.dart`, `test/helpers/fake_fact_source.dart`, `test/data/fact_repository_test.dart`

**Interfaces:**
- Consumes: `DayFacts` from Task 2.
- Produces: `abstract class FactSource { Future<DayFacts> collect(String dayKey); }`; `class FactRepository { const FactRepository(this.source); Future<DayFacts> collectForDate(DateTime date); }`; `FakeFactSource` in `test/helpers/fake_fact_source.dart` with settable `response` and `error`, and recorded `lastDayKey`.

- [ ] **Step 1: Write the failing tests**

```dart
test('repository passes the local calendar day key', () async {
  final source = FakeFactSource()..response = sampleFacts(dayKey: '2026-11-23');
  final repo = FactRepository(source);
  await repo.collectForDate(DateTime(2026, 11, 23, 23, 30));
  expect(source.lastDayKey, '2026-11-23');
});

test('repository propagates collection errors', () async {
  final source = FakeFactSource()..error = StateError('permission denied');
  expect(FactRepository(source).collectForDate(DateTime(2026)), throwsStateError);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/data/fact_repository_test.dart`
Expected: FAIL with undefined `FactRepository`.

- [ ] **Step 3: Implement the contract and repository**

`collectForDate` formats the date's `year`, `month`, `day` as zero-padded `yyyy-MM-dd` and calls `source.collect(dayKey)`. Do not catch errors.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/data/fact_repository_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data test/data test/helpers && git commit -m "feat: add fact source contract"
```

### Task 4: Android fact collection and method channel

**Files:**
- Create: `android/app/src/main/kotlin/com/phonebiography/phone_biography/UsageEventAggregator.kt`, `android/app/src/main/kotlin/com/phonebiography/phone_biography/FactCollectorPlugin.kt`, `android/app/src/test/kotlin/com/phonebiography/phone_biography/UsageEventAggregatorTest.kt`, `lib/data/method_channel_fact_source.dart`, `test/data/method_channel_fact_source_test.dart`
- Modify: `android/app/src/main/kotlin/com/phonebiography/phone_biography/MainActivity.kt`

**Interfaces:**
- Consumes: `FactSource`, `DayFacts` from Tasks 2–3; channel name constant from Task 2.
- Produces: `MethodChannelFactSource implements FactSource` using channel `com.phonebiography/facts`; Kotlin methods `collectDayFacts(String dayKey): Map<String, Any?>`, `hasUsageAccess(): Boolean`, `openUsageSettings(): Unit`; pure Kotlin `UsageEventAggregator.aggregatePickups(events): Int`.

- [ ] **Step 1: Write the failing Dart tests**

```dart
test('channel source parses a native fact map', () async {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('com.phonebiography/facts'), (call) async {
    return {
      'dayKey': '2026-11-23', 'pickups': 11, 'screenOnMinutes': 210,
      'screenOffMinutes': 1230, 'faceDownMinutes': 42, 'movingMinutes': 65,
      'lightBucket': 2, 'batteryLevel': 87, 'wasCharging': true, 'busiestPhase': 0,
    };
  });
  final facts = await MethodChannelFactSource().collect('2026-11-23');
  expect(facts.pickups, 11);
  expect(facts.wasCharging, isTrue);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/data/method_channel_fact_source_test.dart`
Expected: FAIL with undefined `MethodChannelFactSource`.

- [ ] **Step 3: Write the failing JUnit test**

```kotlin
@Test
fun `counts only background to foreground transitions as pickups`() {
  val events = listOf(
    Event(9, 0, BACKGROUND), Event(9, 1, FOREGROUND),
    Event(9, 2, FOREGROUND), Event(9, 3, BACKGROUND), Event(9, 4, FOREGROUND),
  )
  assertEquals(2, UsageEventAggregator.aggregatePickups(events))
}
```

- [ ] **Step 4: Implement the Kotlin aggregator and plugin**

`aggregatePickups` counts transitions into foreground only. Define a minimal `Event(timeHour: Int, order: Int, kind: Int)` fixture with `BACKGROUND = 0` and `FOREGROUND = 1` in the JUnit test. `FactCollectorPlugin` reads UsageStatsManager events for the local calendar day, PowerManager screen state, battery level/charging, a coarse light bucket, and activity recognition when available; unavailable facts return `0` or `false`. No microphone, no AccessibilityService, no foreground service. Aggregate raw events in memory and discard them immediately after producing the map; never persist timed events. Register the channel from `MainActivity.kt` in `configureFlutterEngine`.

- [ ] **Step 5: Implement the Dart channel source**

`collect(dayKey)` invokes `collectDayFacts` and passes the result to `DayFacts.fromJson`. Expose `hasUsageAccess()` and `openUsageSettings()` as Future methods on the same class.

- [ ] **Step 6: Run all tests and a debug build**

Run: `flutter test test/data/method_channel_fact_source_test.dart && flutter build apk --debug`
Expected: Dart test PASS; Gradle test task PASS; APK builds.

- [ ] **Step 7: Commit**

```bash
git add lib/data android test/data && git commit -m "feat: collect day facts on Android"
```

### Task 5: Local story archive

**Files:**
- Create: `lib/data/story_archive.dart`, `test/data/story_archive_test.dart`

**Interfaces:**
- Consumes: `Story` from Task 2.
- Produces: `class StoryArchive { StoryArchive(this.prefs); Future<void> save(Story story); Future<Story?> forDay(String dayKey); Future<List<Story>> all(); Future<void> remove(String dayKey); }` backed by a single `SharedPreferences` JSON map under key `stories`.

- [ ] **Step 1: Write the failing tests**

```dart
test('stories are keyed by day and replacing a day does not duplicate', () async {
  SharedPreferences.setMockInitialValues({});
  final archive = StoryArchive(await SharedPreferences.getInstance());
  await archive.save(story('2026-11-23', 'first'));
  await archive.save(story('2026-11-23', 'second'));
  expect((await archive.all()).length, 1);
  expect((await archive.forDay('2026-11-23'))!.body, 'second');
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/data/story_archive_test.dart`
Expected: FAIL with undefined `StoryArchive`.

- [ ] **Step 3: Implement the archive**

Store `Map<String, String>` of `dayKey -> story.toJson()` under key `stories`; `all()` sorts by `dayKey` ascending. Serialize through `Story.toJson` / `Story.fromJson` only.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/data/story_archive_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/story_archive.dart test/data/story_archive_test.dart && git commit -m "feat: archive stories by local day"
```

### Task 6: Model config, support check and consented download

**Files:**
- Create: `lib/config/model_config.dart`, `lib/llm/model_manager.dart`, `test/llm/model_manager_test.dart`

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: `ModelConfig` with `artifactUrl`, `expectedSizeBytes`, `modelSha256`; `enum ModelStatus { unsupported, notDownloaded, downloading, ready, error }`; `class ChecksumMismatch implements Exception`; `abstract class DownloadClient { Stream<List<int>> download(String url); }`; `class ModelManager { ModelManager({required this.client, required this.isWifi, required this.sha256, this.isSupported = defaultSupportCheck}); Future<ModelStatus> checkSupport(); Stream<double> download(); Future<void> deleteModel(); }`.

- [ ] **Step 1: Write the failing tests**

```dart
test('download does not start on cellular', () async {
  final client = FakeDownloadClient();
  final manager = ModelManager(client: client, isWifi: () => false, sha256: validDigest);
  expect(await manager.download().isEmpty, isTrue);
  expect(client.calls, 0);
});

test('a checksum mismatch fails the download', () async {
  final manager = ModelManager(client: FakeDownloadClient(bytes: [1, 2, 3]),
      isWifi: () => true, sha256: validDigest);
  await expectLater(manager.download().toList(), throwsA(isA<ChecksumMismatch>()));
});

test('an unsupported device reports unsupported', () async {
  final manager = ModelManager(client: FakeDownloadClient(), isWifi: () => true,
      sha256: validDigest, isSupported: () => false);
  expect(await manager.checkSupport(), ModelStatus.unsupported);
});

test('model config pins a 64 character hex digest', () {
  expect(ModelConfig.modelSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/llm/model_manager_test.dart`
Expected: FAIL with undefined `ModelManager`.

- [ ] **Step 3: Implement config and manager**

Define `FakeDownloadClient` (with `calls` and optional `bytes`) and a 64-character `validDigest` in the test file. Set `artifactUrl` to the public `litert-community/Qwen3-0.6B` `.litertlm` artifact URL and `expectedSizeBytes` to `500 * 1024 * 1024`. Copy the artifact's published digest into `modelSha256` after `sha256sum` of the pinned file. `checkSupport()` uses `isSupported()` (real implementation checks arm64, Android API ≥ 30 and free storage ≥ `expectedSizeBytes`) and returns `unsupported` when it is false. `download()` emits progress in `0..1` only on Wi-Fi, verifies the digest before writing the final file, and throws `ChecksumMismatch` on a mismatch. `deleteModel()` removes the local artifact.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/llm/model_manager_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/config/model_config.dart lib/llm/model_manager.dart test/llm && git commit -m "feat: manage on-device model download"
```

### Task 7: Prompt builder and story validator

**Files:**
- Create: `lib/llm/prompt_builder.dart`, `lib/llm/story_validator.dart`, `test/llm/prompt_builder_test.dart`, `test/llm/story_validator_test.dart`

**Interfaces:**
- Consumes: `SanitizedFacts`, `Tone`, word limits from Tasks 2.
- Produces: `String buildStoryPrompt({required SanitizedFacts facts, required Tone tone})`; `enum ValidationIssue { empty, tooShort, tooLong, clockTime, locationClaim }`; `class ValidationResult { final List<ValidationIssue> issues; const ValidationResult(this.issues); bool get isValid => issues.isEmpty; }`; `ValidationResult validateStory(String text)`.

- [ ] **Step 1: Write the failing validator tests**

```dart
test('rejects a clock time', () {
  expect(validateStory('I waited until 13:40 and then you came back.').issues, contains(ValidationIssue.clockTime));
});

test('rejects a location claim', () {
  expect(validateStory('You walked to the gym in the afternoon.').issues, contains(ValidationIssue.locationClaim));
});

test('accepts a 150 word story with counts and rough time', () {
  final body = List.filled(150, 'word').join(' ');
  expect(validateStory(body).isValid, isTrue);
});
```

- [ ] **Step 2: Write the failing prompt test**

```dart
test('prompt contains facts, tone and hard rules', () {
  final prompt = buildStoryPrompt(facts: sanitized(pickups: 11), tone: Tone.sarcastic);
  expect(prompt, contains('11'));
  expect(prompt, contains('sarcastic'));
  expect(prompt, contains('never invent'));
});
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `flutter test test/llm/prompt_builder_test.dart test/llm/story_validator_test.dart`
Expected: FAIL with undefined functions.

- [ ] **Step 4: Implement both pure functions**

Validator clocks: `\b([01]?\d|2[0-3]):[0-5]\d\b` and `\b\d{1,2}\s?(am|pm)\b` case-insensitive. Location claims: `\b(at|to|from)\s+(home|work|the office|the gym|school|the store)\b` and `\b(address|street|avenue|city|neighborhood)\b`, case-insensitive. Length uses `storyMinWords`/`storyMaxWords`. Prompt fixes the narrator as the phone in first person, the selected tone, the sanitized facts only, the no-invention rule, no exact times, no locations, and output as `TITLE\n\nBODY`.

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/llm/prompt_builder_test.dart test/llm/story_validator_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/llm test/llm && git commit -m "feat: build prompts and validate stories"
```

### Task 8: Story generation orchestration

**Files:**
- Create: `lib/llm/story_generator.dart`, `lib/llm/litert_text_engine.dart`, `test/llm/story_generator_test.dart`, `test/helpers/fake_text_engine.dart`

**Interfaces:**
- Consumes: `DayFacts`, `sanitizeFacts`, `buildStoryPrompt`, `validateStory` from Tasks 2 and 7.
- Produces: `abstract class TextEngine { Future<String> generate(String prompt, {required Duration timeout}); }`; `class LiteRTTextEngine implements TextEngine { LiteRTTextEngine(this.modelManager); }` wrapping `flutter_edge_ai_litertlm` with a 90-second timeout; `FakeTextEngine` with settable `responses` and counted `calls`; `class StoryGenerator { StoryGenerator(this.engine, {this.validate = validateStory}); Future<Story?> generate({required DayFacts facts, required Tone tone, required DateTime now}); }` returning `null` when no story should be produced.

- [ ] **Step 1: Write the failing tests**

```dart
test('a bad first response is regenerated once', () async {
  final engine = FakeTextEngine(responses: ['At 13:40 you came back.', 'You came back later in the day.']);
  final story = await StoryGenerator(engine).generate(facts: enoughFacts(), tone: Tone.honest, now: DateTime(2026, 11, 23));
  expect(story!.body, contains('later in the day'));
  expect(engine.calls, 2);
});

test('two invalid responses produce no story', () async {
  final engine = FakeTextEngine(responses: ['At 13:40 you came back.', 'You went to the gym.']);
  expect(await StoryGenerator(engine).generate(facts: enoughFacts(), tone: Tone.honest, now: DateTime(2026)), isNull);
});

test('too few facts produce no story without calling the engine', () async {
  final engine = FakeTextEngine(responses: ['anything']);
  expect(await StoryGenerator(engine).generate(facts: sparseFacts(), tone: Tone.honest, now: DateTime(2026)), isNull);
  expect(engine.calls, 0);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/llm/story_generator_test.dart`
Expected: FAIL with undefined `StoryGenerator`.

- [ ] **Step 3: Implement the orchestration**

Return `null` when `!facts.hasEnoughFacts`. Build the prompt from `sanitizeFacts(facts)` and `tone`. Ask the engine once with a 90-second timeout; if validation fails, ask once more with the same prompt; if still invalid or the engine throws, return `null`. Split the accepted text on the first blank line into title and body. Set `createdAt` to `now`. Implement `LiteRTTextEngine` by loading the model through `ModelManager` and registering the LiteRT-LM engine once with `flutter_edge_ai_litertlm`; implement `FakeTextEngine` in the test helper.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/llm/story_generator_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/llm/story_generator.dart test/llm/story_generator_test.dart && git commit -m "feat: orchestrate nightly story generation"
```

### Task 9: Nightly generation window and scheduler

**Files:**
- Create: `lib/scheduler/generation_window.dart`, `lib/scheduler/nightly_scheduler.dart`, `test/scheduler/generation_window_test.dart`

**Interfaces:**
- Consumes: window hours from Task 2.
- Produces: `bool shouldGenerateNow({required DateTime now, required bool isCharging, required bool isIdle, required bool alreadyGenerated})`; `class NightlyScheduler { NightlyScheduler(this.onDue); Future<void> initialize(); Future<void> scheduleDaily(); }` where `onDue` is `Future<void> Function()`.

- [ ] **Step 1: Write the failing tests**

```dart
test('before 21:00 never generates', () {
  expect(shouldGenerateNow(now: DateTime(2026, 11, 23, 20, 59), isCharging: true, isIdle: true, alreadyGenerated: false), isFalse);
});

test('between 21:00 and 23:00 requires charging and idle', () {
  expect(shouldGenerateNow(now: DateTime(2026, 11, 23, 22, 0), isCharging: false, isIdle: true, alreadyGenerated: false), isFalse);
  expect(shouldGenerateNow(now: DateTime(2026, 11, 23, 22, 0), isCharging: true, isIdle: true, alreadyGenerated: false), isTrue);
});

test('at deadline generates regardless of charging, but not for a generated day', () {
  expect(shouldGenerateNow(now: DateTime(2026, 11, 23, 23, 0), isCharging: false, isIdle: false, alreadyGenerated: false), isTrue);
  expect(shouldGenerateNow(now: DateTime(2026, 11, 23, 23, 0), isCharging: true, isIdle: true, alreadyGenerated: true), isFalse);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/scheduler/generation_window_test.dart`
Expected: FAIL with undefined `shouldGenerateNow`.

- [ ] **Step 3: Implement the window rule and scheduler**

Return false before 21:00 or when `alreadyGenerated`; true between 21:00 and 22:59 only when `isCharging && isIdle`; true from 23:00 until midnight regardless of charging. `NightlyScheduler.initialize()` registers the `workmanager` callback that invokes `onDue`; `scheduleDaily()` registers a periodic job at 21:00 with battery-not-low constraint and retries until the deadline.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/scheduler/generation_window_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/scheduler test/scheduler && git commit -m "feat: schedule generation in nightly window"
```

### Task 10: Share card rendering and system sharing

**Files:**
- Create: `lib/share/story_card.dart`, `lib/share/card_sharer.dart`, `test/share/story_card_test.dart`, `test/share/card_sharer_test.dart`

**Interfaces:**
- Consumes: `Story`, `Tone`, card dimensions from Task 2.
- Produces: `class StoryCard extends StatelessWidget { const StoryCard({required this.story, super.key}); }`; `Future<Uint8List> renderStoryCard(Story story)` rendering a logical 360×640 widget at pixel ratio 3; `abstract class CardSharer { Future<void> saveToGallery(Uint8List bytes); Future<void> share(Uint8List bytes); }`; `SystemCardSharer implements CardSharer`.

- [ ] **Step 1: Write the failing tests**

```dart
testWidgets('card shows date, title, tone badge and footer', (tester) async {
  await tester.pumpWidget(MaterialApp(home: StoryCard(story: sampleStory())));
  expect(find.text('2026-11-23'), findsOneWidget);
  expect(find.text('sarcastic'), findsOneWidget);
  expect(find.text('phone biography'), findsOneWidget);
});

test('rendered card is 1080 by 1920 pixels', () async {
  final bytes = await renderStoryCard(sampleStory());
  final image = await decodeImageFromList(bytes);
  expect(image.width, 1080);
  expect(image.height, 1920);
});

test('sharer writes bytes to the gallery and share sheet', () async {
  final sharer = FakeCardSharer();
  await sharer.saveToGallery(bytes);
  await sharer.share(bytes);
  expect(sharer.saved, isNotNull);
  expect(sharer.shared, isNotNull);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/share/`
Expected: FAIL with undefined `StoryCard`.

- [ ] **Step 3: Implement the card and sharer**

Card layout: date, title, tone badge, body, footer. Use a fixed logical `SizedBox(width: 360, height: 640)` and `RepaintBoundary` with `pixelRatio: 3` in `renderStoryCard`. `SystemCardSharer` uses `gal` to save a PNG and `share_plus` with an `XFile` from a temp PNG.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/share/`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/share test/share && git commit -m "feat: render and share story cards"
```

### Task 11: Onboarding, story page and settings UI

**Files:**
- Create: `lib/data/settings_store.dart`, `lib/ui/onboarding_page.dart`, `lib/ui/story_page.dart`, `lib/ui/settings_page.dart`, `test/data/settings_store_test.dart`, `test/ui/story_page_test.dart`

**Interfaces:**
- Consumes: `SettingsStore` contract, `StoryGenerator`, `StoryArchive`, `CardSharer`, `MethodChannelFactSource` from earlier tasks.
- Produces: `class SettingsStore { SettingsStore(this.prefs); Future<Tone> loadTone(); Future<void> saveTone(Tone tone); Future<bool> loadModelConsent(); Future<void> saveModelConsent(bool consent); }`; `class StoryPage extends StatefulWidget { const StoryPage({required this.story, required this.onRetry, required this.onSave, required this.onShare, super.key}); }` with `Story? story`, `onRetry` is `Future<void> Function()`, `onSave`/`onShare` are `Future<void> Function()`; `OnboardingPage` and `SettingsPage` expose a `Tone` selector and model consent via `SettingsStore`.

- [ ] **Step 1: Write the failing tests**

```dart
test('settings store persists tone', () async {
  SharedPreferences.setMockInitialValues({});
  final store = SettingsStore(await SharedPreferences.getInstance());
  await store.saveTone(Tone.quiet);
  expect(await store.loadTone(), Tone.quiet);
});

testWidgets('empty story state offers retry', (tester) async {
  var retries = 0;
  await tester.pumpWidget(MaterialApp(home: StoryPage(story: null, onRetry: () async { retries++; }, onSave: () async {}, onShare: () async {})));
  await tester.tap(find.text('Try again'));
  await tester.pumpAndSettle();
  expect(retries, 1);
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/data/settings_store_test.dart test/ui/story_page_test.dart`
Expected: FAIL with undefined `SettingsStore` / `StoryPage`.

- [ ] **Step 3: Implement settings and screens**

`SettingsStore` persists `tone` as the enum name and `modelConsent` as bool in SharedPreferences. `OnboardingPage` explains Usage access, offers `MethodChannelFactSource.openUsageSettings()`, asks model-download consent, and selects tone; it cannot proceed until consent is explicitly answered. `StoryPage` shows the card preview and Save/Share actions when a story exists, otherwise the "Try again" empty state. `SettingsPage` changes tone, deletes the model, and lists archived stories.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/data/settings_store_test.dart test/ui/story_page_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/settings_store.dart lib/ui test/data/settings_store_test.dart test/ui && git commit -m "feat: add onboarding and story UI"
```

### Task 12: Wiring, end-to-end smoke and release build

**Files:**
- Modify: `lib/main.dart`
- Create: `test/smoke_test.dart` (extend), `test/helpers/fake_fact_source.dart` (reuse)

**Interfaces:**
- Consumes: every `Produces` block above.
- Produces: wired app shell only; no new public types.

- [ ] **Step 1: Write the failing smoke test**

```dart
testWidgets('wired app starts on onboarding or story page', (tester) async {
  await tester.pumpWidget(PhoneBiographyApp(
    repository: FactRepository(FakeFactSource()),
    archive: StoryArchive(await SharedPreferences.getInstance()),
  ));
  await tester.pumpAndSettle();
  expect(find.byType(Scaffold), findsWidgets);
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/smoke_test.dart`
Expected: FAIL because `PhoneBiographyApp` takes no dependencies.

- [ ] **Step 3: Wire dependencies and the generation callback**

`PhoneBiographyApp` accepts optional `repository`, `archive`, `settings`, `generator`, `sharer` and defaults to real implementations (`LiteRTTextEngine`, `SystemCardSharer`, `MethodChannelFactSource`). Construct `NightlyScheduler` with a closure that collects facts via `FactRepository`, checks `shouldGenerateNow`, generates via `StoryGenerator`, saves via `StoryArchive`, and shows a notification. Routing: onboarding until consent and usage access are settled, then story page or settings.

- [ ] **Step 4: Run the full suite and release build**

Run: `flutter test && flutter build apk --release`
Expected: all tests PASS; release APK produced.

- [ ] **Step 5: Commit**

```bash
git add lib/main.dart test/smoke_test.dart && git commit -m "feat: wire the app end to end"
```
