import 'answer_matching.dart';

/// One blank inside a cloze (fill-in-the-blank) question.
class ClozeBlank {
  const ClozeBlank({
    required this.id,
    required this.position,
    required this.correctAnswers,
    this.caseSensitive = false,
  });

  /// Stable identifier, e.g. `b1`. Used as the key for the learner's answer.
  final String id;

  /// 1-based order of this blank within the question text.
  final int position;

  /// Accepted answers. The first is treated as the canonical one for review;
  /// any entry counts as correct.
  final List<String> correctAnswers;

  final bool caseSensitive;

  String get canonicalAnswer =>
      correctAnswers.isNotEmpty ? correctAnswers.first : '';

  bool accepts(String? given) =>
      given != null &&
      matchesAnswer(given, correctAnswers, caseSensitive: caseSensitive);

  factory ClozeBlank.fromJson(Map<String, dynamic> json, int fallbackPosition) {
    final rawAnswers = json['correct_answers'] ?? json['answers'];
    final answers = <String>[
      if (rawAnswers is List) ...rawAnswers.map((e) => e.toString()),
      if (rawAnswers is String) rawAnswers,
      if (json['correct_answer'] != null) json['correct_answer'].toString(),
    ].where((e) => e.trim().isNotEmpty).toList();

    return ClozeBlank(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? json['id'] as String
          : 'b$fallbackPosition',
      position: (json['position'] as num?)?.toInt() ?? fallbackPosition,
      correctAnswers: answers,
      caseSensitive: json['case_sensitive'] as bool? ?? false,
    );
  }
}

/// Result of grading a cloze question.
class ClozeGrade {
  const ClozeGrade({
    required this.earned,
    required this.maxMarks,
    required this.perBlankCorrect,
  });

  final double earned;
  final double maxMarks;

  /// blankId -> was that blank answered correctly.
  final Map<String, bool> perBlankCorrect;

  int get correctBlanks =>
      perBlankCorrect.values.where((v) => v).length;
  int get totalBlanks => perBlankCorrect.length;
  bool get allCorrect => totalBlanks > 0 && correctBlanks == totalBlanks;
}

/// Grades a set of blank answers.
///
/// [questionMarks] is the total for the question; it is split equally across
/// blanks. [negativeMarks] (question level) is likewise split — applied per
/// blank only when that blank was answered but wrong. The final earned score is
/// clamped to `>= 0`.
ClozeGrade gradeCloze({
  required List<ClozeBlank> blanks,
  required Map<String, String> answers,
  required double questionMarks,
  double negativeMarks = 0,
}) {
  if (blanks.isEmpty) {
    return const ClozeGrade(earned: 0, maxMarks: 0, perBlankCorrect: {});
  }
  final perBlankMark = questionMarks / blanks.length;
  final perBlankNeg = negativeMarks / blanks.length;

  var earned = 0.0;
  final perBlank = <String, bool>{};

  for (final b in blanks) {
    final given = answers[b.id];
    final ok = b.accepts(given);
    perBlank[b.id] = ok;
    if (ok) {
      earned += perBlankMark;
    } else if ((given ?? '').trim().isNotEmpty) {
      earned -= perBlankNeg;
    }
  }

  return ClozeGrade(
    earned: earned < 0 ? 0 : earned,
    maxMarks: questionMarks,
    perBlankCorrect: perBlank,
  );
}

/// A parsed piece of cloze question text — either literal text or a blank slot.
class ClozeSegment {
  const ClozeSegment.text(this.text)
      : blank = null,
        blankIndex = -1;
  const ClozeSegment.blank(this.blank, this.blankIndex) : text = '';

  final String text;
  final ClozeBlank? blank;
  final int blankIndex; // 0-based index into the ordered blanks list

  bool get isBlank => blank != null;
}

/// Splits [questionText] into text + blank segments.
///
/// Supported blank markers, in priority order:
///   1. `{{blankId}}` or `{{1}}` — explicit token matched to a blank by id or
///      1-based position.
///   2. runs of 2+ underscores (`__`, `______`) — matched to blanks in order.
///
/// Any blanks not consumed by markers are appended at the end so every blank
/// still gets an input.
List<ClozeSegment> parseCloze(String questionText, List<ClozeBlank> blanks) {
  final ordered = [...blanks]..sort((a, b) => a.position.compareTo(b.position));
  final byId = {for (final b in ordered) b.id: b};

  final tokenRe = RegExp(r'\{\{\s*([A-Za-z0-9_-]+)\s*\}\}');
  final hasTokens = tokenRe.hasMatch(questionText);
  final segments = <ClozeSegment>[];
  final used = <String>{};

  if (hasTokens) {
    var last = 0;
    for (final m in tokenRe.allMatches(questionText)) {
      if (m.start > last) {
        segments.add(ClozeSegment.text(questionText.substring(last, m.start)));
      }
      final key = m.group(1)!;
      ClozeBlank? blank = byId[key];
      blank ??= ordered.firstWhere(
        (b) => b.position.toString() == key,
        orElse: () => ordered.isNotEmpty ? ordered.first : _empty,
      );
      final idx = ordered.indexOf(blank);
      if (blank.id.isNotEmpty) used.add(blank.id);
      segments.add(ClozeSegment.blank(blank, idx < 0 ? 0 : idx));
      last = m.end;
    }
    if (last < questionText.length) {
      segments.add(ClozeSegment.text(questionText.substring(last)));
    }
  } else {
    final underscoreRe = RegExp(r'_{2,}');
    var last = 0;
    var i = 0;
    for (final m in underscoreRe.allMatches(questionText)) {
      if (m.start > last) {
        segments.add(ClozeSegment.text(questionText.substring(last, m.start)));
      }
      final blank = i < ordered.length ? ordered[i] : null;
      if (blank != null) {
        used.add(blank.id);
        segments.add(ClozeSegment.blank(blank, i));
      } else {
        segments.add(ClozeSegment.text(m.group(0)!));
      }
      last = m.end;
      i++;
    }
    if (last < questionText.length) {
      segments.add(ClozeSegment.text(questionText.substring(last)));
    }
  }

  // Append any blanks the text never referenced.
  for (var idx = 0; idx < ordered.length; idx++) {
    if (!used.contains(ordered[idx].id)) {
      segments.add(const ClozeSegment.text(' '));
      segments.add(ClozeSegment.blank(ordered[idx], idx));
    }
  }
  return segments;
}

const ClozeBlank _empty =
    ClozeBlank(id: '', position: 0, correctAnswers: <String>[]);
