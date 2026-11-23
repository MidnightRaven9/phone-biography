import 'package:material_ui/material_ui.dart';

import '../domain/story.dart';
import '../share/story_card.dart';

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
    super.key,
  });

  final Story? story;
  final Future<void> Function() onRetry;
  final Future<void> Function() onSave;
  final Future<void> Function() onShare;

  /// Optional settings entry point added by the Task 12 app shell. Existing
  /// callers that omit it keep the original AppBar unchanged.
  final VoidCallback? onSettings;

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
        StoryCard(story: story),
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
      ],
    );
  }
}
