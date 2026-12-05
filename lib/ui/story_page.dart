import 'package:material_ui/material_ui.dart';

import '../domain/story.dart';
import '../domain/tone.dart';
import 'app_chrome.dart';
import 'app_theme.dart';
import 'day_label.dart';
import 'story_surface.dart';
import 'tone_selector.dart';

/// Shows tonight's story, or an empty state with a manual retry when the
/// nightly generation had too little to work with.
///
/// The story is shown on an editorial reading surface ([StorySurface]).
///
/// Save and Share still produce the separate exported PNG card, so what the
/// owner reads here is laid out for reading rather than squeezed into the
/// fixed-size export.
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

  Duration _motion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    final archiveStory = widget.fromArchive ? story : null;
    final isArchive = archiveStory != null;
    return Scaffold(
      body: AppBackdrop(
        child: SafeArea(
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
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Back'),
                      ),
                trailing: (!isArchive && widget.onSettings != null)
                    ? AppIconButton(
                        tooltip: 'Settings',
                        icon: Icons.settings_outlined,
                        onPressed: widget.onSettings,
                      )
                    : null,
              ),
              Expanded(
                child: story == null
                    ? _emptyState()
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppTheme.gutter,
                          AppTheme.space5,
                          AppTheme.gutter,
                          AppTheme.space8,
                        ),
                        child: Column(
                          children: <Widget>[
                            _storySurface(story),
                            if (!isArchive) ...<Widget>[
                              const SizedBox(height: AppTheme.space6),
                              _voicePanel(),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: story == null ? null : _actionBar(),
    );
  }

  /// Tonight's entry as an editorial reading surface.
  ///
  /// The exported PNG card is a separate artifact produced on Save/Share, so
  /// the reading layout is never squeezed into the fixed 360x640 card. Long
  /// stories stay at reading size and the page scrolls.
  Widget _storySurface(Story story) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: StorySurface(story: story),
      ),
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
    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionLabel(label: 'Narrator voice'),
          const SizedBox(height: AppTheme.space4),
          ToneSelector(value: tone, onChanged: onToneChanged),
          const SizedBox(height: AppTheme.space4),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(onRewrite),
            icon: const Icon(Icons.autorenew_rounded, size: 20),
            label: const Text('Rewrite in this voice'),
          ),
          const SizedBox(height: AppTheme.space2),
          const Text(
            "Rewrites tonight's entry in the new voice.",
            style: AppType.micro,
          ),
        ],
      ),
    );
  }

  Widget _actionBar() {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final stackActions = textScale > 1.4;
    final save = FilledButton.icon(
      onPressed: _busy
          ? null
          : () => _run(
              widget.onSave,
              failureMessage: 'Could not save the card. Try again.',
            ),
      icon: const Icon(Icons.download_rounded, size: 20),
      label: const Text('Save'),
    );
    final share = OutlinedButton.icon(
      onPressed: _busy
          ? null
          : () => _run(
              widget.onShare,
              failureMessage: 'Could not share the card. Try again.',
            ),
      icon: const Icon(Icons.ios_share_rounded, size: 20),
      label: const Text('Share'),
    );

    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(
            top: BorderSide(color: AppTheme.divider, width: 1),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppTheme.gutter,
          AppTheme.space3,
          AppTheme.gutter,
          AppTheme.space3,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedSize(
              duration: _motion(context),
              alignment: Alignment.topCenter,
              child: (_busy || _error != null)
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: AppTheme.space2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (_busy)
                            const Padding(
                              padding: EdgeInsets.only(
                                bottom: AppTheme.space2,
                              ),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          if (_error != null)
                            Text(
                              _error!,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppTheme.danger),
                              textAlign: TextAlign.center,
                            ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (stackActions)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  save,
                  const SizedBox(height: AppTheme.space2),
                  share,
                ],
              )
            else
              Row(
                children: <Widget>[
                  Expanded(child: save),
                  const SizedBox(width: AppTheme.space3),
                  Expanded(child: share),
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
              padding: const EdgeInsets.all(AppTheme.gutter),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppTheme.accentWash,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.auto_stories_outlined,
                      size: 32,
                      color: AppTheme.accent,
                    ),
                  ),
                  const SizedBox(height: AppTheme.space5),
                  Text(
                    'No story for tonight',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppTheme.space2),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Text(
                      'There were not enough moments to write about. Try again '
                      'later, or come back after a busier day.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.muted,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: AppTheme.space6),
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
