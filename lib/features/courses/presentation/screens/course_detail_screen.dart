import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/storage_url.dart';
import '../providers/course_provider.dart';
import '../../../assessments/providers/assessment_provider.dart';
import '../../../../shared/models/assessment_model.dart';
import '../../../../shared/models/course_model.dart';
import '../../../../shared/models/lesson_model.dart';

final _priceFormat = NumberFormat.decimalPattern();

/// `₹1,000` — whole rupees, thousands-grouped.
String _formatPrice(double? price) {
  if (price == null || price <= 0) return 'Paid';
  return '₹${_priceFormat.format(price.round())}';
}

/// Seconds → `1h 20m` / `45m` / `30s`.
String _formatDuration(int seconds) {
  if (seconds <= 0) return '0m';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return m > 0 ? '${h}h ${m}m' : '${h}h';
  if (m > 0) return '${m}m';
  return '${seconds}s';
}

/// Fetches a single lesson row from public.lessons by ID.
final lessonByIdProvider = FutureProvider.family<LessonModel?, String>((ref, lessonId) async {
  final data = await SupabaseService.client
      .from('lessons')
      .select()
      .eq('id', lessonId)
      .maybeSingle();
  if (data == null) return null;
  return LessonModel.fromJson(data as Map<String, dynamic>);
});

/// Resolves a Supabase Storage signed URL (2 h) from the lesson's video_url path.
final lessonVideoUrlProvider = FutureProvider.family<String?, String>((ref, lessonId) async {
  final lesson = await ref.read(lessonByIdProvider(lessonId).future);
  final path = lesson?.videoUrl;
  if (path == null || path.isEmpty) return null;
  if (path.startsWith('http')) return path;
  return SupabaseService.client.storage
      .from(ApiConstants.lessonVideosBucket)
      .createSignedUrl(path, 7200);
});

class CourseDetailScreen extends ConsumerStatefulWidget {
  final String courseId;

  const CourseDetailScreen({super.key, required this.courseId});

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  
  String? _activeLessonId;
  bool _initStarted = false;
  bool _isVideoError = false;
  String? _videoErrorMsg;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    // Initially, _activeLessonId is null. We will set it when lessons load.
  }

  @override
  void dispose() {
    _isDisposed = true;
    _videoController?.dispose();
    _chewieController?.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Future<void> _initPlayer(String url, String lessonId) async {
    if (_initStarted) return;
    _initStarted = true;
    
    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
      await ctrl.initialize();
      if (_isDisposed) {
        ctrl.dispose();
        return;
      }
      
      // Listen for video completion to auto-trigger assessment
      ctrl.addListener(() {
        if (_isDisposed) return;
        if (ctrl.value.position >= ctrl.value.duration && ctrl.value.duration > Duration.zero) {
          // Video finished playing
          if (!ctrl.value.isPlaying) {
             _onVideoCompleted(lessonId);
          }
        }
      });

      final chewie = ChewieController(
        videoPlayerController: ctrl,
        autoPlay: true,
        looping: false,
        aspectRatio: ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : 16 / 9,
        allowFullScreen: true,
        allowMuting: true,
        showControlsOnInitialize: true,
        errorBuilder: (ctx, msg) => Center(
          child: Text(msg, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
      );

      setState(() {
        _videoController = ctrl;
        _chewieController = chewie;
      });
    } catch (e) {
      if (!_isDisposed) {
        setState(() {
          _isVideoError = true;
          _videoErrorMsg = e.toString();
        });
      }
    }
  }

  void _onVideoCompleted(String lessonId) async {
    // Prevent triggering multiple times
    if (_isDisposed) return;
    
    final quizzes = await ref.read(courseQuizzesProvider(widget.courseId).future);
    
    // Find if there's an assessment for this specific lesson (assuming lesson_id is present)
    // Or fallback: Just get the first quiz available that is tied to this lesson or sequentially matches.
    // Based on implementation plan, we assume quizzes have a lesson_id or we match by index.
    final lessons = await ref.read(courseLessonsProvider(widget.courseId).future);
    final lessonIndex = lessons.indexWhere((l) => l.id == lessonId);
    
    if (lessonIndex != -1 && lessonIndex < quizzes.length) {
      final quiz = quizzes[lessonIndex];
      // Auto open assessment
      final title = await ref.read(courseDetailProvider(widget.courseId).future).then((c) => c?.title ?? '');
      if (mounted) {
         context.push('/assessments/${widget.courseId}?title=${Uri.encodeComponent(title)}');
      }
    }
  }

  void _loadLessonVideo(String lessonId) {
    if (_activeLessonId == lessonId) return; // already loading/playing this lesson
    
    // Cleanup previous video
    _videoController?.dispose();
    _chewieController?.dispose();
    _initStarted = false;
    _isVideoError = false;
    _videoErrorMsg = null;
    _videoController = null;
    _chewieController = null;
    
    setState(() {
      _activeLessonId = lessonId;
    });
  }

  Widget _buildVideoArea() {
    if (_activeLessonId == null) {
       return const Center(
         child: Icon(Icons.play_circle_outline_rounded, size: 72, color: Colors.white54),
       );
    }

    if (_isVideoError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.white38, size: 48),
            const SizedBox(height: 12),
            const Text('Failed to load video', style: TextStyle(color: Colors.white54, fontSize: 14)),
            if (_videoErrorMsg != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(_videoErrorMsg!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white24, fontSize: 11)),
              ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                setState(() {
                  _isVideoError = false;
                  _videoErrorMsg = null;
                  _initStarted = false;
                });
              },
              child: const Text('Retry', style: TextStyle(color: AppColors.primary)),
            ),
          ],
        ),
      );
    }

    if (_chewieController != null) {
      return Chewie(controller: _chewieController!);
    }

    // Watch URL provider — init player when URL resolves
    final videoUrlAsync = ref.watch(lessonVideoUrlProvider(_activeLessonId!));
    
    return videoUrlAsync.when(
      data: (url) {
        if (url == null) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.videocam_off_rounded, color: Colors.white24, size: 52),
                SizedBox(height: 12),
                Text('Video not available yet', style: TextStyle(color: Colors.white38, fontSize: 14)),
              ],
            ),
          );
        }
        
        // Use Future.microtask to init player so we don't call setState during build
        if (!_initStarted) {
           Future.microtask(() => _initPlayer(url, _activeLessonId!));
        }
        
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (err, _) => Center(
        child: Text('Error: $err', style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final courseAsync = ref.watch(courseDetailProvider(widget.courseId));
    final lessonsAsync = ref.watch(courseLessonsProvider(widget.courseId));
    final enrollmentAsync = ref.watch(enrollmentProvider(widget.courseId));
    final assessmentsAsync = ref.watch(assessmentsProvider(widget.courseId));
    final passedAssessmentIdsAsync = ref.watch(passedAssessmentIdsProvider);
    final completedLessonIdsAsync = ref.watch(completedLessonIdsProvider);

    // Auto-select first lesson if none is selected and we are enrolled
    if (_activeLessonId == null && enrollmentAsync.value != null && lessonsAsync.value != null && lessonsAsync.value!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
         if (mounted && _activeLessonId == null) {
           _loadLessonVideo(lessonsAsync.value!.first.id);
         }
      });
    }

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RouteNames.home);
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: courseAsync.when(
        loading: () => const AppLoading(),
        error: (err, _) => AppError(message: err.toString()),
        data: (course) {
          if (course == null) return const AppError(message: 'Course not found');
          
          final isEnrolled = enrollmentAsync.value != null;

          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Header / Video Player
              SliverAppBar(
                expandedHeight: 220,
                pinned: true,
                automaticallyImplyLeading: false,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(gradient: AppColors.cardGradient),
                    child: isEnrolled
                        ? _buildVideoArea()
                        : _CoursePoster(thumbnailUrl: course.thumbnailUrl),
                  ),
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_rounded, size: 20, color: Colors.white),
                  onPressed: () {
                     // Ensure video stops playing when navigating back
                     _videoController?.pause();
                     context.canPop() ? context.pop() : context.go(RouteNames.home);
                  },
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _LevelBadge(level: course.level.name),
                      const SizedBox(height: 12),
                      Text(course.title, style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 8),
                      if (course.description != null && course.description!.trim().isNotEmpty)
                        Text(course.description!,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                )),
                      const SizedBox(height: 16),

                      // Stats — boxed. Price sits alongside lessons / duration.
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _StatBox(
                            icon: course.isFree ? Icons.check_circle_outline_rounded : Icons.sell_outlined,
                            label: course.isFree ? 'Free' : _formatPrice(course.price),
                            iconColor: AppColors.primary,
                            highlighted: true,
                          ),
                          _StatBox(
                            icon: Icons.play_lesson_outlined,
                            label:
                                '${lessonsAsync.valueOrNull?.length ?? course.totalLessons} lessons',
                          ),
                          if (course.totalDurationSeconds > 0)
                            _StatBox(
                              icon: Icons.schedule_rounded,
                              label: _formatDuration(course.totalDurationSeconds),
                            ),
                          _StatBox(
                            icon: Icons.star_rounded,
                            label: course.rating > 0 ? course.rating.toStringAsFixed(1) : 'New',
                            iconColor: AppColors.warning,
                          ),
                          _StatBox(
                            icon: Icons.people_outline_rounded,
                            label: '${course.enrollmentCount} enrolled',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Instructor
                      if (course.instructorName != null)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: AppColors.primary.withOpacity(0.15),
                                child: const Icon(Icons.person, color: AppColors.primary),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Instructor', style: Theme.of(context).textTheme.labelSmall),
                                  Text(course.instructorName!,
                                      style: Theme.of(context).textTheme.titleSmall),
                                ],
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),

                      // Lessons Header
                      Text('Course Content', style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),

              // Lesson list
              lessonsAsync.when(
                loading: () => const SliverToBoxAdapter(child: AppLoading()),
                error: (err, _) => SliverToBoxAdapter(child: AppError(message: err.toString())),
                data: (lessons) {
                  // Use valueOrNull so a failed/missing optional provider (e.g. the
                  // assessments table not existing yet) degrades gracefully instead
                  // of rethrowing and white-screening the whole course page.
                  final assessments = assessmentsAsync.valueOrNull ?? [];
                  final passedAssessmentIds = passedAssessmentIdsAsync.valueOrNull ?? [];
                  final completedLessonIds = completedLessonIdsAsync.valueOrNull ?? [];

                  // Pair assessments to modules by class_module_id when the LMS
                  // sync provides it; otherwise fall back to pairing by order.
                  final assessmentsAreLinked =
                      assessments.any((a) => a.classModuleId != null);
                  AssessmentModel? assessmentForModule(String lessonId, int idx) {
                    if (assessmentsAreLinked) {
                      for (final a in assessments) {
                        if (a.classModuleId == lessonId) return a;
                      }
                      return null;
                    }
                    return idx < assessments.length ? assessments[idx] : null;
                  }

                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final lesson = lessons[index];

                        // Module N is unlocked if N == 0, or the assessment for
                        // module N-1 is passed (or that module has no assessment
                        // and its video is complete).
                        bool isLocked = false;
                        if (index > 0) {
                          final prevLesson = lessons[index - 1];
                          final prevAssessment =
                              assessmentForModule(prevLesson.id, index - 1);
                          if (prevAssessment != null) {
                            isLocked =
                                !passedAssessmentIds.contains(prevAssessment.id);
                          } else {
                            isLocked =
                                !completedLessonIds.contains(prevLesson.id);
                          }
                        }

                        final moduleAssessment =
                            assessmentForModule(lesson.id, index);

                        final isActive = _activeLessonId == lesson.id;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          child: Theme(
                            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                            child: ExpansionTile(
                              collapsedBackgroundColor: isActive ? AppColors.primary.withOpacity(0.05) : AppColors.surface,
                              backgroundColor: isActive ? AppColors.primary.withOpacity(0.05) : AppColors.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: isActive ? AppColors.primary : AppColors.border),
                              ),
                              collapsedShape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: isActive ? AppColors.primary : AppColors.border),
                              ),
                              initiallyExpanded: isActive,
                              title: Text('Module ${index + 1}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: isLocked ? Colors.grey : AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                  )),
                              subtitle: isLocked
                                  ? const Text('Locked', style: TextStyle(color: Colors.grey, fontSize: 12))
                                  : null,
                              trailing: isLocked
                                  ? const Icon(Icons.lock, size: 20, color: Colors.grey)
                                  : const Icon(Icons.keyboard_arrow_down, color: AppColors.textTertiary),
                              children: [
                                const Divider(color: AppColors.border, height: 1),
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  leading: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: isLocked ? Colors.grey.withOpacity(0.1) : AppColors.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      lesson.type == LessonType.pdf
                                          ? Icons.picture_as_pdf_outlined
                                          : Icons.play_circle_outline_rounded,
                                      color: isLocked ? Colors.grey : AppColors.primary,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(lesson.title,
                                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        color: isLocked ? Colors.grey : (isActive ? AppColors.primary : null),
                                      )),
                                  subtitle: Text('${lesson.durationSeconds ~/ 60} min',
                                      style: Theme.of(context).textTheme.bodySmall),
                                  onTap: isLocked || !isEnrolled
                                      ? null
                                      : () {
                                          if (lesson.type == LessonType.video) {
                                            _loadLessonVideo(lesson.id);
                                          } else {
                                            context.push('/lesson/${lesson.id}/pdf');
                                          }
                                        },
                                ),
                                if (moduleAssessment != null && isEnrolled)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: isLocked
                                            ? null
                                            : () {
                                                context.push('/assessment-quiz', extra: moduleAssessment);
                                              },
                                        icon: const Icon(Icons.quiz_rounded, size: 18),
                                        label: Text(
                                          passedAssessmentIds.contains(moduleAssessment.id)
                                              ? 'Retake Assessment'
                                              : 'Take Assessment',
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                          disabledBackgroundColor: Colors.grey.withOpacity(0.2),
                                          disabledForegroundColor: Colors.grey,
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                    },
                    childCount: lessons.length,
                  ),
                );
                },
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          );
        },
      ),
      bottomNavigationBar: courseAsync.maybeWhen(
        orElse: () => const SizedBox.shrink(),
        data: (course) {
          if (course == null) return const SizedBox.shrink();
          final isEnrolled = enrollmentAsync.valueOrNull != null;
          if (isEnrolled) return const SizedBox.shrink();
          return _CoursePurchaseBar(course: course);
        },
      ),
    ));
  }
}

/// Bottom bar: time-limited offer price + "Buy now" (paid) and "Apply for Enquiry".
class _CoursePurchaseBar extends StatelessWidget {
  const _CoursePurchaseBar({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final paid = !course.isFree;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (paid) ...[
              _OfferPriceBlock(course: course),
              const SizedBox(height: 12),
            ],
            if (paid) ...[
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  label: 'Buy now',
                  onPressed: () => context.push('/courses/${course.id}/pay'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  label: 'Apply for Enquiry',
                  variant: AppButtonVariant.outline,
                  onPressed: () =>
                      context.push('/courses/${course.id}/enroll'),
                ),
              ),
            ] else
              SizedBox(
                width: double.infinity,
                child: AppButton(
                  label: 'Apply for Enquiry',
                  onPressed: () =>
                      context.push('/courses/${course.id}/enroll'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The ₹499  ~~₹799~~   "37% off · 6 hours left at this price" block.
class _OfferPriceBlock extends StatelessWidget {
  const _OfferPriceBlock({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.decimalPattern();
    final price = course.price ?? 0;

    if (!course.hasActiveOffer) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '₹${fmt.format(price.round())}',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '₹${fmt.format(course.offerPrice!.round())}',
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(width: 10),
            Text(
              '₹${fmt.format(price.round())}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.textTertiary,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: AppColors.textTertiary,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Icons.timer_outlined, size: 16, color: AppColors.error),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${course.offerPercentOff}% off · ${_timeLeft(course.offerEndsAt)}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w700,
                    ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _timeLeft(DateTime? endsAt) {
    if (endsAt == null) return 'limited time';
    final d = endsAt.difference(DateTime.now());
    if (d.isNegative) return 'offer ending';
    if (d.inHours >= 24) return '${d.inDays}d left at this price';
    if (d.inHours >= 1) return '${d.inHours} hours left at this price';
    return '${d.inMinutes} min left at this price';
  }
}

class _LevelBadge extends StatelessWidget {
  final String level;
  const _LevelBadge({required this.level});

  Color get _color {
    switch (level) {
      case 'intermediate': return AppColors.intermediate;
      case 'advanced': return AppColors.advanced;
      default: return AppColors.beginner;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(level.toUpperCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _color)),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.label,
    this.iconColor,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final Color? iconColor;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlighted
            ? AppColors.primary.withValues(alpha: 0.08)
            : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlighted
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor ?? AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: highlighted ? AppColors.primary : AppColors.textPrimary,
                ),
          ),
        ],
      ),
    );
  }
}

/// Course thumbnail in the header when the user isn't enrolled yet.
class _CoursePoster extends StatelessWidget {
  const _CoursePoster({this.thumbnailUrl});

  final String? thumbnailUrl;

  @override
  Widget build(BuildContext context) {
    final url = resolveCourseImageUrl(thumbnailUrl);
    if (url == null) {
      return const Center(
        child: Icon(Icons.play_circle_outline_rounded, size: 72, color: Colors.white54),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          url,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : const ColoredBox(color: Colors.black12),
          errorBuilder: (context, error, stack) => const Center(
            child: Icon(Icons.image_not_supported_outlined, size: 48, color: Colors.white54),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.center,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black26],
            ),
          ),
        ),
      ],
    );
  }
}
