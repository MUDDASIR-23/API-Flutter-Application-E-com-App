import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/location_utils.dart';
import '../../models/activity_post.dart';
import '../../models/availability.dart';
import '../../models/sath_user.dart';
import '../../widgets/activity_art.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/sath_cards.dart';
import '../../widgets/sheets/availability_sheet.dart';
import '../../widgets/sheets/request_sheet.dart';
import '../../widgets/user_avatar.dart';
import '../safety/safety_center_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.user,
    required this.onOpenDiscover,
    required this.onOpenMeetups,
    required this.onOpenProfile,
  });

  final SathUser user;
  final VoidCallback onOpenDiscover;
  final VoidCallback onOpenMeetups;
  final VoidCallback onOpenProfile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final repo = AppScope.of(context).repository;
      repo.expireAvailabilityIfDue(widget.user.uid);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _openAvailability({String? activityId}) async {
    final result = await showAvailabilitySheet(
      context,
      user: widget.user,
      initialActivityId: activityId,
    );
    if (result != null && mounted) {
      showSathSnack(
        context,
        'You\'re live for ${result.durationMinutes} minutes. People nearby can now ask to join.',
      );
    }
  }

  Future<void> _requestAvailability(Availability availability) async {
    final sent = await showRequestSheet(
      context,
      me: widget.user,
      target: RequestTarget.fromAvailability(availability),
    );
    if (sent && mounted) {
      showSathSnack(
        context,
        'Request sent. You\'ll be notified when ${availability.name} replies.',
      );
    }
  }

  Future<void> _requestPost(ActivityPost post) async {
    final sent = await showRequestSheet(
      context,
      me: widget.user,
      target: RequestTarget.fromPost(post),
    );
    if (sent && mounted) {
      showSathSnack(
        context,
        'Request sent. You\'ll be notified when ${post.ownerName} replies.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    final now = DateTime.now();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        SathFormat.greeting(now),
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.inkColor,
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.9,
                        ),
                      ),
                    ],
                  ),
                ),
                NotificationBell(user: widget.user),
                const SizedBox(width: 9),
                GestureDetector(
                  onTap: widget.onOpenProfile,
                  child: UserAvatar(
                    name: widget.user.fullName,
                    photoUrl: widget.user.photoUrl,
                    size: 44,
                    borderWidth: 2,
                  ),
                ),
              ],
            ),
            if (repo.isDemo) ...[
              const SizedBox(height: 14),
              const _DemoNotice(),
            ],
            const SizedBox(height: 18),
            _MyAvailabilityCard(
              user: widget.user,
              onOpenDiscover: widget.onOpenDiscover,
              onGoAvailable: _openAvailability,
            ),
            const SizedBox(height: 26),
            SectionHeader(
              title: 'What are you up for?',
              subtitle: 'Tap an activity to go live for a short window.',
              actionLabel: 'Discover',
              onAction: widget.onOpenDiscover,
              padding: EdgeInsets.zero,
            ),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: ActivityCatalog.all.length,
                separatorBuilder: (_, _) => const SizedBox(width: 9),
                itemBuilder: (context, index) {
                  final activity = ActivityCatalog.all[index];
                  return _QuickActivity(
                    activity: activity,
                    onTap: () => _openAvailability(activityId: activity.id),
                  );
                },
              ),
            ),
            const SizedBox(height: 26),
            StreamBuilder<List<Availability>>(
              stream: repo.watchNearbyAvailability(widget.user.uid),
              builder: (context, snapshot) {
                final items = [...(snapshot.data ?? const <Availability>[])]
                  ..sort((a, b) {
                    final da =
                        LocationUtils.distanceKm(
                          widget.user.lat,
                          widget.user.lng,
                          a.lat,
                          a.lng,
                        ) ??
                        9999;
                    final db =
                        LocationUtils.distanceKm(
                          widget.user.lat,
                          widget.user.lng,
                          b.lat,
                          b.lng,
                        ) ??
                        9999;
                    return da.compareTo(db);
                  });
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Free right now',
                      subtitle: items.isEmpty
                          ? 'Live availability near you'
                          : '${items.length} ${items.length == 1 ? 'person' : 'people'} live near you',
                      actionLabel: items.isEmpty ? null : 'See all',
                      onAction: items.isEmpty ? null : widget.onOpenDiscover,
                      padding: EdgeInsets.zero,
                    ),
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: SathLoader(label: 'Finding people nearby…'),
                      )
                    else if (snapshot.hasError)
                      ErrorState(
                        message: snapshot.error.toString(),
                        onRetry: () => setState(() {}),
                      )
                    else if (items.isEmpty)
                      EmptyState(
                        emoji: '🌙',
                        title: 'No one is live right now',
                        message: 'Be the first — go available, or post a plan and let people ask to join.',
                        actionLabel: 'Open Discover',
                        onAction: widget.onOpenDiscover,
                        compact: true,
                      )
                    else
                      ...items
                          .take(3)
                          .map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: AvailabilityCard(
                                availability: item,
                                me: widget.user,
                                onRequest: () => _requestAvailability(item),
                              ),
                            ),
                          ),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),
            StreamBuilder<List<ActivityPost>>(
              stream: repo.watchActivePosts(),
              builder: (context, snapshot) {
                final posts = snapshot.data ?? const <ActivityPost>[];
                if (posts.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Plans happening',
                      subtitle: 'Join someone\'s plan or post your own.',
                      actionLabel: 'See all',
                      onAction: widget.onOpenDiscover,
                      padding: EdgeInsets.zero,
                    ),
                    ...posts
                        .take(2)
                        .map(
                          (post) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PostCard(
                              post: post,
                              me: widget.user,
                              onRequest: post.ownerId == widget.user.uid
                                  ? null
                                  : () => _requestPost(post),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _SafetyTip(
              onOpenSafety: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SafetyCenterScreen(user: widget.user),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          const Icon(Icons.science_outlined, size: 15, color: AppColors.amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Demo Mode — local sample people only. Nothing is uploaded to Firebase.',
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 10.3,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyAvailabilityCard extends StatefulWidget {
  const _MyAvailabilityCard({
    required this.user,
    required this.onOpenDiscover,
    required this.onGoAvailable,
  });

  final SathUser user;
  final VoidCallback onOpenDiscover;
  final Future<void> Function({String? activityId}) onGoAvailable;

  @override
  State<_MyAvailabilityCard> createState() => _MyAvailabilityCardState();
}

class _MyAvailabilityCardState extends State<_MyAvailabilityCard> {
  Timer? _timer;
  Availability? _latest;
  bool _stopping = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _syncTimer(Availability? availability) {
    _latest = availability;
    final live = availability != null && availability.isLiveAt(DateTime.now());
    if (live && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        final item = _latest;
        if (item != null && !item.expiresAt.isAfter(DateTime.now())) {
          _timer?.cancel();
          _timer = null;
          AppScope.of(context).repository.expireAvailabilityIfDue(item.uid);
        }
      });
    } else if (!live && _timer != null) {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _stop() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    try {
      await AppScope.of(context).repository
          .deactivateAvailability(widget.user.uid);
      if (mounted) {
        showSathSnack(context, 'You\'re no longer available.');
      }
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _stopping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return StreamBuilder<Availability?>(
      stream: repo.watchMyAvailability(widget.user.uid),
      builder: (context, snapshot) {
        final availability = snapshot.data;
        _syncTimer(availability);
        final now = DateTime.now();
        final live = availability != null && availability.isLiveAt(now);
        if (!live) {
          return _InactiveHero(
            onGoAvailable: () => widget.onGoAvailable(),
            hasHistory: availability != null,
          );
        }
        final activity = ActivityCatalog.byId(availability.activityId);
        final remaining = availability.remainingAt(now);
        final totalSeconds = math.max(1, availability.durationMinutes * 60);
        final progress = (remaining.inSeconds / totalSeconds).clamp(0.0, 1.0);
        return Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF10261F), Color(0xFF0D1B18), Color(0xFF102033)],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.mint.withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(
                color: AppColors.mint.withValues(alpha: 0.12),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const StatusPill(
                    label: 'LIVE NOW',
                    color: AppColors.mint,
                    icon: Icons.bolt_rounded,
                  ),
                  const Spacer(),
                  Text(
                    SathFormat.countdown(remaining),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'left',
                    style: TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  ActivityArt(activity: activity, size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activity.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 12,
                              color: Colors.white54,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                availability.locationLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  valueColor: const AlwaysStoppedAnimation(AppColors.mint),
                ),
              ),
              const SizedBox(height: 13),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _stopping ? null : _stop,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(_stopping ? 'Stopping…' : 'Stop sharing'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => widget.onGoAvailable(
                        activityId: availability.activityId,
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        backgroundColor: AppColors.mint,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 15),
                      label: const Text('Change window'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: widget.onOpenDiscover,
                child: const Row(
                  children: [
                    Icon(
                      Icons.people_alt_rounded,
                      size: 14,
                      color: AppColors.mint,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'See who else is free right now',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.mint,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 15,
                      color: AppColors.mint,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InactiveHero extends StatelessWidget {
  const _InactiveHero({required this.onGoAvailable, required this.hasHistory});

  final VoidCallback onGoAvailable;
  final bool hasHistory;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.32),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -32,
            top: -42,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 24,
            bottom: -46,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.08),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    'AVAILABLE NOW',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                hasHistory ? 'Free again?' : 'Got a free hour?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Let compatible people nearby know you\'re up for chai, a walk, the gym or anything else — for a short window only.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 11.8,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onGoAvailable,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryDeep,
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('I\'m Available Now'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 11,
                    color: Colors.white54,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Only your approximate area is shown. Exact GPS stays private.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 9.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActivity extends StatelessWidget {
  const _QuickActivity({required this.activity, required this.onTap});

  final ActivityInfo activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: 76,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.borderColor),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ActivityArt(activity: activity, size: 38, radius: 12),
              const SizedBox(height: 6),
              Text(
                activity.shortTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafetyTip extends StatelessWidget {
  const _SafetyTip({required this.onOpenSafety});

  final VoidCallback onOpenSafety;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.shield_outlined,
              size: 20,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A quick safety reminder',
                  style: TextStyle(
                    color: context.inkColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  kPublicPlaceTips.first,
                  style: TextStyle(
                    color: context.mutedColor,
                    fontSize: 10.8,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  onTap: onOpenSafety,
                  child: const Text(
                    'Open Safety Center →',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 10.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
