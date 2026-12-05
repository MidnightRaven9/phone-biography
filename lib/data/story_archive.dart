import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/story.dart';

/// A local, per-local-day archive of generated stories.
///
/// All stories live under a single SharedPreferences key as one JSON-encoded
/// map of `dayKey -> jsonEncode(story.toJson())`. Serialization goes through
/// [Story.toJson] and [Story.fromJson] only.
class StoryArchive {
  StoryArchive(this.prefs);

  /// SharedPreferences key holding the whole archive as a single JSON string.
  static const String storageKey = 'stories';

  final SharedPreferences prefs;

  /// Stores [story], replacing any earlier story for the same local day.
  Future<void> save(Story story) async {
    final stories = _readAll();
    stories[story.dayKey] = jsonEncode(story.toJson());
    await _writeAll(stories);
  }

  /// Returns the story for [dayKey], or `null` when that day has none.
  Future<Story?> forDay(String dayKey) async {
    final encoded = _readAll()[dayKey];
    if (encoded == null) return null;
    return _decode(encoded);
  }

  /// Returns every readable story, ordered by [Story.dayKey] ascending.
  Future<List<Story>> all() async {
    final stories = _readAll().values.map(_decode).whereType<Story>().toList();
    stories.sort((a, b) => a.dayKey.compareTo(b.dayKey));
    return stories;
  }

  /// Removes the story for [dayKey]; does nothing when the day has none.
  Future<void> remove(String dayKey) async {
    final stories = _readAll();
    if (stories.remove(dayKey) == null) return;
    await _writeAll(stories);
  }

  Map<String, String> _readAll() {
    // Read untyped first: a preference written by another version or by hand
    // could be an int or bool, and `getString` would throw before the guards
    // below could treat it as an empty archive.
    final stored = prefs.get(storageKey);
    if (stored is! String || stored.isEmpty) return <String, String>{};
    final Object? decoded;
    try {
      decoded = jsonDecode(stored);
    } catch (_) {
      return <String, String>{};
    }
    if (decoded is! Map) return <String, String>{};
    return decoded.map(
      (key, value) =>
          MapEntry<String, String>(key.toString(), value.toString()),
    );
  }

  Future<void> _writeAll(Map<String, String> stories) {
    return prefs.setString(storageKey, jsonEncode(stories));
  }

  Story? _decode(String encoded) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic>) return null;
      return Story.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}
