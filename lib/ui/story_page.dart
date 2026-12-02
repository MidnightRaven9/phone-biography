import 'package:material_ui/material_ui.dart';

import '../domain/story.dart';
import '../domain/tone.dart';
import '../share/story_card.dart';
import 'app_theme.dart';

/// Shows tonight's story, or an empty state with a manual retry when the
/// nightly generation had too little to work with.
///
/// The preview is the real [StoryCard] used for the exported PNG, so what the
/// owner sees here is exactly what will be saved or shared.
class StoryPage extends StatefulWidget {
  const StoryPage({
    required this.story,
    required this.onRetry,
    required this.onSave,
    required this.onShare,
    this.onSettings,
    this.currentTone,
    this.onToneChanged,
    this.onRewrite,
    super.key,
  });

  final Story? story;
  final Future<void> Function() onRetry;
  final Future<void> Function() onSave;
  final Future<void> Function() onShare;

  /// Optional settings entry point added by the Task 12 app shell. Existing
  /// callers that omit it keep the original AppBar unchanged.
  final VoidCallback? onSettings;

  /// Optional voice controls. The brief's four required callbacks are
  /// unchanged; callers that omit these keep the original story view.
  final Tone? currentTone;
  final ValueChanged<Tone>? onToneChanged;
  final Future<void> Function()? onRewrite;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tonight'),
        actions: <Widget>[
          if (widget.onSettings != null)
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: widget.onSettings,
            ),
        ],
      ),
      body: SafeArea(
        child: story == null
            ? _emptyState()
            : FittedBox(
                // The card is authored at a fixed 360x640 for export. Scale
                // the whole preview down so Save and Share stay reachable on
                // short screens instead of sitting below the fold.
                fit: BoxFit.contain,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _storyContent(story),
                ),
              ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.auto_stories, size: 48),
            const SizedBox(height: 16),
            const Text(
              'No story for tonight',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'There were not enough moments to write about. Try again later, '
              'or come back after a busier day.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : () => _run(widget.onRetry),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _storyContent(Story story) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // The exported card is flat navy. On the grey page a one-pixel edge
        // keeps its boundary visible; the frame is page chrome and is not
        // part of the rendered PNG. Paint the border in the foreground so the
        // card cannot cover it.
        DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.cardEdge, width: 1),
          ),
          child: StoryCard(story: story),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FilledButton(
              onPressed: _busy ? null : () => _run(widget.onSave),
              child: const Text('Save'),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: _busy ? null : () => _run(widget.onShare),
              child: const Text('Share'),
            ),
          ],
        ),
        _voiceControls(),
      ],
    );
  }

  /// Tone is changeable on the story page; tapping "Rewrite in this voice"
  /// regenerates tonight's story with the newly chosen voice (spec §119-122).
  Widget _voiceControls() {
    final tone = widget.currentTone;
    final onToneChanged = widget.onToneChanged;
    final onRewrite = widget.onRewrite;
    if (tone == null || onToneChanged == null || onRewrite == null) {
      return const SizedBox.shrink();
    }
    return Column(
      children: <Widget>[
        const SizedBox(height: 12),
        const Text(
          'Narrator voice',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: <Widget>[
            for (final option in Tone.values)
              ChoiceChip(
                label: Text(option.label),
                selected: option == tone,
                onSelected: (_) => onToneChanged(option),
              ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _run(onRewrite),
          icon: const Icon(Icons.autorenew),
          label: const Text('Rewrite in this voice'),
        ),
      ],
    );
  }
}
