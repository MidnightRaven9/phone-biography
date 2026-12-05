import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/ui/app_chrome.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/tone_selector.dart';

void main() {
  testWidgets('header shows the eyebrow, serif title and subtitle', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: AppPageHeader(
            eyebrow: 'PHONE BIOGRAPHY',
            title: 'Tonight',
            subtitle: 'Tuesday, 1 December',
          ),
        ),
      ),
    );
    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text('Tonight'), findsOneWidget);
    expect(find.text('Tuesday, 1 December'), findsOneWidget);
    final title = tester.widget<Text>(find.text('Tonight'));
    expect(title.style!.fontFamily, 'Newsreader');
  });

  testWidgets('header leading and trailing are tappable', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: AppPageHeader(
            eyebrow: 'PHONE BIOGRAPHY',
            title: 'Settings',
            leading: TextButton(
              onPressed: () => taps++,
              child: const Text('Back'),
            ),
            trailing: IconButton(
              tooltip: 'Settings',
              onPressed: () => taps++,
              icon: const Icon(Icons.settings_outlined),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Back'));
    await tester.tap(find.byTooltip('Settings'));
    expect(taps, 2);
  });

  testWidgets('section label wraps at large text without overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(3)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 120,
              child: SectionLabel(label: 'Story service'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Story service'), findsOneWidget);
  });

  testWidgets('status line reports its state in the text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: Column(
            children: [
              StatusLine(text: 'API key saved', active: true),
              StatusLine(text: 'No API key saved', active: false),
            ],
          ),
        ),
      ),
    );
    expect(find.text('API key saved'), findsOneWidget);
    expect(find.text('No API key saved'), findsOneWidget);
  });

  testWidgets('tone selector changes the selected voice', (tester) async {
    var value = Tone.honest;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ToneSelector(value: value, onChanged: (next) => value = next),
        ),
      ),
    );
    await tester.tap(find.text('funny'));
    await tester.pumpAndSettle();
    expect(value, Tone.funny);
  });

  testWidgets('selected voice carries a check icon as well as the violet fill', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ToneSelector(value: Tone.honest, onChanged: (_) {}),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('honest'),
          matching: find.byType(AnimatedContainer),
        ),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('funny'),
          matching: find.byType(AnimatedContainer),
        ),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsNothing,
    );
  });

  testWidgets('tone selector honors reduced motion', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: ToneSelector(value: Tone.honest, onChanged: (_) {}),
        ),
      ),
    );
    final pills = tester.widgetList<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    expect(pills, isNotEmpty);
    for (final pill in pills) {
      expect(pill.duration, Duration.zero);
    }
  });

  testWidgets('tone segments keep a 44px pill inside a 48px tap target', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ToneSelector(value: Tone.honest, onChanged: (_) {}),
        ),
      ),
    );
    final inkwells = find.byType(InkWell);
    final pills = find.byType(AnimatedContainer);
    expect(inkwells, findsNWidgets(Tone.values.length));
    expect(pills, findsNWidgets(Tone.values.length));
    for (var i = 0; i < Tone.values.length; i++) {
      expect(tester.getSize(inkwells.at(i)).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(pills.at(i)).height, 44);
    }
  });
}
