import 'package:phone_biography/config/app_config.dart';

/// Why a generated story was rejected.
enum ValidationIssue { empty, tooShort, tooLong, clockTime, locationClaim }

/// The list of problems found in a generated story.
class ValidationResult {
  const ValidationResult(this.issues);

  final List<ValidationIssue> issues;

  bool get isValid => issues.isEmpty;
}

final RegExp _clock24 = RegExp(r'\b([01]?\d|2[0-3]):[0-5]\d\b');
final RegExp _clock12 = RegExp(r'\b\d{1,2}\s?(am|pm)\b', caseSensitive: false);
final RegExp _destination = RegExp(
  r'\b(at|to|from)\s+(home|work|the office|the gym|school|the store)\b',
  caseSensitive: false,
);
final RegExp _placeWord = RegExp(
  r'\b(address|street|avenue|city|neighborhood)\b',
  caseSensitive: false,
);

/// Rejects generated text that is empty, wrongly sized, or leaks a clock time
/// or a place. Rough phases such as "afternoon" are allowed.
ValidationResult validateStory(String text) {
  final issues = <ValidationIssue>[];

  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    issues.add(ValidationIssue.empty);
  } else {
    final words = trimmed.split(RegExp(r'\s+')).length;
    if (words < storyMinWords) issues.add(ValidationIssue.tooShort);
    if (words > storyMaxWords) issues.add(ValidationIssue.tooLong);
  }

  if (_clock24.hasMatch(text) || _clock12.hasMatch(text)) {
    issues.add(ValidationIssue.clockTime);
  }
  if (_destination.hasMatch(text) || _placeWord.hasMatch(text)) {
    issues.add(ValidationIssue.locationClaim);
  }

  return ValidationResult(issues);
}
