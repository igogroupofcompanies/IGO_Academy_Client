import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_error.dart';
import '../../../../shared/models/notification_model.dart';
import '../providers/notification_provider.dart';
import '../../data/repositories/notification_repository.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

final _uuidRe = RegExp(r'^[0-9a-fA-F-]{36}$');

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // The user is looking at the list now — clear anything in the device tray.
    NotificationService.cancelAll();
  }

  @override
  void dispose() {
    // "Seen" — mark every admin notification currently shown as read so it
    // disappears from the list (and clears the badge) on the next visit.
    _markShownAsRead();
    super.dispose();
  }

  void _markShownAsRead() {
    final list = ref.read(notificationsProvider).valueOrNull;
    if (list == null) return;
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) return;
    final repo = ref.read(notificationRepositoryProvider);
    final unreadRealIds = list
        .where((n) => !n.isRead && _uuidRe.hasMatch(n.id))
        .map((n) => n.id)
        .toList();
    if (unreadRealIds.isEmpty) return;
    // Cheaper to do one bulk update, and it also covers rows not in this list.
    repo.markAllAsRead(userId);
  }

  Future<void> _onTapNotification(NotificationModel n) async {
    if (_uuidRe.hasMatch(n.id) && !n.isRead) {
      await ref.read(notificationRepositoryProvider).markAsRead(n.id);
    }
    await NotificationService.cancel(NotificationService.trayId(n.id));
    if (!mounted) return;
    final target = n.targetId;
    if (target != null && target.isNotEmpty &&
        (n.type == NotificationType.courseUpdate ||
            n.type == NotificationType.newLesson)) {
      context.push('/courses/$target');
    }
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          notificationsAsync.maybeWhen(
            data: (notifications) {
              final hasUnread = notifications.any((n) => !n.isRead && _uuidRe.hasMatch(n.id));
              if (!hasUnread) return const SizedBox.shrink();
              return TextButton(
                onPressed: () {
                  final userId = ref.read(authProvider).user?.id;
                  if (userId != null) {
                    ref.read(notificationRepositoryProvider).markAllAsRead(userId);
                    NotificationService.cancelAll();
                  }
                },
                child: const Text('Mark all read',
                    style: TextStyle(color: Colors.white)),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: notificationsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
        error: (error, _) => AppError(
          message: 'Could not load notifications.\n$error',
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (all) {
          // "After seeing it disappears" — only surface unread items.
          final notifications =
              all.where((n) => !n.isRead).toList();
          if (notifications.isEmpty) {
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => ref.invalidate(notificationsProvider),
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: c.maxHeight,
                    child: const AppEmptyState(
                      title: 'No New Notifications',
                      subtitle: "You're all caught up! New updates will appear here.",
                      icon: Icons.notifications_none_rounded,
                    ),
                  ),
                ),
              ),
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.invalidate(notificationsProvider),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: notifications.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 1, indent: 72),
              itemBuilder: (context, index) {
                final n = notifications[index];
                return _NotificationTile(
                  notification: n,
                  onTap: () => _onTapNotification(n),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const _NotificationTile({required this.notification, required this.onTap});

  IconData get _icon {
    switch (notification.type) {
      case NotificationType.newLesson:
        return Icons.play_circle_outline_rounded;
      case NotificationType.quiz:
        return Icons.quiz_outlined;
      case NotificationType.certificate:
        return Icons.workspace_premium_outlined;
      case NotificationType.courseUpdate:
        return Icons.update_rounded;
      default:
        return Icons.campaign_outlined;
    }
  }

  Color get _iconColor {
    switch (notification.type) {
      case NotificationType.newLesson:
        return AppColors.primary;
      case NotificationType.quiz:
        return AppColors.warning;
      case NotificationType.certificate:
        return const Color(0xFFB8860B);
      case NotificationType.courseUpdate:
        return AppColors.info;
      default:
        return AppColors.secondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      tileColor:
          notification.isRead ? null : AppColors.primary.withValues(alpha: 0.04),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: _iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(_icon, color: _iconColor, size: 22),
      ),
      title: Text(notification.title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight:
                    notification.isRead ? FontWeight.w400 : FontWeight.w600,
              )),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 2),
          Text(notification.body,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(_relativeTime(notification.createdAt),
              style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
      isThreeLine: true,
      trailing: notification.isRead
          ? null
          : Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            ),
    );
  }

  static String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final d = dt.toLocal();
    return '${d.day}/${d.month}/${d.year}';
  }
}
