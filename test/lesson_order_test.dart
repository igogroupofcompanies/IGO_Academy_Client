import 'package:flutter_test/flutter_test.dart';
import 'package:igo_academy/shared/models/lesson_model.dart';

LessonModel _m(int n, {DateTime? createdAt, String? title}) => LessonModel(
      id: 'id-$n',
      courseId: 'c',
      title: title ?? 'M$n',
      orderIndex: n,
      createdAt: createdAt,
    );

void main() {
  test('sortLessons orders shuffled modules M1..M15', () {
    final shuffled = [for (var i = 1; i <= 15; i++) _m(i)]
      ..shuffle();
    final reversed = [for (var i = 15; i >= 1; i--) _m(i)];

    for (final input in [shuffled, reversed]) {
      final out = sortLessons(input);
      expect(out.map((l) => l.title).toList(),
          [for (var i = 1; i <= 15; i++) 'M$i']);
    }
  });

  test('ties on orderIndex fall back to createdAt ascending', () {
    final t = DateTime.utc(2026, 1, 1);
    final out = sortLessons([
      _m(1, title: 'late', createdAt: t.add(const Duration(hours: 2))),
      _m(1, title: 'early', createdAt: t),
    ]);
    expect(out.map((l) => l.title), ['early', 'late']);
  });

  test('stray high order_index row (Summary at 16) sorts last', () {
    final out = sortLessons([
      _m(16, title: 'Summary'),
      for (var i = 15; i >= 1; i--) _m(i),
    ]);
    expect(out.last.title, 'Summary');
    expect(out.first.title, 'M1');
  });

  test('sortLessons does not mutate its input', () {
    final input = [_m(2), _m(1)];
    sortLessons(input);
    expect(input.first.orderIndex, 2);
  });
}
