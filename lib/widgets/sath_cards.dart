import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/location_utils.dart';
import '../models/activity_post.dart';
import '../models/availability.dart';
import '../models/meetup.dart';
import '../models/meetup_request.dart';
import '../models/sath_user.dart';
import 'activity_art.dart';
import 'user_avatar.dart';

class AvailabilityCard extends StatelessWidget {
  const AvailabilityCard({
    super.key,
    required this.availability,
    required this.me,
    this.onRequest,
    this.onTap,
  });

  final Availability availability;
  final SathUser me;
  final VoidCallback? onRequest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final distance = LocationUtils.distanceKm(
      me.lat,
      me.lng,
      availability.lat,
      availability.lng,
    );
    final commonInterests = availability.activityIds
        .where(me.activityIds.contains)
        .length;
    final now = DateTime.now();
    final content = Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                name: availability.name,
                photoUrl: availability.photoUrl,
                size: 54,
                online: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${availability.name}, ${availability.age}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.inkColor,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: AppColors.electricBlue,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 12,
                          color: context.mutedColor,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            availability.locationLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.mutedColor,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ActivityPill(activityId: availability.activityId, compact: true),
            ],
          ),
          if (availability.bio.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              availability.bio,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 11),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MetaChip(
                icon: Icons.timer_outlined,
                label: SathFormat.remainingLabel(
                  availability.expiresAt,
                  now: now,
                ),
                color: AppColors.mint,
              ),
              _MetaChip(
                icon: Icons.near_me_outlined,
                label: SathFormat.shortDistance(distance),
                color: AppColors.electricBlue,
              ),
              if (commonInterests > 0)
                _MetaChip(
                  icon: Icons.interests_rounded,
                  label:
                      '$commonInterests shared interest${commonInterests == 1 ? '' : 's'}',
                  color: AppColors.primary,
                ),
            ],
          ),
          if (onRequest != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onRequest,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                icon: const Icon(Icons.waving_hand_rounded, size: 16),
                label: Text(
                  'Ask to ${ActivityCatalogById.short(availability.activityId)}',
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

/// Small helper so copy stays natural without another import in this file.
class ActivityCatalogById {
  ActivityCatalogById._();

  static String short(String activityId) {
    switch (activityId) {
      case 'chai':
        return 'grab chai';
      case 'coffee':
        return 'grab coffee';
      case 'lunch':
        return 'do lunch';
      case 'dinner':
        return 'do dinner';
      case 'walk':
        return 'take a walk';
      case 'gym':
        return 'work out';
      case 'gaming':
        return 'game';
      case 'study':
        return 'study';
      case 'shopping':
        return 'shop';
      case 'hangout':
        return 'hang out';
      case 'talk':
        return 'talk';
      case 'smoke':
        return 'take a break';
      default:
        return 'meet up';
    }
  }
}

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.me,
    this.onRequest,
    this.onCancel,
    this.onTap,
  });

  final ActivityPost post;
  final SathUser me;
  final VoidCallback? onRequest;
  final VoidCallback? onCancel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final distance = LocationUtils.distanceKm(
      me.lat,
      me.lng,
      post.lat,
      post.lng,
    );
    final mine = post.ownerId == me.uid;
    final content = Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ActivityArt(
                activity: ActivityCatalog.byId(post.activityId),
                size: 48,
                radius: 16,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ActivityCatalog.byId(post.activityId).title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      mine
                          ? 'Your plan · ${post.areaName}'
                          : '${post.ownerName}, ${post.ownerAge} · ${post.areaName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.mutedColor, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (mine)
                StatusPill(label: 'Your plan', color: AppColors.primary)
              else
                UserAvatar(
                  name: post.ownerName,
                  photoUrl: post.ownerPhotoUrl,
                  size: 36,
                  borderWidth: 1.5,
                ),
            ],
          ),
          if (post.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              post.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.inkColor,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MetaChip(
                icon: Icons.schedule_rounded,
                label: SathFormat.planWhen(post.startsAt),
                color: AppColors.primary,
              ),
              _MetaChip(
                icon: Icons.people_outline_rounded,
                label:
                    '${post.peopleNeeded} ${post.peopleNeeded == 1 ? 'person' : 'people'} needed',
                color: AppColors.electricBlue,
              ),
              if (!mine)
                _MetaChip(
                  icon: Icons.near_me_outlined,
                  label: SathFormat.shortDistance(distance),
                  color: AppColors.mint,
                ),
              if (post.startsAt.isAfter(
                DateTime.now().add(const Duration(minutes: 3)),
              ))
                _MetaChip(
                  icon: Icons.event_outlined,
                  label: SathFormat.shortDate(post.startsAt),
                  color: AppColors.amber,
                ),
            ],
          ),
          if (onRequest != null || onCancel != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (mine && onCancel != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Cancel plan'),
                    ),
                  )
                else if (!mine && onRequest != null)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onRequest,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const Icon(Icons.waving_hand_rounded, size: 16),
                      label: const Text('I\'m in — ask to join'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

class MeetupCard extends StatelessWidget {
  const MeetupCard({
    super.key,
    required this.meetup,
    required this.uid,
    this.onTap,
  });

  final Meetup meetup;
  final String uid;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final otherUid = meetup.otherUid(uid);
    final otherName = meetup.nameOf(otherUid);
    final color = switch (meetup.status) {
      MeetupStatus.scheduled => AppColors.amber,
      MeetupStatus.confirmed => AppColors.success,
      MeetupStatus.completed => AppColors.electricBlue,
      MeetupStatus.cancelled => AppColors.danger,
      MeetupStatus.expired => context.mutedColor,
    };
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ActivityArt(
                      activity: ActivityCatalog.byId(meetup.activityId),
                      size: 46,
                      radius: 15,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${ActivityCatalog.byId(meetup.activityId).title} with $otherName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.inkColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              UserAvatar(
                                name: otherName,
                                photoUrl: meetup.photoOf(otherUid),
                                size: 18,
                                borderWidth: 1,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  meetup.locationLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.mutedColor,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusPill(label: meetup.statusLabel, color: color),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: context.mutedColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      SathFormat.meetupTime(meetup.agreedTime),
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (meetup.isActive)
                      Text(
                        meetup.bothConfirmed
                            ? 'Both confirmed'
                            : 'Confirm to lock in',
                        style: TextStyle(
                          color: meetup.bothConfirmed
                              ? AppColors.success
                              : AppColors.amber,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    required this.uid,
    this.onAccept,
    this.onDecline,
    this.onWithdraw,
    this.onOpenMeetup,
    this.busy = false,
  });

  final MeetupRequest request;
  final String uid;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onWithdraw;
  final VoidCallback? onOpenMeetup;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final incoming = request.isIncomingFor(uid);
    final otherName = request.otherName(uid);
    final status = request.effectiveStatus(DateTime.now());
    final color = switch (status) {
      MeetupRequestStatus.pending => AppColors.amber,
      MeetupRequestStatus.accepted => AppColors.success,
      MeetupRequestStatus.declined => AppColors.danger,
      MeetupRequestStatus.cancelled => context.mutedColor,
      MeetupRequestStatus.completed => AppColors.electricBlue,
      MeetupRequestStatus.expired => context.mutedColor,
    };
    final label = switch (status) {
      MeetupRequestStatus.pending => incoming ? 'Needs your reply' : 'Pending',
      MeetupRequestStatus.accepted => 'Accepted',
      MeetupRequestStatus.declined => 'Declined',
      MeetupRequestStatus.cancelled => 'Cancelled',
      MeetupRequestStatus.completed => 'Completed',
      MeetupRequestStatus.expired => 'Expired',
    };
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: status == MeetupRequestStatus.pending && incoming
              ? AppColors.amber.withValues(alpha: 0.45)
              : context.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                name: otherName,
                photoUrl: request.otherPhoto(uid),
                size: 46,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      incoming
                          ? '$otherName wants to ${ActivityCatalogById.short(request.activityId)}'
                          : 'You asked $otherName to ${ActivityCatalogById.short(request.activityId)}',
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ActivityPill(
                          activityId: request.activityId,
                          compact: true,
                        ),
                        Text(
                          request.locationLabel,
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              StatusPill(label: label, color: color),
            ],
          ),
          if (request.message.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.cardHighColor,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                '"${request.message}"',
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 11.5,
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 12, color: context.mutedColor),
              const SizedBox(width: 4),
              Text(
                status == MeetupRequestStatus.pending
                    ? 'Expires in ${SathFormat.remainingLabel(request.expiresAt)}'
                    : SathFormat.relative(
                        request.respondedAt ?? request.createdAt,
                      ),
                style: TextStyle(color: context.mutedColor, fontSize: 10.5),
              ),
            ],
          ),
          if (status == MeetupRequestStatus.pending && incoming) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onDecline,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      foregroundColor: AppColors.danger,
                      side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: busy ? null : onAccept,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      backgroundColor: AppColors.success,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: busy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Accept & plan'),
                  ),
                ),
              ],
            ),
          ] else if (status == MeetupRequestStatus.pending && !incoming) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: busy ? null : onWithdraw,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Withdraw request'),
              ),
            ),
          ] else if (status == MeetupRequestStatus.accepted &&
              request.meetupId != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onOpenMeetup,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.celebration_rounded, size: 16),
                label: const Text('Open meetup & chat'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
