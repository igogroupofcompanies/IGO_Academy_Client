import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../shared/models/notification_model.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/notification_repository.dart';
import '../../../courses/presentation/providers/course_provider.dart';

final notificationsProvider = StreamProvider.autoDispose<List<NotificationModel>>((ref) async* {
  final authState = ref.watch(authProvider);
  final userId = authState.user?.id;

  if (userId == null) {
    yield [];
    return;
  }

  final repo = ref.watch(notificationRepositoryProvider);
  final courseRepo = ref.watch(courseRepositoryProvider);
  
  // Create a stream controller to combine DB notifications and dynamic ones
  final controller = StreamController<List<NotificationModel>>();
  
  // 1. Fetch active enrollments to generate dynamic progress notifications
  final dynamicNotifications = <NotificationModel>[];
  try {
    final enrollmentResult = await courseRepo.getUserEnrollments();
    if (enrollmentResult.failure == null) {
      for (final enrollment in enrollmentResult.enrollments) {
        if (enrollment.progressPercent > 0 && enrollment.progressPercent < 100) {
          // Fetch course name
          final courseResult = await courseRepo.getCourseById(enrollment.courseId);
          final courseTitle = courseResult.course?.title ?? 'a course';
          
          dynamicNotifications.add(
            NotificationModel(
              id: 'progress_${enrollment.courseId}',
              userId: userId,
              title: 'Course Progress',
              body: 'You have completed ${enrollment.progressPercent.toStringAsFixed(0)}% of $courseTitle. Keep it up!',
              type: NotificationType.courseUpdate,
              targetId: enrollment.courseId,
              isRead: false,
              createdAt: DateTime.now(), // always show on top
            ),
          );
        }
      }
    }
  } catch (e) {
    // Ignore errors for dynamic notifications
  }

  // 2. Listen to the Realtime database notifications
  final sub = repo.watchNotifications(userId).listen((dbNotifications) {
    // Combine dynamic ones with real ones, and sort by date descending
    final combined = [...dynamicNotifications, ...dbNotifications];
    combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    controller.add(combined);
  });

  ref.onDispose(() {
    sub.cancel();
    controller.close();
  });

  yield* controller.stream;
});

/// Count of unread admin notifications — drives the bottom-nav badge.
/// (Synthetic "progress_*" nudges are excluded so the badge can reach zero.)
final unreadNotificationCountProvider = Provider.autoDispose<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull ?? const [];
  return list.where((n) => !n.isRead && _isRealRow(n.id)).length;
});

DateTime _readLastNotifiedAt() {
  final raw = StorageService.getString(AppConstants.keyLastNotifiedAt);
  if (raw == null) return DateTime.fromMillisecondsSinceEpoch(0);
  return DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
}

Future<void> _writeLastNotifiedAt(DateTime t) =>
    StorageService.setString(AppConstants.keyLastNotifiedAt, t.toIso8601String());

bool _isRealRow(String id) =>
    RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id); // uuid, not a synthetic "progress_*"

/// App-wide listener: pops a device-tray notification for every genuinely new
/// (previously unseen) notification the admin sends. Keep this alive by watching
/// it from a long-lived widget (see [MainShell]).
final notificationPopupListenerProvider = Provider<void>((ref) {
  ref.listen<AsyncValue<List<NotificationModel>>>(
    notificationsProvider,
    (previous, next) async {
      final list = next.valueOrNull;
      if (list == null || list.isEmpty) return;

      final firstObservation =
          StorageService.getString(AppConstants.keyLastNotifiedAt) == null;
      final baseline = _readLastNotifiedAt();

      // Newest createdAt in the current list.
      var newest = baseline;
      for (final n in list) {
        if (n.createdAt.isAfter(newest)) newest = n.createdAt;
      }

      if (firstObservation) {
        // Don't retro-notify for history — just set the baseline.
        await _writeLastNotifiedAt(newest);
        return;
      }

      for (final n in list) {
        if (n.isRead) continue;
        if (!_isRealRow(n.id)) continue;
        if (!n.createdAt.isAfter(baseline)) continue;
        await NotificationService.showLocal(
          id: NotificationService.trayId(n.id),
          title: n.title,
          body: n.body,
          payload: n.id,
        );
      }

      if (newest.isAfter(baseline)) {
        await _writeLastNotifiedAt(newest);
      }
    },
    fireImmediately: true,
  );
});
