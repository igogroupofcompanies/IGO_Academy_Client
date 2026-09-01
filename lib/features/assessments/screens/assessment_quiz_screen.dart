import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/assessment_model.dart';
import '../providers/assessment_provider.dart';
import 'widgets/cloze_question_view.dart';

class AssessmentQuizScreen extends ConsumerStatefulWidget {
  final AssessmentModel assessment;

  const AssessmentQuizScreen({super.key, required this.assessment});

  @override
  ConsumerState<AssessmentQuizScreen> createState() =>
      _AssessmentQuizScreenState();
}

class _AssessmentQuizScreenState extends ConsumerState<AssessmentQuizScreen> {
  /// Choice (MCQ / true-false) and descriptive answers: questionId → answer.
  final Map<String, String> _answers = {};

  /// Cloze answers: questionId → { blankId → text }.
  final Map<String, Map<String, String>> _clozeAnswers = {};

  int _currentIndex = 0;
  bool _submitting = false;

  // Timer
  Timer? _timer;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    if (widget.assessment.timerMins != null) {
      _secondsLeft = widget.assessment.timerMins! * 60;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_secondsLeft <= 1) {
          _timer?.cancel();
          _submit(forced: true);
        } else {
          setState(() => _secondsLeft--);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  AssessmentQuestion get _currentQ =>
      widget.assessment.questions[_currentIndex];

  bool get _isLast =>
      _currentIndex == widget.assessment.questions.length - 1;

  void _select(String option) =>
      setState(() => _answers[_currentQ.id] = option);

  /// A question counts as "answered" for the progress bar / submit warning.
  bool _isAnswered(AssessmentQuestion q) {
    if (q.isCloze) {
      final a = _clozeAnswers[q.id];
      if (a == null || q.blanks.isEmpty) return false;
      return q.blanks.every((b) => (a[b.id] ?? '').trim().isNotEmpty);
    }
    return (_answers[q.id] ?? '').trim().isNotEmpty;
  }

  int get _answeredCount =>
      widget.assessment.questions.where(_isAnswered).length;

  void _next() {
    if (_currentIndex < widget.assessment.questions.length - 1) {
      setState(() => _currentIndex++);
    }
  }

  void _prev() {
    if (_currentIndex > 0) setState(() => _currentIndex--);
  }

  Future<void> _submit({bool forced = false}) async {
    if (!forced) {
      final unanswered = widget.assessment.questions
          .where((q) => !_isAnswered(q))
          .length;
      if (unanswered > 0) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Submit Quiz?'),
            content: Text('$unanswered question(s) unanswered. Submit anyway?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go Back')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit')),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }

    setState(() => _submitting = true);
    try {
      final result = await submitAssessment(
        assessment: widget.assessment,
        selectedAnswers: _answers,
        clozeAnswers: _clozeAnswers,
      );
      if (mounted) {
        context.pushReplacement('/assessment-result', extra: result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
        setState(() => _submitting = false);
      }
    }
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _choiceTile(int i, String opt, String? selected) {
    final isSelected = selected == opt;
    final letter = String.fromCharCode(65 + i);
    return GestureDetector(
      onTap: () => _select(opt),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.2)
              : Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : Colors.white.withOpacity(0.1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary
                    : Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(letter,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(opt,
                  style: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : Colors.white.withOpacity(0.8),
                    fontSize: 14,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.w400,
                  )),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.primary, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final questions = widget.assessment.questions;
    final q = _currentQ;
    final selected = _answers[q.id];
    final answered = _answeredCount;

    return Scaffold(
      backgroundColor: const Color(0xFF0C2014),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.arrow_back_ios_rounded, size: 16, color: Colors.white),
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          widget.assessment.title,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
        actions: [
          if (widget.assessment.timerMins != null)
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _secondsLeft < 60
                    ? Colors.red.withOpacity(0.8)
                    : Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '⏱ ${_formatTime(_secondsLeft)}',
                style: TextStyle(
                  color: _secondsLeft < 60 ? Colors.white : Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Progress bar
          LinearProgressIndicator(
            value: (answered) / questions.length,
            backgroundColor: Colors.white.withOpacity(0.1),
            color: AppColors.primary,
            minHeight: 3,
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Question counter
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Question ${_currentIndex + 1} of ${questions.length}',
                        style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
                      ),
                      Text(
                        '$answered/${questions.length} answered',
                        style: const TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  if (q.isCloze)
                    ClozeQuestionView(
                      key: ValueKey('cloze-${q.id}'),
                      question: q,
                      answers: _clozeAnswers[q.id] ?? const {},
                      onChanged: (m) =>
                          setState(() => _clozeAnswers[q.id] = m),
                    )
                  else ...[
                    // Question text
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.12)),
                      ),
                      child: Text(
                        q.text,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            height: 1.5),
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (q.isDescriptive)
                      _DescriptiveField(
                        key: ValueKey('desc-${q.id}'),
                        initialValue: _answers[q.id] ?? '',
                        onChanged: (v) => setState(() => _answers[q.id] = v),
                      )
                    else
                      // Options (MCQ / true-false)
                      ...q.options.asMap().entries.map(
                          (e) => _choiceTile(e.key, e.value, selected)),
                  ],
                ],
              ),
            ),
          ),

          // Navigation
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            decoration: BoxDecoration(
              color: const Color(0xFF0C2014),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, -4))],
            ),
            child: Row(
              children: [
                if (_currentIndex > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _prev,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withOpacity(0.3)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('← Previous'),
                    ),
                  ),
                if (_currentIndex > 0) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: _isLast
                      ? ElevatedButton(
                          onPressed: _submitting ? null : () => _submit(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _submitting
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Text('Submit Quiz', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        )
                      : ElevatedButton(
                          onPressed: _next,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Next →', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Multi-line free-text input for descriptive questions. Keeps its own
/// controller so the cursor / text survive parent rebuilds.
class _DescriptiveField extends StatefulWidget {
  const _DescriptiveField({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  State<_DescriptiveField> createState() => _DescriptiveFieldState();
}

class _DescriptiveFieldState extends State<_DescriptiveField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      onChanged: widget.onChanged,
      minLines: 4,
      maxLines: 10,
      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
      cursorColor: AppColors.primary,
      decoration: InputDecoration(
        hintText: 'Type your answer…',
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }
}
