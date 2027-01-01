import 'dart:async';

import 'package:flutter/material.dart';

import '../../ads/ad_slot.dart';
import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/location_utils.dart';
import '../../data/sath_repository.dart';
import '../../models/activity_post.dart';
import '../../models/availability.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/sath_cards.dart';
import '../../widgets/sheets/request_sheet.dart';
import 'nearby_map_view.dart';

enum _DiscoverMode { available, plans, map }

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final TextEditingController _searchController = TextEditingController();
  _DiscoverMode _mode = _DiscoverMode.available;
  String? _activityId;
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
    _searchController.dispose();
    super.dispose();
  }

  String get _query => _searchController.text.trim().toLowerCase();

  bool _matchesActivity(String activityId) =>
      _activityId == null || _activityId == activityId;

  Future<void> _requestAvailability(Availability availability) async {
    final sent = await showRequestSheet(
      context,
      me: widget.user,
      target: RequestTarget.fromAvailability(availability),
    );
    if (sent && mounted) {
      showSathSnack(
        context,
        'Request sent to ${availability.name}. You\'ll be notified when they reply.',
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
        'Request sent to ${post.ownerName}. You\'ll be notified when they reply.',
      );
    }
  }

  Future<void> _cancelPost(ActivityPost post) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this plan?',
      message:
          'Your ${ActivityCatalog.byId(post.activityId).title} plan will be removed from Discover. People who already asked to join can no longer send new requests.',
      confirmLabel: 'Cancel plan',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await AppScope.of(context).repository.cancelActivityPost(post.id);
      if (mounted) showSathSnack(context, 'Your plan was cancelled.');
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Discover',
                          style: TextStyle(
                            color: context.inkColor,
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.9,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Real people, real plans, right around you.',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  NotificationBell(user: widget.user),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _ModeSwitch(
                    mode: _mode,
                    onChanged: (mode) => setState(() => _mode = mode),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: switch (_mode) {
                        _DiscoverMode.available =>
                          'Search people, activities or areas',
                        _DiscoverMode.plans =>
                          'Search plans, activities or areas',
                        _DiscoverMode.map =>
                          'Search map pins by name, activity or area',
                      },
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _ActivityFilterChip(
                    label: 'All',
                    emoji: '✨',
                    color: AppColors.primary,
                    selected: _activityId == null,
                    onTap: () => setState(() => _activityId = null),
                  ),
                  ...ActivityCatalog.all.map(
                    (activity) => Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: _ActivityFilterChip(
                        label: activity.shortTitle,
                        emoji: activity.emoji,
                        color: activity.colors.last,
                        selected: _activityId == activity.id,
                        onTap: () => setState(
                          () => _activityId = _activityId == activity.id
                              ? null
                              : activity.id,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: switch (_mode) {
                _DiscoverMode.available => _AvailableList(
                  user: widget.user,
                  repo: repo,
                  query: _query,
                  matchesActivity: _matchesActivity,
                  onRequest: _requestAvailability,
                ),
                _DiscoverMode.plans => _PlansList(
                  user: widget.user,
                  repo: repo,
                  query: _query,
                  matchesActivity: _matchesActivity,
                  onRequest: _requestPost,
                  onCancel: _cancelPost,
                ),
                _DiscoverMode.map => NearbyMapView(
                  user: widget.user,
                  repo: repo,
                  query: _query,
                  matchesActivity: _matchesActivity,
                  onRequestPerson: _requestAvailability,
                  onRequestPost: _requestPost,
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final _DiscoverMode mode;
  final ValueChanged<_DiscoverMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.cardHighColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          _ModeButton(
            label: 'Live Now',
            icon: Icons.bolt_rounded,
            selected: mode == _DiscoverMode.available,
            onTap: () => onChanged(_DiscoverMode.available),
          ),
          _ModeButton(
            label: 'Plans',
            icon: Icons.event_note_rounded,
            selected: mode == _DiscoverMode.plans,
            onTap: () => onChanged(_DiscoverMode.plans),
          ),
          _ModeButton(
            label: 'Map',
            icon: Icons.map_outlined,
            selected: mode == _DiscoverMode.map,
            onTap: () => onChanged(_DiscoverMode.map),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? context.cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: context.isDark ? 0.2 : 0.06,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.primary : context.mutedColor,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? context.inkColor : context.mutedColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityFilterChip extends StatelessWidget {
  const _ActivityFilterChip({
    required this.label,
    required this.emoji,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String emoji;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.14) : context.cardColor,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.5)
                : context.borderColor,
          ),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: selected ? color : context.inkColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvailableList extends StatelessWidget {
  const _AvailableList({
    required this.user,
    required this.repo,
    required this.query,
    required this.matchesActivity,
    required this.onRequest,
  });

  final SathUser user;
  final SathRepository repo;
  final String query;
  final bool Function(String) matchesActivity;
  final ValueChanged<Availability> onRequest;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Availability>>(
      stream: repo.watchNearbyAvailability(user.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SathLoader(label: 'Finding people near you…');
        }
        if (snapshot.hasError) {
          return ErrorState(message: snapshot.error.toString());
        }
        final all = snapshot.data ?? const <Availability>[];
        final items =
            all.where((item) {
              if (!matchesActivity(item.activityId)) return false;
              if (query.isEmpty) return true;
              final activity = ActivityCatalog.byId(item.activityId).title;
              return item.name.toLowerCase().contains(query) ||
                  item.bio.toLowerCase().contains(query) ||
                  item.areaName.toLowerCase().contains(query) ||
                  item.city.toLowerCase().contains(query) ||
                  activity.toLowerCase().contains(query);
            }).toList()..sort((a, b) {
              final da =
                  LocationUtils.distanceKm(user.lat, user.lng, a.lat, a.lng) ??
                  9999;
              final db =
                  LocationUtils.distanceKm(user.lat, user.lng, b.lat, b.lng) ??
                  9999;
              return da.compareTo(db);
            });
        if (items.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              EmptyState(
                emoji: '🔎',
                title: 'No one matches right now',
                message: all.isEmpty
                    ? 'Nobody is live in your area yet. Go available yourself, or check the Plans tab for scheduled activities.'
                    : 'Try another activity, clear the search, or check back in a few minutes.',
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 120),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.mint,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${items.length} ${items.length == 1 ? 'person' : 'people'} live now',
                    style: TextStyle(
                      color: context.mutedColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Nearest first',
                    style: TextStyle(color: context.mutedColor, fontSize: 10),
                  ),
                ],
              ),
            ),
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AvailabilityCard(
                  availability: item,
                  me: user,
                  onRequest: () => onRequest(item),
                ),
              ),
            ),
            const DiscoverAdSlot(),
          ],
        );
      },
    );
  }
}

class _PlansList extends StatelessWidget {
  const _PlansList({
    required this.user,
    required this.repo,
    required this.query,
    required this.matchesActivity,
    required this.onRequest,
    required this.onCancel,
  });

  final SathUser user;
  final SathRepository repo;
  final String query;
  final bool Function(String) matchesActivity;
  final ValueChanged<ActivityPost> onRequest;
  final ValueChanged<ActivityPost> onCancel;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ActivityPost>>(
      stream: repo.watchActivePosts(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SathLoader(label: 'Loading plans near you…');
        }
        if (snapshot.hasError) {
          return ErrorState(message: snapshot.error.toString());
        }
        final all = snapshot.data ?? const <ActivityPost>[];
        final items = all.where((post) {
          if (!matchesActivity(post.activityId)) return false;
          if (query.isEmpty) return true;
          final activity = ActivityCatalog.byId(post.activityId).title;
          return post.ownerName.toLowerCase().contains(query) ||
              post.description.toLowerCase().contains(query) ||
              post.areaName.toLowerCase().contains(query) ||
              post.city.toLowerCase().contains(query) ||
              activity.toLowerCase().contains(query);
        }).toList();
        if (items.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              EmptyState(
                emoji: '🗓️',
                title: 'No plans here yet',
                message: 'Nobody has posted this activity yet. Try another filter, or create your own plan and let people ask to join.',
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 120),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${items.length} open ${items.length == 1 ? 'plan' : 'plans'}',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ...items.map(
              (post) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PostCard(
                  post: post,
                  me: user,
                  onRequest: post.ownerId == user.uid
                      ? null
                      : () => onRequest(post),
                  onCancel: post.ownerId == user.uid
                      ? () => onCancel(post)
                      : null,
                ),
              ),
            ),
            const DiscoverAdSlot(),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Plans expire automatically. Always agree on a public place before meeting.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
