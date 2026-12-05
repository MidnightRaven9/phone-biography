# Reopen Past Stories Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let an owner tap any entry under Settings → Past stories and reread it, with Save and Share for that entry.

**Architecture:** Reuse the existing `StoryPage` in a small archive mode instead of building a second reader. Settings wraps each archive row in an `InkWell`, pushes the archive `StoryPage`, and passes per-story Save/Share callbacks supplied by the app shell.

**Tech Stack:** Flutter 3.50.1 / Dart, `material_ui`, existing `StoryArchive`, `StoryCard`, and widget tests.

**Spec:** `docs/superpowers/specs/2026-12-05-reopen-past-stories-design.md`

## Global Constraints

- No archive format, storage-key, or migration change.
- No new dependency.
- Keep existing user-facing labels, including `Past stories`, `No saved stories yet.`, `Save`, `Share`, `Back`, `Tonight`, `Narrator voice`, and `Rewrite in this voice`.
- An archive reader must not show the voice selector, rewrite button, retry action, or settings gear.
- Save and Share from a reopened story must act on that story, never on tonight's story.
- `flutter analyze` stays clean and the full `flutter test` suite passes.
- Screenshots remain real widget output; regenerate any changed screenshot and keep phone screens 1080x2400.
- Do not touch untracked `.superpowers/` or older `docs/superpowers/` plans/specs.

## Review Focus

- Save or Share after reopening an older entry exports that older entry, not tonight's story. Pinned in Task 2.
- Back returns to Settings rather than exiting the app or landing on onboarding. Pinned in Tasks 1 and 2.
- Voice and rewrite controls are absent in archive mode even when callbacks are supplied. Pinned in Task 1.
- A very long archive title stays ellipsized and its row keeps at least a 48dp tall tap target. Pinned in Task 2.
- An empty archive shows `No saved stories yet.` and creates no story row. Pinned in Task 2.

---

### Task 1: Archive mode on `StoryPage`

**Files:**
- Modify: `lib/ui/story_page.dart`
- Test: `test/ui/story_page_test.dart`

**Interfaces:**
- Consumes: existing `Story`, `StoryCard`, `shortDayLabel`, `longDayLabel`, `AppPageHeader`.
- Produces:
  - `StoryPage({required Story? story, Future<void> Function()? onRetry, required Future<void> Function() onSave, required Future<void> Function() onShare, VoidCallback? onSettings, Tone? currentTone, ValueChanged<Tone>? onToneChanged, Future<void> Function()? onRewrite, VoidCallback? onBack, bool fromArchive = false, Key? key})`
  - Archive header: title `shortDayLabel(story.dayKey)`, subtitle `${story.tone.label} · ${story.wordCount} words`.

- [ ] **Step 1: Write the failing archive-mode test**

Add `import 'package:phone_biography/ui/day_label.dart';` to the imports in `test/ui/story_page_test.dart`, then add this test after `a story shows the card preview and save/share actions`:

```dart
testWidgets('a past story opens read-only with back, save and share', (
  tester,
) async {
  final story = sampleStory();
  var backs = 0;
  var saves = 0;
  var shares = 0;

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: StoryPage(
        story: story,
        fromArchive: true,
        onBack: () => backs++,
        onSave: () async {
          saves++;
        },
        onShare: () async {
          shares++;
        },
        onSettings: () {},
        currentTone: Tone.honest,
        onToneChanged: (_) {},
        onRewrite: () async {},
      ),
    ),
  );
  await tester.pumpAndSettle();

  expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
  expect(find.text(shortDayLabel(story.dayKey)), findsOneWidget);
  expect(find.text('Tonight'), findsNothing);
  expect(find.text('Narrator voice'), findsNothing);
  expect(find.text('Rewrite in this voice'), findsNothing);
  expect(find.byTooltip('Settings'), findsNothing);
  expect(find.byType(StoryCard), findsOneWidget);

  await tester.tap(find.text('Back'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Share'));
  await tester.pumpAndSettle();

  expect(backs, 1);
  expect(saves, 1);
  expect(shares, 1);
});
```

- [ ] **Step 2: Run the test and verify it fails**

Run:

```bash
flutter test test/ui/story_page_test.dart --plain-name 'a past story opens read-only with back, save and share'
```

Expected: compile error because `StoryPage` has no `fromArchive` or `onBack` parameter.

- [ ] **Step 3: Implement archive mode in `StoryPage`**

In `lib/ui/story_page.dart`, make `onRetry` optional and add `onBack` and `fromArchive`:

```dart
const StoryPage({
  required this.story,
  this.onRetry,
  required this.onSave,
  required this.onShare,
  this.onSettings,
  this.currentTone,
  this.onToneChanged,
  this.onRewrite,
  this.onBack,
  this.fromArchive = false,
  super.key,
}) : assert(!fromArchive || story != null, 'Archive mode needs a story.');

final Future<void> Function()? onRetry;
final VoidCallback? onBack;
final bool fromArchive;
```

In `build`, compute an archive story local so null-safety flow analysis can promote it, then change the header:

```dart
final archiveStory = widget.fromArchive ? story : null;
final isArchive = archiveStory != null;

AppPageHeader(
  eyebrow: 'PHONE BIOGRAPHY',
  title: archiveStory != null
      ? shortDayLabel(archiveStory.dayKey)
      : 'Tonight',
  subtitle: archiveStory != null
      ? '${archiveStory.tone.label} · ${archiveStory.wordCount} words'
      : story == null
          ? 'The day, as told by your phone.'
          : longDayLabel(story.dayKey),
  leading: widget.onBack == null
      ? null
      : TextButton.icon(
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Back'),
        ),
  trailing: (!isArchive && widget.onSettings != null)
      ? IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: widget.onSettings,
        )
      : null,
),
```

In the story branch, render the voice panel only when `!isArchive`:

```dart
if (!isArchive) _voicePanel(),
```

In `_emptyState`, show the retry button only when a retry callback exists:

```dart
if (widget.onRetry != null)
  FilledButton(
    onPressed: _busy ? null : () => _run(widget.onRetry!),
    child: const Text('Try again'),
  ),
```

Keep Save and Share in the action bar for both modes.

- [ ] **Step 4: Run the archive-mode test and the rest of the page tests**

Run:

```bash
flutter test test/ui/story_page_test.dart
```

Expected: PASS, including the existing empty-state, tone, and layout tests.

- [ ] **Step 5: Commit**

```bash
git add lib/ui/story_page.dart test/ui/story_page_test.dart
git commit -m "feat: add a read-only archive mode to the story page"
```

---

### Task 2: Tappable archive rows and per-story Save/Share

**Files:**
- Modify: `lib/ui/settings_page.dart`
- Modify: `lib/main.dart`
- Modify: `test/ui/story_page_test.dart`
- Modify: `test/ui/app_navigation_test.dart`
- Modify: `tool/screenshots/render_screenshots_test.dart`

**Interfaces:**
- Consumes: `StoryPage.fromArchive`, `onBack`, `StoryArchive.all()`, `renderStoryCard`, `CardSharer`.
- Produces:
  - `SettingsPage({required SettingsStore settings, required StoryArchive archive, required ApiCredentialStore credentials, required Future<bool> Function() hasUsageAccess, required Future<void> Function() openUsageSettings, required Future<void> Function() openBatteryOptimizationSettings, required Future<void> Function() onApiKeyRemoved, required Future<void> Function(Story story) onSaveStory, required Future<void> Function(Story story) onShareStory, Key? key})`
  - App shell helpers `Future<void> _saveStoryFor(Story story)` and `Future<void> _shareStoryFor(Story story)`.

- [ ] **Step 1: Write the failing integration test**

Add this test after the existing `settings refreshes the archive when the app resumes` test in `test/ui/story_page_test.dart`:

```dart
testWidgets('settings opens a past story and its actions use that story', (
  tester,
) async {
  final prefs = await SharedPreferences.getInstance();
  final archive = StoryArchive(prefs);
  await archive.save(
    Story(
      dayKey: '2026-12-01',
      tone: Tone.funny,
      title: 'The older entry',
      body: 'The body that belongs to the older entry.',
      createdAt: DateTime(2026, 12, 1, 22),
    ),
  );
  Story? saved;
  Story? shared;

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: SettingsPage(
        settings: SettingsStore(prefs),
        archive: archive,
        credentials: ApiCredentialStore(store: InMemorySecureStore()),
        hasUsageAccess: () async => true,
        openUsageSettings: () async {},
        openBatteryOptimizationSettings: () async {},
        onApiKeyRemoved: () async {},
        onSaveStory: (value) async {
          saved = value;
        },
        onShareStory: (value) async {
          shared = value;
        },
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.scrollUntilVisible(
    find.text('The older entry'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  final row = find
      .ancestor(
        of: find.text('The older entry'),
        matching: find.byType(InkWell),
      )
      .first;
  expect(tester.getSize(row).height, greaterThanOrEqualTo(48));

  await tester.tap(find.text('The older entry'));
  await tester.pumpAndSettle();

  expect(find.text('1 December 2026'), findsOneWidget);
  expect(find.text('Tonight'), findsNothing);
  expect(find.text('Rewrite in this voice'), findsNothing);
  expect(
    find.descendant(
      of: find.byType(StoryCard),
      matching: find.text('The body that belongs to the older entry.'),
    ),
    findsOneWidget,
  );

  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Share'));
  await tester.pumpAndSettle();
  expect(saved?.dayKey, '2026-12-01');
  expect(shared?.dayKey, '2026-12-01');

  await tester.tap(find.text('Back'));
  await tester.pumpAndSettle();
  expect(find.text('Past stories'), findsOneWidget);
});
```

- [ ] **Step 2: Run the test and verify it fails**

Run:

```bash
flutter test test/ui/story_page_test.dart --plain-name 'settings opens a past story and its actions use that story'
```

Expected: compile error because `SettingsPage` has no `onSaveStory` or `onShareStory` parameter.

- [ ] **Step 3: Implement Settings rows and app wiring**

In `lib/ui/settings_page.dart`, import the story page:

```dart
import 'story_page.dart';
```

Add the required callbacks to the constructor and fields:

```dart
required this.onSaveStory,
required this.onShareStory,

final Future<void> Function(Story story) onSaveStory;
final Future<void> Function(Story story) onShareStory;
```

Add the navigation method:

```dart
Future<void> _openStory(Story story) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (routeContext) => StoryPage(
        story: story,
        fromArchive: true,
        onSave: () => widget.onSaveStory(story),
        onShare: () => widget.onShareStory(story),
        onBack: () {
          Navigator.of(routeContext).maybePop();
        },
      ),
    ),
  );
}
```

Replace `_storyRow` with a tappable row that keeps the existing text and adds a chevron:

```dart
Widget _storyRow(Story story) {
  final textTheme = Theme.of(context).textTheme;
  final title = story.title.trim().isEmpty
      ? longDayLabel(story.dayKey)
      : story.title;
  return Semantics(
    button: true,
    child: InkWell(
      onTap: () => _openStory(story),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: textTheme.bodyLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${shortDayLabel(story.dayKey)} · ${story.tone.label} · '
                    '${story.wordCount} words',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.muted,
            ),
          ],
        ),
      ),
    ),
  );
}
```

In `lib/main.dart`, replace the two action helpers with story-parameterized versions and keep the tonight wrappers:

```dart
Future<void> _saveStoryFor(Story story) async {
  final sharer = _sharer;
  if (sharer == null) return;
  final bytes = await renderStoryCard(story);
  await sharer.saveToGallery(bytes);
}

Future<void> _shareStoryFor(Story story) async {
  final sharer = _sharer;
  if (sharer == null) return;
  final bytes = await renderStoryCard(story);
  await sharer.share(bytes);
}

Future<void> _saveStory() async {
  final story = _story;
  if (story != null) await _saveStoryFor(story);
}

Future<void> _shareStory() async {
  final story = _story;
  if (story != null) await _shareStoryFor(story);
}
```

Pass the new callbacks where `_openSettings` builds `SettingsPage`:

```dart
onSaveStory: _saveStoryFor,
onShareStory: _shareStoryFor,
```

Update every other `SettingsPage(...)` call site with no-op callbacks:

```dart
onSaveStory: (_) async {},
onShareStory: (_) async {},
```

That includes the remaining five constructions in `test/ui/story_page_test.dart`, both in `test/ui/app_navigation_test.dart`, and the renderer in `tool/screenshots/render_screenshots_test.dart`.

In the existing `settings shows sections and a readable archive row` test, add the two no-op callbacks and assert the row target after scrolling to `Past stories`:

```dart
final row = find
    .ancestor(
      of: find.textContaining('A very long title'),
      matching: find.byType(InkWell),
    )
    .first;
expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
```

Leave the existing empty-archive test and its `No saved stories yet.` assertion intact.

- [ ] **Step 4: Run the affected widget tests**

Run:

```bash
flutter test test/ui/story_page_test.dart test/ui/app_navigation_test.dart
```

Expected: PASS, including the new integration test and the long-title target assertion.

- [ ] **Step 5: Run the analyzer**

Run:

```bash
flutter analyze
```

Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add lib/ui/settings_page.dart lib/main.dart test/ui/story_page_test.dart test/ui/app_navigation_test.dart tool/screenshots/render_screenshots_test.dart
git commit -m "feat: reopen past stories from settings"
```

---

### Task 3: Regenerate the changed screenshot and document the feature

**Files:**
- Modify: `docs/screenshots/settings.png`
- Modify: `README.md`
- Modify: `CHANGELOG.md`

**Interfaces:**
- Consumes: the finished Settings row UI and its no-op renderer callbacks.
- Produces: accurate public screenshots and release notes.

- [ ] **Step 1: Update the README feature line**

Replace lines 69–70 of `README.md`:

```markdown
- **A local archive.** Past stories stay on the device and can be reread at any
  time.
```

with:

```markdown
- **A local archive.** Past stories stay on the device; open any entry in
  Settings to reread it, or save and share its card again.
```

- [ ] **Step 2: Add the changelog entry**

Under `## [Unreleased]` in `CHANGELOG.md`, add:

```markdown
### Added

- Past stories can be reopened from Settings, with the same Save and Share
  actions as tonight's entry.
```

- [ ] **Step 3: Regenerate the screenshot suite**

Run:

```bash
flutter test tool/screenshots/render_screenshots_test.dart
```

Expected: PASS. Only `docs/screenshots/settings.png` should change because the archive rows now have chevrons.

- [ ] **Step 4: Verify the regenerated screenshot and the diff**

Run:

```bash
file docs/screenshots/settings.png
git status --short docs/screenshots
git diff --stat
```

Expected: the PNG reports 1080 x 2400; only the settings screenshot is modified; no other screenshot bytes changed.

- [ ] **Step 5: Run the full verification**

Run:

```bash
flutter analyze
flutter test
```

Expected: analyzer clean and all tests pass.

- [ ] **Step 6: Commit**

```bash
git add README.md CHANGELOG.md docs/screenshots/settings.png
git commit -m "docs: note reopening past stories"
```

---

## Final verification after all tasks

Run:

```bash
flutter analyze
flutter test
git status --short
git log --oneline -3
```

Expected: analyzer clean, the full suite passes, only intentionally untracked files remain, and the branch contains the three task commits.
