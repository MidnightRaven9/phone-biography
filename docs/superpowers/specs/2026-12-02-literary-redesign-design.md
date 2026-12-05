# Literary redesign — design

Date: 2026-12-02
Status: approved by the owner on 2026-12-02
Supersedes the visual layer of `2026-12-02-dark-grey-theme-design.md`; the
dark-grey requirement, the navy story card, and the exported PNG are unchanged.

## Intent

The app works, but it reads as a scaffold: stock Material app bars, default
Roboto, four equal-weight buttons, identical chips, and a `Divider(height: 32)`
between every block. Nothing establishes a reading hierarchy, and the story
card is the only object with a point of view.

This pass makes the app feel authored by a designer: it should read like a
bound nightly diary, not a settings form. The phone's story is the product, so
the chrome must become a quiet stage for the navy card.

The owner picked **Literary keepsake** from three directions:

1. **Literary keepsake — chosen.** Warm ivory typography, a serif display face,
   brass used only for action and selection, generous margins, hairline rules,
   and a modern editorial hierarchy.
2. **Nocturnal cinematic.** Deep gradients, a floating card with rim light,
   oversized type. Rejected: gradients and glows age badly and risk the generic
   "AI-designed" look the owner is trying to escape.
3. **Swiss utility.** Monochrome, strict grid, all-sans. Rejected: precise but
   cold; it undersells that the product is a written story.

The attached reference image was not readable by the model, so this design is
based on the current UI, the product brief, and the owner's stated complaint
that the app looks "basic". If the reference contains a specific motif the
owner wants, that is a follow-up correction, not a blocker.

## Goals

- Every screen looks deliberately composed at a glance: one clear title, one
  clear primary action, and a visible reading order.
- The story card is the hero. It keeps its exact navy design and export.
- Typography carries the identity: a serif display face for titles, a neutral
  sans for controls and body copy.
- Controls are quiet, consistent, and comfortably tappable; no stock `AppBar`,
  no default `ChoiceChip` row, no repeated full-width dividers.
- The app remains dark grey on every screen and keeps WCAG AA contrast.
- No change to story generation, storage, scheduling, notifications,
  permissions, or the exported PNG.

## Non-goals

- No new screens, navigation model, or bottom navigation bar.
- No light theme, no theme switcher.
- No change to `StoryCard` or `renderStoryCard`; the 1080×1920 PNG stays
  byte-for-byte the same design.
- No new runtime service, network font fetch, or animation library.
- No change to API key handling, the OpenRouter request, or the archive format.

## Anti-goals

- Decorative gradients, glows, glassmorphism, or neon.
- A card around every section.
- Shrinking the whole page to fit, which is what makes the current preview
  controls tiny and off-centre.
- Uppercasing test-critical labels in a way that makes the UI copy different
  from the product language.

## Constraints

- Android-only Flutter app; min/target SDK unchanged.
- The four existing tone labels (`funny`, `sarcastic`, `honest`, `quiet`) and
  these exact user-facing strings are load-bearing for tests and must remain
  present verbatim: `Tonight`, `Welcome`, `Usage access`, `Open usage
  settings`, `Battery reliability`, `Voice`, `Story service`, `API key saved`,
  `No API key saved`, `OpenRouter API key`, `Save key`, `Remove key`,
  `Past stories`, `Continue`, `Save`, `Share`, `Try again`, `Rewrite in this
  voice`.
- The long onboarding privacy paragraph is asserted verbatim in a test and
  must stay one text string.
- The story card keeps its own navy palette and its own Roboto typography. The
  app theme must not leak into it. `StoryCard` itself is not edited; the
  preview call site wraps it in a clean `DefaultTextStyle(fontFamily:
  'Roboto')` so the on-screen card matches `renderStoryCard`, which already
  forces Roboto. This also resets the UI letter-spacing the card's own text
  styles do not set.
- The existing dark-grey palette is retained. Warmth comes from the ivory ink,
  the brass accent, and the typography, not from a new page hue. This keeps the
  approved contrast work intact.

## Approaches considered

The three directions above were the build approaches. The chosen one is
implemented as a small design system, not as one-off styling per screen:

- **Shared chrome** (`AppPageHeader`, `SectionLabel`, `ToneSelector`,
  `StatusLine`, `Hairline`, typography tokens) so all three screens agree.
- **Bundled typefaces** rather than system fonts, so the identity is stable on
  every Android device.
- **A real scroll layout** with a fixed action bar, rather than a `FittedBox`
  that scales buttons and chips down with the card.

## Design

### Colour tokens

Existing names stay; roles are clarified. Values are unchanged unless noted.

| Token | Value | Role |
| --- | --- | --- |
| `page` | `#1B1B1D` | Scaffold background on every screen |
| `surface` | `#232326` | Bottom action bar, list rows, grouped controls |
| `elevated` | `#2C2C30` | Text fields, pressed/raised surfaces |
| `divider` | `#3A3A3F` | Hairlines, floating snackbar |
| `outline` | `#7C7C84` | Unfocused field borders, quiet icons |
| `cardEdge` | `#3A4058` | 1px frame around the navy story preview |
| `ink` | `#F3F1EA` | Primary text |
| `muted` | `#A9A9A2` | Secondary text, eyebrows, captions |
| `accent` | `#E6B85C` | Primary action, selection, small section marker |
| `danger` (new) | `#E0A79C` | `Remove key` only; ≥4.5:1 on `page` |
| `shadow` (new) | `#66000000` | Card and bottom-bar elevation only |

No other colour is introduced in the UI. The card preview keeps
`#111527`, `#F7F4EC`, `#B7BDD2`, and `#F2C879` inside `StoryCard`.

### Typography

Two families, bundled as static instances generated from the upstream OFL
variable fonts and committed under `assets/fonts/`. No runtime download.

- **Newsreader** — display serif. Weights 400, 500, 600; optical size 32.
  Used only for page titles and large empty-state headings.
- **Inter** — UI sans. Weights 400, 500, 600; optical size 14. Used for body,
  labels, buttons, fields, and metadata.
- `StoryCard` continues to use Roboto and is not affected by these families.

Scale (logical pixels):

| Role | Family / weight | Size / line | Tracking | Colour |
| --- | --- | --- | --- | --- |
| Page title | Newsreader 500 | 34 / 40 | −0.4 | ink |
| Section display | Newsreader 500 | 28 / 34 | −0.2 | ink |
| Body large | Inter 400 | 16 / 24 | 0 | ink |
| Body | Inter 400 | 15 / 23 | 0 | ink |
| Body small | Inter 400 | 13 / 20 | 0 | muted |
| Section label | Inter 600 | 12 / 16 | 1.0 | ink |
| Eyebrow | Inter 600 | 11 / 14 | 2.0 | muted |
| Button | Inter 600 | 14 / 20 | 0.1 | role-dependent |
| Micro / caption | Inter 500 | 11 / 16 | 0.6 | muted |

Use `ThemeData.textTheme` roles where Material uses them, and a small
`AppType` set of `TextStyle` constants for the editorial roles (`title`,
`eyebrow`, `section`, `micro`). Do not sprinkle one-off font sizes.

### Spacing, shape, elevation

- Spacing scale: 4, 8, 12, 16, 24, 32, 40. Page gutter 24. Section gap 40.
- Radii: 10 for buttons and fields, 14 for grouped panels, 999 only for the
  status pill if one is kept. One scale, reused.
- Elevation is carried by a 1px hairline and one soft card shadow, not by
  Material elevation numbers. No `Card` widget with default elevation.
- Header: 24 horizontal, 20 top, 16 bottom, with a single 1px `divider`
  hairline below it. Body content starts 24 below that.

### Shared components

**`AppPageHeader`**

- Optional leading `Back` text button (`arrow_back_rounded`, tooltip `Back`).
- Left column: eyebrow (uppercase, tracked, muted) above a serif title.
- Optional subtitle in `bodySmall` below the title.
- Optional trailing 40×40 icon button (the Settings gear on the story page).
- Title is a semantics header.

**`SectionLabel`**

- A 4×4 brass rounded square, 8px gap, then the label in `AppType.section`.
- Title case, not uppercased, so the strings stay verbatim for tests.
- No full-width divider above or below.

**`ToneSelector`**

- A single grouped control: `surface` background, 1px `divider` border,
  radius 14, 4px inner padding.
- Four equal segments. Selected segment is a solid brass pill (radius 10)
  with `page` text; unselected text is `muted`. 44px height. Animated
  colour change over 140ms, disabled when the platform asks for reduced
  motion.
- `Semantics(button: true, selected: ...)` per segment.
- Shared by onboarding, settings, and the story page so the choice looks the
  same everywhere.

**`StatusLine`**

- 7px dot (`accent` when on/saved, `outline` when off) + status text.
- Dot is decorative and excluded from semantics; the text carries the state.

**Buttons**

- Filled: brass background, `page` label, 48px minimum height, 10 radius,
  20px horizontal padding, optional 18px leading icon.
- Outlined: transparent background, 1px `outline`, `ink` label, same height
  and radius.
- Text: brass label, 44px minimum height.
- Disabled: `elevated` background / `muted` label for filled; `divider`
  border for outlined.
- One filled button per screen region; everything else is outlined or text.

**Text fields**

- Filled `elevated`, 10 radius, 1px `outline` when enabled, 1.5px `accent`
  when focused, `muted` label/hint, `ink` input text, brass cursor.
- Key field: brass key prefix icon, visibility suffix, `autocorrect: false`,
  `enableSuggestions: false`, `textInputAction: done`.

### Screen layouts

**Story (`StoryPage`)**

- No `AppBar`. Fixed header: eyebrow `PHONE BIOGRAPHY`, serif `Tonight`,
  subtitle is the formatted day (e.g. `Tuesday, 1 December`) whenever a story
  exists, and `The day, as told by your phone.` only when `story == null`
  (a blank title or body still counts as a story); gear icon on the right with
  tooltip `Settings`, inside a 48×48 tap target.
- Body is a single scroll view with 24px gutters.
- Card: centred, width `min(available - 48, 360)`, 9:16 aspect. The preview
  `StoryCard` sits inside a `DefaultTextStyle(fontFamily: 'Roboto')` so the
  Inter/Newsreader app theme cannot leak into it. It is wrapped in an outer
  shadow decoration and an inner foreground 1px `cardEdge` border, preserving
  the existing edge test. The old outer `FittedBox` no longer contains buttons
  or chips; only the card is scaled.
- Below the card: a grouped `surface` panel with `Narrator voice` (section
  label), the shared tone selector, a full-width outlined `Rewrite in this
  voice` button with `autorenew_rounded`, and a `bodySmall` line explaining
  that rewriting regenerates tonight's entry.
- Bottom action bar (only when a story exists): `surface` background, top
  hairline, 24px gutters, `Save` (filled, `download_rounded`) and `Share`
  (outlined, `ios_share_rounded`) side by side. While busy, a 16px brass
  spinner replaces the leading icon area and both buttons disable.
- Empty state: same header, centred serif `No story for tonight`, body copy,
  filled `Try again`. No bottom bar.
- Content gets bottom padding so the last control clears the action bar.

**Settings (`SettingsPage`)**

- Fixed header: `Back` text button, eyebrow `PHONE BIOGRAPHY`, serif
  `Settings`, hairline.
- Scroll view, 24px gutters, 40px between sections; no full-width dividers.
- `Usage access`: section label, `StatusLine` with the existing On/Off text,
  outlined `Open usage settings`.
- `Battery`: section label, existing doze explanation, outlined `Battery
  reliability`.
- `Voice`: section label, shared tone selector.
- `Story service`: section label, `StatusLine` with `API key saved` /
  `No API key saved`, key field, full-width filled `Save key` (enabled only
  when text is present), and `Remove key` as a `danger` text button with a
  delete icon when a key is saved.
- `Past stories`: section label, then rows separated by hairlines. Each row
  shows the story title in `bodyLarge` (fallback: formatted day), and a
  `bodySmall` subtitle `1 December · funny · 132 words`. No story shows
  `No saved stories yet.` in `bodySmall`.
- Day labels are formatted in English by a small pure helper
  (`lib/ui/day_label.dart`), no `intl` dependency: `dayKey` parses with
  `DateTime.tryParse`; invalid keys fall back to the raw string.

**Onboarding (`OnboardingPage`)**

- Scroll view with no `AppBar`.
- Header: eyebrow `PHONE BIOGRAPHY`, serif `Welcome`, then the existing
  explanatory paragraph (`Every night your phone gathers ... Writing happens
  online.`) unchanged, because a test asserts `Writing happens online.` There
  is no additional intro line; one paragraph is enough and avoids repetition.
- Three steps, each with a brass two-digit index (`01`, `02`, `03`) and the
  exact labels `Usage access`, `Voice`, `Story service`.
- Step 1: existing access explanation + outlined `Open usage settings`.
- Step 2: shared tone selector.
- Step 3: the exact privacy paragraph, key field, and the full-width filled
  `Continue` with an arrow icon. Continue stays disabled until a key is saved
  or typed.
- 40px between steps, 24px gutters.

**Loading**

- Branded boot screen: eyebrow `PHONE BIOGRAPHY`, serif `Phone Biography`,
  a 2px brass `CircularProgressIndicator`, and `Preparing tonight's entry`
  in `bodySmall`. Wrapped in `AppSystemBars`.

**System bars**

- `MaterialApp.builder` wraps the navigator in `AppSystemBars`, so every
  route has light status/navigation icons and the page colour, including
  routes without an app bar. Existing per-route wrapping may be removed.
- Edge-to-edge behaviour on Android 15+ is accepted; verification checks
  light icons, not an exact nav-bar fill.

### Motion

- Tone selection: 140ms `easeOut` background/text colour.
- Page transitions stay native Material.
- No card entrance animation, parallax, or glow.
- If `MediaQuery.disableAnimations` is true, selection changes instantly.

### Accessibility

- Text contrast ≥ 4.5:1 on its actual background; outlines ≥ 3:1.
- All interactive targets ≥ 48×48 logical pixels. The gear and back controls
  use 48×48 tap targets; tone segments are 44 high inside a control with 4px
  padding, giving a 52px outer target.
- Titles are semantics headers; back and gear have tooltips; tone segments
  expose selected state; status dots are decorative.
- Layout scrolls under large text; no ellipsized headings except archive
  rows and the card's own fixed design.
- Focus remains visible through the Material focus overlay; the accent focus
  border is used on fields.

## Test and verification plan

Automated:

- Update `test/ui/app_theme_test.dart` for the typography theme, new tokens,
  and contrast of `danger`.
- Extend the source guard to every file under `lib/ui/` (no `Colors.white`,
  `Colors.black`, or `Brightness.light`).
- Add `test/ui/app_chrome_test.dart` for header/section/tone/status widgets.
- Add a story-layout test proving the action buttons are not inside the
  card's scaling `FittedBox`.
- Add a day-label test for valid and malformed `dayKey`s.
- Update existing page tests to pump `theme: AppTheme.dark` and to scroll to
  the voice controls now that the page scrolls.
- Full suite and `flutter analyze` clean.

Device (emulator-5554, debug APK):

- Story: page `#1B1B1D`, card `#111527`, card frame `#3A4058` on all four
  edges, brass `#E6B85C` primary action, card centred with equal side
  margins, bottom bar surface visible.
- Settings: page `#1B1B1D`, field `#2C2C30`, brass action, no navy, archive
  row text present.
- Reinstall must keep the saved key and story; `sk-or-v1` absent from
  SharedPreferences and logcat.
- Onboarding is verified by widget tests; the real key is not cleared.
- Release APK remains environment-blocked; do not claim one.

## Risks and trade-offs

- Two bundled families add roughly 1 MB to the APK. Accepted for a stable
  identity; the card's Roboto is unchanged.
- Static font instances are generated once with `fontTools` and committed, so
  normal builds need no font tooling. OFL licences ship beside the fonts.
- Replacing stock app bars means system-bar styling moves to the app shell;
  this is handled centrally.
- More vertical space is used, so the story page scrolls on short screens.
  This is deliberate: normal-sized controls beat a shrunken page.
- Existing widget tests that assumed a single non-scrolling story page need
  to scroll before tapping voice controls. The assertions stay the same.

## What is left to the builder

- Exact font instance generation commands and file names.
- Exact card width cap (proposed 360) and shadow values.
- Exact English day-label formats.
- Whether `danger` is introduced as a token or kept local to Settings.
- The precise `Semantics` wrappers and reduced-motion check.
- Test-by-test updates required by the new scroll layout.
