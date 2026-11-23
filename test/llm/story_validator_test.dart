import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/llm/story_validator.dart';

void main() {
  group('validateStory length', () {
    test('rejects empty text', () {
      final result = validateStory('   \n  ');
      expect(result.issues, contains(ValidationIssue.empty));
      expect(result.isValid, isFalse);
    });

    test('rejects a story below the word minimum', () {
      final body = List.filled(99, 'word').join(' ');
      expect(validateStory(body).issues, contains(ValidationIssue.tooShort));
    });

    test('rejects a story above the word maximum', () {
      final body = List.filled(181, 'word').join(' ');
      expect(validateStory(body).issues, contains(ValidationIssue.tooLong));
    });

    test('accepts the word limit boundaries', () {
      expect(validateStory(List.filled(100, 'word').join(' ')).isValid, isTrue);
      expect(validateStory(List.filled(180, 'word').join(' ')).isValid, isTrue);
    });

    test('accepts a 150 word story with counts and rough time', () {
      final body = List.filled(150, 'word').join(' ');
      expect(validateStory(body).isValid, isTrue);
    });

    test('counts words by trimming and splitting on whitespace', () {
      final body = '${List.filled(99, 'word').join(' ')}  \n\t last';
      expect(validateStory(body).isValid, isTrue);
    });
  });

  group('validateStory clock times', () {
    test('rejects a clock time', () {
      expect(
        validateStory('I waited until 13:40 and then you came back.').issues,
        contains(ValidationIssue.clockTime),
      );
    });

    test('rejects a twelve hour clock time with a space and mixed case', () {
      expect(
        validateStory('You set me down at 9 Am and picked me up at 4pm.').issues,
        contains(ValidationIssue.clockTime),
      );
    });

    test('accepts rough phases of day', () {
      final body =
          '${List.filled(75, 'word').join(' ')} early '
          '${List.filled(74, 'word').join(' ')}';
      expect(validateStory('$body afternoon later after dark').issues,
          isNot(contains(ValidationIssue.clockTime)));
    });
  });

  group('validateStory locations', () {
    test('rejects a location claim', () {
      expect(
        validateStory('You walked to the gym in the afternoon.').issues,
        contains(ValidationIssue.locationClaim),
      );
    });

    test('rejects named destination patterns', () {
      for (final phrase in [
        'at home',
        'to work',
        'from the office',
        'to school',
        'to the store',
      ]) {
        expect(validateStory('You went $phrase once.').issues,
            contains(ValidationIssue.locationClaim), reason: phrase);
      }
    });

    test('rejects place words', () {
      for (final word in [
        'address',
        'street',
        'avenue',
        'city',
        'neighborhood',
      ]) {
        expect(validateStory('That $word was somewhere nearby.').issues,
            contains(ValidationIssue.locationClaim), reason: word);
      }
    });
  });

  test('reports every issue found and builds a valid result from no issues', () {
    final issues = validateStory('You went to the gym at 13:40.').issues;
    expect(issues, containsAll([
      ValidationIssue.tooShort,
      ValidationIssue.clockTime,
      ValidationIssue.locationClaim,
    ]));
    expect(const ValidationResult([]).isValid, isTrue);
    expect(ValidationResult([ValidationIssue.empty]).isValid, isFalse);
  });
}
