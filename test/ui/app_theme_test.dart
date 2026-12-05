import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/onboarding_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:phone_biography/ui/story_surface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fact_fixtures.dart';
import '../helpers/in_memory_secure_store.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('theme is dark and uses the Midnight Violet page surface', () {
    final theme = AppTheme.dark;
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, AppTheme.page);
    expect(theme.colorScheme.surface, AppTheme.surface);
    expect(theme.colorScheme.onSurface, AppTheme.ink);
    expect(theme.colorScheme.onSurfaceVariant, AppTheme.muted);
    expect(theme.colorScheme.outline, AppTheme.outline);
  });

  test('text, accent and interactive borders meet WCAG AA', () {
    expect(contrast(AppTheme.ink, AppTheme.page), greaterThanOrEqualTo(4.5));
    expect(contrast(AppTheme.muted, AppTheme.page), greaterThanOrEqualTo(4.5));
    expect(
      contrast(AppTheme.ink, AppTheme.elevated),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(AppTheme.muted, AppTheme.elevated),
      greaterThanOrEqualTo(4.5),
    );
    expect(contrast(AppTheme.page, AppTheme.accent), greaterThanOrEqualTo(4.5));
    expect(
      contrast(AppTheme.outline, AppTheme.page),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      contrast(AppTheme.outline, AppTheme.elevated),
      greaterThanOrEqualTo(3.0),
    );
  });

  test('buttons, chips, inputs and popups use dark surfaces', () {
    final theme = AppTheme.dark;
    final filled = theme.filledButtonTheme.style!;
    expect(filled.backgroundColor!.resolve(<WidgetState>{}), AppTheme.accent);
    expect(filled.foregroundColor!.resolve(<WidgetState>{}), AppTheme.page);
    expect(
      filled.backgroundColor!.resolve(<WidgetState>{WidgetState.disabled}),
      AppTheme.elevated,
    );
    expect(
      filled.foregroundColor!.resolve(<WidgetState>{WidgetState.disabled}),
      AppTheme.muted,
    );

    final outlined = theme.outlinedButtonTheme.style!;
    final outlinedSide = outlined.side!.resolve(<WidgetState>{});
    expect(outlinedSide, isNotNull);
    expect(outlinedSide!.color, AppTheme.outline);
    expect(
      outlined.foregroundColor!.resolve(<WidgetState>{WidgetState.disabled}),
      AppTheme.muted,
    );

    expect(theme.chipTheme.backgroundColor, AppTheme.elevated);
    expect(theme.chipTheme.secondarySelectedColor, AppTheme.accent);
    expect(theme.chipTheme.labelStyle?.color, AppTheme.ink);
    expect(theme.chipTheme.secondaryLabelStyle?.color, AppTheme.page);
    expect(theme.chipTheme.showCheckmark, isFalse);

    expect(theme.inputDecorationTheme.filled, isTrue);
    expect(theme.inputDecorationTheme.fillColor, AppTheme.elevated);
    expect(theme.inputDecorationTheme.labelStyle?.color, AppTheme.muted);
    expect(theme.inputDecorationTheme.hintStyle?.color, AppTheme.muted);
    final enabledBorder =
        theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
    expect(enabledBorder.borderSide.color, AppTheme.outline);
    final focusedBorder =
        theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder;
    expect(focusedBorder.borderSide.color, AppTheme.accent);
    expect(theme.textSelectionTheme.cursorColor, AppTheme.accent);
    expect(theme.textSelectionTheme.selectionHandleColor, AppTheme.accent);

    expect(theme.snackBarTheme.backgroundColor, AppTheme.elevated);
    expect(theme.snackBarTheme.contentTextStyle?.color, AppTheme.ink);
    expect(theme.dialogTheme.backgroundColor, AppTheme.elevated);
    expect(theme.dialogTheme.contentTextStyle?.color, AppTheme.ink);
  });

  test('buttons and text fields match the literary geometry', () {
    final theme = AppTheme.dark;
    const radius = AppRadius.controlAll;

    void expectButton(ButtonStyle style, double minimumHeight) {
      expect(
        style.minimumSize!.resolve(<WidgetState>{}),
        Size(0, minimumHeight),
      );
      final shape = style.shape!.resolve(<WidgetState>{});
      expect(shape, isA<RoundedRectangleBorder>());
      expect((shape! as RoundedRectangleBorder).borderRadius, radius);
    }

    expectButton(theme.filledButtonTheme.style!, 48);
    expectButton(theme.outlinedButtonTheme.style!, 48);
    expectButton(theme.textButtonTheme.style!, 48);

    final enabledBorder =
        theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
    final focusedBorder =
        theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder;
    final border = theme.inputDecorationTheme.border! as OutlineInputBorder;
    final disabledBorder =
        theme.inputDecorationTheme.disabledBorder! as OutlineInputBorder;
    for (final inputBorder in <OutlineInputBorder>[
      enabledBorder,
      focusedBorder,
      border,
      disabledBorder,
    ]) {
      expect(inputBorder.borderRadius, radius);
    }
    expect(theme.inputDecorationTheme.prefixIconColor, AppTheme.accent);
  });

  test('system bars match the page with light icons', () {
    final style = AppTheme.systemUiOverlayStyle;
    expect(style.statusBarColor, AppTheme.page);
    expect(style.systemNavigationBarColor, AppTheme.page);
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
    expect(AppTheme.dark.appBarTheme.backgroundColor, AppTheme.page);
    expect(AppTheme.dark.appBarTheme.foregroundColor, AppTheme.ink);
  });

  testWidgets('system bar wrapper keeps icons light without an AppBar', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AppSystemBars(child: Scaffold())),
    );
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(region.value.statusBarColor, AppTheme.page);
    expect(region.value.statusBarIconBrightness, Brightness.light);
    expect(region.value.systemNavigationBarIconBrightness, Brightness.light);
  });

  testWidgets('story page inherits the dark scaffold', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: null,
          onRetry: () async {},
          onSave: () async {},
          onShare: () async {},
        ),
      ),
    );
    final context = tester.element(find.byType(StoryPage));
    expect(Theme.of(context).scaffoldBackgroundColor, AppTheme.page);
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('story surface is the violet hero panel, not the export card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: sampleStory(),
          onRetry: () async {},
          onSave: () async {},
          onShare: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The in-app story is the reading surface. The fixed-size navy export
    // card is only produced on Save/Share and never embedded in this screen.
    expect(find.byType(StorySurface), findsOneWidget);
    expect(find.byType(StoryCard), findsNothing);

    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(StorySurface),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.borderRadius, AppRadius.heroAll);
    final border = decoration.border! as Border;
    expect(border.top.color, AppTheme.divider);
    expect(border.top.width, 1);
    expect(decoration.gradient, isA<LinearGradient>());
    expect(
      (decoration.gradient! as LinearGradient).colors,
      <Color>[AppTheme.elevated, AppTheme.surface],
    );
  });

  testWidgets('onboarding page inherits the dark scaffold', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: OnboardingPage(
          settings: SettingsStore(prefs),
          factSource: MethodChannelFactSource(),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          onFinished: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(OnboardingPage));
    expect(Theme.of(context).scaffoldBackgroundColor, AppTheme.page);
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  test('pages do not hardcode light surfaces', () {
    for (final path in <String>[
      'lib/main.dart',
      'lib/ui/story_page.dart',
      'lib/ui/settings_page.dart',
      'lib/ui/onboarding_page.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('Colors.white')), reason: path);
      expect(source, isNot(contains('Colors.black')), reason: path);
      expect(source, isNot(contains('Brightness.light')), reason: path);
    }
  });

  test('bundled typefaces are declared and present on disk', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final family in <String>['Newsreader', 'Inter']) {
      expect(pubspec, contains('family: $family'), reason: family);
    }
    for (final name in <String>[
      'Newsreader-Regular.ttf',
      'Newsreader-Medium.ttf',
      'Newsreader-SemiBold.ttf',
      'Inter-Regular.ttf',
      'Inter-Medium.ttf',
      'Inter-SemiBold.ttf',
    ]) {
      final file = File('assets/fonts/$name');
      expect(file.existsSync(), isTrue, reason: name);
      expect(file.lengthSync(), greaterThan(10000), reason: name);
    }
  });

  test('theme uses the editorial type scale', () {
    final text = AppTheme.dark.textTheme;
    expect(text.displaySmall!.fontFamily, AppTheme.displayFont);
    expect(text.headlineSmall!.fontFamily, AppTheme.displayFont);
    expect(text.bodyMedium!.fontFamily, AppTheme.uiFont);
    expect(text.labelLarge!.fontFamily, AppTheme.uiFont);
    expect(text.displaySmall!.fontSize, 34);
    expect(text.headlineSmall!.fontSize, 28);
    expect(text.bodyMedium!.fontSize, 15);
    expect(text.labelLarge!.fontWeight, FontWeight.w600);
  });

  test('danger is readable and shadow is translucent', () {
    expect(contrast(AppTheme.danger, AppTheme.page), greaterThanOrEqualTo(4.5));
    expect(AppTheme.shadow.a, closeTo(0.4, 0.01));
  });

  test('ui code does not hardcode light surfaces', () {
    final files = Directory('lib/ui')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('Colors.white')), reason: file.path);
      expect(source, isNot(contains('Colors.black')), reason: file.path);
      // app_theme.dart owns the Android status/navigation icon brightness;
      // it must stay light against the dark page.
      if (file.path == 'lib/ui/app_theme.dart') continue;
      expect(source, isNot(contains('Brightness.light')), reason: file.path);
    }
  });
}
