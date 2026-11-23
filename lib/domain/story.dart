import 'tone.dart';

/// A generated first-person story for one local calendar day.
class Story {
  const Story({
    required this.dayKey,
    required this.tone,
    required this.title,
    required this.body,
    required this.createdAt,
  });

  /// Local calendar day formatted `yyyy-MM-dd`; archive key.
  final String dayKey;

  final Tone tone;
  final String title;
  final String body;
  final DateTime createdAt;

  /// Words in the body, ignoring extra and multiline whitespace.
  int get wordCount {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  Map<String, dynamic> toJson() {
    return {
      'dayKey': dayKey,
      'tone': tone.name,
      'title': title,
      'body': body,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Story.fromJson(Map<String, dynamic> json) {
    return Story(
      dayKey: json['dayKey'] as String? ?? '',
      tone: _asTone(json['tone']),
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

Tone _asTone(Object? value) {
  for (final tone in Tone.values) {
    if (tone.name == value) return tone;
  }
  return Tone.honest;
}
