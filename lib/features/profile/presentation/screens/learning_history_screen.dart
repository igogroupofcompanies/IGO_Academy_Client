import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_error.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../shared/models/enrollment_model.dart';
import '../../../courses/presentation/providers/course_provider.dart';
import '../../../assessments/providers/assessment_provider.dart';

final completedEnrollmentsProvider = FutureProvider.autoDispose<List<EnrollmentModel>>((ref) async {
  final enrollments = await ref.watch(userEnrollmentsStreamProvider.future);
  final completedLessonIds = await ref.watch(completedLessonIdsProvider.future);
  final passedAssessmentIds = await ref.watch(passedAssessmentIdsProvider.future);
  
  List<EnrollmentModel> completed = [];
  
  for (var enrollment in enrollments) {
    final course = await ref.watch(courseDetailProvider(enrollment.courseId).future);
    if (course == null || course.totalLessons == 0) continue;

    final courseLessons = await ref.watch(courseLessonsProvider(enrollment.courseId).future);
    final courseAssessments = await ref.watch(assessmentsProvider(enrollment.courseId).future);
    
    int openedCount = 0;
    for (int i = 0; i < courseLessons.length; i++) {
      bool isLocked = false;
      if (i > 0) {
        if (courseAssessments.length > i - 1) {
          final prevAssessment = courseAssessments[i - 1];
          isLocked = !passedAssessmentIds.contains(prevAssessment.id);
        } else {
          final prevLesson = courseLessons[i - 1];
          isLocked = !completedLessonIds.contains(prevLesson.id);
        }
      }
      
      if (!isLocked) {
        openedCount++;
      }
    }
    
    if (openedCount == course.totalLessons) {
      completed.add(enrollment);
    }
  }
  return completed;
});

class LearningHistoryScreen extends ConsumerWidget {
  const LearningHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completedAsync = ref.watch(completedEnrollmentsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Learning History')),
      body: completedAsync.when(
        loading: () => const AppLoading(),
        error: (err, _) => AppError(message: err.toString()),
        data: (completedEnrollments) {
          if (completedEnrollments.isEmpty) {
            return const AppEmptyState(
              title: 'No History Yet',
              subtitle: 'Your 100% completed courses will appear here.',
              icon: Icons.history_rounded,
            );
          }
          
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: completedEnrollments.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              return _HistoryCard(enrollment: completedEnrollments[index]);
            },
          );
        },
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  final EnrollmentModel enrollment;
  const _HistoryCard({required this.enrollment});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courseAsync = ref.watch(courseDetailProvider(enrollment.courseId));
    
    return courseAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (course) {
        if (course == null) return const SizedBox.shrink();
        
        return GestureDetector(
          onTap: () => context.push('/courses/${enrollment.courseId}'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.check_circle_outline_rounded,
                      size: 30, color: AppColors.success),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(course.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      Text('Completed 100%', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.success)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }
    );
  }
}
