import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/models/assessment_model.dart';
import '../../domain/cloze.dart';

/// Renders a cloze (fill-in-the-blank) question: the passage text with an inline
/// text field for every blank. Styled for the dark assessment screen.
///
/// State (the per-blank text) is owned by the parent via [answers] +
/// [onChanged] so it survives navigation between questions.
class ClozeQuestionView extends StatefulWidget {
  const ClozeQuestionView({
    super.key,
    required this.question,
    required this.answers,
    required this.onChanged,
  });

  final AssessmentQuestion question;

  /// blankId -> current text.
  final Map<String, String> answers;

  /// Called with the full updated map whenever any blank changes.
  final ValueChanged<Map<String, String>> onChanged;

  @override
  State<ClozeQuestionView> createState() => _ClozeQuestionViewState();
}

class _ClozeQuestionViewState extends State<ClozeQuestionView> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant ClozeQuestionView old) {
    super.didUpdateWidget(old);
    if (old.question.id != widget.question.id) {
      _disposeControllers();
      _syncControllers();
    }
  }

  void _syncControllers() {
    for (final b in widget.question.blanks) {
      _controllers[b.id] =
          TextEditingController(text: widget.answers[b.id] ?? '');
    }
  }

  void _disposeControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _emit(String blankId, String value) {
    final next = <String, String>{
      for (final b in widget.question.blanks)
        b.id: _controllers[b.id]?.text ?? (widget.answers[b.id] ?? ''),
    };
    next[blankId] = value;
    widget.onChanged(next);
  }

  void _reset() {
    for (final c in _controllers.values) {
      c.clear();
    }
    widget.onChanged({for (final b in widget.question.blanks) b.id: ''});
  }

  @override
  Widget build(BuildContext context) {
    final segments = parseCloze(widget.question.text, widget.question.blanks);
    final anyFilled =
        _controllers.values.any((c) => c.text.trim().isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 10,
            children: [
              for (final seg in segments)
                if (seg.isBlank)
                  _BlankField(
                    number: seg.blankIndex + 1,
                    controller: _controllers[seg.blank!.id],
                    onChanged: (v) => _emit(seg.blank!.id, v),
                  )
                else
                  _RichText(seg.text),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.edit_note_rounded,
                size: 16, color: Colors.white.withValues(alpha: 0.5)),
            const SizedBox(width: 6),
            Text(
              widget.question.blanks.length == 1
                  ? 'Type the missing word in the blank'
                  : 'Fill in all ${widget.question.blanks.length} blanks',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5), fontSize: 12.5),
            ),
            const Spacer(),
            if (anyFilled)
              TextButton.icon(
                onPressed: _reset,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white.withValues(alpha: 0.7),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: const Text('Reset', style: TextStyle(fontSize: 12.5)),
              ),
          ],
        ),
      ],
    );
  }
}

class _RichText extends StatelessWidget {
  const _RichText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.7,
      ),
    );
  }
}

class _BlankField extends StatelessWidget {
  const _BlankField({
    required this.number,
    required this.controller,
    required this.onChanged,
  });

  final int number;
  final TextEditingController? controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 96, maxWidth: 200),
        child: IntrinsicWidth(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            textAlignVertical: TextAlignVertical.center,
            textCapitalization: TextCapitalization.none,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            cursorColor: AppColors.primary,
            decoration: InputDecoration(
              isDense: true,
              hintText: '($number)',
              hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.35),
                  fontWeight: FontWeight.w400),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              filled: true,
              fillColor: AppColors.primary.withValues(alpha: 0.14),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.5)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
