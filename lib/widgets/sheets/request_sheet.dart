import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../models/availability.dart';
import '../../models/activity_post.dart';
import '../../models/meetup_request.dart';
import '../../models/sath_user.dart';
import '../activity_art.dart';
import '../gradient_button.dart';
import '../user_avatar.dart';

class RequestTarget {
  const RequestTarget({
    required this.uid,
    required this.name,
    required this.age,
    required this.photoUrl,
    required this.activityId,
    required this.areaName,
    required this.city,
    this.bio = '',
    this.lat,
    this.lng,
    this.postId = '',
    this.isAvailable = true,
    this.availableLabel,
  });

  final String uid;
  final String name;
  final int age;
  final String photoUrl;
  final String activityId;
  final String areaName;
  final String city;
  final String bio;
  final double? lat;
  final double? lng;
  final String postId;
  final bool isAvailable;
  final String? availableLabel;

  factory RequestTarget.fromAvailability(Availability availability) {
    return RequestTarget(
      uid: availability.uid,
      name: availability.name,
      age: availability.age,
      photoUrl: availability.photoUrl,
      activityId: availability.activityId,
      areaName: availability.areaName,
      city: availability.city,
      bio: availability.bio,
      lat: availability.lat,
      lng: availability.lng,
      availableLabel: 'Available now',
    );
  }

  factory RequestTarget.fromPost(ActivityPost post) {
    return RequestTarget(
      uid: post.ownerId,
      name: post.ownerName,
      age: post.ownerAge,
      photoUrl: post.ownerPhotoUrl,
      activityId: post.activityId,
      areaName: post.areaName,
      city: post.city,
      lat: post.lat,
      lng: post.lng,
      postId: post.id,
      availableLabel: 'Posted a plan',
    );
  }
}

Future<bool> showRequestSheet(
  BuildContext context, {
  required SathUser me,
  required RequestTarget target,
}) async {
  final messageController = TextEditingController();
  var sending = false;
  String? errorText;
  final activity = ActivityCatalog.byId(target.activityId);

  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) {
        Future<void> send() async {
          setSheetState(() {
            sending = true;
            errorText = null;
          });
          try {
            final repo = AppScope.of(context).repository;
            final now = DateTime.now();
            await repo.sendMeetupRequest(
              MeetupRequest(
                id: '',
                participantIds: [me.uid, target.uid],
                fromUserId: me.uid,
                fromName: me.fullName,
                fromPhotoUrl: me.photoUrl,
                fromAge: me.age,
                toUserId: target.uid,
                toName: target.name,
                toPhotoUrl: target.photoUrl,
                toAge: target.age,
                activityId: target.activityId,
                postId: target.postId,
                areaName: target.areaName,
                city: target.city,
                message: messageController.text.trim(),
                status: MeetupRequestStatus.pending,
                createdAt: now,
                expiresAt: now.add(const Duration(minutes: 30)),
                lat: target.lat,
                lng: target.lng,
              ),
            );
            if (!sheetContext.mounted) return;
            Navigator.of(sheetContext).pop(true);
          } catch (error) {
            setSheetState(() {
              sending = false;
              errorText = error.toString();
            });
          }
        }

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.borderColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Send a meetup request',
                  style: TextStyle(
                    color: context.inkColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'A request is not a chat. They choose whether to accept first.',
                  style: TextStyle(color: context.mutedColor, fontSize: 11.5),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cardHighColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Row(
                    children: [
                      UserAvatar(
                        name: target.name,
                        photoUrl: target.photoUrl,
                        size: 54,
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
                                    '${target.name}, ${target.age}',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.inkColor,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                ActivityPill(
                                  activityId: target.activityId,
                                  compact: true,
                                ),
                                if (target.availableLabel != null) ...[
                                  const SizedBox(width: 6),
                                  StatusPill(
                                    label: target.availableLabel!,
                                    color: target.isAvailable
                                        ? AppColors.success
                                        : AppColors.amber,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: context.mutedColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${target.areaName.isNotEmpty ? target.areaName : target.city} · public place recommended',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Add a short intro (optional)',
                  style: TextStyle(
                    color: context.inkColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: messageController,
                  enabled: !sending,
                  maxLines: 3,
                  maxLength: 140,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText:
                        'Hey! I\'m free around ${target.areaName}. Up for ${activity.shortTitle.toLowerCase()}?',
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.mint.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.mint.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        size: 17,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Keep it public. Never share your home address or phone number in an intro.',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 10.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                GradientButton(
                  label: 'Send request',
                  icon: Icons.send_rounded,
                  loading: sending,
                  onPressed: send,
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  messageController.dispose();
  return sent ?? false;
}
