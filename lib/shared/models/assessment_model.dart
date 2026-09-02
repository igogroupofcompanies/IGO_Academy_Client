import '../../features/assessments/domain/answer_matching.dart';
import '../../features/assessments/domain/cloze.dart';

enum QuestionType {
  mcq,
  trueFalse,
  cloze,
  descriptive;

  static QuestionType fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'cloze':
      case 'fill_blank':
      case 'fill_in_the_blank':
        return QuestionType.cloze;
      case 'true_false':
      case 'truefalse':
      case 'boolean':
        return QuestionType.trueFalse;
      case 'descriptive':
      case 'text':
      case 'long_answer':
        return QuestionType.descriptive;
      default:
        return QuestionType.mcq;
    }
  }

  String get wire => switch (this) {
        QuestionType.mcq => 'mcq',
        QuestionType.trueFalse => 'true_false',
        QuestionType.cloze => 'cloze',
        QuestionType.descriptive => 'descriptive',
      };
}

class AssessmentQuestion {
  final String id;
  final String text;
  final QuestionType type;

  // MCQ / true-false
  final List<String> options;
  final String correctAnswer;

  // Cloze
  final List<ClozeBlank> blanks;

  final int points;
  final double negativeMarks;
  final String? explanation;
  final int order;

  const AssessmentQuestion({
    required this.id,
    required this.text,
    this.type = QuestionType.mcq,
    this.options = const [],
    this.correctAnswer = '',
    this.blanks = const [],
    this.points = 1,
    this.negativeMarks = 0,
    this.explanation,
    this.order = 0,
  });

  bool get isCloze => type == QuestionType.cloze;
  bool get isDescriptive => type == QuestionType.descriptive;
  bool get isChoice =>
      type == QuestionType.mcq || type == QuestionType.trueFalse;

  /// Full marks available for this question.
  double get maxMarks => points.toDouble();

  // ---- Grading -----------------------------------------------------------

  /// Grade a single-answer (MCQ / true-false) response. Returns the marks
  /// earned (may be negative if negative marking is configured and the learner
  /// answered incorrectly). An unanswered question scores 0.
  double gradeChoice(String? given) {
    if (given == null || given.trim().isEmpty) return 0;
    final ok = matchesAnswer(given, [correctAnswer], caseSensitive: false);
    if (ok) return points.toDouble();
    return negativeMarks > 0 ? -negativeMarks : 0;
  }

  /// Grade a cloze response (blankId -> text).
  ClozeGrade gradeClozeAnswers(Map<String, String> blankAnswers) => gradeCloze(
        blanks: blanks,
        answers: blankAnswers,
        questionMarks: points.toDouble(),
        negativeMarks: negativeMarks,
      );

  /// Human-readable canonical answer, for the result review screen.
  String get displayCorrectAnswer {
    if (isCloze) {
      return blanks.map((b) => b.canonicalAnswer).join('  /  ');
    }
    return correctAnswer;
  }

  factory AssessmentQuestion.fromJson(Map<String, dynamic> json) {
    final type = QuestionType.fromString(json['type'] as String?);

    final rawBlanks = json['blanks'];
    final blanks = <ClozeBlank>[];
    if (rawBlanks is List) {
      for (var i = 0; i < rawBlanks.length; i++) {
        final b = rawBlanks[i];
        if (b is Map<String, dynamic>) {
          blanks.add(ClozeBlank.fromJson(b, i + 1));
        } else if (b is Map) {
          blanks.add(ClozeBlank.fromJson(Map<String, dynamic>.from(b), i + 1));
        }
      }
    }

    return AssessmentQuestion(
      id: json['id'] as String? ?? '',
      text: (json['text'] ?? json['question_text'] ?? '') as String,
      type: type,
      options: (json['options'] as List<dynamic>?)?.cast<String>() ?? const [],
      correctAnswer:
          (json['correct_answer'] ?? json['correctAnswer'] ?? '') as String,
      blanks: blanks,
      points: (json['points'] ?? json['marks'] as num?)?.toInt() ?? 1,
      negativeMarks:
          (json['negative_marks'] as num?)?.toDouble() ?? 0,
      explanation: json['explanation'] as String?,
      order: (json['order'] ?? json['question_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class AssessmentModel {
  final String id;
  final String courseId;

  /// The class module (lesson) this assessment belongs to, when the LMS sync
  /// provides it. Null = not linked → the app falls back to pairing by order.
  final String? classModuleId;
  final String title;
  final List<AssessmentQuestion> questions;
  final int maxScore;
  final int passScore;
  final int maxAttempts;
  final int? timerMins;

  const AssessmentModel({
    required this.id,
    required this.courseId,
    this.classModuleId,
    required this.title,
    required this.questions,
    this.maxScore = 100,
    this.passScore = 60,
    this.maxAttempts = 1,
    this.timerMins,
  });

  /// Sum of every question's full marks.
  double get totalMarks =>
      questions.fold(0.0, (sum, q) => sum + q.maxMarks);

  factory AssessmentModel.fromJson(Map<String, dynamic> json) {
    final rawQ = json['questions'];
    List<AssessmentQuestion> questions = [];
    if (rawQ is List) {
      questions = rawQ
          .whereType<Map>()
          .map((q) =>
              AssessmentQuestion.fromJson(Map<String, dynamic>.from(q)))
          .toList();
      questions.sort((a, b) => a.order.compareTo(b.order));
    }
    return AssessmentModel(
      id: json['id'] as String,
      courseId: json['course_id'] as String,
      classModuleId: (json['class_module_id'] ?? json['module_id']) as String?,
      title: json['title'] as String,
      questions: questions,
      maxScore: json['max_score'] as int? ?? 100,
      passScore: json['pass_score'] as int? ?? 60,
      maxAttempts: json['max_attempts'] as int? ?? 1,
      timerMins: json['timer_mins'] as int?,
    );
  }
}

class AssessmentResult {
  final String courseId;
  final int totalQuestions;
  final int correctCount;
  final double scorePercent;
  final bool passed;
  final int passScore;
  final double earnedMarks;
  final double totalMarks;
  final Map<String, String> selectedAnswers; // questionId → learner answer(s)
  final Map<String, String> correctAnswers; // questionId → correct answer(s)
  final Map<String, bool> questionCorrect; // questionId → fully correct
  final Map<String, String?> explanations; // questionId → explanation (nullable)

  const AssessmentResult({
    required this.courseId,
    required this.totalQuestions,
    required this.correctCount,
    required this.scorePercent,
    required this.passed,
    required this.passScore,
    this.earnedMarks = 0,
    this.totalMarks = 0,
    required this.selectedAnswers,
    required this.correctAnswers,
    this.questionCorrect = const {},
    this.explanations = const {},
  });
}
