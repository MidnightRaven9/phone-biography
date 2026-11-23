import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/share/story_card.dart';

import '../helpers/fact_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('card shows date, title, tone badge and footer', (tester) async {
    await tester.pumpWidget(MaterialApp(home: StoryCard(story: sampleStory())));

    expect(find.text('2026-11-23'), findsOneWidget);
    expect(find.text('The day I was mostly a paperweight'), findsOneWidget);
    expect(find.text('sarcastic'), findsOneWidget);
    expect(find.text('phone biography'), findsOneWidget);
  });

  test('rendered card is 1080 by 1920 pixels', () async {
    final bytes = await renderStoryCard(sampleStory());
    final image = await decodePng(bytes);

    expect(image.width, 1080);
    expect(image.height, 1920);
  });

  test('repeated renders keep the global pointer routes balanced', () async {
    final routesBefore =
        GestureBinding.instance.pointerRouter.debugGlobalRouteCount;

    for (var i = 0; i < 3; i++) {
      final image = await decodePng(await renderStoryCard(sampleStory()));
      expect(image.width, 1080);
      expect(image.height, 1920);
      image.dispose();
    }

    expect(
      GestureBinding.instance.pointerRouter.debugGlobalRouteCount,
      routesBefore,
    );
  });
}

/// Decodes PNG bytes with dart:ui, whose [ui.decodeImageFromList] uses a
/// callback rather than returning a future in this Flutter version.
Future<ui.Image> decodePng(Uint8List bytes) {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromList(bytes, completer.complete);
  return completer.future;
}
