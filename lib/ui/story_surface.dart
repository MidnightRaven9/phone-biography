import 'package:material_ui/material_ui.dart';

import '../domain/story.dart';
import 'app_theme.dart';
import 'day_label.dart';

/// The editorial reading surface for one story.
///
/// This is the in-app presentation only. The exported 360x640 PNG card keeps
/// its own fixed palette and Roboto type in the share renderer; nothing here
/// changes what Save or Share produce.
///
/// The full body is laid out at reading size and never truncated; the page
/// scrolls instead. Paragraph breaks in the stored body are preserved, and a
/// body without blank lines simply reads as one paragraph.
class StorySurface extends StatelessWidget {
  const StorySurface({required this.story, super.key});

  final Story story;

  /// Stored bodies are plain text. Blank lines are paragraph breaks; single
  /// newlines stay inside a paragraph and are rendered as spaces by Text.
  List<String> get _paragraphs {
    final parts = story.body
        .split(RegExp(r'\n\s*\n'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    return parts.isEmpty ? <String>[story.body.trim()] : parts;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = story.title.trim().isEmpty
        ? longDayLabel(story.dayKey)
        : story.title;
    final bodyStyle = textTheme.bodyLarge!.copyWith(
      fontSize: 17,
      height: 1.62,
      color: AppTheme.ink,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.elevated, AppTheme.surface],
        ),
        borderRadius: AppRadius.heroAll,
        border: Border.all(color: AppTheme.divider),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space6,
        AppTheme.space6,
        AppTheme.space6,
        AppTheme.space8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child: Text(
                  story.tone.label.toUpperCase(),
                  style: AppType.eyebrow.copyWith(
                    color: AppTheme.accent,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.space3),
              Flexible(
                child: Text(
                  '${shortDayLabel(story.dayKey)} · ${story.wordCount} words',
                  style: AppType.metadata,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space4),
          Text(title, style: AppType.storyTitle),
          const SizedBox(height: AppTheme.space5),
          for (var i = 0; i < _paragraphs.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: AppTheme.space4),
            Text(_paragraphs[i], style: bodyStyle),
          ],
        ],
      ),
    );
  }
}
