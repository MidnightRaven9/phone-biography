# Runtime relaxation design — Phone Biography

Date: 2026-11-23

## Intent and why

The owner wants a story written every night at 22:00 (with retries until 23:00)
without waiting for a charger, even on a day with almost no phone use. They
also want to opt in to downloading the on-device model over mobile data, and
want the app to offer a shortcut to Android's battery-optimization prompt so
the nightly job is not deferred by Doze.

## Goals

- Generate tonight's story on the first WorkManager check at or after 22:00
  local time, regardless of charging, idle state, or how much the phone was used.
- Show a heads-up "story ready" notification when a story is newly archived.
- Let the owner persistently choose `Wi-Fi only` (default) or `Any network` for
  the one-time ~500 MB model download, with a one-time mobile-data warning.
- Offer a Settings action that opens the system "ignore battery optimizations"
  prompt for Phone Biography.
- Preserve one story per local day, on-device only generation, the 100–200 word
  validation, and all redaction rules (no clock times, places, addresses).

## Non-goals / anti-goals

- No all-day foreground service, no AccessibilityService, no microphone.
- No automatic download: consent is still required before any bytes are fetched.
- One notification per generated story; no error or all-day notification.
- No cloud upload, no sync, no analytics.
- No exact alarm or custom scheduler replacement for WorkManager.
- Do not relax the validator; a story that fails validation twice still skips.
- Do not silently ignore battery optimizations; the owner must accept the system
  prompt themselves.

## Constraints

- Android-only Flutter app; existing local Flutter plugin carries all custom
  MethodChannels and is registered in `GeneratedPluginRegistrant`.
- All Material imports continue to come from `package:material_ui/material_ui.dart`.
- Background WorkManager isolate stays lean: no download UI, no `gal`/`share_plus`.
- Release APK remains environment-blocked by the missing linux-arm64 release
  `gen_snapshot`; verify with analyze, tests, debug APK, and manifest inspection.

## Approaches considered

1. **Relax app logic (chosen).** Change `shouldGenerateNow`, `StoryGenerator`,
   `ModelManager` network gating, and the settings/onboarding UI; add one native
   activity intent for battery optimization. Smallest change that meets every
   request while keeping the existing scheduler and privacy boundaries.
2. **Exact alarm / AlarmManager.** More precise firing, but adds OS-version
   branching and a new permission path; unnecessary once charging/idle gating is
   removed from the job itself.
3. **Foreground service.** Rejected: explicitly forbidden by the product spec.

## Decisions

- **Timing:** set `windowStartHour = 22` and keep `windowDeadlineHour = 23`.
  The first periodic check with `now.hour >= 22` generates if no story exists for
  that local day; checks through 23:00 remain as a retry fallback if an earlier
  job is deferred. `shouldGenerateNow` keeps only `now` and `alreadyGenerated`;
  charging and idle are no longer gate inputs. The 15-minute WorkManager
  interval and low-battery guard stay unchanged. WorkManager/Doze can still
  delay a job; the battery action below is the user-controlled remedy.
- **Sparse days:** remove the `hasEnoughFacts` early return in `StoryGenerator`.
  `buildStoryPrompt` gains a short branch for all-zero narrative facts that
  frames the story as a quiet, mostly unrecorded day, still using only sanitized
  facts. Validation and the two-attempt retry remain. Manual retry behaves the
  same way.
- **Generation wiring:** drop device-state sampling from `generateStoryOnce` and
  the background dispatcher because charging/idle no longer affect generation.
  Keep `deviceState()` on the facts source for Wi-Fi-aware download UI.
- **Network choice:** add `SettingsStore.downloadOnAnyNetwork` (bool, default
  `false`) and a `Wi-Fi only / Any network` choice in onboarding and Settings.
  Selecting `Any network` shows a one-time confirmation naming the ~500 MB size.
  `ModelManager` replaces its `isWifi` predicate with a `canDownload()` predicate
  supplied by the caller: Wi-Fi when the stored choice is off, otherwise any
  connected network. The pinned SHA-256, resume, progress, cancel, and delete
  behavior are unchanged.
- **Battery reliability:** add `openBatteryOptimizationSettings()` to the facts
  channel. The native handler uses the attached Activity and
  `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` with the app's package; the
  manifest declares `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`. A Settings button
  labelled `Battery reliability` opens it, with copy explaining that Doze can
  delay the nightly story on an unplugged phone. Declining is safe and does not
  disable generation.
- **Story-ready pop-up:** the archive→notify call already exists in
  `generateStoryOnce`; change the native `Stories` channel from
  `IMPORTANCE_DEFAULT` to `IMPORTANCE_HIGH` so it appears as a heads-up banner,
  and keep POST_NOTIFICATIONS being requested once at onboarding. No foreground
  service or extra notifications are added.

## Left to the implementer

- Update the pure-gate, generator, prompt, manager, settings store, onboarding,
  settings page, main shell, plugin, and manifest accordingly.
- Update and add focused tests for: unconditional 22:00 generation, the 23:00
  retry fallback, zero-fact story generation, persisted network choice and
  cellular download, the warning dialog, the battery channel contract, and the
  story-ready notification call after a successful archive.
- Run `flutter analyze`, full `flutter test`, `flutter build apk --debug`, and
  reinstall on the connected device. Update the SDD ledger and commit; do not
  merge or push.
