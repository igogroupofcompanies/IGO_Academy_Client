/// A showcase course shown in the "Popular Courses" list on the home screen.
///
/// Served by the `popular-courses` edge function, which resolves the stored
/// storage paths to public URLs before returning them.
class PopularCourse {
  const PopularCourse({
    required this.id,
    required this.title,
    required this.instructor,
    required this.description,
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.durationLabel,
    required this.level,
    required this.learningPoints,
    required this.rating,
    required this.lessonCount,
    required this.enquiryCategoryId,
  });

  final String id;
  final String title;
  final String instructor;
  final String description;
  final String? videoUrl;
  final String? thumbnailUrl;
  final String durationLabel;
  final String level;
  final List<String> learningPoints;
  final double? rating;
  final int lessonCount;
  final String? enquiryCategoryId;

  factory PopularCourse.fromJson(Map<String, dynamic> json) {
    return PopularCourse(
      id: json['id']?.toString() ?? '',
      title: (json['title'] as String?)?.trim() ?? 'Untitled course',
      instructor: (json['instructor'] as String?)?.trim() ?? 'IGO Academy',
      description: (json['description'] as String?)?.trim() ?? '',
      videoUrl: _cleanUrl(json['videoUrl']),
      thumbnailUrl: _cleanUrl(json['thumbnailUrl']),
      durationLabel: (json['durationLabel'] as String?)?.trim() ?? '',
      level: (json['level'] as String?)?.trim().isNotEmpty == true
          ? (json['level'] as String).trim()
          : 'All Levels',
      learningPoints: (json['learningPoints'] as List?)
              ?.map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList() ??
          const [],
      rating: (json['rating'] as num?)?.toDouble(),
      lessonCount: (json['lessonCount'] as num?)?.toInt() ?? 0,
      enquiryCategoryId: (json['enquiryCategoryId'] as String?)?.trim(),
    );
  }

  static String? _cleanUrl(dynamic value) {
    final v = value?.toString().trim() ?? '';
    return v.isEmpty ? null : v;
  }
}
