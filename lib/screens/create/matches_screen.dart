import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../models/activity_post.dart';
import '../../models/availability.dart';
import '../../models/sath_user.dart';
import '../../widgets/activity_art.dart';
import '../../widgets/common.dart';
import '../../widgets/sath_cards.dart';
import '../../widgets/sheets/availability_sheet.dart';
import '../../widgets/sheets/request_sheet.dart';

/// Shown right after a plan is posted: surfaces live people who match the
/// activity and lets the creator send the first requests.
class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key, required this.user, required this.post});

  final SathUser user;
  final ActivityPost post;

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  List<Availability> _matches = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = AppScope.of(context).repository;
      final matches = await repo.fetchMatches(
        activityId: widget.post.activityId,
        lat: widget.post.lat,
        lng: widget.post.lng,
        myActivities: widget.user.activityIds,
      );
      if (!mounted) return;
      setState(() {
        _matches = matches;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _request(Availability availability) async {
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

  Future<void> _goAvailable() async {
    final result = await showAvailabilitySheet(
      context,
      user: widget.user,
      initialActivityId: widget.post.activityId,
    );
    if (result != null && mounted) {
      showSathSnack(
        context,
        'You\'re live for ${result.durationMinutes} minutes. People nearby can now ask to join.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = ActivityCatalog.byId(widget.post.activityId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your plan is live'),
        actions: [
          IconButton(
            tooltip: 'Refresh matches',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      activity.colors.last,
                      activity.colors.first.withValues(alpha: 0.78),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ActivityArt(activity: activity, size: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activity.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.post.areaName}, ${widget.post.city}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.82),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'POSTED',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.post.description,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _HeroChip(
                          icon: Icons.schedule_rounded,
                          label: SathFormat.planWhen(widget.post.startsAt),
                        ),
                        _HeroChip(
                          icon: Icons.timelapse_rounded,
                          label: '${widget.post.durationMinutes} min',
                        ),
                        _HeroChip(
                          icon: Icons.people_outline_rounded,
                          label:
                              '${widget.post.peopleNeeded} ${widget.post.peopleNeeded == 1 ? 'person' : 'people'} needed',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'People free for ${activity.shortTitle}',
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (!_loading)
                    Text(
                      '${_matches.length} found',
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Send a request to anyone who looks like a good fit. They choose whether to accept — a request is not a chat.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: SathLoader(label: 'Finding compatible people nearby…'),
                )
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _load)
              else if (_matches.isEmpty)
                EmptyState(
                  emoji: '🫶',
                  title: 'No one is free for this yet',
                  message: 'Your plan is already visible in Discover. You can also go available right now so people can find you instantly.',
                  actionLabel: 'Go Available Now',
                  onAction: _goAvailable,
                )
              else
                ..._matches.map(
                  (match) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AvailabilityCard(
                      availability: match,
                      me: widget.user,
                      onRequest: () => _request(match),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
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
                      size: 18,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Agree on a busy public place before meeting. Your exact location is never shared automatically.',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 10.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
