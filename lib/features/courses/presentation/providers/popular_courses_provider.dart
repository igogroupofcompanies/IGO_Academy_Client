import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_constants.dart';
import '../../data/popular_course.dart';

final _popularCoursesDioProvider = Provider<Dio>((_) => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    )));

/// Fetches the home-screen "Popular Courses" from the `popular-courses` edge
/// function. Returns an empty list on any failure so the section simply hides
/// itself instead of showing an error (the backend may not be deployed yet).
final popularCoursesProvider =
    FutureProvider<List<PopularCourse>>((ref) async {
  final dio = ref.watch(_popularCoursesDioProvider);
  try {
    final res = await dio.getUri(
      Uri.parse(ApiConstants.popularCoursesFn),
      options: Options(
        headers: {
          'apikey': ApiConstants.supabaseAnonKey,
          'Authorization': 'Bearer ${ApiConstants.supabaseAnonKey}',
        },
        validateStatus: (_) => true,
      ),
    );

    if (res.statusCode != 200) return const [];

    final body = res.data is String && (res.data as String).isNotEmpty
        ? jsonDecode(res.data as String)
        : res.data;

    final list = (body is Map ? body['courses'] : null);
    if (list is! List) return const [];

    return list
        .whereType<Map>()
        .map((e) => PopularCourse.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  } on DioException {
    return const [];
  } catch (_) {
    return const [];
  }
});

/// Convenience lookup used by the detail screen.
final popularCourseByIdProvider =
    Provider.family<PopularCourse?, String>((ref, id) {
  final courses = ref.watch(popularCoursesProvider).valueOrNull ?? const [];
  for (final c in courses) {
    if (c.id == id) return c;
  }
  return null;
});
