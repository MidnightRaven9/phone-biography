# Literary Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the stock Material chrome with a warm, editorial "literary keepsake" design across Story, Settings, Onboarding, and Loading, without changing the navy story card or the exported PNG.

**Architecture:** Bundle Newsreader (display) and Inter (UI) as static fonts, extend `AppTheme` with an editorial type scale and two tokens, add shared chrome widgets, then rebuild each screen around a fixed header, a scrolling body, and — on the story screen — a fixed bottom action bar. `StoryCard` is never edited; the preview is isolated with Roboto at the call site.

**Tech Stack:** Flutter/Dart, Material, `fontTools` as a one-time asset-generation step only, `adb` + ffmpeg + Python for device verification.

**Spec:** `docs/superpowers/specs/2026-12-02-literary-redesign-design.md`

## Global Constraints

- Every exact string in the spec's constraint list must remain present verbatim. The full list is in the spec under **Constraints**; the most test-critical are `Tonight`, `Welcome`, `Usage access`, `Open usage settings`, `Battery reliability`, `Voice`, `Story service`, `API key saved`, `No API key saved`, `OpenRouter API key`, `Save key`, `Remove key`, `Past stories`, `Continue`, `Save`, `Share`, `Try again`, `Rewrite in this voice`.
- Palette stays: page `#1B1B1D`, surface `#232326`, elevated `#2C2C30`, divider `#3A3A3F`, outline `#7C7C84`, cardEdge `#3A4058`, ink `#F3F1EA`, muted `#A9A9A2`, accent `#E6B85C`. New: danger `#E0A79C`, shadow `#66000000`.
- The story card keeps `#111527` / `#F7F4EC` / `#B7BDD2` / `#F2C879` and Roboto. Do not edit `lib/share/story_card.dart` or `renderStoryCard`.
- No new runtime dependencies; no network font fetch. Fonts are committed assets.
- No light theme, no new screens, no navigation model change.
- Do not merge, push, or publish. Do not touch unrelated untracked files.
- Release APK assembly is environment-blocked; never claim one.
- `flutter analyze` must be clean and the full suite must pass before the final report.

## Review Focus

1. **Small screens and large text.** A narrow phone or a large `textScaleFactor` must not overflow; the page scrolls and the bottom actions stay reachable. Pinned in Task 3 (320×480), Task 4 (keyboard), Task 5 (long onboarding).
2. **Card font leak.** The preview must render Roboto, not Inter/Newsreader, or the on-screen card stops matching the exported PNG. Pinned in Task 3.
3. **Missing font assets.** A missing TTF silently falls back to Roboto. Pinned in Task 1 (files exist, pubspec declares them).
4. **Long archive titles.** Past-story titles can be long; rows must ellipsize, not overflow. Pinned in Task 4.
5. **System bars on app-bar-less routes.** Light icons must survive the removal of every `AppBar`. Pinned in Task 5 and checked on device in Task 6.
6. **Keyboard over the key field.** Settings and onboarding must scroll the focused field and their actions above the keyboard. Pinned in Task 4 and Task 5.

---

## File Structure

**Create**
- `assets/fonts/Newsreader-{Regular,Medium,SemiBold}.ttf`
- `assets/fonts/Inter-{Regular,Medium,SemiBold}.ttf`
- `assets/fonts/OFL-Newsreader.txt`, `assets/fonts/OFL-Inter.txt`
- `lib/ui/app_chrome.dart` — `AppPageHeader`, `SectionLabel`, `StatusLine`, `Hairline`
- `lib/ui/tone_selector.dart` — shared `ToneSelector`
- `lib/ui/day_label.dart` — English date labels, no `intl`
- `lib/ui/loading_page.dart` — branded boot screen
- `test/ui/app_chrome_test.dart`
- `test/ui/day_label_test.dart`
- `test/ui/loading_page_test.dart`

**Modify**
- `pubspec.yaml`
- `lib/ui/app_theme.dart`
- `lib/ui/story_page.dart`
- `lib/ui/settings_page.dart`
- `lib/ui/onboarding_page.dart`
- `lib/main.dart`
- `test/ui/app_theme_test.dart`
- `test/ui/story_page_test.dart`
- `test/ui/app_navigation_test.dart` only if a test needs the dark theme wrapper

**Do not modify**
- `lib/share/story_card.dart`
- `lib/domain/*`, `lib/data/*`, `lib/llm/*`, `lib/share/card_sharer.dart`, native code

---

## Setup

- [ ] Commit the approved spec and this plan.

```bash
git add docs/superpowers/specs/2026-12-02-literary-redesign-design.md docs/superpowers/plans/2026-12-02-literary-redesign.md
git commit -m "docs: specify the literary redesign"
```

- [ ] Create the plan ledger with the first line `# SDD ledger — plan: docs/superpowers/plans/2026-12-02-literary-redesign.md`. Use the execution skill's workspace script if it is available; otherwise create `.superpowers/sdd/2026-12-02-literary-redesign/progress.md`.

---

### Task 1: Bundle the typefaces and build the editorial theme

**Files:**
- Create: `assets/fonts/*.ttf`, `assets/fonts/OFL-*.txt`
- Modify: `pubspec.yaml`, `lib/ui/app_theme.dart`
- Test: `test/ui/app_theme_test.dart`

**Interfaces:**
- Produces: `AppTheme.displayFont == 'Newsreader'`, `AppTheme.uiFont == 'Inter'`, `AppTheme.danger` (`#E0A79C`), `AppTheme.shadow` (`#66000000`), and a `ThemeData.textTheme` where `displaySmall`/`headlineSmall` are Newsreader and the body/label roles are Inter.
- Produces: `class AppType` with `static const TextStyle eyebrow`, `section`, `micro` (sizes/tracking from the spec).

- [ ] **Step 1: Add the failing typography and asset tests**

Append to `test/ui/app_theme_test.dart`:

```dart
test('bundled typefaces are declared and present on disk', () {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  for (final family in <String>['Newsreader', 'Inter']) {
    expect(pubspec, contains('family: $family'), reason: family);
  }
  for (final name in <String>[
    'Newsreader-Regular.ttf',
    'Newsreader-Medium.ttf',
    'Newsreader-SemiBold.ttf',
    'Inter-Regular.ttf',
    'Inter-Medium.ttf',
    'Inter-SemiBold.ttf',
  ]) {
    final file = File('assets/fonts/$name');
    expect(file.existsSync(), isTrue, reason: name);
    expect(file.lengthSync(), greaterThan(10000), reason: name);
  }
});

test('theme uses the editorial type scale', () {
  final text = AppTheme.dark.textTheme;
  expect(text.displaySmall!.fontFamily, AppTheme.displayFont);
  expect(text.headlineSmall!.fontFamily, AppTheme.displayFont);
  expect(text.bodyMedium!.fontFamily, AppTheme.uiFont);
  expect(text.labelLarge!.fontFamily, AppTheme.uiFont);
  expect(text.displaySmall!.fontSize, 34);
  expect(text.headlineSmall!.fontSize, 28);
  expect(text.bodyMedium!.fontSize, 15);
  expect(text.labelLarge!.fontWeight, FontWeight.w600);
});

test('danger is readable and shadow is translucent', () {
  expect(contrast(AppTheme.danger, AppTheme.page), greaterThanOrEqualTo(4.5));
  expect(AppTheme.shadow.a, closeTo(0.4, 0.01));
});

test('ui code does not hardcode light surfaces', () {
  final files = Directory('lib/ui')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'));
  expect(files, isNotEmpty);
  for (final file in files) {
    final source = file.readAsStringSync();
    expect(source, isNot(contains('Colors.white')), reason: file.path);
    expect(source, isNot(contains('Colors.black')), reason: file.path);
    expect(source, isNot(contains('Brightness.light')), reason: file.path);
  }
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/ui/app_theme_test.dart`
Expected: FAIL — the font files are missing, the families are not declared, and the new tokens do not exist.

- [ ] **Step 3: Generate and commit the static font instances**

Run from the repo root. This is a one-time asset generation; normal builds do not need `fontTools`.

```bash
FD=/data/user/0/ai.antigem/files/usr/tmp/opencode/font-build
rm -rf "$FD" && mkdir -p "$FD" assets/fonts
curl -sL --max-time 60 -o "$FD/Newsreader-VF.ttf" \
  'https://raw.githubusercontent.com/google/fonts/main/ofl/newsreader/Newsreader%5Bopsz,wght%5D.ttf'
curl -sL --max-time 60 -o "$FD/Inter-VF.ttf" \
  'https://raw.githubusercontent.com/google/fonts/main/ofl/inter/Inter%5Bopsz,wght%5D.ttf'
python3 -m pip install --quiet --target "$FD/pylib" fonttools
for w in 400 500 600; do
  case $w in
    400) name=Regular ;;
    500) name=Medium ;;
    600) name=SemiBold ;;
  esac
  PYTHONPATH="$FD/pylib" python3 -m fontTools.varLib.instancer \
    "$FD/Newsreader-VF.ttf" wght=$w opsz=32 \
    --output="assets/fonts/Newsreader-$name.ttf"
  PYTHONPATH="$FD/pylib" python3 -m fontTools.varLib.instancer \
    "$FD/Inter-VF.ttf" wght=$w opsz=14 \
    --output="assets/fonts/Inter-$name.ttf"
done
curl -sL --max-time 60 -o assets/fonts/OFL-Newsreader.txt \
  'https://raw.githubusercontent.com/google/fonts/main/ofl/newsreader/OFL.txt'
curl -sL --max-time 60 -o assets/fonts/OFL-Inter.txt \
  'https://raw.githubusercontent.com/google/fonts/main/ofl/inter/OFL.txt'
```

- [ ] **Step 4: Declare the families in `pubspec.yaml`**

Under `flutter:`, keep `uses-material-design: true` and add:

```yaml
  fonts:
    - family: Newsreader
      fonts:
        - asset: assets/fonts/Newsreader-Regular.ttf
          weight: 400
        - asset: assets/fonts/Newsreader-Medium.ttf
          weight: 500
        - asset: assets/fonts/Newsreader-SemiBold.ttf
          weight: 600
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter-Regular.ttf
          weight: 400
        - asset: assets/fonts/Inter-Medium.ttf
          weight: 500
        - asset: assets/fonts/Inter-SemiBold.ttf
          weight: 600
```

- [ ] **Step 5: Implement the tokens and type scale in `lib/ui/app_theme.dart`**

Add the four `static const` values, then build the text theme from `ThemeData.dark().textTheme.apply(fontFamily: uiFont, bodyColor: ink, displayColor: ink)` and `copyWith` these roles:

| Role | Family / weight | Size / height multiplier | Tracking | Colour |
| --- | --- | --- | --- | --- |
| `displaySmall` | Newsreader 500 | 34 / 1.176 | −0.4 | ink |
| `headlineSmall` | Newsreader 500 | 28 / 1.214 | −0.2 | ink |
| `bodyLarge` | Inter 400 | 16 / 1.5 | 0 | ink |
| `bodyMedium` | Inter 400 | 15 / 1.533 | 0 | ink |
| `bodySmall` | Inter 400 | 13 / 1.538 | 0 | muted |
| `labelLarge` | Inter 600 | 14 / 1.429 | 0.1 | ink |
| `labelMedium` | Inter 600 | 12 / 1.333 | 1.0 | ink |
| `labelSmall` | Inter 600 | 11 / 1.273 | 2.0 | muted |

Add `AppType` beside `AppTheme` with `eyebrow` (the `labelSmall` recipe), `section` (the `labelMedium` recipe, ink), and `micro` (Inter 500, 11 / 1.455, tracking 0.6, muted). Set `textTheme` and `primaryTextTheme` on the returned `ThemeData`.

Keep the existing button, chip, input, popup, and system-bar themes working; do not delete values the existing tests assert.

- [ ] **Step 6: Run the focused tests**

Run: `flutter test test/ui/app_theme_test.dart`
Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add assets/fonts pubspec.yaml lib/ui/app_theme.dart test/ui/app_theme_test.dart
git commit -m "feat(ui): bundle the literary typefaces and type scale"
```

---

### Task 2: Add the shared chrome widgets and date labels

**Files:**
- Create: `lib/ui/app_chrome.dart`, `lib/ui/tone_selector.dart`, `lib/ui/day_label.dart`
- Test: `test/ui/app_chrome_test.dart`, `test/ui/day_label_test.dart`

**Interfaces:**
- Consumes: `AppTheme`, `AppType`, `Tone`.
- Produces:
  - `AppPageHeader({required String eyebrow, required String title, String? subtitle, Widget? leading, Widget? trailing, Key? key})`
  - `SectionLabel({required String label, Key? key})`
  - `StatusLine({required String text, required bool active, Key? key})`
  - `Hairline({Key? key})`
  - `ToneSelector({required Tone value, required ValueChanged<Tone> onChanged, Key? key})`
  - `String longDayLabel(String dayKey)` → `Tuesday, 1 December`
  - `String shortDayLabel(String dayKey)` → `1 December 2026`
  - Both date helpers return `dayKey` unchanged when it is not `yyyy-MM-dd`.

- [ ] **Step 1: Write the failing widget and date tests**

`test/ui/day_label_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/ui/day_label.dart';

void main() {
  test('formats a valid local day key', () {
    expect(longDayLabel('2026-12-01'), 'Tuesday, 1 December');
    expect(shortDayLabel('2026-12-01'), '1 December 2026');
  });

  test('falls back to the raw key when parsing fails', () {
    expect(longDayLabel('not-a-day'), 'not-a-day');
    expect(shortDayLabel(''), '');
  });
}
```

`test/ui/app_chrome_test.dart`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/ui/app_chrome.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/tone_selector.dart';

void main() {
  testWidgets('header shows the eyebrow, serif title and subtitle', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: AppPageHeader(
            eyebrow: 'PHONE BIOGRAPHY',
            title: 'Tonight',
            subtitle: 'Tuesday, 1 December',
          ),
        ),
      ),
    );
    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text('Tonight'), findsOneWidget);
    expect(find.text('Tuesday, 1 December'), findsOneWidget);
    final title = tester.widget<Text>(find.text('Tonight'));
    expect(title.style!.fontFamily, 'Newsreader');
  });

  testWidgets('header leading and trailing are tappable', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: AppPageHeader(
            eyebrow: 'PHONE BIOGRAPHY',
            title: 'Settings',
            leading: TextButton(
              onPressed: () => taps++,
              child: const Text('Back'),
            ),
            trailing: IconButton(
              tooltip: 'Settings',
              onPressed: () => taps++,
              icon: const Icon(Icons.settings_outlined),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Back'));
    await tester.tap(find.byTooltip('Settings'));
    expect(taps, 2);
  });

  testWidgets('status line reports its state in the text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: Column(children: [
            StatusLine(text: 'API key saved', active: true),
            StatusLine(text: 'No API key saved', active: false),
          ]),
        ),
      ),
    );
    expect(find.text('API key saved'), findsOneWidget);
    expect(find.text('No API key saved'), findsOneWidget);
  });

  testWidgets('tone selector changes the selected voice', (tester) async {
    var value = Tone.honest;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ToneSelector(
            value: value,
            onChanged: (next) => value = next,
          ),
        ),
      ),
    );
    await tester.tap(find.text('funny'));
    await tester.pumpAndSettle();
    expect(value, Tone.funny);
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/ui/day_label_test.dart test/ui/app_chrome_test.dart`
Expected: FAIL — the files do not exist.

- [ ] **Step 3: Implement `day_label.dart`**

Use const English weekday/month lists and `DateTime.tryParse`. Format with no leading zero. Do not add `intl`.

- [ ] **Step 4: Implement `app_chrome.dart`**

- `AppPageHeader`: outer padding `EdgeInsets.fromLTRB(24, 20, 24, 16)`; optional leading above the text; a `Row` holding an `Expanded` text column and optional trailing; eyebrow `AppType.eyebrow`, title `textTheme.displaySmall` inside `Semantics(header: true)`, optional subtitle `textTheme.bodySmall`; a full-width `Hairline` after the padding.
- `SectionLabel`: `Row` with a 4×4 accent rounded square, 8 gap, label in `AppType.section`; no divider.
- `StatusLine`: `ExcludeSemantics` 7×7 dot (`accent` when active, `outline` when not) + 8 gap + `Expanded(Text(text, style: bodyMedium))`.
- `Hairline`: 1px `Container` in `AppTheme.divider`.

- [ ] **Step 5: Implement `tone_selector.dart`**

A `surface` container with a 1px `divider` border, radius 14, 4px padding, and four `Expanded` segments. Each segment is a `Semantics(button: true, selected: ...)` wrapping an `InkWell` and an `AnimatedContainer` (140ms, zero when `MediaQuery.disableAnimations`), 44px high, radius 10, brass fill when selected, `page` label when selected, `muted` otherwise. Use `textTheme.labelLarge` at 13px and `FittedBox(scaleDown)` around the label.

- [ ] **Step 6: Run the focused tests**

Run: `flutter test test/ui/day_label_test.dart test/ui/app_chrome_test.dart`
Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/ui/app_chrome.dart lib/ui/tone_selector.dart lib/ui/day_label.dart test/ui/app_chrome_test.dart test/ui/day_label_test.dart
git commit -m "feat(ui): add the shared editorial chrome"
```

---

### Task 3: Rebuild the story page

**Files:**
- Modify: `lib/ui/story_page.dart`
- Test: `test/ui/story_page_test.dart`, `test/ui/app_theme_test.dart`

**Interfaces:**
- Consumes: `AppPageHeader`, `Hairline`, `SectionLabel`, `ToneSelector`, `AppTheme`, `story`.
- Produces: the same `StoryPage` constructor and callbacks; no public API change.

- [ ] **Step 1: Update the failing story tests**

In `test/ui/story_page_test.dart`, import `package:phone_biography/ui/app_theme.dart`, add `theme: AppTheme.dark` to every direct `MaterialApp`, and add:

```dart
testWidgets('story page keeps actions outside the scaled card', (tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: StoryPage(
        story: sampleStory(),
        onRetry: () async {},
        onSave: () async {},
        onShare: () async {},
      ),
    ),
  );
  await tester.pumpAndSettle();

  expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
  expect(find.text('Tonight'), findsOneWidget);
  expect(find.text('Save'), findsOneWidget);
  expect(find.text('Share'), findsOneWidget);
  expect(
    find.ancestor(of: find.text('Save'), matching: find.byType(FittedBox)),
    findsNothing,
  );
  expect(
    find.ancestor(of: find.byType(StoryCard), matching: find.byType(FittedBox)),
    findsOneWidget,
  );

  final cardDefaults = tester.widgetList<DefaultTextStyle>(
    find.ancestor(
      of: find.byType(StoryCard),
      matching: find.byType(DefaultTextStyle),
    ),
  );
  expect(
    cardDefaults.any((style) => style.style.fontFamily == 'Roboto'),
    isTrue,
  );
});

testWidgets('story page fits a narrow phone without overflow', (tester) async {
  tester.view.physicalSize = const Size(320, 480);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: StoryPage(
        story: sampleStory(),
        onRetry: () async {},
        onSave: () async {},
        onShare: () async {},
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expect(find.text('Save'), findsOneWidget);
  expect(find.text('Share'), findsOneWidget);
});
```

In the existing voice test, scroll before tapping:

```dart
await tester.scrollUntilVisible(
  find.text('Rewrite in this voice'),
  200,
  scrollable: find.byType(Scrollable).first,
);
await tester.tap(find.text('funny'));
await tester.pumpAndSettle();
await tester.tap(find.text('Rewrite in this voice'));
await tester.pumpAndSettle();
```

In `test/ui/app_theme_test.dart`, change the card-edge test to select the foreground decoration rather than assuming it is first:

```dart
final frames = tester.widgetList<DecoratedBox>(
  find.ancestor(of: find.byType(StoryCard), matching: find.byType(DecoratedBox)),
);
final frame = frames.firstWhere(
  (decorated) => decorated.position == DecorationPosition.foreground,
);
final border = (frame.decoration as BoxDecoration).border! as Border;
expect(border.top.color, AppTheme.cardEdge);
expect(border.top.width, 1);
```

- [ ] **Step 2: Run the story tests to verify they fail**

Run: `flutter test test/ui/story_page_test.dart test/ui/app_theme_test.dart`
Expected: FAIL — the old `AppBar`/`FittedBox` layout has no editorial header, no Roboto wrapper, and no scroll target.

- [ ] **Step 3: Rebuild `StoryPage`**

Structure:

```text
Scaffold
  body: SafeArea(
    child: Column(
      children: [
        AppPageHeader(
          eyebrow: 'PHONE BIOGRAPHY',
          title: 'Tonight',
          subtitle: story == null
              ? 'The day, as told by your phone.'
              : longDayLabel(story.dayKey),
          trailing: gear IconButton(tooltip: 'Settings'),
        ),
        Expanded(
          child: story == null
              ? _emptyState()
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(24, 24, 24, 32),
                  child: Column(
                    children: [
                      _preview(story),
                      24,
                      _voicePanel(),
                    ],
                  ),
                ),
        ),
      ],
    ),
  )
  bottomNavigationBar: story == null ? null : _actionBar(),
```

- `_preview`: `LayoutBuilder` → `width = min(constraints.maxWidth, 360)`, height `width * 640 / 360`; `Center` → `DecoratedBox` with the soft `AppTheme.shadow` → `DecoratedBox(position: foreground, border: cardEdge 1)` → `DefaultTextStyle(style: TextStyle(fontFamily: 'Roboto'))` → `SizedBox(width, height, child: FittedBox(fit: BoxFit.contain, child: StoryCard(story)))`.
- `_voicePanel`: `Container` on `surface`, radius 14, 1px `divider`, padding 16; `SectionLabel('Narrator voice')`, `ToneSelector`, 16 gap, full-width `OutlinedButton.icon(Icons.autorenew_rounded, 'Rewrite in this voice')`, `AppType.micro` line `Rewrites tonight's entry in the new voice.`
- `_actionBar`: `SafeArea(top: false)` → `Container` on `surface`, top 1px `divider`, padding `EdgeInsets.fromLTRB(24, 12, 24, 12)` → `Row` with `Expanded(FilledButton.icon(... 'Save', Icons.download_rounded))`, 12 gap, `Expanded(OutlinedButton.icon(... 'Share', Icons.ios_share_rounded))`. While `_busy`, show a 16px `CircularProgressIndicator(strokeWidth: 2)` above the row and disable both.
- `_emptyState`: `LayoutBuilder` → `SingleChildScrollView` → `ConstrainedBox(minHeight: constraints.maxHeight)` → `Center` → padding 24 → `Icons.auto_stories_outlined` in `muted`, serif `No story for tonight` via `headlineSmall`, body copy, filled `Try again`. It scrolls under large text instead of clipping.
- Remove the `AppBar` entirely. Keep the `_run` busy guard and all callbacks.

- [ ] **Step 4: Run the focused tests to verify they pass**

Run: `flutter test test/ui/story_page_test.dart test/ui/app_theme_test.dart`
Expected: PASS.

- [ ] **Step 5: Run the full suite**

Run: `flutter test --reporter compact`
Expected: PASS (all existing tests, with any remaining direct `MaterialApp` pumps updated to `theme: AppTheme.dark`).

- [ ] **Step 6: Commit**

```bash
git add lib/ui/story_page.dart test/ui/story_page_test.dart test/ui/app_theme_test.dart
git commit -m "feat(ui): rebuild the story page as an editorial reading view"
```

---

### Task 4: Rebuild Settings

**Files:**
- Modify: `lib/ui/settings_page.dart`
- Test: `test/ui/story_page_test.dart`, `test/ui/app_navigation_test.dart` only if needed

**Interfaces:**
- Consumes: `AppPageHeader`, `SectionLabel`, `StatusLine`, `Hairline`, `ToneSelector`, `shortDayLabel`, `AppTheme`.
- Produces: the same `SettingsPage` constructor and callbacks.

- [ ] **Step 1: Add the failing settings tests**

Add to `test/ui/story_page_test.dart`:

```dart
testWidgets('settings shows sections and a readable archive row', (tester) async {
  final prefs = await SharedPreferences.getInstance();
  await StoryArchive(prefs).save(
    Story(
      dayKey: '2026-12-01',
      tone: Tone.funny,
      title: 'A very long title that should be clipped before it ever reaches the edge of the row',
      body: 'one two three',
      createdAt: DateTime(2026, 12, 1, 22),
    ),
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: SettingsPage(
        settings: SettingsStore(prefs),
        archive: StoryArchive(prefs),
        credentials: ApiCredentialStore(store: InMemorySecureStore()),
        hasUsageAccess: () async => true,
        openUsageSettings: () async {},
        openBatteryOptimizationSettings: () async {},
        onApiKeyRemoved: () async {},
      ),
    ),
  );
  await tester.pumpAndSettle();

  expect(find.text('Usage access'), findsOneWidget);
  expect(find.text('Voice'), findsOneWidget);
  expect(find.text('Story service'), findsOneWidget);
  await tester.scrollUntilVisible(
    find.text('Past stories'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  expect(find.text('Past stories'), findsOneWidget);
  expect(find.textContaining('A very long title'), findsOneWidget);
  expect(find.textContaining('1 December 2026 · funny · 3 words'), findsOneWidget);
  expect(tester.takeException(), isNull);
});

testWidgets('settings scrolls the key field and actions above the keyboard', (tester) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: SettingsPage(
        settings: SettingsStore(prefs),
        archive: StoryArchive(prefs),
        credentials: ApiCredentialStore(store: InMemorySecureStore()),
        hasUsageAccess: () async => true,
        openUsageSettings: () async {},
        openBatteryOptimizationSettings: () async {},
        onApiKeyRemoved: () async {},
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.scrollUntilVisible(
    find.byType(TextField),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.enterText(find.byType(TextField), 'sk-test');
  await tester.pump();
  await tester.scrollUntilVisible(
    find.text('Save key'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  expect(find.text('Save key'), findsOneWidget);
  expect(tester.takeException(), isNull);
});
```

Keep the existing `settings replaces and removes the API key` test; add `theme: AppTheme.dark` and keep its scroll calls. Add `import 'package:phone_biography/domain/story.dart';` to `test/ui/story_page_test.dart` for the constructed `Story`, and import `app_theme.dart`.

- [ ] **Step 2: Run the settings tests to verify they fail**

Run: `flutter test test/ui/story_page_test.dart --plain-name "settings"`
Expected: FAIL — the old page has no formatted archive rows and no editorial sections.

- [ ] **Step 3: Rebuild `SettingsPage`**

- Fixed `AppPageHeader` with a `Back` `TextButton.icon` (`arrow_back_rounded`, tooltip `Back`, `Navigator.maybePop`), eyebrow `PHONE BIOGRAPHY`, title `Settings`.
- `Expanded(ListView(padding: EdgeInsets.fromLTRB(24, 24, 24, 40)))`.
- Sections with 40px gaps, no `Divider`:
  - `Usage access` → `StatusLine` (exact On/Off copy) → outlined `Open usage settings` with an open-in-new icon.
  - `Battery` → existing doze copy → outlined `Battery reliability` with a battery icon.
  - `Voice` → `ToneSelector`.
  - `Story service` → `StatusLine` (`API key saved` / `No API key saved`) → `TextField` (key prefix, visibility suffix, no autocorrect/suggestions) → full-width filled `Save key` → `Remove key` text button in `AppTheme.danger` with a delete icon when a key is saved.
  - `Past stories` → if empty, `No saved stories yet.`; otherwise a `Column` of rows separated by `Hairline`. Row: title in `bodyLarge` with `maxLines: 1, overflow: ellipsis` (fallback `longDayLabel(story.dayKey)`), subtitle `'${shortDayLabel(story.dayKey)} · ${story.tone.label} · ${story.wordCount} words'` in `bodySmall`.
- Keep every callback, busy guard, and async load exactly as today.

- [ ] **Step 4: Run the focused tests to verify they pass**

Run: `flutter test test/ui/story_page_test.dart --plain-name "settings"`
Expected: PASS.

- [ ] **Step 5: Run the navigation tests**

Run: `flutter test test/ui/app_navigation_test.dart test/smoke_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/ui/settings_page.dart test/ui/story_page_test.dart test/ui/app_navigation_test.dart
git commit -m "feat(ui): rebuild settings as a readable editorial page"
```

---

### Task 5: Rebuild Onboarding, add the branded loading page, and apply system bars globally

**Files:**
- Modify: `lib/ui/onboarding_page.dart`, `lib/main.dart`
- Create: `lib/ui/loading_page.dart`
- Test: `test/ui/story_page_test.dart`, `test/ui/loading_page_test.dart`

**Interfaces:**
- Consumes: `AppPageHeader`, `SectionLabel`, `ToneSelector`, `AppTheme`.
- Produces: `class LoadingPage extends StatelessWidget` with a `const LoadingPage({super.key})` constructor.
- Produces: `MaterialApp.builder` applies `AppSystemBars` to every route.

- [ ] **Step 1: Add the failing onboarding and loading tests**

Extend the existing onboarding test in `test/ui/story_page_test.dart`:

```dart
expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
expect(find.text('Welcome'), findsOneWidget);
expect(find.text('01'), findsOneWidget);
expect(find.text('02'), findsOneWidget);
expect(find.text('03'), findsOneWidget);
expect(find.text('Usage access'), findsOneWidget);
expect(find.text('Voice'), findsOneWidget);
expect(find.text('Story service'), findsOneWidget);
expect(find.textContaining('Writing happens online.'), findsOneWidget);
```

Keep the exact privacy-paragraph assertion and the `Continue` enable/tap flow.

`test/ui/loading_page_test.dart`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/loading_page.dart';

void main() {
  testWidgets('loading page is branded and keeps light system icons', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const LoadingPage()),
    );
    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text('Phone Biography'), findsOneWidget);
    expect(find.text("Preparing tonight's entry"), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(region.value.statusBarIconBrightness, Brightness.light);
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/ui/story_page_test.dart --plain-name "onboarding" test/ui/loading_page_test.dart`
Expected: FAIL — the onboarding page has no numbered steps and `LoadingPage` does not exist.

- [ ] **Step 3: Rebuild `OnboardingPage`**

- `SafeArea` → `SingleChildScrollView` with no horizontal padding.
- `AppPageHeader(eyebrow: 'PHONE BIOGRAPHY', title: 'Welcome')`; then the existing intro paragraph as `bodyLarge`, 24px below.
- Three 40px-separated steps. Each step header is a `Row`: index (`01`, `02`, `03`) in `AppType.eyebrow` with `accent`, 10 gap, exact label in `textTheme.titleMedium`.
  - Step 1: existing usage explanation + outlined `Open usage settings`.
  - Step 2: `ToneSelector`.
  - Step 3: the exact privacy paragraph as one `Text`, key `TextField`, full-width filled `Continue` with `arrow_forward_rounded`.
- Wrap content in `Padding(EdgeInsets.fromLTRB(24, 0, 24, 40))` after the header.
- Keep the load, save-tone, open-usage, and finish logic unchanged.

- [ ] **Step 4: Add `LoadingPage` and wire it into `main.dart`**

```dart
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) => AppSystemBars(
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('PHONE BIOGRAPHY', style: AppType.eyebrow),
                  const SizedBox(height: 12),
                  Text('Phone Biography', style: Theme.of(context).textTheme.displaySmall),
                  const SizedBox(height: 28),
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: 16),
                  Text("Preparing tonight's entry", style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      );
}
```

In `main.dart`, replace the inline loading scaffold with `const LoadingPage()`, and add:

```dart
builder: (context, child) => AppSystemBars(
  child: child ?? const SizedBox.shrink(),
),
```

to `MaterialApp`. Keep `theme: AppTheme.dark`.

- [ ] **Step 5: Run the focused tests**

Run: `flutter test test/ui/story_page_test.dart test/ui/loading_page_test.dart test/smoke_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/ui/onboarding_page.dart lib/ui/loading_page.dart lib/main.dart test/ui/story_page_test.dart test/ui/loading_page_test.dart
git commit -m "feat(ui): rebuild onboarding and brand the loading screen"
```

---

### Task 6: Full verification and device check

**Files:**
- Modify: `.superpowers/sdd/2026-12-02-literary-redesign/progress.md`
- Code only if verification finds a defect

- [ ] **Step 1: Run static analysis and the full suite**

```bash
flutter analyze
flutter test --reporter compact
```

Expected: `No issues found!` and all tests passing. Record the exact count.

- [ ] **Step 2: Build and install the debug APK**

Use the existing `local.properties` workaround; the trailing newline is required.

```bash
LP=/data/user/0/ai.antigem/files/usr/tmp/opencode/android-local.properties.diag-backup
cp "$LP" android/local.properties
printf '\ncmake.dir=/data/user/0/ai.antigem/files/usr\n' >> android/local.properties
ANDROID_HOME=/data/user/0/ai.antigem/files/home/android-sdk \
  /data/user/0/ai.antigem/files/home/flutter/bin/flutter build apk --debug
rc=$?
cp "$LP" android/local.properties
echo "rc=$rc"
sha256sum android/local.properties
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
```

Expected: `rc=0`, the APK installs, and `local.properties` restores to
`c72e41606b3b582e9ba9dcdaad6d318b521b6873217d6a0787661a1411d00b79`.

- [ ] **Step 3: Capture and sample the story screen**

```bash
adb -s emulator-5554 shell input keyevent 224
adb -s emulator-5554 shell wm dismiss-keyguard
adb -s emulator-5554 shell am start -n com.phonebiography.phone_biography/.MainActivity
sleep 5
adb -s emulator-5554 exec-out screencap -p > /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-story.png
ffmpeg -v error -i /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-story.png \
  -f image2pipe -vcodec ppm - > /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-story.ppm
```

Sample with Python: the page must be `#1B1B1D`, the card `#111527`, the frame `#3A4058` on all four edges, the bottom bar `#232326`, and the primary action `#E6B85C`. The navy bounding box must have equal left/right page margins (within 2px). The old failure was a card whose buttons were inside the scaled `FittedBox`; also confirm the Save and Share labels are normal action size, not tiny.

- [ ] **Step 4: Capture and sample Settings**

Open the gear and screenshot. Use `uiautomator` to find the gear and the action-bar bounds rather than guessing coordinates:

```bash
adb -s emulator-5554 shell uiautomator dump /sdcard/ui.xml
adb -s emulator-5554 pull /sdcard/ui.xml /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-ui.xml
grep -o 'content-desc="Settings"[^>]*bounds="[^"]*"' /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-ui.xml
```

Tap the centre of those bounds, then screenshot and sample: page `#1B1B1D`, field `#2C2C30`, brass action `#E6B85C`, no navy `#111527` anywhere. Confirm the archive row text is present. Use the same dump to confirm the `Save` and `Share` nodes are at least 48dp tall (144 physical pixels at density 3); do not claim button size from colour alone. Light system-bar icons are asserted by the `AppSystemBars` widget test; the device screenshot is for the owner to inspect.

- [ ] **Step 5: Confirm the saved key and story survived**

```bash
adb -s emulator-5554 exec-out run-as com.phonebiography.phone_biography \
  cat shared_prefs/FlutterSharedPreferences.xml \
  > /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-prefs.xml
grep -c "flutter.stories" /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-prefs.xml
grep -c "sk-or-v1" /data/user/0/ai.antigem/files/usr/tmp/opencode/redesign-prefs.xml
adb -s emulator-5554 logcat -d | grep -c "sk-or-v1"
```

Expected: the stories key is present, the key is not in preferences, and logcat reports zero. Do not clear the real key to test onboarding; onboarding is covered by widget tests.

- [ ] **Step 6: Record the result**

Append to the ledger: `Task 6: complete` with the test count, analyze result, measured colors, card margins, and the `local.properties` hash. If verification found a defect, add a failing test, fix it, rerun, and commit with `fix(ui): ...`.

---

## Self-Review

- **Spec coverage:** fonts/type scale/tokens (Task 1), shared header/section/status/tone/date (Task 2), story layout and card isolation (Task 3), settings sections/archive/keyboard (Task 4), onboarding/loading/system bars (Task 5), device verification (Task 6). All spec sections have a task.
- **Step scan:** every task has a failing test, a run, an implementation, a passing run, and a commit. Values are pinned; bodies are left to the implementer.
- **Type consistency:** `ToneSelector` uses `Tone`; `longDayLabel`/`shortDayLabel` are used consistently in Story and Settings; `AppPageHeader` shares one signature across all three screens.
- **Review focus:** each of the six risks has a named test in Task 1, 3, 4, or 5, plus the device check in Task 6.
- **Proportion:** the plan is longer than the spec because it carries exact test names, values, and commands; no implementation body is transcribed except the small `LoadingPage` composition, which the spec fixes.
