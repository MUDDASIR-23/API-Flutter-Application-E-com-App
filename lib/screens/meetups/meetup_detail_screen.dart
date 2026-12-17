import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../data/demo_seed.dart';
import '../../models/chat.dart';
import '../../models/meetup.dart';
import '../../models/report.dart';
import '../../models/sath_user.dart';
import '../../services/location_service.dart';
import '../../widgets/activity_art.dart';
import '../../widgets/common.dart';
import '../../widgets/safety_actions.dart';
import '../../widgets/user_avatar.dart';
import '../chat/chat_screen.dart';
import '../safety/safety_center_screen.dart';

enum _MeetupMenuAction { reportUser, reportMeetup, blockUser }

class MeetupDetailScreen extends StatefulWidget {
  const MeetupDetailScreen({
    super.key,
    required this.user,
    required this.meetupId,
  });

  final SathUser user;
  final String meetupId;

  @override
  State<MeetupDetailScreen> createState() => _MeetupDetailScreenState();
}

class _MeetupDetailScreenState extends State<MeetupDetailScreen> {
  String? _busy;

  Future<void> _run(
    String key,
    Future<void> Function() action,
    String success,
  ) async {
    if (_busy != null) return;
    setState(() => _busy = key);
    try {
      await action();
      if (mounted) showSathSnack(context, success);
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _confirm() => _run(
    'confirm',
    () => AppScope.of(context).repository.confirmMeetup(widget.meetupId),
    'Confirmed. We\'ll let them know.',
  );

  Future<void> _cancel() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this meetup?',
      message: 'Your meetup will be cancelled for both of you and the chat becomes read-only. This can\'t be undone.',
      confirmLabel: 'Cancel meetup',
      destructive: true,
      icon: Icons.event_busy_rounded,
    );
    if (!confirmed || !mounted) return;
    await _run(
      'cancel',
      () => AppScope.of(context).repository.cancelMeetup(widget.meetupId),
      'Meetup cancelled. They have been notified.',
    );
  }

  Future<void> _complete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Mark as completed?',
      message: 'Confirm that you met up. The meetup moves to your history and the chat becomes read-only.',
      confirmLabel: 'Mark completed',
      icon: Icons.task_alt_rounded,
    );
    if (!confirmed || !mounted) return;
    await _run(
      'complete',
      () => AppScope.of(context).repository.completeMeetup(widget.meetupId),
      'Meetup completed. Hope it went well!',
    );
  }

  void _openChat(Meetup meetup) {
    final otherUid = meetup.otherUid(widget.user.uid);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          user: widget.user,
          chatId: meetup.chatId,
          meetupId: meetup.id,
          title: meetup.nameOf(otherUid),
        ),
      ),
    );
  }

  Future<void> _handleMenu(_MeetupMenuAction action, Meetup meetup) async {
    final otherUid = meetup.otherUid(widget.user.uid);
    final activity = ActivityCatalog.byId(meetup.activityId);
    switch (action) {
      case _MeetupMenuAction.reportUser:
        await showReportSheet(
          context,
          targetUserId: otherUid,
          targetType: ReportTargetType.user,
          contextLabel: 'Meetup: ${activity.title}',
        );
        break;
      case _MeetupMenuAction.reportMeetup:
        await showReportSheet(
          context,
          targetUserId: otherUid,
          targetType: ReportTargetType.meetup,
          targetId: meetup.id,
          contextLabel: 'Meetup: ${activity.title}',
        );
        break;
      case _MeetupMenuAction.blockUser:
        final blocked = await confirmBlockUser(
          context,
          blockedUid: otherUid,
          name: meetup.nameOf(otherUid),
        );
        if (blocked && mounted) Navigator.of(context).pop();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return StreamBuilder<Meetup?>(
      stream: repo.watchMeetup(widget.meetupId),
      builder: (context, snapshot) {
        final meetup = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Meetup details'),
            actions: [
              if (meetup != null)
                PopupMenuButton<_MeetupMenuAction>(
                  tooltip: 'Safety options',
                  onSelected: (action) => _handleMenu(action, meetup),
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _MeetupMenuAction.reportUser,
                      child: Text('Report this person'),
                    ),
                    PopupMenuItem(
                      value: _MeetupMenuAction.reportMeetup,
                      child: Text('Report this meetup'),
                    ),
                    PopupMenuItem(
                      value: _MeetupMenuAction.blockUser,
                      child: Text('Block this person'),
                    ),
                  ],
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child:
                snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData
                ? const SathLoader(label: 'Loading meetup…')
                : snapshot.hasError
                ? ErrorState(message: snapshot.error.toString())
                : meetup == null
                ? const EmptyState(
                    emoji: '🕵️',
                    title: 'Meetup not found',
                    message: 'This meetup may have been removed, or you no longer have access to it.',
                  )
                : _MeetupBody(
                    user: widget.user,
                    meetup: meetup,
                    busy: _busy,
                    onConfirm: _confirm,
                    onCancel: _cancel,
                    onComplete: _complete,
                    onOpenChat: () => _openChat(meetup),
                  ),
          ),
        );
      },
    );
  }
}

class _MeetupBody extends StatelessWidget {
  const _MeetupBody({
    required this.user,
    required this.meetup,
    required this.busy,
    required this.onConfirm,
    required this.onCancel,
    required this.onComplete,
    required this.onOpenChat,
  });

  final SathUser user;
  final Meetup meetup;
  final String? busy;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback onComplete;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final activity = ActivityCatalog.byId(meetup.activityId);
    final otherUid = meetup.otherUid(user.uid);
    final otherName = meetup.nameOf(otherUid);
    final otherAge = meetup.ageOf(otherUid);
    final statusColor = switch (meetup.status) {
      MeetupStatus.scheduled => AppColors.amber,
      MeetupStatus.confirmed => AppColors.success,
      MeetupStatus.completed => AppColors.electricBlue,
      MeetupStatus.cancelled => AppColors.danger,
      MeetupStatus.expired => context.mutedColor,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 34),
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
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: activity.colors.last.withValues(alpha: 0.25),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(
                    label: meetup.statusLabel.toUpperCase(),
                    color: Colors.white,
                    icon: Icons.circle,
                  ),
                  const Spacer(),
                  ActivityArt(activity: activity, size: 46, radius: 15),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                activity.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  UserAvatar(
                    name: otherName,
                    photoUrl: meetup.photoOf(otherUid),
                    size: 34,
                    borderWidth: 1.5,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      otherAge > 0
                          ? 'with $otherName, $otherAge'
                          : 'with $otherName',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 14,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      meetup.locationLabel.isEmpty
                          ? 'Public place to be agreed'
                          : meetup.locationLabel,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (meetup.isActive)
          _ConfirmationCard(
            user: user,
            meetup: meetup,
            otherName: otherName,
            busy: busy,
            onConfirm: onConfirm,
          ),
        if (meetup.isActive) const SizedBox(height: 14),
        SathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Plan details',
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              InfoRow(
                icon: Icons.schedule_rounded,
                label: 'When',
                value: SathFormat.meetupTime(meetup.agreedTime),
              ),
              InfoRow(
                icon: Icons.timelapse_rounded,
                label: 'Duration',
                value: _durationLabel(meetup.durationMinutes),
              ),
              InfoRow(
                icon: Icons.place_outlined,
                label: 'Area',
                value: meetup.locationLabel.isEmpty
                    ? 'Public place to be agreed'
                    : meetup.locationLabel,
              ),
              InfoRow(
                icon: Icons.interests_rounded,
                label: 'Activity',
                value: activity.title,
              ),
              const SizedBox(height: 4),
              Text(
                'Choose a busy public place for your first meetup. Never share your home address.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (meetup.isActive)
          _LocationSharingCard(user: user, meetup: meetup)
        else
          SathCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.cardHighColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.location_off_rounded,
                    size: 19,
                    color: context.mutedColor,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Precise location sharing is off',
                        style: TextStyle(
                          color: context.inkColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'This meetup is ${meetup.statusLabel.toLowerCase()}, so live location sharing is disabled.',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 10.8,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: meetup.isActive
              ? FilledButton.icon(
                  onPressed: onOpenChat,
                  icon: const Icon(Icons.chat_bubble_rounded, size: 19),
                  label: const Text('Open private chat'),
                )
              : OutlinedButton.icon(
                  onPressed: onOpenChat,
                  icon: const Icon(Icons.lock_outline_rounded, size: 19),
                  label: const Text('View chat (read-only)'),
                ),
        ),
        if (meetup.isActive) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy == null ? onComplete : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.task_alt_rounded, size: 17),
                  label: Text(
                    busy == 'complete' ? 'Saving…' : 'Mark completed',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy == null ? onCancel : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: AppColors.danger,
                    side: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: Text(busy == 'cancel' ? 'Cancelling…' : 'Cancel'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        SathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    size: 18,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Meet safely',
                    style: TextStyle(
                      color: context.inkColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                kPublicPlaceTips.first,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SafetyCenterScreen(user: user),
                  ),
                ),
                child: const Text(
                  'Open Safety Center →',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Status: ${meetup.statusLabel}. ${statusColor == AppColors.danger ? 'This meetup was cancelled.' : 'If anything feels off, report or block from the menu above.'}',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.mutedColor,
            fontSize: 10.3,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

String _durationLabel(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours hr' : '$hours hr $rest min';
}

class _ConfirmationCard extends StatelessWidget {
  const _ConfirmationCard({
    required this.user,
    required this.meetup,
    required this.otherName,
    required this.busy,
    required this.onConfirm,
  });

  final SathUser user;
  final Meetup meetup;
  final String otherName;
  final String? busy;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final meConfirmed = meetup.isConfirmedBy(user.uid);
    final otherUid = meetup.otherUid(user.uid);
    final otherConfirmed = meetup.isConfirmedBy(otherUid);
    final both = meetup.bothConfirmed;
    final color = both ? AppColors.success : AppColors.amber;
    return SathCard(
      borderColor: color.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                both ? Icons.verified_rounded : Icons.how_to_reg_outlined,
                size: 19,
                color: color,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  both ? 'You\'re both confirmed' : 'Confirm your plan',
                  style: TextStyle(
                    color: context.inkColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusPill(label: both ? 'LOCKED IN' : 'PENDING', color: color),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            both
                ? 'You and $otherName are all set. Meet in a public place and enjoy!'
                : 'Both of you need to confirm. This is not a guarantee — just a clear signal that you\'re both still in.',
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 10.8,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ConfirmState(name: 'You', confirmed: meConfirmed),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ConfirmState(
                  name: otherName,
                  confirmed: otherConfirmed,
                ),
              ),
            ],
          ),
          if (!meConfirmed) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy == null ? onConfirm : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  backgroundColor: AppColors.success,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                icon: busy == 'confirm'
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  busy == 'confirm' ? 'Confirming…' : 'I\'m still in',
                ),
              ),
            ),
          ] else if (!both) ...[
            const SizedBox(height: 8),
            Text(
              'Waiting for $otherName to confirm. You can still chat in the meantime.',
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 10.3,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ConfirmState extends StatelessWidget {
  const _ConfirmState({required this.name, required this.confirmed});

  final String name;
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final color = confirmed ? AppColors.success : context.mutedColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: confirmed ? 0.1 : 0.05),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(
            confirmed
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: confirmed ? color : context.mutedColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationSharingCard extends StatefulWidget {
  const _LocationSharingCard({required this.user, required this.meetup});

  final SathUser user;
  final Meetup meetup;

  @override
  State<_LocationSharingCard> createState() => _LocationSharingCardState();
}

class _LocationSharingCardState extends State<_LocationSharingCard> {
  Timer? _ticker;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _share() async {
    if (_busy) return;
    final otherName = widget.meetup.nameOf(
      widget.meetup.otherUid(widget.user.uid),
    );
    final confirmed = await showConfirmDialog(
      context,
      title: 'Share precise location?',
      message:
          'For the next 15 minutes, $otherName can see your exact GPS location — but only if they also choose to share theirs. Sharing expires automatically and you can stop it any time.',
      confirmLabel: 'Share for 15 min',
      icon: Icons.my_location_rounded,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      final repo = AppScope.of(context).repository;
      double lat;
      double lng;
      if (repo.isDemo) {
        // Demo Mode never asks for real GPS — it shares the fictional demo area.
        lat = DemoSeed.centerLat;
        lng = DemoSeed.centerLng;
      } else {
        final position = await LocationService.currentPrecise();
        lat = position.latitude;
        lng = position.longitude;
      }
      await repo.sharePreciseLocation(
        meetupId: widget.meetup.id,
        uid: widget.user.uid,
        lat: lat,
        lng: lng,
        duration: const Duration(minutes: 15),
      );
      if (mounted) {
        showSathSnack(
          context,
          'Precise location shared for 15 minutes. It turns off automatically.',
        );
      }
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AppScope.of(context).repository.stopSharingLocation(
        meetupId: widget.meetup.id,
        uid: widget.user.uid,
      );
      if (mounted) showSathSnack(context, 'You stopped sharing your location.');
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openMaps(double lat, double lng) async {
    final geo = Uri.parse('geo:$lat,$lng?q=$lat,$lng');
    final web = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    try {
      if (await launchUrl(geo, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Fall through to the web maps URL.
    }
    try {
      if (await launchUrl(web, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Show the coordinates as a last resort below.
    }
    if (mounted) {
      showSathSnack(
        context,
        'No maps app available. Coordinates: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    final otherUid = widget.meetup.otherUid(widget.user.uid);
    final otherName = widget.meetup.nameOf(otherUid);
    final now = DateTime.now();
    return StreamBuilder<LocationShare?>(
      stream: repo.watchLocationShare(widget.meetup.id, widget.user.uid),
      builder: (context, mineSnapshot) {
        final mine = mineSnapshot.data;
        final myActive = mine?.isActiveAt(now) ?? false;
        return StreamBuilder<LocationShare?>(
          stream: repo.watchLocationShare(widget.meetup.id, otherUid),
          builder: (context, otherSnapshot) {
            final other = otherSnapshot.data;
            final otherActive = other?.isActiveAt(now) ?? false;
            final mutual = myActive && otherActive;
            final statusLabel = mutual
                ? 'MUTUAL'
                : myActive
                ? 'ON'
                : 'OFF';
            final statusColor = mutual
                ? AppColors.success
                : myActive
                ? AppColors.amber
                : context.mutedColor;
            return SathCard(
              borderColor: mutual
                  ? AppColors.success.withValues(alpha: 0.4)
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.electricBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          size: 19,
                          color: AppColors.electricBlue,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Precise location',
                              style: TextStyle(
                                color: context.inkColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Optional · temporary · mutual',
                              style: TextStyle(
                                color: context.mutedColor,
                                fontSize: 10.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(label: statusLabel, color: statusColor),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (mutual) ...[
                    Text(
                      'You and $otherName can both see each other\'s live location for this meetup. It expires in ${SathFormat.remainingLabel(other!.expiresAt, now: now).replaceAll(' left', '')}.',
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 11),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _openMaps(other.lat!, other.lng!),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.map_rounded, size: 17),
                            label: const Text('Open in Maps'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy ? null : _stop,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Stop sharing'),
                          ),
                        ),
                      ],
                    ),
                  ] else if (myActive) ...[
                    Text(
                      'You\'re sharing your precise location. ${SathFormat.remainingLabel(mine!.expiresAt, now: now)}. $otherName can only see it after they also opt in.',
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _stop,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.location_off_rounded, size: 17),
                        label: const Text('Stop sharing my location'),
                      ),
                    ),
                  ] else ...[
                    Text(
                      'Your exact GPS stays hidden by default. If you both explicitly opt in, you can see each other\'s live location for up to 15 minutes during this meetup.',
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _share,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          foregroundColor: AppColors.electricBlue,
                          side: BorderSide(
                            color: AppColors.electricBlue.withValues(
                              alpha: 0.4,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.near_me_rounded, size: 17),
                        label: const Text('Share precise location (15 min)'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 9),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Exact coordinates are never shown on profiles, and sharing stops automatically. Meeting in a public place is always safer.',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 9.7,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
