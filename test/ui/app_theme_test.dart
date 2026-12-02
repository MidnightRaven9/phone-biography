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
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fact_fixtures.dart';
import '../helpers/in_memory_secure_store.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('theme is dark and uses the grey page surface', () {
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

  testWidgets('story preview paints the card edge above the card', (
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
    final decorated = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.byType(StoryCard),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    // A background border sits under the card, which paints over it, so the
    // frame disappears against the grey page. Paint it in the foreground.
    expect(decorated.position, DecorationPosition.foreground);
    final border = (decorated.decoration as BoxDecoration).border! as Border;
    expect(border.top.color, AppTheme.cardEdge);
    expect(border.top.width, 1);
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
}
