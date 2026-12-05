# Privacy

Phone Biography is a local-first Android app. It collects a small set of coarse
facts about your phone's day so a story can be written about it. This page
describes exactly what leaves the device and what does not.

## What stays on your device

- Your OpenRouter API key. It is stored in app-private storage encrypted with an
  Android Keystore key (`flutter_secure_storage`), never in plaintext, logs,
  screenshots, or exported cards.
- Your story archive and the generated PNG files. They are saved locally and
  are only shared when you choose Save or Share.
- The coarse day facts collected from Android usage access. The app keeps them
  locally while it prepares a story.

## What is sent to OpenRouter

When a story is generated, the app sends an HTTPS request to:

`https://openrouter.ai/api/v1/chat/completions`

The request contains the selected voice, the OpenRouter model name, and a
prompt built from sanitized facts:

- Rough pickup and screen-time counts.
- Rounded screen-off, face-down, and movement durations. Face-down time is
  currently always reported as zero; the app does not collect it.
- A light-level bucket (for example, dim, indoor, or bright).
- A battery bucket as a quarter (empty to full). Charging state is not sent.
- A rough time-of-day phase, such as early or late.
- The narrator voice.

The prompt does **not** contain app names, notification text, message content,
web addresses, exact clock times, place names, street addresses, contact names,
the local date key, or a description of your routines. The sanitizer and prompt
builder are covered by tests that treat those values as a redaction gate.

Your API key travels in the request's `Authorization: Bearer` header so
OpenRouter can authenticate the call. It is not part of the prompt. OpenRouter
and the model provider it routes to process that request under their own terms
and privacy policy. Phone Biography has no control over that processing and is
not affiliated with OpenRouter.

## What is never collected

- No analytics, telemetry, advertising ID, or crash-reporting SDK.
- No account, email address, or phone number.
- No contacts, calendar, photos, microphone audio, or location.
- No accessibility-service access and no all-day foreground service.

## Permissions

- **Usage access** lets the app count pickups and screen state. Denying it is
  safe: stories use the remaining facts and may be less detailed.
- **Notifications** let the app show a heads-up when a story is ready.
- **Battery optimization prompt** is optional. Declining it is safe; Android
  may delay the nightly job.

The app does not request the microphone or accessibility permissions.

## Removing your data

- **Remove key** in Settings deletes the stored OpenRouter key and returns the
  app to key setup.
- **Past stories** are stored locally. Uninstalling the app removes them.
- Exported PNGs remain wherever you saved or shared them.
- Revoke a leaked key at [openrouter.ai/keys](https://openrouter.ai/keys).

## Changes

This policy may change with the app. Material changes will be noted in
[CHANGELOG.md](CHANGELOG.md) and in the release notes.
