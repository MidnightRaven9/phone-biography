import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/ui/day_label.dart';

void main() {
  test('formats a valid local day key', () {
    expect(longDayLabel('2026-12-01'), 'Tuesday, 1 December');
    expect(shortDayLabel('2026-12-01'), '1 December 2026');
  });

  test('falls back to the raw key when parsing fails', () {
    expect(longDayLabel('not-a-day'), 'not-a-day');
    expect(shortDayLabel(''), '');
  });
}
