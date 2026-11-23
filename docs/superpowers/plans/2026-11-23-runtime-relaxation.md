# Runtime Relaxation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make Phone Biography write a story every night at 22:00 without charging or a busy day, let the owner opt into cellular model download, and make the story notification pop up.

**Architecture:** Keep WorkManager and the existing on-device pipeline; remove the charging/idle and sparse-day gates, add a persistent network choice that feeds a `canDownload()` predicate into `ModelManager`, and add one native method that opens Android's battery-optimization prompt. The story-ready notification already exists; only its channel importance changes.

**Tech Stack:** Flutter/Dart, WorkManager via `workmanager`, local Kotlin plugin `phone_biography_channels`, SharedPreferences, Material widgets from `package:material_ui/material_ui.dart`.

**Spec:** `docs/superpowers/specs/2026-11-23-runtime-relaxation-design.md`

## Global Constraints

- Android only; native Flutter compile; not a web wrapper.
- `windowStartHour = 22`, `windowDeadlineHour = 23` (device-local time).
- One story per local day; archive idempotency uses `DayFacts.dayKey`.
- Story length stays `storyMinWords = 100` to `storyMaxWords = 180`; no clock times, place names, addresses, or routines.
- Model artifact URL, SHA-256, resume, progress, cancel, and delete behavior are unchanged; default network choice is Wi-Fi only.
- No all-day foreground service, no AccessibilityService, no microphone permission.
- All Material imports use `package:material_ui/material_ui.dart`.
- Background WorkManager isolate stays lean: no download UI, no `gal`/`share_plus`.
- Release APK remains environment-blocked (missing linux-arm64 release `gen_snapshot`); verify with analyze, tests, debug APK, and manifest inspection. Do not claim a release APK.

## Review Focus

- **A quiet day with zero narrative facts:** must still produce a story with a quiet-day prompt, not silently skip. Test: `story_generator_test.dart` zero-fact case and `prompt_builder_test.dart` quiet-branch assertion (Task 2).
- **Unplugged phone at 22:00:** must generate; at 21:59 must still skip. Test: `generation_window_test.dart` cases (Task 1).
- **Cellular download before and after opt-in:** default must fetch zero bytes; after `Any network` is stored, bytes must stream. Test: `model_manager_test.dart` and `settings_store_test.dart` (Task 3).
- **User cancels the mobile-data warning:** choice must remain Wi-Fi only. Test: onboarding/settings widget tests (Task 3).
- **Notification failure must not lose the archived story:** notify throws, story still saved. Test: existing wiring case plus retained `save → notify` order assertion (Task 1).

---

### Task 1: Move the nightly target to 22:00 and remove the device-state gate

**Files:**
- Modify: `lib/config/app_config.dart:4-11`
- Modify: `lib/scheduler/generation_window.dart:3-33`
- Modify: `lib/scheduler/nightly_scheduler.dart:67-69,123-128`
- Modify: `lib/main.dart:105-151,160-192,263-281,362-372`
- Test: `test/scheduler/generation_window_test.dart`
- Test: `test/wiring_test.dart`

**Interfaces:**
- Consumes: `DayFacts.dayKey`, `SettingsStore`, `StoryArchive`, `StoryGenerator`, `StoryNotifier`.
- Produces: `bool shouldGenerateNow({required DateTime now, required bool alreadyGenerated})`; `windowStartHour = 22`; `windowDeadlineHour = 23`; `Future<void> generateStoryOnce({required FactRepository repository, required StoryArchive archive, required SettingsStore settings, required StoryGenerator generator, required StoryNotifier notifier, DateTime Function()? clock, bool force = false, bool manual = false})` — no `deviceState` parameter.

- [ ] **Step 1: Write failing gate tests**

In `test/scheduler/generation_window_test.dart`, replace charging/idle cases with: `21:59 skips`, `22:00 unplugged and busy generates`, `23:00 generates`, and `already generated never generates`. Assert via `shouldGenerateNow(now: ..., alreadyGenerated: ...)` only; remove `isCharging`/`isIdle` arguments from all calls.

- [ ] **Step 2: Run the gate test and verify it fails**

Run: `flutter test test/scheduler/generation_window_test.dart`
Expected: compile failure or failing assertions because the old signature still requires `isCharging`/`isIdle` and `windowStartHour` is 21.

- [ ] **Step 3: Implement the new gate and values**

Change `windowStartHour` to 22 and update its comment. Reduce `shouldGenerateNow` to the two named parameters above with rules: already generated → false; hour < start → false; otherwise true. Update `nightly_scheduler.dart` comments from 21:00 to 22:00. Remove `deviceState` from `generateStoryOnce`, its `state` read, and `shouldGenerateNow` call; update callers in `_generateTonight` and `_nightlyCallbackDispatcher`. Keep the background `source.deviceState()`/`state` local for now because the Task 3 `ModelManager` constructor still consumes `state['isWifi']`; Task 3 replaces that with the network choice. Keep Wi-Fi sampling in the UI boot path.

- [ ] **Step 4: Update wiring tests and verify**

In `test/wiring_test.dart`, delete `deviceState` from `_Case` and every `generateStoryOnce(...)` call. Change the case named `a not-charging early evening is skipped` to `an unplugged 22:00 day still generates` with clock 22 and expected engine/save/notify counts of 1. Keep the `21:00 window` case as `before the 22:00 window skips...` with clock 12. Keep `sparse: true` for the later Task 2 update.

Run: `flutter test test/scheduler/generation_window_test.dart test/wiring_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/config/app_config.dart lib/scheduler/generation_window.dart lib/scheduler/nightly_scheduler.dart lib/main.dart test/scheduler/generation_window_test.dart test/wiring_test.dart
git commit -m "fix(scheduler): generate at 22:00 without charging"
```

### Task 2: Always write a story, including quiet days

**Files:**
- Modify: `lib/llm/story_generator.dart:21-67`
- Modify: `lib/llm/prompt_builder.dart:11-40`
- Test: `test/llm/story_generator_test.dart`
- Test: `test/llm/prompt_builder_test.dart`

**Interfaces:**
- Consumes: `SanitizedFacts`, `Tone`, `validateStory`, `TextEngine.generate`.
- Produces: `StoryGenerator.generate` always attempts the engine (two tries) regardless of `facts.hasEnoughFacts`; `buildStoryPrompt` emits the literal line `Almost nothing was recorded today; write about the quiet.` immediately before the `Hard rules:` block when every narrative fact is zero.

- [ ] **Step 1: Write failing quiet-day tests**

In `test/llm/story_generator_test.dart`, invert `too few facts produce no story without calling the engine` into `a zero-fact day still generates a story`: pass `allZeroFacts()` (add to `test/helpers/fact_fixtures.dart` if absent) and a valid fake response; expect one engine call, one story, and day key preserved. In `test/llm/prompt_builder_test.dart`, assert the quiet line is present for all-zero facts and absent for `sampleFacts()`. In `test/wiring_test.dart`, change the `a null story skips quietly...` case to `a sparse day now saves and notifies` with `engineResponses: [_validResponse()]` and expected engine/save/notify counts of 1.

- [ ] **Step 2: Run tests and verify they fail**

Run: `flutter test test/llm/story_generator_test.dart test/llm/prompt_builder_test.dart`
Expected: FAIL because `StoryGenerator` returns null early and the prompt line is absent.

- [ ] **Step 3: Implement**

Delete the `hasEnoughFacts` early return in `StoryGenerator.generate`; keep the validation loop, 90-second timeout, and two-attempt limit. Add the exact quiet line to `buildStoryPrompt` only when all narrative counts are zero; derive the condition from the sanitized facts, not from the unsanitized `DayFacts`.

- [ ] **Step 4: Run tests and verify they pass**

Run: `flutter test test/llm/story_generator_test.dart test/llm/prompt_builder_test.dart test/wiring_test.dart`
Expected: PASS, including the updated sparse wiring case producing a story and notification.

- [ ] **Step 5: Commit**

```bash
git add lib/llm/story_generator.dart lib/llm/prompt_builder.dart test/llm/story_generator_test.dart test/llm/prompt_builder_test.dart test/helpers/fact_fixtures.dart
git commit -m "feat(llm): write a story even on quiet days"
```

### Task 3: Persistent network choice for the model download

**Files:**
- Modify: `lib/data/settings_store.dart:10-35`
- Modify: `lib/llm/model_manager.dart:42-51,112-130,176-187`
- Create: `lib/ui/mobile_data_confirmation.dart`
- Modify: `lib/ui/onboarding_page.dart:28-65,91-168`
- Modify: `lib/ui/settings_page.dart:29-80,120-155`
- Modify: `lib/main.dart:225-317,410-440`
- Test: `test/data/settings_store_test.dart`
- Test: `test/llm/model_manager_test.dart`
- Test: `test/ui/story_page_test.dart`
- Test: `test/ui/app_navigation_test.dart`

**Interfaces:**
- Consumes: `SharedPreferences`, `MethodChannelFactSource.deviceState`, `ModelManager`.
- Produces: `SettingsStore.downloadOnAnyNetworkKey = 'downloadOnAnyNetwork'`, `Future<bool> loadDownloadOnAnyNetwork()`, `Future<void> saveDownloadOnAnyNetwork(bool)`; `ModelManager({required DownloadClient client, required bool Function() canDownload, required String sha256, bool Function() isSupported = defaultSupportCheck})`; `Future<bool> confirmMobileData(BuildContext context)` in `lib/ui/mobile_data_confirmation.dart`, returning `true` only on the `Use mobile data` action.

- [ ] **Step 1: Write failing storage and download tests**

Add to `test/data/settings_store_test.dart`: default is false; save true survives a fresh `SettingsStore` over the same prefs. In `test/llm/model_manager_test.dart`, replace every `isWifi:` constructor argument with `canDownload:`, add `a cellular download proceeds when the owner opted in` where `canDownload: () => true` and a `false isWifi` equivalent is not consulted, and keep the existing default-refusal case as `canDownload: () => false`.

- [ ] **Step 2: Run tests and verify they fail**

Run: `flutter test test/data/settings_store_test.dart test/llm/model_manager_test.dart`
Expected: FAIL on missing methods and constructor parameter.

- [ ] **Step 3: Implement store and manager**

Add the key and two methods to `SettingsStore`. Rename `ModelManager.isWifi` to `canDownload` everywhere in its file, including the class doc and `DownloadClient` doc; `download()` starts with `if (!canDownload()) return;`. Do not touch hashing, resume, progress, or cancel logic.

- [ ] **Step 4: Add the confirmation helper and UI choice**

Create `confirmMobileData` with an `AlertDialog<bool>` titled `Use mobile data?`, body `Downloading the writing model uses about 500 MB and may incur carrier charges. Wi-Fi is recommended.`, actions `Cancel` (false) and `Use mobile data` (true). Add a two-chip row (`Wi-Fi only`, `Any network`) to onboarding and Settings. On selecting `Any network` from false, await `confirmMobileData(context)`; persist `true` only when confirmed, otherwise leave the stored value false. Selecting `Wi-Fi only` persists false with no dialog. Reuse the existing chip styling pattern.

- [ ] **Step 5: Wire the shell**

Build both `ModelManager`s with `canDownload: () => _lastIsWifi || _networkAllowsDownload` where `_networkAllowsDownload` is a field refreshed from `settings.loadDownloadOnAnyNetwork()` inside `_startModelDownloadIfNeeded` before the gate check (so a choice made in onboarding or Settings is seen without an extra callback). Replace `_startModelDownloadIfNeeded`'s `if (!_lastIsWifi)` early return with that predicate; keep the progress UI and cancel path. In the background dispatcher, replace the Task 1 temporary `isWifi: () => state['isWifi'] == true` with `canDownload: () => false` and remove the now-unused `state` local; the background job never downloads.

- [ ] **Step 6: Add UI tests and verify everything passes**

In `test/ui/story_page_test.dart` and `test/ui/app_navigation_test.dart`, add tests that tapping `Any network` opens the dialog, `Cancel` leaves `loadDownloadOnAnyNetwork()` false, and `Use mobile data` stores true. Assert the Settings page still shows the usage-access section.

Run: `flutter test test/data/settings_store_test.dart test/llm/model_manager_test.dart test/ui/story_page_test.dart test/ui/app_navigation_test.dart test/smoke_test.dart`
Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/data/settings_store.dart lib/llm/model_manager.dart lib/ui/mobile_data_confirmation.dart lib/ui/onboarding_page.dart lib/ui/settings_page.dart lib/main.dart test/data/settings_store_test.dart test/llm/model_manager_test.dart test/ui/story_page_test.dart test/ui/app_navigation_test.dart
git commit -m "feat(model): let the owner allow cellular download"
```

### Task 4: Battery-reliability action and heads-up story notification

**Files:**
- Modify: `native/phone_biography_channels/android/src/main/kotlin/com/phonebiography/phone_biography_channels/FactCollector.kt:3-22,42-89,233-242`
- Modify: `native/phone_biography_channels/android/src/main/kotlin/com/phonebiography/phone_biography_channels/PhoneBiographyChannelsPlugin.kt:18-37`
- Modify: `native/phone_biography_channels/android/src/main/kotlin/com/phonebiography/phone_biography_channels/NotificationHelper.kt:19-20,100-112`
- Modify: `android/app/src/main/AndroidManifest.xml:14-18`
- Modify: `lib/data/method_channel_fact_source.dart:25-47`
- Modify: `lib/ui/settings_page.dart:20-40,120-170`
- Modify: `test/data/method_channel_fact_source_test.dart`
- Modify: `test/wiring_test.dart`

**Interfaces:**
- Consumes: attached `Activity` from `PhoneBiographyChannelsPlugin`, facts MethodChannel `com.phonebiography/facts`, `StoryNotifier.show`.
- Produces: `Future<void> MethodChannelFactSource.openBatteryOptimizationSettings()` invoking method `openBatteryOptimizationSettings`; Kotlin constant `METHOD_OPEN_BATTERY_SETTINGS`; Settings action button `Battery reliability`.

- [ ] **Step 1: Write failing channel-contract tests**

In `test/data/method_channel_fact_source_test.dart`, add a test invoking `openBatteryOptimizationSettings()` and asserting the recorded method name. In `test/wiring_test.dart`, extend the existing source-text test to assert that `FactCollector.kt` contains `METHOD_OPEN_BATTERY_SETTINGS = "openBatteryOptimizationSettings"` and the manifest contains `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, and assert the notification channel uses `IMPORTANCE_HIGH`.

- [ ] **Step 2: Run tests and verify they fail**

Run: `flutter test test/data/method_channel_fact_source_test.dart test/wiring_test.dart`
Expected: FAIL on missing Dart method and missing native/source strings.

- [ ] **Step 3: Implement the native action**

Give `FactCollector` an `activityProvider: () -> Activity?` constructor argument, add `METHOD_OPEN_BATTERY_SETTINGS`, and handle it by posting to the main thread with `activity?.runOnUiThread` (falling back to `Handler(Looper.getMainLooper()).post`) and starting `Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)`, catching `ActivityNotFoundException` and returning `result.success(null)` either way. Pass the plugin's `activity` supplier into the collector. Add the manifest permission next to `POST_NOTIFICATIONS`.

- [ ] **Step 4: Implement Dart and UI**

Add `openBatteryOptimizationSettings()` to `MethodChannelFactSource` on the existing facts channel. Pass `factSource.openBatteryOptimizationSettings` into `SettingsPage` (add a required seam with a test double in both settings tests). Add a `Battery reliability` `OutlinedButton.icon` after the usage-access section with subtitle `Doze can delay the nightly story on an unplugged phone. This opens Android's battery prompt; declining is safe.`

- [ ] **Step 5: Make the notification a heads-up**

In `NotificationHelper.createChannel()`, replace `IMPORTANCE_DEFAULT` with `IMPORTANCE_HIGH`. Leave the one-shot ID, auto-cancel, tap intent, and permission check unchanged.

- [ ] **Step 6: Run full verification and commit**

Run: `flutter analyze && flutter test && flutter build apk --debug`
Expected: `No issues found!`, all tests PASS, debug APK built.

```bash
git add native/phone_biography_channels/android/src/main/kotlin/com/phonebiography/phone_biography_channels/FactCollector.kt native/phone_biography_channels/android/src/main/kotlin/com/phonebiography/phone_biography_channels/PhoneBiographyChannelsPlugin.kt native/phone_biography_channels/android/src/main/kotlin/com/phonebiography/phone_biography_channels/NotificationHelper.kt android/app/src/main/AndroidManifest.xml lib/data/method_channel_fact_source.dart lib/ui/settings_page.dart test/data/method_channel_fact_source_test.dart test/wiring_test.dart
git commit -m "feat(settings): add battery action and story pop-up"
```

### Task 5: Ledger, install, and handoff

**Files:**
- Modify: `.superpowers/sdd/2026-11-23-phone-biography/progress.md`
- Modify: `.superpowers/sdd/2026-11-23-phone-biography/rulings-register.md`

- [ ] **Step 1: Verify the installed build**

Run: `adb install -r build/app/outputs/flutter-apk/app-debug.apk`
Expected: `Success` on `emulator-5554`. Do not merge or push.

- [ ] **Step 2: Record the work**

Append the four task outcomes, ruling (why app-side gates were relaxed instead of an exact alarm/FGS), fresh analyze/test/build evidence, and residual device-only checks to the SDD ledger files.

- [ ] **Step 3: Commit the docs**

The design and plan files are tracked; commit them with the ledger update if they are still untracked:

```bash
git add docs/superpowers/specs/2026-11-23-runtime-relaxation-design.md docs/superpowers/plans/2026-11-23-runtime-relaxation.md
git commit -m "docs: record runtime relaxation design and plan"
```
