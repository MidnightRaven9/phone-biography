import '../domain/day_facts.dart';

/// Collects one local calendar day of facts for a `yyyy-MM-dd` day key.
abstract class FactSource {
  Future<DayFacts> collect(String dayKey);
}

/// Resolves a local calendar date to a day key and collects its facts.
class FactRepository {
  const FactRepository(this.source);

  final FactSource source;

  Future<DayFacts> collectForDate(DateTime date) {
    final local = date.toLocal();
    return source.collect(_formatDayKey(local));
  }
}

/// Formats the date's local year, month and day as zero-padded `yyyy-MM-dd`.
String _formatDayKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
