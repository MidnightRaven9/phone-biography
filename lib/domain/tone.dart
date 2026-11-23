/// The narrator voices offered in v1. English labels only.
enum Tone {
  funny,
  sarcastic,
  honest,
  quiet;

  /// Lowercase voice name used as the display badge and prompt keyword.
  String get label => name;
}
