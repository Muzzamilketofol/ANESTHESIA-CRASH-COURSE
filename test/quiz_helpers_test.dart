import 'package:flutter_test/flutter_test.dart';
import 'package:szabmu_mcq_bank/quiz/quiz_helpers.dart';

void main() {
  group('QuizHelpers.extractOptions', () {
    test('extracts List<String> options', () {
      final q = {
        'options': ['A) Alpha', 'B) Beta', 'C) Gamma'],
      };
      expect(QuizHelpers.extractOptions(q), ['A) Alpha', 'B) Beta', 'C) Gamma']);
    });

    test('extracts List<Map> options with letter and text', () {
      final q = {
        'options': [
          {'letter': 'a', 'text': 'First'},
          {'letter': 'b', 'text': 'Second', 'isCorrect': true},
        ],
      };
      expect(QuizHelpers.extractOptions(q), ['A) First', 'B) Second']);
    });

    test('extracts Map<String, String> options sorted by key', () {
      final q = {
        'options': {'b': 'Beta', 'a': 'Alpha', 'c': 'Gamma'},
      };
      expect(QuizHelpers.extractOptions(q), ['A) Alpha', 'B) Beta', 'C) Gamma']);
    });

    test('extracts legacy option_a..option_d fields', () {
      final q = {
        'option_a': 'One',
        'option_b': 'Two',
        'option_c': 'Three',
      };
      expect(QuizHelpers.extractOptions(q), ['One', 'Two', 'Three']);
    });
  });

  group('QuizHelpers.getFullCorrectAnswer', () {
    test('resolves isCorrect flag from option map', () {
      final q = {
        'options': [
          {'letter': 'A', 'text': 'Wrong'},
          {'letter': 'B', 'text': 'Right', 'isCorrect': true},
        ],
      };
      final opts = QuizHelpers.extractOptions(q);
      expect(QuizHelpers.getFullCorrectAnswer(q, opts), 'B) Right');
    });

    test('resolves Cyprian option arrays and legacy answer flags', () {
      final options = [
        {'text': 'First', 'correct': false},
        {'text': 'Second', 'correct': true},
        {'text': 'Third', 'correct': false},
      ];
      for (final key in ['options', 'a']) {
        final question = {key: options};
        final extracted = QuizHelpers.extractOptions(question);
        expect(extracted, ['First', 'Second', 'Third']);
        expect(QuizHelpers.getFullCorrectAnswer(question, extracted), 'Second');
      }
    });

    test('resolves 0-based numeric index', () {
      final q = {
        'options': ['Compressed oxygen', 'Compressed air', 'Electricity'],
        'correctAnswer': '2',
      };
      final opts = QuizHelpers.extractOptions(q);
      expect(QuizHelpers.getFullCorrectAnswer(q, opts), 'Electricity');
    });

    test('resolves single letter against prefixed and unprefixed options', () {
      final opts = ['A) Propofol', 'B) Etomidate', 'C) Ketamine'];
      expect(
        QuizHelpers.getFullCorrectAnswer({'correctAnswer': 'b'}, opts),
        'B) Etomidate',
      );
      final plainOpts = ['Propofol', 'Etomidate', 'Ketamine'];
      expect(
        QuizHelpers.getFullCorrectAnswer({'correctAnswer': 'C'}, plainOpts),
        'Ketamine',
      );
    });

    test('uses a populated legacy correct field when the primary key is blank', () {
      final options = ['First', 'Second', 'Third'];
      expect(
        QuizHelpers.getFullCorrectAnswer({'correctAnswer': ' ', 'correct': 1}, options),
        'Second',
      );
    });

    test('does not interpret an unlabeled option starting with B as option B', () {
      final options = ['B lymphocytes', 'T lymphocytes', 'Neutrophils'];
      expect(
        QuizHelpers.getFullCorrectAnswer({'answer': 'B'}, options),
        'T lymphocytes',
      );
    });

    test('matches line-wrapped answer text to the option', () {
      final options = ['A) First choice', 'B) A line-wrapped option'];
      expect(
        QuizHelpers.getFullCorrectAnswer(
          {'correctAnswer': 'B) A line-wrapped\noption'},
          options,
        ),
        options[1],
      );
    });

    test('returns Unknown when answer is missing', () {
      expect(QuizHelpers.getFullCorrectAnswer({'options': ['A', 'B']}, ['A', 'B']), 'Unknown');
    });
  });

  group('QuizHelpers.isAnswerCorrect', () {
    test('normalizes case and extra whitespace', () {
      expect(QuizHelpers.isAnswerCorrect('  B)   Etomidate ', 'b) etomidate'), isTrue);
      expect(QuizHelpers.isAnswerCorrect('A) Propofol', 'B) Etomidate'), isFalse);
    });
  });
}
