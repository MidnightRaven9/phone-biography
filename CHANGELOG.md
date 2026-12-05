# Changelog

All notable changes to Phone Biography are documented here. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this
project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.2.1] - 2026-12-05

### Fixed

- The "Battery reliability" button in Settings now opens this app's Android
  battery settings, where the owner can switch between Optimized and
  Unrestricted. It previously did nothing on most devices: it fired the
  one-shot exemption dialog with the package in the wrong place, which is a
  no-op once the app is exempt and cannot undo an exemption. Failures to
  open any settings screen are now reported in the app instead of silently
  doing nothing.

## [1.2.0] - 2026-12-05

A visual redesign: the whole interface is now "Midnight Violet" — near-black
surfaces, restrained violet accents, and an editorial reading panel for
tonight's story. No behavior changed: generation, voices, saving, sharing,
and the archive work exactly as in 1.1.0.

### Changed

- The mustard-gold accent is gone from the interface. Buttons, selection,
  focus, and status now use a violet accent on near-black surfaces.
- Tonight's story is presented on a full reading panel with serif title and
  comfortable body text that scrolls naturally, instead of a shrunk copy of
  the export card. The saved/shared card image is unchanged.
- Settings is grouped into labelled panels (usage access, battery, voice,
  story service, past stories); archive entries show a serif title with
  date, voice, and word count.
- Onboarding is presented as three numbered steps.
- All controls meet 48dp touch targets; the selected narrator voice is
  marked with a check icon as well as color, and animations respect the
  system reduced-motion setting.

## [1.1.0] - 2026-12-05

Past stories can now be reopened: tap any entry in Settings to see that day's
card again and save or share it.

### Added

- Past stories can be reopened from Settings, with the same Save and Share
  actions as tonight's entry.

### Fixed

- A failed Save or Share now shows a message and keeps the action retryable.
- Removing the API key closes an open archived story and returns to key setup.
- A malformed stored archive preference no longer prevents the app from
  starting.
- Public documentation now matches what the app actually collects and sends.

## [1.0.0] - 2026-12-05

The first public release: a nightly, first-person story of the phone's day,
written online and exported as a shareable card.

### Added

- Nightly story generation at 22:00 local time, with retries while the
  generation window stays open.
- Four narrator voices: `funny`, `sarcastic`, `honest`, and `quiet`, with
  "Rewrite in this voice" on the story page.
- OpenRouter story service using a free online model, with the owner's API key
  held in Android Keystore-backed secure storage.
- Redacted day facts: rough counts, durations, and buckets only. No app
  content, exact times, places, addresses, or routines are sent.
- A 1080x1920 story card that can be saved to the gallery or shared.
- A story-ready heads-up notification.
- A dark editorial interface with bundled Newsreader and Inter fonts, a navy
  story card, and a local archive of past entries.
- Launcher icon, adaptive and monochrome icon layers, and an Android 12+
  splash screen.
- Open-source project files: README, MIT license, contribution and security
  policies, issue forms, CI, and a tag-driven release workflow.

### Changed

- Story generation is online-only. There is no local model or template
  fallback; a network connection and an OpenRouter API key are required.
- A missing usage-access grant degrades the detail in a story but never blocks
  generation.

### Removed

- The old on-device model path and its downloaded artifacts. Upgrades perform a
  one-time best-effort cleanup of those files.

### Notes

- The GitHub release APK is signed with a dedicated release key. It cannot
  update a debug build in place: uninstall the debug app first, then re-enter
  the API key. Local stories in the debug install are erased by that uninstall.
- Android 11 or newer on 64-bit ARM is required.

[Unreleased]: https://github.com/MidnightRaven9/phone-biography/compare/v1.2.1...HEAD
[1.2.1]: https://github.com/MidnightRaven9/phone-biography/releases/tag/v1.2.1
[1.2.0]: https://github.com/MidnightRaven9/phone-biography/releases/tag/v1.2.0
[1.1.0]: https://github.com/MidnightRaven9/phone-biography/releases/tag/v1.1.0
[1.0.0]: https://github.com/MidnightRaven9/phone-biography/releases/tag/v1.0.0
