import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/models/assessment_model.dart';

final _client = Supabase.instance.client;

// Assessments for a course
final assessmentsProvider =
    FutureProvider.family<List<AssessmentModel>, String>((ref, courseId) async {
  final response = await _client
      .from('assessments')
      .select()
      .eq('course_id', courseId)
      .eq('is_published', true)
      .order('created_at');
  return (response as List)
      .map((e) => AssessmentModel.fromJson(e as Map<String, dynamic>))
      .toList();
});

// Stream of passed assessment IDs for the current user
final passedAssessmentIdsProvider = StreamProvider.autoDispose<List<String>>((ref) {
  final userId = _client.auth.currentUser?.id;
  if (userId == null) return Stream.value([]);

  return _client
      .from('assessment_submissions')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .map((data) => data
          .where((json) => json['passed'] == true)
          .map((json) => json['assessment_id'] as String)
          .toList());
});

// Previous submission for an assessment
final mySubmissionProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, assessmentId) async {
  final userId = _client.auth.currentUser?.id;
  if (userId == null) return null;
  final response = await _client
      .from('assessment_submissions')
      .select()
      .eq('assessment_id', assessmentId)
      .eq('user_id', userId)
      .order('submitted_at', ascending: false)
      .limit(1)
      .maybeSingle();
  return response as Map<String, dynamic>?;
});

// Submit quiz answers.
//
// Grades every supported question type:
//  - MCQ / true-false  : exact match (case-insensitive), optional negative marks
//  - cloze             : per-blank marks (question marks split across blanks),
//                        trim + case rules + alternative answers
//  - descriptive       : not auto-graded (contributes 0 to the auto score;
//                        marked for manual review)
//
// The final percentage is earned marks / total marks so multi-mark and
// multi-blank questions are weighted correctly. `correctCount` = number of
// fully-correct questions (for the results header).
Future<AssessmentResult> submitAssessment({
  required AssessmentModel assessment,
  required Map<String, String> selectedAnswers, // questionId → choice / text
  Map<String, Map<String, String>> clozeAnswers = const {}, // qId → blankId → text
}) async {
  final userId = _client.auth.currentUser?.id;
  if (userId == null) throw Exception('Not logged in');

  var earned = 0.0;
  var totalMarks = 0.0;
  var correct = 0;

  final Map<String, String> correctAnswers = {};
  final Map<String, String> givenAnswers = {};
  final Map<String, bool> questionCorrect = {};
  final Map<String, String?> explanations = {};

  for (final q in assessment.questions) {
    totalMarks += q.maxMarks;
    correctAnswers[q.id] = q.displayCorrectAnswer;
    explanations[q.id] = q.explanation;

    if (q.isCloze) {
      final blankAns = clozeAnswers[q.id] ?? const {};
      final grade = q.gradeClozeAnswers(blankAns);
      earned += grade.earned;
      questionCorrect[q.id] = grade.allCorrect;
      if (grade.allCorrect) correct++;
      givenAnswers[q.id] = q.blanks
          .map((b) => (blankAns[b.id] ?? '').trim().isEmpty
              ? '—'
              : blankAns[b.id]!.trim())
          .join('  /  ');
    } else if (q.isDescriptive) {
      givenAnswers[q.id] = selectedAnswers[q.id] ?? '';
      questionCorrect[q.id] = false; // pending manual review
    } else {
      final a = selectedAnswers[q.id];
      givenAnswers[q.id] = a ?? '';
      final marks = q.gradeChoice(a);
      earned += marks;
      final ok = marks > 0 && marks >= q.maxMarks;
      questionCorrect[q.id] = ok;
      if (ok) correct++;
    }
  }

  if (earned < 0) earned = 0;
  final total = assessment.questions.length;
  final scorePercent =
      totalMarks > 0 ? (earned / totalMarks) * 100 : 0.0;
  final passed = scorePercent >= assessment.passScore;

  // Persist. `answers` keeps both maps so a review can be rebuilt later.
  await _client.from('assessment_submissions').insert({
    'assessment_id': assessment.id,
    'user_id': userId,
    'answers': {
      'choice': selectedAnswers,
      'cloze': clozeAnswers,
    },
    'score': scorePercent,
    'earned_marks': earned,
    'total_marks': totalMarks,
    'passed': passed,
  });

  return AssessmentResult(
    courseId: assessment.courseId,
    totalQuestions: total,
    correctCount: correct,
    scorePercent: scorePercent,
    passed: passed,
    passScore: assessment.passScore,
    earnedMarks: earned,
    totalMarks: totalMarks,
    selectedAnswers: givenAnswers,
    correctAnswers: correctAnswers,
    questionCorrect: questionCorrect,
    explanations: explanations,
  );
}
