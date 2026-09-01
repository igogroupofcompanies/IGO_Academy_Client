import 'package:flutter_test/flutter_test.dart';
import 'package:igo_academy/features/assessments/domain/answer_matching.dart';
import 'package:igo_academy/features/assessments/domain/cloze.dart';
import 'package:igo_academy/shared/models/assessment_model.dart';

void main() {
  group('matchesAnswer', () {
    test('exact match', () {
      expect(matchesAnswer('Dart', ['Dart']), isTrue);
    });

    test('case-insensitive by default', () {
      expect(matchesAnswer('dart', ['Dart']), isTrue);
      expect(matchesAnswer('DART', ['Dart']), isTrue);
    });

    test('case-sensitive when requested', () {
      expect(matchesAnswer('dart', ['Dart'], caseSensitive: true), isFalse);
      expect(matchesAnswer('Dart', ['Dart'], caseSensitive: true), isTrue);
    });

    test('trims and collapses whitespace', () {
      expect(matchesAnswer('  Dart  ', ['Dart']), isTrue);
      expect(matchesAnswer('flutter   framework', ['flutter framework']),
          isTrue);
    });

    test('accepts any of several correct answers', () {
      expect(matchesAnswer('flutter framework', ['Flutter', 'flutter framework']),
          isTrue);
      expect(matchesAnswer('Flutter', ['Flutter', 'flutter framework']), isTrue);
    });

    test('empty answer never matches', () {
      expect(matchesAnswer('', ['Dart']), isFalse);
      expect(matchesAnswer('   ', ['Dart']), isFalse);
    });
  });

  group('gradeCloze — single blank', () {
    final blanks = [
      const ClozeBlank(id: 'b1', position: 1, correctAnswers: ['UI']),
    ];

    test('correct answer earns full marks', () {
      final g = gradeCloze(
          blanks: blanks, answers: {'b1': 'UI'}, questionMarks: 1);
      expect(g.earned, 1);
      expect(g.allCorrect, isTrue);
    });

    test('incorrect answer earns 0', () {
      final g = gradeCloze(
          blanks: blanks, answers: {'b1': 'API'}, questionMarks: 1);
      expect(g.earned, 0);
      expect(g.allCorrect, isFalse);
    });

    test('empty answer earns 0', () {
      final g =
          gradeCloze(blanks: blanks, answers: {'b1': ''}, questionMarks: 1);
      expect(g.earned, 0);
    });
  });

  group('gradeCloze — multiple blanks', () {
    final blanks = [
      const ClozeBlank(
          id: 'b1', position: 1, correctAnswers: ['Widgets', 'widget']),
      const ClozeBlank(id: 'b2', position: 2, correctAnswers: ['Dart']),
    ];

    test('all correct earns full marks', () {
      final g = gradeCloze(
        blanks: blanks,
        answers: {'b1': 'widgets', 'b2': 'DART'},
        questionMarks: 2,
      );
      expect(g.earned, 2);
      expect(g.allCorrect, isTrue);
      expect(g.correctBlanks, 2);
    });

    test('validates each blank independently', () {
      final g = gradeCloze(
        blanks: blanks,
        answers: {'b1': 'Widgets', 'b2': 'JavaScript'},
        questionMarks: 2,
      );
      expect(g.earned, 1); // 2 marks / 2 blanks
      expect(g.allCorrect, isFalse);
      expect(g.perBlankCorrect['b1'], isTrue);
      expect(g.perBlankCorrect['b2'], isFalse);
    });

    test('negative marking applies only to answered-wrong blanks', () {
      final g = gradeCloze(
        blanks: blanks,
        answers: {'b1': 'Widgets', 'b2': 'wrong'},
        questionMarks: 2,
        negativeMarks: 1,
      );
      // b1: +1 ; b2: -0.5 => 0.5
      expect(g.earned, closeTo(0.5, 0.0001));
    });

    test('earned score never goes below zero', () {
      final g = gradeCloze(
        blanks: blanks,
        answers: {'b1': 'x', 'b2': 'y'},
        questionMarks: 2,
        negativeMarks: 10,
      );
      expect(g.earned, 0);
    });
  });

  group('parseCloze', () {
    final blanks = [
      const ClozeBlank(id: 'b1', position: 1, correctAnswers: ['Widgets']),
      const ClozeBlank(id: 'b2', position: 2, correctAnswers: ['Dart']),
    ];

    test('splits on underscore runs in order', () {
      final segs = parseCloze(
          'Flutter uses ______ and ______ language.', blanks);
      final blankSegs = segs.where((s) => s.isBlank).toList();
      expect(blankSegs.length, 2);
      expect(blankSegs[0].blank!.id, 'b1');
      expect(blankSegs[1].blank!.id, 'b2');
    });

    test('supports {{id}} tokens', () {
      final segs =
          parseCloze('Uses {{b2}} language and {{b1}} for UI.', blanks);
      final blankSegs = segs.where((s) => s.isBlank).toList();
      expect(blankSegs[0].blank!.id, 'b2');
      expect(blankSegs[1].blank!.id, 'b1');
    });

    test('appends blanks the text never referenced', () {
      final segs = parseCloze('Flutter uses ______ for UI.', blanks);
      expect(segs.where((s) => s.isBlank).length, 2);
    });
  });

  group('AssessmentQuestion grading integration', () {
    test('cloze question via model', () {
      final q = AssessmentQuestion.fromJson({
        'id': 'q1',
        'type': 'cloze',
        'text': 'Flutter uses ______ and ______.',
        'points': 2,
        'blanks': [
          {
            'id': 'b1',
            'position': 1,
            'correct_answers': ['Widgets'],
            'case_sensitive': false
          },
          {
            'id': 'b2',
            'position': 2,
            'correct_answers': ['Dart'],
            'case_sensitive': false
          },
        ],
      });
      expect(q.isCloze, isTrue);
      expect(q.blanks.length, 2);
      final g = q.gradeClozeAnswers({'b1': 'widgets', 'b2': 'dart'});
      expect(g.earned, 2);
      expect(q.displayCorrectAnswer, 'Widgets  /  Dart');
    });

    test('mcq question still works and defaults to mcq type', () {
      final q = AssessmentQuestion.fromJson({
        'id': 'q1',
        'text': 'Capital of France?',
        'options': ['Paris', 'Berlin'],
        'correct_answer': 'Paris',
        'points': 1,
      });
      expect(q.type, QuestionType.mcq);
      expect(q.gradeChoice('Paris'), 1);
      expect(q.gradeChoice('paris'), 1); // case-insensitive
      expect(q.gradeChoice('Berlin'), 0);
      expect(q.gradeChoice(null), 0);
    });

    test('mcq negative marking', () {
      final q = AssessmentQuestion.fromJson({
        'id': 'q1',
        'text': 'x',
        'options': ['a', 'b'],
        'correct_answer': 'a',
        'points': 2,
        'negative_marks': 0.5,
      });
      expect(q.gradeChoice('b'), -0.5);
      expect(q.gradeChoice(null), 0); // unanswered = no penalty
    });
  });
}
