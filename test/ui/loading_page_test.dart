import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/loading_page.dart';

void main() {
  testWidgets('loading page is branded and keeps light system icons', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const LoadingPage()),
    );
    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text('Phone Biography'), findsOneWidget);
    expect(find.text("Preparing tonight's entry"), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(region.value.statusBarIconBrightness, Brightness.light);
  });
}
