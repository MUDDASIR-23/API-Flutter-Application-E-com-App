import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/app_theme.dart';
import '../models/app_notification.dart';
import '../models/sath_user.dart';
import '../screens/notifications/notifications_screen.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, required this.user, this.onDark = false});

  final SathUser user;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return StreamBuilder<List<AppNotification>>(
      stream: repo.watchNotifications(user.uid),
      builder: (context, snapshot) {
        final unread = (snapshot.data ?? const <AppNotification>[])
            .where((item) => !item.read)
            .length;
        final foreground = onDark ? Colors.white : context.inkColor;
        return Material(
          color: onDark
              ? Colors.white.withValues(alpha: 0.09)
              : context.cardColor,
          borderRadius: BorderRadius.circular(15),
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NotificationsScreen(user: user),
              ),
            ),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: onDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : context.borderColor,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    color: foreground,
                    size: 22,
                  ),
                  if (unread > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(minWidth: 15),
                        decoration: BoxDecoration(
                          color: AppColors.rose,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: onDark
                                ? AppColors.darkBg
                                : context.cardColor,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          unread > 9 ? '9+' : '$unread',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
