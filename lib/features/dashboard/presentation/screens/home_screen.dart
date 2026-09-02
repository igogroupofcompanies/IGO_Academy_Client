import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/voice_assistant_bottom_sheet.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../../../courses/presentation/providers/course_provider.dart';
import '../../../courses/presentation/providers/popular_courses_provider.dart';
import '../../../courses/data/popular_course.dart';
import '../../../../shared/models/enrollment_model.dart';
import '../../../assessments/providers/assessment_provider.dart';
import '../../../../shared/models/assessment_model.dart';
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(userEnrollmentsStreamProvider);
    ref.invalidate(completedLessonIdsProvider);
    ref.invalidate(passedAssessmentIdsProvider);
    ref.invalidate(courseListProvider);
    ref.invalidate(popularCoursesProvider);
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Green header at the top — keep status-bar icons light so the clock,
      // network and battery stay visible.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(32),
                    bottomRight: Radius.circular(32),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: Column(
                      children: [
                        _HomeHeader(),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: -24,
                child: _SearchBar(),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _refresh(ref),
              color: AppColors.primary,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _SectionTitle(title: 'Featured Courses')),
                  SliverToBoxAdapter(child: _FeaturedCoursesCarousel()),
                  SliverToBoxAdapter(child: _SectionTitle(title: 'Continue Learning')),
                  SliverToBoxAdapter(child: _ContinueLearningList()),
                  SliverToBoxAdapter(child: _PopularCoursesSection()),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good Morning! 👋',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white70,
                      ),
                ),
                const SizedBox(height: 2),
                Text('Explore Courses', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => context.go(RouteNames.profile),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/logo/IGO Academy.jpg',
                width: 44,
                height: 44,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.go(RouteNames.search),
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Row(
                    children: [
                      const Icon(Icons.search, color: AppColors.textTertiary, size: 20),
                      const SizedBox(width: 10),
                      Text('Search courses, topics…',
                          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textTertiary)),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.mic_rounded, color: AppColors.primary, size: 22),
              onPressed: () => VoiceAssistantBottomSheet.show(context),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;

  const _SectionTitle({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: const Text('See All'),
            ),
        ],
      ),
    );
  }
}

class _FeaturedCoursesCarousel extends StatelessWidget {
  final List<Map<String, String>> _courses = const [
    {
      'title': 'Mushroom Cultivation',
      'image': 'assets/categories/Mushroom Cultivation.jpg',
    },
    {
      'title': 'Microgreens Production',
      'image': 'assets/categories/Microgreens Production.jpeg',
    },
    {
      'title': 'Polyhouse Training',
      'image': 'assets/categories/Polyhouse Training.jpeg',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return CarouselSlider(
      options: CarouselOptions(
        height: 200,
        autoPlay: true,
        enlargeCenterPage: true,
        viewportFraction: 0.85,
        autoPlayInterval: const Duration(seconds: 4),
      ),
      items: _courses.map((course) {
        return Builder(
          builder: (BuildContext context) {
            return GestureDetector(
              onTap: () => context.push(RouteNames.courseList),
              child: Container(
                width: MediaQuery.of(context).size.width,
                margin: const EdgeInsets.symmetric(horizontal: 5.0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  image: DecorationImage(
                    image: AssetImage(course['image']!),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      Colors.black.withOpacity(0.4),
                      BlendMode.darken,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('Featured', style: AppTextStyles.labelSmall.copyWith(color: Colors.white)),
                    ),
                    const Spacer(),
                    Text(
                      course['title']!,
                      style: AppTextStyles.titleLarge.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '24 lessons • 12h 30 min',
                      style: AppTextStyles.bodySmall.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      }).toList(),
    );
  }
}

class _ContinueLearningList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrollmentsAsync = ref.watch(userEnrollmentsStreamProvider);

    return enrollmentsAsync.when(
      data: (enrollments) {
        if (enrollments.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text('Start a course to see your progress here', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textTertiary)),
          );
        }
        return SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: enrollments.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              return _ContinueLearningCard(enrollment: enrollments[index]);
            },
          ),
        );
      },
      loading: () => const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      ),
      error: (e, st) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text('Failed to load progress', style: TextStyle(color: Colors.red)),
      ),
    );
  }
}

class _ContinueLearningCard extends ConsumerWidget {
  final EnrollmentModel enrollment;
  const _ContinueLearningCard({required this.enrollment});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courseAsync = ref.watch(courseDetailProvider(enrollment.courseId));
    final courseLessonsAsync = ref.watch(courseLessonsProvider(enrollment.courseId));
    final completedLessonIdsAsync = ref.watch(completedLessonIdsProvider);
    final assessmentsAsync = ref.watch(assessmentsProvider(enrollment.courseId));
    final passedAssessmentIdsAsync = ref.watch(passedAssessmentIdsProvider);

    return GestureDetector(
      onTap: () => context.push('/courses/${enrollment.courseId}'),
      child: Container(
        width: 260,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: courseAsync.when(
          data: (course) {
            if (course == null) return const SizedBox.shrink();
            
            int actualCompleted = enrollment.completedLessons;
            if (courseLessonsAsync.hasValue && 
                completedLessonIdsAsync.hasValue && 
                assessmentsAsync.hasValue && 
                passedAssessmentIdsAsync.hasValue) {
              
              final courseLessons = courseLessonsAsync.value!;
              final completedIds = completedLessonIdsAsync.value!;
              final courseAssessments = assessmentsAsync.value!;
              final passedIds = passedAssessmentIdsAsync.value!;
              
              final linked =
                  courseAssessments.any((a) => a.classModuleId != null);
              int openedCount = 0;
              for (int i = 0; i < courseLessons.length; i++) {
                bool isLocked = false;
                if (i > 0) {
                  final prevLesson = courseLessons[i - 1];
                  AssessmentModel? prevAssessment;
                  if (linked) {
                    for (final a in courseAssessments) {
                      if (a.classModuleId == prevLesson.id) {
                        prevAssessment = a;
                        break;
                      }
                    }
                  } else if (courseAssessments.length > i - 1) {
                    prevAssessment = courseAssessments[i - 1];
                  }
                  if (prevAssessment != null) {
                    isLocked = !passedIds.contains(prevAssessment.id);
                  } else {
                    isLocked = !completedIds.contains(prevLesson.id);
                  }
                }
                
                if (!isLocked) {
                  openedCount++;
                }
              }
              actualCompleted = openedCount;
            }

            final double calculatedPercent = course.totalLessons > 0
                ? (actualCompleted / course.totalLessons * 100)
                : 0.0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title, style: Theme.of(context).textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text('Module $actualCompleted of ${course.totalLessons}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: (calculatedPercent / 100).clamp(0.0, 1.0),
                  backgroundColor: AppColors.surfaceVariant,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 4),
                Text('${calculatedPercent.toStringAsFixed(0)}% complete',
                    style: Theme.of(context).textTheme.labelSmall),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          error: (_, __) => const Text('Error loading course'),
        ),
      ),
    );
  }
}

/// "Popular Courses" — now driven by the `popular-courses` edge function.
/// Hides itself entirely while loading fails or returns nothing (e.g. before
/// the backend is deployed / the admin adds any).
class _PopularCoursesSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(popularCoursesProvider).valueOrNull ?? const [];
    if (courses.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        _SectionTitle(
          title: 'Popular Courses',
          onSeeAll: () => context.push(RouteNames.courseList),
        ),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: courses.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) =>
              _PopularCourseCard(course: courses[index]),
        ),
      ],
    );
  }
}

class _PopularCourseCard extends StatelessWidget {
  const _PopularCourseCard({required this.course});

  final PopularCourse course;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push(
        RouteNames.popularCourseDetail.replaceFirst(':id', course.id),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 72,
                height: 72,
                child: course.thumbnailUrl != null
                    ? Image.network(
                        course.thumbnailUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const _PopularThumbFallback(),
                      )
                    : const _PopularThumbFallback(),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(course.title,
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(course.instructor,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          color: AppColors.warning, size: 14),
                      const SizedBox(width: 2),
                      Text((course.rating ?? 4.8).toStringAsFixed(1),
                          style: Theme.of(context).textTheme.labelSmall),
                      if (course.lessonCount > 0) ...[
                        const SizedBox(width: 8),
                        Text('• ${course.lessonCount} lessons',
                            style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _PopularThumbFallback extends StatelessWidget {
  const _PopularThumbFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceVariant,
      child: const Icon(Icons.play_circle_outline_rounded,
          size: 32, color: AppColors.primary),
    );
  }
}
