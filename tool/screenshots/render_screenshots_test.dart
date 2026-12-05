import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show ByteData, FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/onboarding_page.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/fact_fixtures.dart';
import '../../test/helpers/in_memory_secure_store.dart';

/// Phone screenshots are 1080x2400 (360x800 at 3x). The exported card keeps
/// its own exact 1080x1920 size.
const double _ratio = 3;
const Size _phone = Size(360, 800);

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      Future<ByteData>.value(
        ByteData.sublistView(File(path).readAsBytesSync()),
      ),
    );
  }
  await loader.load();
}

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null || root.isEmpty) {
    throw StateError(
      'FLUTTER_ROOT is not set. Run through flutter test so the renderer can '
      'find Roboto and MaterialIcons in the SDK.',
    );
  }
  final sdkFonts =
      '$root/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts';

  await _loadFont('Newsreader', <String>[
    'assets/fonts/Newsreader-Regular.ttf',
    'assets/fonts/Newsreader-Medium.ttf',
    'assets/fonts/Newsreader-SemiBold.ttf',
  ]);
  await _loadFont('Inter', <String>[
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
  ]);
  await _loadFont('Roboto', <String>[
    '$sdkFonts/Roboto/Roboto-Regular.ttf',
    '$sdkFonts/Roboto/Roboto-Medium.ttf',
    '$sdkFonts/Roboto/Roboto-Bold.ttf',
  ]);
  await _loadFont('MaterialIcons', <String>[
    '$sdkFonts/MaterialIcons-Regular.otf',
  ]);
}

Future<void> _capture(
  WidgetTester tester,
  String name,
  Widget page, {
  Future<void> Function()? prepare,
}) async {
  tester.view.physicalSize = Size(_phone.width * _ratio, _phone.height * _ratio);
  tester.view.devicePixelRatio = _ratio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: page,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (prepare != null) {
    await prepare();
    await tester.pumpAndSettle();
  }

  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

  // Image encoding and file I/O need the real event loop; inside testWidgets'
  // fake-async zone they never complete.
  final bytes = await tester.runAsync<Uint8List>(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode $name.');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  });
  if (bytes == null) throw StateError('Could not capture $name.');
  File('docs/screenshots/$name').writeAsBytesSync(bytes);
}

Story _tonight() => Story(
  dayKey: '2026-12-04',
  tone: Tone.sarcastic,
  title: 'The day I was mostly a paperweight',
  body: sampleStory().body,
  createdAt: DateTime(2026, 12, 4, 22, 15),
);

List<Story> _archiveStories() => <Story>[
  _tonight(),
  Story(
    dayKey: '2026-12-03',
    tone: Tone.quiet,
    title: 'A small, grey Thursday',
    body: sampleStory().body,
    createdAt: DateTime(2026, 12, 3, 22, 10),
  ),
  Story(
    dayKey: '2026-12-02',
    tone: Tone.funny,
    title: 'I was carried like royalty',
    body: sampleStory().body,
    createdAt: DateTime(2026, 12, 2, 22, 5),
  ),
];

Future<(SettingsStore, StoryArchive, ApiCredentialStore)> _stores({
  bool withStories = false,
  bool withKey = false,
}) async {
  // This file is run by `flutter test`, so the test-only hook is valid even
  // though it lives outside test/.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsStore(prefs);
  final archive = StoryArchive(prefs);
  if (withStories) {
    for (final story in _archiveStories()) {
      await archive.save(story);
    }
  }
  final credentials = ApiCredentialStore(store: InMemorySecureStore());
  if (withKey) {
    await credentials.saveKey('sk-or-v1-example-not-a-real-key');
  }
  return (settings, archive, credentials);
}

Future<void> _noop() async {}

/// Ahem, the test fallback, advances every glyph by exactly 1em, so its
/// paragraph has a rigid width and no kerning. Real faces differ from that
/// and from each other; a missing family would fall back to Ahem and slip
/// box glyphs into a screenshot.
void _expectRealFont(String family) {
  final painter = TextPainter(
    text: TextSpan(
      text: 'Handgloves, nightly.',
      style: TextStyle(fontFamily: family, fontSize: 20),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final ahemWidth = 20.0 * 'Handgloves, nightly.'.length;
  expect(
    painter.width,
    isNot(closeTo(ahemWidth, 0.5)),
    reason: '$family fell back to Ahem',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
    await Directory('docs/screenshots').create(recursive: true);
  });

  test('real fonts are loaded', () {
    _expectRealFont('Newsreader');
    _expectRealFont('Inter');
    _expectRealFont('Roboto');
    final widths = <String, double>{
      for (final family in <String>['Newsreader', 'Inter', 'Roboto'])
        family: (TextPainter(
          text: TextSpan(
            text: 'Handgloves, nightly.',
            style: TextStyle(fontFamily: family, fontSize: 20),
          ),
          textDirection: TextDirection.ltr,
        )..layout()).width,
    };
    expect(widths.values.toSet().length, 3, reason: 'families must render differently');
  });

  testWidgets('story page', (tester) async {
    await _stores();
    await _capture(
      tester,
      'story.png',
      StoryPage(
        story: _tonight(),
        onRetry: _noop,
        onSave: _noop,
        onShare: _noop,
        onSettings: () {},
        currentTone: Tone.sarcastic,
        onToneChanged: (_) {},
        onRewrite: _noop,
      ),
    );
  });

  testWidgets('empty story page', (tester) async {
    await _stores();
    await _capture(
      tester,
      'tonight-empty.png',
      StoryPage(
        story: null,
        onRetry: _noop,
        onSave: _noop,
        onShare: _noop,
        onSettings: () {},
      ),
    );
  });

  testWidgets('settings page', (tester) async {
    final (settings, archive, credentials) = await _stores(
      withStories: true,
      withKey: true,
    );
    await _capture(
      tester,
      'settings.png',
      SettingsPage(
        settings: settings,
        archive: archive,
        credentials: credentials,
        hasUsageAccess: () async => true,
        openUsageSettings: _noop,
        openBatteryOptimizationSettings: _noop,
        onApiKeyRemoved: _noop,
        onSaveStory: (_) async {},
        onShareStory: (_) async {},
      ),
      prepare: () async {
        await tester.drag(find.byType(ListView), const Offset(0, -520));
        await tester.pump();
        expect(find.text('Story service').hitTestable(), findsWidgets);
        expect(find.text('Past stories').hitTestable(), findsWidgets);
      },
    );
  });

  testWidgets('welcome page', (tester) async {
    final (settings, _, credentials) = await _stores();
    await _capture(
      tester,
      'welcome.png',
      OnboardingPage(
        settings: settings,
        factSource: MethodChannelFactSource(),
        credentials: credentials,
        onFinished: () {},
      ),
    );
  });

  testWidgets('welcome key step', (tester) async {
    final (settings, _, credentials) = await _stores();
    await _capture(
      tester,
      'welcome-key.png',
      OnboardingPage(
        settings: settings,
        factSource: MethodChannelFactSource(),
        credentials: credentials,
        onFinished: () {},
      ),
      prepare: () async {
        await tester.enterText(
          find.byType(TextField),
          'sk-or-v1-example-not-a-real-key',
        );
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -620),
        );
        await tester.pump();
        expect(find.text('Story service').hitTestable(), findsWidgets);
        expect(find.text('Continue').hitTestable(), findsWidgets);
      },
    );
  });

  test('exported story card', () async {
    final png = await renderStoryCard(_tonight());
    await File('docs/screenshots/card.png').writeAsBytes(png);
  });
}
