import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:phone_biography/main.dart';

void main() {
  testWidgets('app shell renders', (tester) async {
    await tester.pumpWidget(const PhoneBiographyApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
