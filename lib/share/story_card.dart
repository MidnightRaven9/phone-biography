import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart'
    show
        BoxConstraints,
        LayerHandle,
        OffsetLayer,
        PipelineOwner,
        RenderBox,
        RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../domain/story.dart';

/// The share card is authored in logical pixels; [renderStoryCard] scales it
/// by [_pixelRatio] to reach the physical size in [app_config.dart].
const double _pixelRatio = 3;
const double _logicalWidth = cardWidthPx / _pixelRatio; // 360
const double _logicalHeight = cardHeightPx / _pixelRatio; // 640

const Color _background = Color(0xFF111527);
const Color _ink = Color(0xFFF7F4EC);
const Color _muted = Color(0xFFB7BDD2);
const Color _accent = Color(0xFFF2C879);
const double _contentInset = 28;
const double _bodyWidth = _logicalWidth - 2 * _contentInset;

/// A fixed 360x640 logical card showing one day's story.
///
/// The fixed size is intentional: [renderStoryCard] exports exactly
/// `cardWidthPx x cardHeightPx` physical pixels, and the body is fitted into
/// the remaining space so a full-length story never overflows the card.
class StoryCard extends StatelessWidget {
  const StoryCard({required this.story, super.key});

  final Story story;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _logicalWidth,
      height: _logicalHeight,
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: const BoxDecoration(color: _background),
          child: Padding(
            padding: const EdgeInsets.all(_contentInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  story.dayKey,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  story.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _accent.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    story.tone.name,
                    style: const TextStyle(
                      color: _accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Divider(color: Color(0xFF3A4058), height: 1),
                const SizedBox(height: 18),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: _bodyWidth,
                      child: Text(
                        story.body,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 14,
                          height: 1.48,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'phone biography',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders [story] into a `cardWidthPx x cardHeightPx` PNG.
///
/// The widget tree is built in its own detached render pipeline, so no
/// [StoryCard] needs to be visible on screen when the PNG is produced.
Future<Uint8List> renderStoryCard(Story story) async {
  WidgetsFlutterBinding.ensureInitialized();

  final boundary = RenderRepaintBoundary();
  final pipelineOwner = PipelineOwner();
  // An explicit focus manager keeps the binding's global one untouched. It is
  // disposed below so repeated renders cannot accumulate observers/listeners.
  final buildOwner = BuildOwner(focusManager: FocusManager());
  // A detached render tree has no RenderView to own its root layer. Keep an
  // explicit handle so the layer is released exactly once during cleanup.
  final rootLayer = OffsetLayer();
  final layerHandle = LayerHandle(rootLayer);
  ui.Image? image;

  try {
    boundary.attach(pipelineOwner);
    // Attaching the layer makes flushPaint paint instead of skipping the tree.
    rootLayer.attach(pipelineOwner);
    boundary.scheduleInitialPaint(rootLayer);

    RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: DefaultTextStyle(
          style: const TextStyle(color: _ink, fontFamily: 'Roboto'),
          child: StoryCard(story: story),
        ),
      ),
    ).attachToRenderTree(buildOwner);

    // There is no RenderView to supply constraints to this detached root, so
    // lay it out explicitly at the fixed logical card size.
    boundary.layout(
      const BoxConstraints.tightFor(
        width: _logicalWidth,
        height: _logicalHeight,
      ),
    );
    pipelineOwner
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();

    image = await boundary.toImage(pixelRatio: _pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Could not encode the story card as a PNG.');
    }
    return byteData.buffer.asUint8List();
  } finally {
    image?.dispose();
    if (rootLayer.attached) rootLayer.detach();
    // boundary.dispose() releases the render object's layer handle; releasing
    // ours below disposes the layer exactly once via LayerHandle refcounting.
    boundary.dispose();
    layerHandle.layer = null;
    buildOwner.focusManager.dispose();
    pipelineOwner.dispose();
  }
}
