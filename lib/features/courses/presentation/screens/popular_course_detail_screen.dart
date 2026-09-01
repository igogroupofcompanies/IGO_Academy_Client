import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/router/route_names.dart';
import '../../data/popular_course.dart';
import '../providers/popular_courses_provider.dart';

class PopularCourseDetailScreen extends ConsumerStatefulWidget {
  final String id;

  const PopularCourseDetailScreen({super.key, required this.id});

  @override
  ConsumerState<PopularCourseDetailScreen> createState() =>
      _PopularCourseDetailScreenState();
}

class _PopularCourseDetailScreenState
    extends ConsumerState<PopularCourseDetailScreen> {
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isVideoError = false;
  bool _videoInitStarted = false;

  Future<void> _initVideoPlayer(String url) async {
    try {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(url));
      _videoPlayerController = controller;
      await controller.initialize();
      _chewieController = ChewieController(
        videoPlayerController: controller,
        autoPlay: true,
        looping: false,
        aspectRatio: controller.value.aspectRatio == 0
            ? 16 / 9
            : controller.value.aspectRatio,
        errorBuilder: (context, errorMessage) => Center(
          child: Text(errorMessage,
              style: const TextStyle(color: Colors.white)),
        ),
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _isVideoError = true);
    }
  }

  @override
  void dispose() {
    _videoPlayerController?.dispose();
    _chewieController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncCourses = ref.watch(popularCoursesProvider);
    final course = ref.watch(popularCourseByIdProvider(widget.id));

    // Kick off video init once we know the course (and only once).
    if (course != null && course.videoUrl != null && !_videoInitStarted) {
      _videoInitStarted = true;
      final url = course.videoUrl!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _initVideoPlayer(url));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: Text(
          course?.title ?? 'Course',
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(RouteNames.home),
        ),
      ),
      body: course == null
          ? _buildMissing(asyncCourses)
          : _buildContent(course),
    );
  }

  Widget _buildMissing(AsyncValue<List<PopularCourse>> async) {
    if (async.isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.primary));
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.video_library_outlined,
                size: 48, color: AppColors.textTertiary),
            const SizedBox(height: 12),
            Text(
              'This course is no longer available.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(PopularCourse course) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Video Player
          Container(
            width: double.infinity,
            height: 250,
            color: Colors.black,
            child: course.videoUrl == null
                ? const Center(
                    child: Text('Video coming soon',
                        style: TextStyle(color: Colors.white)))
                : _isVideoError
                    ? const Center(
                        child: Text('Failed to load video',
                            style: TextStyle(color: Colors.white)))
                    : _chewieController != null
                        ? Chewie(controller: _chewieController!)
                        : const Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primary)),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (course.durationLabel.isNotEmpty) ...[
                      _buildTag(Icons.access_time_rounded, course.durationLabel),
                      const SizedBox(width: 12),
                    ],
                    _buildTag(null, course.level, isHighlighted: true),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  course.title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                ),
                const SizedBox(height: 16),
                if (course.description.isNotEmpty) ...[
                  Text(
                    course.description,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.textTertiary,
                          height: 1.5,
                        ),
                  ),
                  const SizedBox(height: 24),
                ],
                ...course.learningPoints.map((point) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle_outline_rounded,
                              color: AppColors.textPrimary, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              point,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: AppColors.textSecondary,
                                    height: 1.4,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    )),
                const SizedBox(height: 40),
                AppButton(
                  label: 'ENROLL IN THIS COURSE',
                  onPressed: () {
                    final catId = course.enquiryCategoryId ?? course.id;
                    context.push(
                      RouteNames.courseEnquiry.replaceFirst(':categoryId', catId),
                    );
                  },
                  suffixIcon: const Icon(Icons.arrow_forward_rounded,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTag(IconData? icon, String text, {bool isHighlighted = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isHighlighted ? AppColors.warningLight : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isHighlighted ? AppColors.warning : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: AppColors.textPrimary),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: isHighlighted ? AppColors.warning : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
