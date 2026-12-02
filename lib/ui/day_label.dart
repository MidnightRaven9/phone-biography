// English day labels for local `yyyy-MM-dd` keys, without an `intl` dependency.
// A malformed key is returned unchanged so an archive row never loses its raw
// value.
final RegExp _dayKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');

const List<String> _weekdays = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _months = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

DateTime? _parseDay(String dayKey) {
  if (!_dayKey.hasMatch(dayKey)) return null;
  final parsed = DateTime.tryParse(dayKey);
  if (parsed == null) return null;
  // tryParse normalises out-of-range components, so reject a date that does
  // not round-trip to the key the caller supplied.
  final year = dayKey.substring(0, 4);
  final month = dayKey.substring(5, 7);
  final day = dayKey.substring(8, 10);
  if (parsed.year.toString() != year ||
      parsed.month.toString().padLeft(2, '0') != month ||
      parsed.day.toString().padLeft(2, '0') != day) {
    return null;
  }
  return parsed;
}

/// `2026-12-01` becomes `Tuesday, 1 December`.
String longDayLabel(String dayKey) {
  final day = _parseDay(dayKey);
  if (day == null) return dayKey;
  return '${_weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]}';
}

/// `2026-12-01` becomes `1 December 2026`.
String shortDayLabel(String dayKey) {
  final day = _parseDay(dayKey);
  if (day == null) return dayKey;
  return '${day.day} ${_months[day.month - 1]} ${day.year}';
}
