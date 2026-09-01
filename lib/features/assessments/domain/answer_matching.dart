/// Pure answer-matching helpers shared by cloze grading (and reusable for any
/// free-text question type). No Flutter / Supabase imports — unit-testable.

/// Normalise a free-text answer: trim ends and collapse internal whitespace.
String normalizeAnswer(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ');

/// True if [given] matches any entry in [accepted].
///
/// - Leading/trailing and repeated inner spaces are ignored.
/// - When [caseSensitive] is false, comparison is case-insensitive.
/// - An empty [given] never matches.
bool matchesAnswer(
  String given,
  List<String> accepted, {
  bool caseSensitive = false,
}) {
  final g = normalizeAnswer(given);
  if (g.isEmpty) return false;
  for (final raw in accepted) {
    final a = normalizeAnswer(raw);
    if (a.isEmpty) continue;
    if (caseSensitive ? g == a : g.toLowerCase() == a.toLowerCase()) {
      return true;
    }
  }
  return false;
}
