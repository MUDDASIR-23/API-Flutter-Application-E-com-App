import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/report.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../../widgets/user_avatar.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final Set<String> _busy = {};

  Future<void> _unblock(BlockedUser blocked) async {
    if (_busy.contains(blocked.uid)) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Unblock ${blocked.name}?',
      message: 'They will be able to see your plans and send you requests again. Past chats stay read-only.',
      confirmLabel: 'Unblock',
      icon: Icons.lock_open_rounded,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy.add(blocked.uid));
    try {
      await AppScope.of(context).repository
          .unblockUser(uid: widget.user.uid, blockedUid: blocked.uid);
      if (mounted) showSathSnack(context, '${blocked.name} is unblocked.');
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(blocked.uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<BlockedUser>>(
          stream: repo.watchBlockedUsers(widget.user.uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const SathLoader(label: 'Loading blocked users…');
            }
            if (snapshot.hasError) {
              return ErrorState(message: snapshot.error.toString());
            }
            final blocked = snapshot.data ?? const <BlockedUser>[];
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cardHighColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        size: 19,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Blocked people can\'t see your plans, send requests or message you. They are never notified. You can unblock anyone at any time.',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 10.8,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (blocked.isEmpty)
                  const EmptyState(
                    emoji: '🛡️',
                    title: 'No blocked users',
                    message: 'If someone makes you uncomfortable, open their profile or chat menu and choose Block. They\'ll appear here.',
                  )
                else
                  ...blocked.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            UserAvatar(name: item.name, size: 44),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.inkColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Blocked ${SathFormat.shortDate(item.blockedAt).toLowerCase()}',
                                    style: TextStyle(
                                      color: context.mutedColor,
                                      fontSize: 10.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _busy.contains(item.uid)
                                  ? null
                                  : () => _unblock(item),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(
                                _busy.contains(item.uid)
                                    ? 'Unblocking…'
                                    : 'Unblock',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
