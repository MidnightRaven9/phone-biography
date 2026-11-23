# Phone Biography — Design

Date: 2026-11-23
Status: Draft for approval

## Intent and why

Phone Biography is a native Android app built with Flutter. It turns one day of a phone's own
sensor life into a short story told by the phone in the first person, and lets the owner save
that night's story as an image for social media.

The point is not productivity or screen-time accounting. It is to make an ordinary device feel
like it has a point of view, and to give the owner a strange, personal thing worth posting.
The phone is the narrator, not a dashboard with prose bolted on.

## Goals

- A genuinely new kind of app: a nightly, first-person story of the day as only a phone could
  tell it.
- Richly descriptive prose, not a list of statistics.
- The user chooses the narrator's tone: funny, sarcastic, honest, and so on.
- One tap from the finished story to an image saved on the phone / shared to social media.
- The shared image never exposes exact times, places, or routines.

## Non-goals

- iOS, web, desktop, or any WebView-based wrapper.
- Accounts, cloud sync, servers, analytics, or uploading personal data.
- Step counting, screen-time coaching, or habit tracking.
- Real-time feedback during the day; the story arrives at night.

## Anti-goals

- A screen-time report with adjectives added.
- A story that lets a stranger reconstruct the owner's schedule or whereabouts.
- A story that invents events the phone did not observe.

## Constraints

- Android only, Flutter, compiled natively. No web-to-app packaging.
- All inference and story assembly happen on the device. The only network activity is the
  one-time model download, over Wi-Fi, with consent.
- Roughly 150 words per story so it fits a 1080x1920 card at a readable size.
- Must run on ordinary mid-range arm64 Android devices, not just flagships.

## Approaches considered

**A. Procedural story engine.** A facts layer feeds per-tone phrase banks that assemble prose.
Fully offline, no model download, tiny battery cost, easy to debug. Tradeoff: repetition unless
the phrase banks and fact-selection rules are extensive.

**B. On-device language model.** A small quantized model writes fresh prose each night from a
sanitized facts payload. Richest language and genuine variation. Tradeoff: several hundred MB
download, RAM and thermal limits, capability checks, a larger build.

**C. Hybrid.** Procedural base with model polish where supported. Best output with a graceful
fallback. Tradeoff: two code paths and two things to maintain.

**Chosen: B.** This was the user's call after seeing the tradeoffs; A was my recommendation.
The reason for B is prose quality and the desire for a story that feels newly written each
night. The download, battery and build costs are accepted as part of the project.

## Decided design

### Runtime and model

- Use LiteRT-LM, Google's current on-device LLM runtime for Android. MediaPipe's older LLM
  Inference API is maintenance-only and is not the basis for a new app.
- Flutter integration through `flutter_edge_ai_litertlm` (LiteRT-LM via `dart:ffi`), or a thin
  platform channel to the Kotlin LiteRT-LM API if that package proves unsuitable.
- Target Qwen3-0.6B in a LiteRT-LM quantized build (roughly 345-500 MB on disk). LiteRT-LM
  artifacts exist for this model. CPU/GPU backend chosen by capability check.
- LiteRT-LM on Android requires minSdk 30 and is arm64-v8a only. Check ABI, OS version, free
  storage and available memory on first run.
- If the device cannot run the model, show a clear unsupported state. There is no procedural
  fallback story engine in v1: the hybrid approach was explicitly rejected.
- Model download requires explicit consent, Wi-Fi only, shows progress, can be cancelled, and
  can be deleted later to reclaim storage.
- **My call:** the model comes from the public `litert-community/Qwen3-0.6B` artifact
  repository. No app-owned hosting or infrastructure. Verify a pinned SHA-256 digest after
  download; the downloader should support resume. "No servers" means no user data leaves the
  device, not no static download URL.

### Facts layer and redaction

Collected locally, with no network and no audio content retained:

- screen pickups (counts, not a timeline)
- rough phase of day (early / afternoon / evening / after dark), never clock times
- durations of screen-on and screen-off stretches
- face-down stretches, from accelerometer and/or proximity sensor
- coarse motion state (still / moving)
- coarse ambient light bucket
- battery level and charging state

Ambient sound level is excluded in v1 (user decision): no all-day foreground service, no
persistent notification, no microphone permission. The story has one less detail, but
onboarding stays clean and battery cost stays low.

A facts sanitizer runs before the model sees anything. It keeps counts, rough time-of-day and
durations; it drops exact times, place names, addresses and routine labels. Only the sanitized
facts enter the prompt.

- **My call:** a "day" is the calendar day in device local time. Raw timed events are held only
  until the nightly reduction, then discarded; only sanitized counts and buckets are kept.
- **My call:** no all-day foreground service and no AccessibilityService. Screen pickups and
  foreground stretches come from Usage access; motion and face-down come from background-friendly
  platform APIs where Android allows them. If a listed fact cannot be collected under that rule,
  it is omitted silently rather than adding a persistent notification. Usage access denial
  degrades the story to the remaining facts, it does not block generation.
- **My call:** if a night has too few facts, or validation rejects two consecutive outputs,
  skip that night with no error notification; the story page shows an empty state with a manual
  "try again" button.

### Story generation

- Prompt establishes the narrator: the phone itself, first person, noticing small physical
  details and admitting what it cannot know.
- Tone is a persistent setting chosen during onboarding and changeable on the story page. The
  nightly story uses the tone set at generation time; changing it after generation regenerates
  tonight's story on tap. This is my call, needed because an unattended background job cannot
  ask for a tone each night.
- Initial tone set: funny, sarcastic, honest, quiet. This set is my call and can be changed.
- The model receives the sanitized facts plus hard rules: roughly 150 words, no exact clock
  times, no locations, no invented events, no second-person advice.
- Output is a title plus body text. Validate before showing: reject and regenerate once if the
  text contains clock-time patterns or obvious place/location claims. Generated text stays on
  device.
- **English only in v1** (user decision). Prompt, validation patterns, tone labels and card
  layout are built for English; other locales are a later project.

### Delivery and storage

- **My call:** generation is a best-effort window, not an indefinite wait. After 9pm local time,
  wait for charging and idle until 11pm, then generate anyway if enough facts exist. Missed
  nights are skipped, not made up later.
- A notification announces the finished story; tapping opens the story page.
- Keep past stories in a local on-device archive, listed by date. This is my call.

### Share card

- Render the story into a 1080x1920 PNG using a Flutter `RepaintBoundary`.
- Card contents: date, story title, tone badge, story body, small "phone biography" footer.
- One action from the story page saves to the gallery; one action opens the system share sheet.
- The card must be legible at social-media thumbnail size, so the ~150 word limit and type
  scale are part of the design, not styling details.

## Left to the builder

- Exact package versions and LiteRT-LM API details.
- Sensor sampling strategy that respects battery life; which sensors are actually needed.
- Prompt text, tone rules, and validation patterns, tuned against real generated stories.
- Backend selection per device capability and the exact pinned model artifact.
- Card typography and layout within the 1080x1920 constraint.
- Test matrix across supported devices and Android 11+.
