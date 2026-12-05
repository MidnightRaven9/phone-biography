# Screenshot renderer

The images in [`docs/screenshots/`](../../docs/screenshots) are produced by the
real pages, not by mockups. `render_screenshots_test.dart` mounts
`StoryPage`, `SettingsPage`, and `OnboardingPage` with the app's own
`AppTheme.dark`, store implementations, and fixtures, then paints each frame to
a PNG. The 1080x1920 card is the output of the real `renderStoryCard()` used by
Save and Share.

## Run it

```bash
flutter test tool/screenshots/render_screenshots_test.dart
```

The file lives outside `test/` on purpose: `flutter test` scans `test/`, so the
normal suite stays fast and the screenshots are only regenerated when you ask.

## Output

| File | Size | Source |
| --- | --- | --- |
| `story.png` | 1080x2400 | `StoryPage` with a finished story |
| `tonight-empty.png` | 1080x2400 | `StoryPage` before a story exists |
| `settings.png` | 1080x2400 | `SettingsPage`, scrolled to the service and archive |
| `welcome.png` | 1080x2400 | `OnboardingPage`, first step |
| `welcome-key.png` | 1080x2400 | `OnboardingPage`, story-service step |
| `card.png` | 1080x1920 | `renderStoryCard()` export |

Phone screens are captured at 360x800 logical pixels and 3x pixel ratio. The
card keeps its own exact 1080x1920 output size.

## Fonts

The renderer loads:

- `assets/fonts/Newsreader-*.ttf` and `assets/fonts/Inter-*.ttf` from this
  repository.
- Roboto and MaterialIcons from the Flutter SDK's cached DevTools fonts at
  `$FLUTTER_ROOT/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts`.

Roboto is only needed for the card preview and export, which use platform
defaults. `FLUTTER_ROOT` is set by `flutter test`. A font-metric test fails if a
family falls back to Ahem (the test-only box font), so a broken run cannot
quietly produce square glyphs.

## Rules

- Never hand-edit a PNG. Change the widget, then re-run the renderer.
- Re-run and review the images after any UI change.
- Do not let a real OpenRouter key, real story text, or personal data enter a
  fixture or screenshot. The onboarding capture types a clearly fake key.
- Do not add device frames, fake status bars, or store badges. These are the
  app's own pixels.
