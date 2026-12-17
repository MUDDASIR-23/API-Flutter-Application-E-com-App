import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/activity_post.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../../widgets/sath_cards.dart';
import '../create/matches_screen.dart';

class MyPostsScreen extends StatefulWidget {
  const MyPostsScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<MyPostsScreen> createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends State<MyPostsScreen> {
  final Set<String> _busy = {};
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _cancel(ActivityPost post) async {
    if (_busy.contains(post.id)) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this plan?',
      message: 'Your plan will disappear from Discover and no one else can ask to join. Any pending requests for it are withdrawn.',
      confirmLabel: 'Cancel plan',
      destructive: true,
      icon: Icons.event_busy_rounded,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy.add(post.id));
    try {
      await AppScope.of(context).repository.cancelActivityPost(post.id);
      if (mounted) showSathSnack(context, 'Plan cancelled.');
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(post.id));
    }
  }

  void _openMatches(ActivityPost post) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchesScreen(user: widget.user, post: post),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My plans'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<ActivityPost>>(
          stream: repo.watchMyPosts(widget.user.uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const SathLoader(label: 'Loading your plans…');
            }
            if (snapshot.hasError) {
              return ErrorState(message: snapshot.error.toString());
            }
            final now = DateTime.now();
            final posts = snapshot.data ?? const <ActivityPost>[];
            final live = posts.where((post) => post.isLiveAt(now)).toList()
              ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
            final past = posts.where((post) => !post.isLiveAt(now)).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            if (posts.isEmpty) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                children: const [
                  EmptyState(
                    emoji: '🗓️',
                    title: 'No plans posted yet',
                    message: 'Tap Create in the bottom bar to post what you want to do, when and where. People nearby can ask to join.',
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
              children: [
                if (live.isNotEmpty) ...[
                  _GroupHeader(
                    title: 'Live now',
                    count: live.length,
                    color: AppColors.success,
                  ),
                  ...live.map(
                    (post) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PostCard(
                            post: post,
                            me: widget.user,
                            onTap: () => _openMatches(post),
                            onCancel: () => _cancel(post),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 5, 6, 0),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 12,
                                  color: context.mutedColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Posted ${SathFormat.relative(post.createdAt)} · ends ${SathFormat.meetupTime(post.expiresAt)}',
                                  style: TextStyle(
                                    color: context.mutedColor,
                                    fontSize: 9.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (past.isNotEmpty) ...[
                  _GroupHeader(
                    title: 'Past plans',
                    count: past.length,
                    color: context.mutedColor,
                  ),
                  ...past.map(
                    (post) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Opacity(
                            opacity: 0.72,
                            child: PostCard(post: post, me: widget.user),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 5, 6, 0),
                            child: Text(
                              '${_statusLabel(post, now)} · ${SathFormat.meetupTime(post.startsAt)}',
                              style: TextStyle(
                                color: context.mutedColor,
                                fontSize: 9.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Plans expire automatically when their time window ends. Cancelled or expired plans stay here for your reference.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.mutedColor,
                    fontSize: 10.3,
                    height: 1.4,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _statusLabel(ActivityPost post, DateTime now) {
    switch (post.effectiveStatus(now)) {
      case 'cancelled':
        return 'Cancelled';
      case 'expired':
        return 'Expired';
      case 'closed':
        return 'Closed';
      default:
        return 'Active';
    }
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 9),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            title,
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
