import 'dart:typed_data';

import '../models/activity_post.dart';
import '../models/app_notification.dart';
import '../models/availability.dart';
import '../models/chat.dart';
import '../models/meetup.dart';
import '../models/meetup_request.dart';
import '../models/report.dart';
import '../models/sath_user.dart';

/// Lightweight foreground push payload surfaced by FCM.
class PushMessage {
  const PushMessage({required this.title, required this.body, this.type = ''});
  final String title;
  final String body;
  final String type;
}

/// Details used purely by the clearly-labelled Demo Mode sign-in helper.
class DemoAccountInfo {
  const DemoAccountInfo({
    required this.uid,
    required this.name,
    required this.age,
    required this.email,
    required this.password,
    required this.headline,
  });
  final String uid;
  final String name;
  final int age;
  final String email;
  final String password;
  final String headline;
}

/// The single data contract the Alongside UI talks to.
///
/// * [FirebaseRepository] is the production implementation (Auth + Firestore +
///   Storage + FCM).
/// * [DemoRepository] is a local-only, clearly-labelled preview backend used
///   when Firebase credentials are not configured. It never pretends to be
///   production data and never shows fake people in Firebase mode.
abstract class SathRepository {
  bool get isDemo;
  bool get supportsGoogleSignIn;
  String? get currentUid;
  List<DemoAccountInfo> get demoAccounts => const [];
  String get suggestedDisplayName => '';
  String get suggestedPhotoUrl => '';

  // ------------------------------------------------------------------ Auth
  Stream<String?> authUidStream();
  Stream<SathUser?> watchProfile(String uid);
  Future<SathUser?> fetchProfile(String uid);
  Future<void> signUp({
    required String email,
    required String password,
    required SathUser profile,
  });
  Future<void> signIn({required String email, required String password});
  Future<void> signInWithGoogle();
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    required String extension,
  });
  Future<void> createProfile(SathUser user);
  Future<void> updateProfile(SathUser user);

  /// Stores only the coarsened (~1 km) area of the signed-in member so the
  /// nearby map can centre on them. Exact GPS coordinates never leave the
  /// device.
  Future<void> updateApproximateLocation({
    required double lat,
    required double lng,
  });

  /// Deletes the signed-in account. [password] is used for a fresh
  /// re-authentication when the account uses email/password sign-in.
  Future<void> deleteAccount({String? password});
  Future<List<SathUser>> fetchRecentlyJoined({int limit = 8});

  // ----------------------------------------------------------- Availability
  Future<AvailabilityPage> fetchAvailabilityPage({
    int limit = 8,
    Object? cursor,
    String? activityId,
  });
  Future<List<Availability>> fetchMatches({
    required String activityId,
    double? lat,
    double? lng,
    List<String> myActivities = const [],
    int limit = 20,
  });
  Stream<List<Availability>> watchNearbyAvailability(String uid);
  Stream<Availability?> watchMyAvailability(String uid);
  Future<void> publishAvailability(Availability availability);
  Future<void> deactivateAvailability(String uid);
  Future<void> expireAvailabilityIfDue(String uid);

  // ---------------------------------------------------------- Activity posts
  Future<ActivityPost> createActivityPost(ActivityPost draft);
  Future<void> cancelActivityPost(String postId);
  Stream<List<ActivityPost>> watchActivePosts();
  Stream<List<ActivityPost>> watchMyPosts(String uid);

  // -------------------------------------------------------- Meetup requests
  Stream<List<MeetupRequest>> watchRequests(String uid);
  Future<MeetupRequest> sendMeetupRequest(MeetupRequest draft);
  Future<void> respondToRequest(String requestId, {required bool accept});
  Future<void> cancelRequest(String requestId);

  // --------------------------------------------------------------- Meetups
  Stream<List<Meetup>> watchMeetups(String uid);
  Stream<Meetup?> watchMeetup(String meetupId);
  Future<Meetup?> fetchMeetup(String meetupId);
  Future<void> confirmMeetup(String meetupId);
  Future<void> cancelMeetup(String meetupId);
  Future<void> completeMeetup(String meetupId);

  // ------------------------------------------------------------------ Chat
  Stream<Chat?> watchChat(String chatId);
  Stream<List<ChatMessage>> watchMessages(String chatId, {int limit = 60});
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  });
  Future<void> markChatRead(String chatId, String uid);

  // ------------------------------------------- Explicit location sharing
  Stream<LocationShare?> watchLocationShare(String meetupId, String uid);
  Future<LocationShare?> fetchLocationShare(String meetupId, String uid);
  Future<void> sharePreciseLocation({
    required String meetupId,
    required String uid,
    required double lat,
    required double lng,
    required Duration duration,
  });
  Future<void> stopSharingLocation({
    required String meetupId,
    required String uid,
  });

  // --------------------------------------------------------- Notifications
  Stream<List<AppNotification>> watchNotifications(String uid);
  Future<void> markNotificationRead(String uid, String notificationId);
  Future<void> markAllNotificationsRead(String uid);
  Stream<PushMessage> get foregroundMessages;

  // ---------------------------------------------------------------- Safety
  Stream<List<BlockedUser>> watchBlockedUsers(String uid);
  Future<void> blockUser({
    required String uid,
    required String blockedUid,
    required String blockedName,
  });
  Future<void> unblockUser({required String uid, required String blockedUid});
  Future<void> report({required UserReport report});

  // ----------------------------------------------------------- Demo helper
  Future<void> resetDemoData();
}
