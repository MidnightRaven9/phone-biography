# Reopen Past Stories Design

**Status:** Approved
**Date:** 2026-12-05

## Intent and why

Stories are already archived locally by day, and Settings lists them under
**Past stories**. The rows are plain text: an owner can see that an entry exists
but cannot open it. Reopening the archive makes the stored stories useful and
makes the README's existing promise — that past stories can be reread — true.

## Goals

- Make each **Past stories** row open that entry in a read-only reader.
- Show the real `StoryCard` for the selected day, the day's date, and working
  **Save** and **Share** actions.
- Return to Settings with the page's **Back** control or the system back action.
- Keep the row a comfortable touch target with a visible chevron.
- Hide editing controls that do not belong on an archived entry: no voice
  selector, no rewrite, no retry, and no settings gear.

## Non-goals

- No deleting, editing, searching, filtering, or starring old stories.
- No new History tab or navigation outside Settings.
- No archive format, storage-key, or migration change.
- No change to nightly generation, notifications, or the card renderer.
- No notification deep links into an old entry.

## Anti-goals

- A tap opens tonight's story, or Save/Share exports a different entry.
- A reopened story can be rewritten by accident.
- The reader duplicates the card preview or action bar instead of reusing them.
- An empty or malformed archive breaks the Settings page.

## Constraints

- Keep the existing dark editorial theme, typography, and user-facing labels.
- `flutter analyze` stays clean and the full test suite passes.
- Screenshots remain real widget output; regenerate any screenshot whose UI
  changes rather than editing a PNG.
- No new dependency.

## Approaches considered

1. **Reuse `StoryPage` in an archive mode; Settings pushes it.** The page
   already owns the real card preview, Save, and Share. The change adds a small
   mode flag and an optional Back control. Least duplication and least risk.
2. **Create a separate `PastStoryPage` and extract shared reader widgets.** More
   separation, but it moves working layout code for a small feature and adds a
   second page to keep visually in sync.
3. **Build a full History screen with its own route.** More room for filters and
   paging, but the user asked to open existing rows, not to redesign archive
   navigation.

**Chosen: approach 1.** It keeps the existing archive list as the entry point
and makes the archive reader the same reading experience as tonight's story.

## Decided details

- `StoryPage` gains `fromArchive` (default `false`) and optional `onBack` and
  `onRetry` members.
- In archive mode the header title is `shortDayLabel(story.dayKey)` and the
  subtitle is `${story.tone.label} · ${story.wordCount} words`. The Back control
  and header leading slot are shown. The settings gear and voice panel are
  hidden even if their callbacks are supplied.
- Save and Share remain available and use the selected story.
- `SettingsPage` gains required `onSaveStory(Story)` and `onShareStory(Story)`
  callbacks. Each archive row is wrapped in a button-semantics `InkWell` with a
  trailing chevron and taps push the archive `StoryPage`.
- The app shell refactors its save/share helpers to accept a `Story`, passes
  those helpers to Settings, and keeps tonight's Save/Share behaviour unchanged.
- An empty archive still shows `No saved stories yet.` with no tappable row.

## Left to the builder

- Exact widget nesting and spacing inside the row, provided the 48dp minimum
  target and ellipsized title are preserved.
- Test names and fixture details.
- Whether to add the changelog entry in the same commit as the feature or in
  the final documentation commit.
