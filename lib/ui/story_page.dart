import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/story.dart';
import '../domain/tone.dart';
import '../share/story_card.dart';
import 'app_chrome.dart';
import 'app_theme.dart';
import 'day_label.dart';
import 'tone_selector.dart';

/// Shows tonight's story, or an empty state with a manual retry when the
/// nightly generation had too little to work with.
///
/// The preview is the real [StoryCard] used for the exported PNG, so what the
/// owner sees here is exactly what will be saved or shared.
class StoryPage extends StatefulWidget {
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

  final Story? story;
  final Future<void> Function()? onRetry;
  final Future<void> Function() onSave;
  final Future<void> Function() onShare;

  /// Optional settings entry point added by the Task 12 app shell. Existing
  /// callers that omit it keep the original story view.
  final VoidCallback? onSettings;

  /// Optional voice controls. The brief's four required callbacks are
  /// unchanged; callers that omit these keep the original story view.
  final Tone? currentTone;
  final ValueChanged<Tone>? onToneChanged;
  final Future<void> Function()? onRewrite;

  /// Present when the page was pushed over another screen, such as Settings.
  final VoidCallback? onBack;

  /// True when showing an archived entry instead of tonight's story: the date
  /// becomes the title and editing controls are hidden.
  final bool fromArchive;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  bool _busy = false;
  String? _error;

  Future<void> _run(
    Future<void> Function() action, {
    String? failureMessage,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (failureMessage == null) rethrow;
      if (mounted) setState(() => _error = failureMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    final archiveStory = widget.fromArchive ? story : null;
    final isArchive = archiveStory != null;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppPageHeader(
              eyebrow: 'PHONE BIOGRAPHY',
              title: archiveStory != null
                  ? shortDayLabel(archiveStory.dayKey)
                  : 'Tonight',
              subtitle: archiveStory != null
                  ? '${archiveStory.tone.label} · '
                        '${archiveStory.wordCount} words'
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
            Expanded(
              child: story == null
                  ? _emptyState()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      child: Column(
                        children: <Widget>[
                          _preview(story),
                          if (!isArchive) ...<Widget>[
                            const SizedBox(height: 24),
                            _voicePanel(),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: story == null ? null : _actionBar(),
    );
  }

  /// The exported card is fixed at 360x640. Only the card is scaled; the
  /// controls below it stay at a normal, tappable size.
  Widget _preview(Story story) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 360.0);
        final height = width * 640 / 360;
        return Center(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppTheme.shadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: DecoratedBox(
              // A background border sits under the card, which paints over it,
              // so the frame disappears against the page. Paint it in the
              // foreground so the card cannot cover the 1px edge.
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: AppTheme.cardEdge, width: 1),
              ),
              child: DefaultTextStyle(
                // The export renderer forces Roboto; keep the on-screen preview
                // identical instead of leaking Inter/Newsreader into the card.
                style: const TextStyle(fontFamily: 'Roboto'),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: StoryCard(story: story),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Tone is changeable on the story page; tapping "Rewrite in this voice"
  /// regenerates tonight's story with the newly chosen voice (spec §119-122).
  Widget _voicePanel() {
    final tone = widget.currentTone;
    final onToneChanged = widget.onToneChanged;
    final onRewrite = widget.onRewrite;
    if (tone == null || onToneChanged == null || onRewrite == null) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border.all(color: AppTheme.divider, width: 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionLabel(label: 'Narrator voice'),
          const SizedBox(height: 16),
          ToneSelector(value: tone, onChanged: onToneChanged),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(onRewrite),
            icon: const Icon(Icons.autorenew_rounded),
            label: const Text('Rewrite in this voice'),
          ),
          const SizedBox(height: 8),
          const Text(
            "Rewrites tonight's entry in the new voice.",
            style: AppType.micro,
          ),
        ],
      ),
    );
  }

  Widget _actionBar() {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(
            top: BorderSide(color: AppTheme.divider, width: 1),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppTheme.danger),
                  textAlign: TextAlign.center,
                ),
              ),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            widget.onSave,
                            failureMessage:
                                'Could not save the card. Try again.',
                          ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Save'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            widget.onShare,
                            failureMessage:
                                'Could not share the card. Try again.',
                          ),
                    icon: const Icon(Icons.ios_share_rounded),
                    label: const Text('Share'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.auto_stories_outlined,
                    size: 48,
                    color: AppTheme.muted,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No story for tonight',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'There were not enough moments to write about. Try again '
                    'later, or come back after a busier day.',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (widget.onRetry != null)
                    FilledButton(
                      onPressed: _busy ? null : () => _run(widget.onRetry!),
                      child: const Text('Try again'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
