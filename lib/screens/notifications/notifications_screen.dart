import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/app_notification.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../chat/chat_screen.dart';
import '../meetups/meetup_detail_screen.dart';
import '../meetups/meetups_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _markingAll = false;

  Future<void> _open(AppNotification notification) async {
    final repo = AppScope.of(context).repository;
    if (!notification.read) {
      try {
        await repo.markNotificationRead(widget.user.uid, notification.id);
      } catch (_) {
        // Navigation should never be blocked by a read receipt.
      }
    }
    if (!mounted) return;
    final data = notification.data;
    final meetupId = data['meetupId'];
    final chatId = data['chatId'];
    switch (notification.type) {
      case AppNotificationType.request:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MeetupsScreen(user: widget.user, asRoute: true),
          ),
        );
        break;
      case AppNotificationType.message:
        if (chatId != null && chatId.isNotEmpty) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ChatScreen(
                user: widget.user,
                chatId: chatId,
                meetupId: meetupId,
              ),
            ),
          );
        }
        break;
      case AppNotificationType.accepted:
      case AppNotificationType.declined:
      case AppNotificationType.cancelled:
      case AppNotificationType.completed:
      case AppNotificationType.reminder:
        if (meetupId != null && meetupId.isNotEmpty) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  MeetupDetailScreen(user: widget.user, meetupId: meetupId),
            ),
          );
        }
        break;
      case AppNotificationType.availability:
        if (mounted) {
          showSathSnack(
            context,
            'Tap I\'m Available Now on Home whenever you\'re free again.',
          );
        }
        break;
      case AppNotificationType.system:
        if (meetupId != null && meetupId.isNotEmpty) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  MeetupDetailScreen(user: widget.user, meetupId: meetupId),
            ),
          );
        }
        break;
    }
  }

  Future<void> _markAll(List<AppNotification> notifications) async {
    if (_markingAll) return;
    final unread = notifications.where((item) => !item.read).length;
    if (unread == 0) return;
    setState(() => _markingAll = true);
    try {
      await AppScope.of(context).repository
          .markAllNotificationsRead(widget.user.uid);
      if (mounted) showSathSnack(context, 'All notifications marked as read.');
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return StreamBuilder<List<AppNotification>>(
      stream: repo.watchNotifications(widget.user.uid),
      builder: (context, snapshot) {
        final notifications = snapshot.data ?? const <AppNotification>[];
        final unread = notifications
            .where((item) => !item.read)
            .toList(growable: false);
        final read = notifications
            .where((item) => item.read)
            .toList(growable: false);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (unread.isNotEmpty)
                TextButton(
                  onPressed: _markingAll ? null : () => _markAll(notifications),
                  child: Text(
                    _markingAll ? 'Saving…' : 'Mark all read',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child:
                snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData
                ? const SathLoader(label: 'Loading notifications…')
                : snapshot.hasError
                ? ErrorState(message: snapshot.error.toString())
                : notifications.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: const [
                      SizedBox(height: 30),
                      EmptyState(
                        emoji: '🔔',
                        title: 'You\'re all caught up',
                        message: 'Meetup requests, accepted plans, messages and reminders will appear here.',
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                    children: [
                      if (unread.isNotEmpty) ...[
                        _SectionLabel(
                          label: 'New',
                          count: unread.length,
                          color: AppColors.primary,
                        ),
                        ...unread.map(
                          (item) => _NotificationTile(
                            notification: item,
                            onTap: () => _open(item),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (read.isNotEmpty) ...[
                        _SectionLabel(
                          label: 'Earlier',
                          count: read.length,
                          color: context.mutedColor,
                        ),
                        ...read.map(
                          (item) => _NotificationTile(
                            notification: item,
                            onTap: () => _open(item),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              color: context.inkColor,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _iconFor(notification.type);
    final unread = !notification.read;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: unread
            ? AppColors.primary.withValues(alpha: 0.07)
            : context.cardColor,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: unread
                    ? AppColors.primary.withValues(alpha: 0.24)
                    : context.borderColor,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 20, color: color),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.inkColor,
                                fontSize: 13,
                                fontWeight: unread
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        notification.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        SathFormat.relative(notification.createdAt),
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: context.mutedColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

(IconData, Color) _iconFor(AppNotificationType type) {
  switch (type) {
    case AppNotificationType.request:
      return (Icons.waving_hand_rounded, AppColors.amber);
    case AppNotificationType.accepted:
      return (Icons.check_circle_rounded, AppColors.success);
    case AppNotificationType.declined:
      return (Icons.cancel_outlined, AppColors.coral);
    case AppNotificationType.cancelled:
      return (Icons.event_busy_rounded, AppColors.danger);
    case AppNotificationType.message:
      return (Icons.chat_bubble_rounded, AppColors.electricBlue);
    case AppNotificationType.reminder:
      return (Icons.alarm_rounded, AppColors.amber);
    case AppNotificationType.availability:
      return (Icons.bolt_rounded, AppColors.mint);
    case AppNotificationType.completed:
      return (Icons.task_alt_rounded, AppColors.electricBlue);
    case AppNotificationType.system:
      return (Icons.info_outline_rounded, AppColors.primary);
  }
}
