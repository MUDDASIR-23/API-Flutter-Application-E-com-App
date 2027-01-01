import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants.dart';
import '../core/firebase_config.dart';
import '../core/location_utils.dart';
import '../models/activity_post.dart';
import '../models/app_notification.dart';
import '../models/availability.dart';
import '../models/chat.dart';
import '../models/meetup.dart';
import '../models/meetup_request.dart';
import '../models/report.dart';
import '../models/sath_user.dart';
import 'sath_repository.dart';

/// Production backend: Firebase Auth, Cloud Firestore, Firebase Storage and
/// Firebase Cloud Messaging.
///
/// Security is enforced by Firestore / Storage rules (see `firestore.rules` and
/// `storage.rules`) — the checks here are only for friendly error messages and
/// rate limiting.
class FirebaseRepository implements SathRepository {
  FirebaseRepository() {
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        unawaited(_registerPushToken(user.uid));
      }
    });
    FirebaseMessaging.onMessage.listen((message) {
      final title =
          message.notification?.title ??
          message.data['title']?.toString() ??
          'Alongside';
      final body =
          message.notification?.body ?? message.data['body']?.toString() ?? '';
      if (title.isEmpty && body.isEmpty) return;
      _foregroundController.add(
        PushMessage(
          title: title,
          body: body,
          type: message.data['type']?.toString() ?? '',
        ),
      );
    });
    // ignore: deprecated_member_use
    _messaging.onTokenRefresh.listen((token) async {
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        try {
          await _savePushToken(uid, token);
        } catch (error) {
          debugPrint('Alongside: could not refresh FCM token: $error');
        }
      }
    });
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final StreamController<PushMessage> _foregroundController =
      StreamController<PushMessage>.broadcast();
  bool _googleInitialized = false;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _availability =>
      _db.collection('availability');
  CollectionReference<Map<String, dynamic>> get _activities =>
      _db.collection('activities');
  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('meetup_requests');
  CollectionReference<Map<String, dynamic>> get _meetups =>
      _db.collection('meetups');
  CollectionReference<Map<String, dynamic>> get _chats =>
      _db.collection('chats');
  CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('reports');

  @override
  bool get isDemo => false;

  @override
  bool get supportsGoogleSignIn =>
      FirebaseConfig.googleServerClientId.isNotEmpty;

  @override
  String? get currentUid => _auth.currentUser?.uid;

  @override
  String get suggestedDisplayName => _auth.currentUser?.displayName ?? '';

  @override
  String get suggestedPhotoUrl => _auth.currentUser?.photoURL ?? '';

  @override
  List<DemoAccountInfo> get demoAccounts => const [];

  @override
  Stream<PushMessage> get foregroundMessages => _foregroundController.stream;

  // ------------------------------------------------------------------- Push

  Future<void> _registerPushToken(String uid) async {
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (token == null) return;
      await _savePushToken(uid, token);
    } catch (error) {
      // Messaging can be unavailable (for example on desktop or before
      // google-services.json is added). Everything else keeps working.
      debugPrint('Alongside: push registration skipped: $error');
    }
  }

  Future<void> _savePushToken(String uid, String token) async {
    final docId = base64Url.encode(utf8.encode(token));
    await _users.doc(uid).collection('tokens').doc(docId).set({
      'token': token,
      'platform': defaultTargetPlatform.name,
      'updatedAt': DateTime.now(),
    }, SetOptions(merge: true));
  }

  // ------------------------------------------------------------------ Errors

  Never _throwFriendly(
    Object error, {
    String fallback =
        'Something went wrong. Please check your connection and try again.',
  }) {
    if (error is SathException) throw error;
    if (error is FirebaseAuthException) {
      throw SathException(_authMessage(error.code));
    }
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          throw const SathException(
            'You don\'t have permission to do that. If you blocked this person or they blocked you, contact is disabled.',
          );
        case 'unavailable':
        case 'network-request-failed':
          throw const SathException(
            'You appear to be offline. Check your internet connection and try again.',
          );
        case 'not-found':
          throw const SathException('That item no longer exists.');
        case 'failed-precondition':
          throw const SathException(
            'The database needs an index for this action. Please try again shortly or contact support.',
          );
      }
      throw SathException(fallback);
    }
    debugPrint('Alongside unexpected error: $error');
    throw SathException(fallback);
  }

  String _authMessage(String code) {
    switch (code) {
      case 'invalid-email':
        return 'That email address doesn\'t look right.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in instead.';
      case 'weak-password':
        return 'Please choose a stronger password.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support if you think this is a mistake.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection and try again.';
      case 'requires-recent-login':
        return 'For your security, please log out, sign in again, and retry this action.';
      case 'operation-not-allowed':
        return 'This sign-in method isn\'t enabled in Firebase Authentication yet.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using a different sign-in method.';
      case 'configuration-not-found':
        return 'Firebase Authentication is not enabled for this project yet. Open Firebase Console → Authentication → Get started, then try again.';
      case 'api-key-not-valid':
      case 'invalid-api-key':
        return 'This build\'s Firebase API key isn\'t valid for the project. Rebuild with the correct Firebase configuration.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }

  Future<void> _sendNotification({
    required String userId,
    required String title,
    required String body,
    required AppNotificationType type,
    Map<String, String> data = const {},
  }) async {
    try {
      final ref = _users.doc(userId).collection('notifications').doc();
      final notification = AppNotification(
        id: ref.id,
        userId: userId,
        title: title,
        body: body,
        type: type,
        data: data,
        read: false,
        createdAt: DateTime.now(),
      );
      await ref.set(notification.toMap());
    } catch (error) {
      // Notifications are best-effort and must never break the main action.
      debugPrint('Alongside: notification not created: $error');
    }
  }

  Future<Set<String>> _myBlockedUids(String uid) async {
    try {
      final snap = await _db
          .collection('blocked_users')
          .doc(uid)
          .collection('blocked')
          .get();
      return snap.docs.map((doc) => doc.id).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<bool> _hasBlocked(String uid, String otherUid) async {
    try {
      final doc = await _db
          .collection('blocked_users')
          .doc(uid)
          .collection('blocked')
          .doc(otherUid)
          .get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------------- Auth

  @override
  Stream<String?> authUidStream() =>
      _auth.authStateChanges().map((user) => user?.uid);

  @override
  Stream<SathUser?> watchProfile(String uid) => _users
      .doc(uid)
      .snapshots()
      .map(
        (snap) => snap.exists && snap.data() != null
            ? SathUser.fromMap(snap.id, snap.data()!)
            : null,
      );

  @override
  Future<SathUser?> fetchProfile(String uid) async {
    try {
      final snap = await _users.doc(uid).get();
      if (!snap.exists || snap.data() == null) return null;
      return SathUser.fromMap(snap.id, snap.data()!);
    } catch (error) {
      _throwFriendly(error, fallback: 'Could not load this profile.');
    }
  }

  Map<String, dynamic> _profileFields(
    SathUser profile, {
    required bool isNew,
    double? lat,
    double? lng,
  }) {
    final now = DateTime.now();
    final coarseLat = lat == null ? null : LocationUtils.coarsen(lat);
    final coarseLng = lng == null ? null : LocationUtils.coarsen(lng);
    return {
      'uid': profile.uid,
      'fullName': profile.fullName.trim(),
      'photoUrl': profile.photoUrl,
      'age': profile.age,
      'gender': profile.gender,
      'bio': profile.bio.trim(),
      'city': profile.city.trim(),
      'areaName': profile.areaName.trim(),
      'activityIds': profile.activityIds,
      'languages': profile.languages,
      'availabilityPrefs': profile.availabilityPrefs,
      'lat': coarseLat ?? profile.lat,
      'lng': coarseLng ?? profile.lng,
      'geohash': (coarseLat != null && coarseLng != null)
          ? LocationUtils.geohash(coarseLat, coarseLng)
          : profile.geohash,
      'updatedAt': now,
      if (isNew) 'createdAt': now,
      if (isNew) 'suspended': false,
      'isDemo': false,
    };
  }

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required SathUser profile,
  }) async {
    if (profile.age < 18) {
      throw const SathException(
        'Alongside is strictly for adults aged 18 and above.',
      );
    }
    UserCredential? credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      await user.updateDisplayName(profile.fullName.trim());
      final created = SathUser(
        uid: user.uid,
        fullName: profile.fullName.trim(),
        photoUrl: profile.photoUrl,
        age: profile.age,
        gender: profile.gender,
        bio: profile.bio.trim(),
        city: profile.city.trim(),
        areaName: profile.areaName.trim(),
        activityIds: profile.activityIds,
        languages: profile.languages,
        availabilityPrefs: profile.availabilityPrefs,
        lat: profile.lat == null ? null : LocationUtils.coarsen(profile.lat!),
        lng: profile.lng == null ? null : LocationUtils.coarsen(profile.lng!),
        geohash: profile.lat != null && profile.lng != null
            ? LocationUtils.geohash(
                LocationUtils.coarsen(profile.lat!),
                LocationUtils.coarsen(profile.lng!),
              )
            : '',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _users.doc(user.uid).set(_profileFields(created, isNew: true));
      await _sendNotification(
        userId: user.uid,
        title: 'Welcome to Alongside 👋',
        body: 'Tap I\'m Available Now whenever you\'re free, or post a plan and see who\'s up for it.',
        type: AppNotificationType.system,
      );
    } catch (error) {
      // Roll back a half-created account so the email is not left orphaned.
      if (credential?.user != null) {
        try {
          await credential!.user!.delete();
        } catch (_) {
          // Ignore rollback failures.
        }
      }
      _throwFriendly(
        error,
        fallback: 'Could not create your account. Please try again.',
      );
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } catch (error) {
      _throwFriendly(error, fallback: 'Could not sign in. Please try again.');
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    if (!supportsGoogleSignIn) {
      throw const SathException(
        'Google Sign-In is not configured. Add GOOGLE_WEB_CLIENT_ID and enable Google in Firebase Authentication.',
      );
    }
    try {
      final google = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await google.initialize(
          serverClientId: FirebaseConfig.googleServerClientId,
        );
        _googleInitialized = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const SathException(
          'Google did not return an ID token. Please try again.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await _auth.signInWithCredential(credential);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const SathException('Google Sign-In was cancelled.');
      }
      _throwFriendly(
        error,
        fallback: 'Google Sign-In failed. Check that Google is enabled in Firebase and the web client ID is correct.',
      );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Google Sign-In failed. Please try again or use email.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      final google = GoogleSignIn.instance;
      if (_googleInitialized) await google.signOut();
      await google.disconnect();
    } catch (_) {
      // Google session may not exist; email sign-out still proceeds.
    }
    await _auth.signOut();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not send the reset email. Please try again.',
      );
    }
  }

  @override
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    required String extension,
  }) async {
    if (uid != currentUid) {
      throw const SathException(
        'You can only change your own profile picture.',
      );
    }
    if (bytes.length > 5 * 1024 * 1024) {
      throw const SathException('Profile pictures must be smaller than 5 MB.');
    }
    final ext = extension.toLowerCase().replaceAll('.', '');
    final normalizedExt = switch (ext) {
      'png' => 'png',
      'webp' => 'webp',
      'gif' => 'gif',
      _ => 'jpg',
    };
    final mime = normalizedExt == 'jpg' ? 'jpeg' : normalizedExt;
    try {
      final ref = _storage.ref(
        'profile_pictures/$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$normalizedExt',
      );
      await ref.putData(
        bytes,
        SettableMetadata(
          contentType: 'image/$mime',
          cacheControl: 'public,max-age=31536000',
        ),
      );
      return await ref.getDownloadURL();
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not upload your photo. Please try again.',
      );
    }
  }

  @override
  Future<void> createProfile(SathUser user) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      if (user.age < 18) {
        throw const SathException(
          'Alongside is strictly for adults aged 18 and above.',
        );
      }
      final created = SathUser(
        uid: uid,
        fullName: user.fullName.trim(),
        photoUrl: user.photoUrl,
        age: user.age,
        gender: user.gender,
        bio: user.bio.trim(),
        city: user.city.trim(),
        areaName: user.areaName.trim(),
        activityIds: user.activityIds,
        languages: user.languages,
        availabilityPrefs: user.availabilityPrefs,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await _users.doc(uid).set(_profileFields(created, isNew: true));
      await _sendNotification(
        userId: uid,
        title: 'Welcome to Alongside 👋',
        body: 'Complete your first plan or tap I\'m Available Now to let nearby people know you\'re free.',
        type: AppNotificationType.system,
      );
      unawaited(_registerPushToken(uid));
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not save your profile. Please try again.',
      );
    }
  }

  @override
  Future<void> updateProfile(SathUser user) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    if (user.uid != uid) {
      throw const SathException('You can only edit your own profile.');
    }
    try {
      await _users.doc(uid).update({
        'fullName': user.fullName.trim(),
        'photoUrl': user.photoUrl,
        'age': user.age,
        'gender': user.gender,
        'bio': user.bio.trim(),
        'city': user.city.trim(),
        'areaName': user.areaName.trim(),
        'activityIds': user.activityIds,
        'languages': user.languages,
        'availabilityPrefs': user.availabilityPrefs,
        'updatedAt': DateTime.now(),
      });
      // Keep an existing live availability snapshot consistent.
      try {
        await _availability.doc(uid).update({
          'name': user.fullName.trim(),
          'age': user.age,
          'photoUrl': user.photoUrl,
          'bio': user.bio.trim(),
          'city': user.city.trim(),
          'areaName': user.areaName.trim(),
          'activityIds': user.activityIds,
          'languages': user.languages,
          'gender': user.gender,
        });
      } catch (_) {
        // No availability document yet — that's fine.
      }
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not update your profile. Please try again.',
      );
    }
  }

  @override
  Future<void> updateApproximateLocation({
    required double lat,
    required double lng,
  }) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    final coarseLat = LocationUtils.coarsen(lat);
    final coarseLng = LocationUtils.coarsen(lng);
    final geohash = LocationUtils.geohash(coarseLat, coarseLng);
    try {
      await _users.doc(uid).update({
        'lat': coarseLat,
        'lng': coarseLng,
        'geohash': geohash,
        'updatedAt': DateTime.now(),
      });
      // Keep a live "Available Now" pin in step with the new approximate area.
      try {
        await _availability.doc(uid).update({
          'lat': coarseLat,
          'lng': coarseLng,
          'geohash': geohash,
        });
      } catch (_) {
        // No availability document yet — nothing to move.
      }
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not update your approximate area. Please try again.',
      );
    }
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw const SathException('Please sign in to continue.');
    final uid = user.uid;
    try {
      // Re-authenticate email/password users so account deletion succeeds.
      final hasPasswordProvider = user.providerData.any(
        (info) => info.providerId == 'password',
      );
      if (hasPasswordProvider) {
        if (password == null || password.isEmpty) {
          throw const SathException(
            'Enter your current password to delete your account.',
          );
        }
        if (user.email == null) {
          throw const SathException(
            'This account has no email address on file.',
          );
        }
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        await user.reauthenticateWithCredential(credential);
      }

      // Gather every document owned by (or involving) this account.
      final results = await Future.wait([
        _activities.where('ownerId', isEqualTo: uid).get(),
        _requests.where('participantIds', arrayContains: uid).get(),
        _meetups.where('participantIds', arrayContains: uid).get(),
        _users.doc(uid).collection('notifications').get(),
        _users.doc(uid).collection('tokens').get(),
        _db.collection('blocked_users').doc(uid).collection('blocked').get(),
      ]);
      final refs = <DocumentReference<Map<String, dynamic>>>[];
      for (final doc in results[0].docs) {
        refs.add(doc.reference);
      }
      for (final doc in results[1].docs) {
        refs.add(doc.reference);
      }
      for (final doc in results[2].docs) {
        final meetup = Meetup.fromMap(doc.id, doc.data());
        // Delete children (messages, location shares) BEFORE their parent chat
        // and meetup documents: the security rules prove access by reading the
        // parent, and batches are chunked at 400 writes so the parent must
        // still exist even in a later chunk.
        final chatRef = _chats.doc(meetup.chatId);
        final messages = await chatRef.collection('messages').get();
        for (final message in messages.docs) {
          refs.add(message.reference);
        }
        for (final participant in meetup.participantIds) {
          refs.add(
            _db
                .collection('meetups')
                .doc(meetup.id)
                .collection('location_shares')
                .doc(participant),
          );
        }
        refs.add(chatRef);
        refs.add(doc.reference);
      }
      for (var i = 3; i < 6; i++) {
        for (final doc in results[i].docs) {
          refs.add(doc.reference);
        }
      }
      refs.add(_availability.doc(uid));

      // Firestore batches are capped at 500 writes.
      for (var start = 0; start < refs.length; start += 400) {
        final end = min(start + 400, refs.length);
        final batch = _db.batch();
        for (var i = start; i < end; i++) {
          batch.delete(refs[i]);
        }
        await batch.commit();
      }

      await _users.doc(uid).delete();
      await user.delete();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const SathException('Current password is incorrect.');
      }
      _throwFriendly(error);
    } on FirebaseException catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not delete your account. Please try again.',
      );
    }
  }

  @override
  Future<List<SathUser>> fetchRecentlyJoined({int limit = 8}) async {
    try {
      final snap = await _users
          .orderBy('createdAt', descending: true)
          .limit(limit + 3)
          .get();
      return snap.docs
          .map((doc) => SathUser.fromMap(doc.id, doc.data()))
          .where((user) => !user.suspended)
          .take(limit)
          .toList();
    } catch (error) {
      _throwFriendly(error, fallback: 'Could not load new members right now.');
    }
  }

  // ----------------------------------------------------------- Availability

  @override
  Future<AvailabilityPage> fetchAvailabilityPage({
    int limit = 8,
    Object? cursor,
    String? activityId,
  }) async {
    final uid = currentUid;
    if (uid == null) {
      return const AvailabilityPage(items: [], hasMore: false);
    }
    try {
      final blocked = await _myBlockedUids(uid);
      final now = DateTime.now();
      DocumentSnapshot<Map<String, dynamic>>? cursorDoc =
          cursor is DocumentSnapshot<Map<String, dynamic>> ? cursor : null;
      final collected = <Availability>[];
      var hasMore = false;
      const fetchSize = 20;

      while (collected.length < limit) {
        Query<Map<String, dynamic>> query = _availability
            .where('active', isEqualTo: true)
            .orderBy('createdAt', descending: true);
        if (cursorDoc != null) {
          query = query.startAfterDocument(cursorDoc);
        }
        final snap = await query.limit(fetchSize).get();
        if (snap.docs.isEmpty) {
          hasMore = false;
          cursorDoc = null;
          break;
        }
        for (final doc in snap.docs) {
          final item = Availability.fromMap(doc.id, doc.data());
          final matches =
              item.uid != uid &&
              item.isLiveAt(now) &&
              !blocked.contains(item.uid) &&
              (activityId == null ||
                  activityId.isEmpty ||
                  item.activityId == activityId);
          if (matches) {
            collected.add(item);
            cursorDoc = doc;
            if (collected.length == limit) break;
          } else {
            cursorDoc = doc;
          }
        }
        if (collected.length == limit) {
          hasMore = true;
          break;
        }
        hasMore = snap.docs.length == fetchSize;
        if (!hasMore) break;
      }
      return AvailabilityPage(
        items: collected,
        hasMore: hasMore && cursorDoc != null,
        nextCursor: hasMore ? cursorDoc : null,
      );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not load nearby people. Pull to retry.',
      );
    }
  }

  @override
  Future<List<Availability>> fetchMatches({
    required String activityId,
    double? lat,
    double? lng,
    List<String> myActivities = const [],
    int limit = 20,
  }) async {
    final uid = currentUid;
    if (uid == null) return const [];
    try {
      final blocked = await _myBlockedUids(uid);
      final snap = await _availability
          .where('active', isEqualTo: true)
          .where('activityId', isEqualTo: activityId)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();
      final now = DateTime.now();
      final candidates = snap.docs
          .map((doc) => Availability.fromMap(doc.id, doc.data()))
          .where(
            (item) =>
                item.uid != uid &&
                item.isLiveAt(now) &&
                !blocked.contains(item.uid),
          )
          .toList();

      double score(Availability item) {
        final distance = LocationUtils.distanceKm(lat, lng, item.lat, item.lng);
        final proximity = distance == null
            ? 0.0
            : max(0.0, 40.0 - distance * 2);
        final shared = item.activityIds.where(myActivities.contains).length;
        return proximity +
            shared * 8.0 +
            (item.durationMinutes >= 30 ? 2.0 : 0.0);
      }

      candidates.sort((a, b) {
        final byScore = score(b).compareTo(score(a));
        if (byScore != 0) return byScore;
        final da = LocationUtils.distanceKm(lat, lng, a.lat, a.lng) ?? 9999;
        final db = LocationUtils.distanceKm(lat, lng, b.lat, b.lng) ?? 9999;
        return da.compareTo(db);
      });
      return candidates.take(limit).toList();
    } catch (error) {
      _throwFriendly(error, fallback: 'Could not load matches right now.');
    }
  }

  @override
  Stream<List<Availability>> watchNearbyAvailability(String uid) {
    return _availability
        .where('active', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .asyncMap((snap) async {
          final blocked = await _myBlockedUids(uid);
          final now = DateTime.now();
          final list = snap.docs
              .map((doc) => Availability.fromMap(doc.id, doc.data()))
              .where(
                (item) =>
                    item.uid != uid &&
                    item.isLiveAt(now) &&
                    !blocked.contains(item.uid),
              )
              .toList();
          return List<Availability>.unmodifiable(list);
        });
  }

  @override
  Stream<Availability?> watchMyAvailability(String uid) => _availability
      .doc(uid)
      .snapshots()
      .map(
        (snap) => snap.exists && snap.data() != null
            ? Availability.fromMap(snap.id, snap.data()!)
            : null,
      );

  @override
  Future<void> publishAvailability(Availability availability) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    if (availability.uid != uid) {
      throw const SathException(
        'You cannot change someone else\'s availability.',
      );
    }
    try {
      final now = DateTime.now();
      final lat = availability.lat == null
          ? null
          : LocationUtils.coarsen(availability.lat!);
      final lng = availability.lng == null
          ? null
          : LocationUtils.coarsen(availability.lng!);
      final expiresAt = now.add(
        Duration(minutes: availability.durationMinutes),
      );
      final doc = Availability(
        uid: uid,
        name: availability.name,
        age: availability.age,
        photoUrl: availability.photoUrl,
        bio: availability.bio,
        city: availability.city,
        areaName: availability.areaName,
        activityId: availability.activityId,
        durationMinutes: availability.durationMinutes,
        activityIds: availability.activityIds,
        languages: availability.languages,
        gender: availability.gender,
        lat: lat,
        lng: lng,
        geohash: lat != null && lng != null
            ? LocationUtils.geohash(lat, lng)
            : '',
        active: true,
        createdAt: now,
        expiresAt: expiresAt,
        isDemo: false,
      );
      await _availability.doc(uid).set(doc.toMap(), SetOptions(merge: true));
      if (lat != null && lng != null) {
        // Remember only the coarse location on the profile for future matching.
        try {
          await _users.doc(uid).update({
            'lat': lat,
            'lng': lng,
            'geohash': LocationUtils.geohash(lat, lng),
          });
        } catch (_) {
          // Profile update is optional; availability is already live.
        }
      }
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not publish your availability. Please try again.',
      );
    }
  }

  @override
  Future<void> deactivateAvailability(String uid) async {
    final current = currentUid;
    if (current == null || uid != current) {
      throw const SathException('You can only change your own availability.');
    }
    try {
      await _availability.doc(uid).update({'active': false});
    } on FirebaseException catch (error) {
      if (error.code == 'not-found') return;
      _throwFriendly(
        error,
        fallback: 'Could not update your availability. Please try again.',
      );
    }
  }

  @override
  Future<void> expireAvailabilityIfDue(String uid) async {
    if (currentUid != uid) return;
    try {
      final snap = await _availability.doc(uid).get();
      if (!snap.exists || snap.data() == null) return;
      final item = Availability.fromMap(snap.id, snap.data()!);
      if (!item.active || item.expiresAt.isAfter(DateTime.now())) return;
      // The scheduled Cloud Function sends the expiry notification + push.
      await _availability.doc(uid).update({'active': false});
    } catch (error) {
      debugPrint('Alongside: expiry check skipped: $error');
    }
  }

  // ---------------------------------------------------------- Activity posts

  @override
  Future<ActivityPost> createActivityPost(ActivityPost draft) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      final profile = await fetchProfile(uid);
      if (profile == null) throw const SathException('Profile not found.');
      final now = DateTime.now();
      final ref = _activities.doc();
      final lat = draft.lat == null ? null : LocationUtils.coarsen(draft.lat!);
      final lng = draft.lng == null ? null : LocationUtils.coarsen(draft.lng!);
      final post = ActivityPost(
        id: ref.id,
        ownerId: uid,
        ownerName: profile.fullName,
        ownerPhotoUrl: profile.photoUrl,
        ownerAge: profile.age,
        activityId: draft.activityId,
        areaName: draft.areaName.trim().isEmpty
            ? profile.areaName
            : draft.areaName.trim(),
        city: draft.city.trim().isEmpty ? profile.city : draft.city.trim(),
        startsAt: draft.startsAt,
        durationMinutes: draft.durationMinutes,
        peopleNeeded: draft.peopleNeeded,
        description: draft.description.trim(),
        status: 'active',
        createdAt: now,
        expiresAt: draft.startsAt.add(Duration(minutes: draft.durationMinutes)),
        lat: lat,
        lng: lng,
        geohash: lat != null && lng != null
            ? LocationUtils.geohash(lat, lng)
            : '',
        isDemo: false,
      );
      await ref.set(post.toMap());
      if (lat != null && lng != null) {
        try {
          await _users.doc(uid).update({
            'lat': lat,
            'lng': lng,
            'geohash': LocationUtils.geohash(lat, lng),
          });
        } catch (_) {
          // Optional profile refresh.
        }
      }
      return post;
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not publish your plan. Please try again.',
      );
    }
  }

  @override
  Future<void> cancelActivityPost(String postId) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      await _activities.doc(postId).update({'status': 'cancelled'});
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not cancel this plan. Please try again.',
      );
    }
  }

  @override
  Stream<List<ActivityPost>> watchActivePosts() {
    return _activities
        .where('status', isEqualTo: 'active')
        .orderBy('createdAt', descending: true)
        .limit(40)
        .snapshots()
        .map((snap) {
          final now = DateTime.now();
          final list = snap.docs
              .map((doc) => ActivityPost.fromMap(doc.id, doc.data()))
              .where((post) => post.isLiveAt(now))
              .toList();
          return List<ActivityPost>.unmodifiable(list);
        });
  }

  @override
  Stream<List<ActivityPost>> watchMyPosts(String uid) {
    return _activities
        .where('ownerId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map(
          (snap) => List<ActivityPost>.unmodifiable(
            snap.docs.map((doc) => ActivityPost.fromMap(doc.id, doc.data())),
          ),
        );
  }

  // -------------------------------------------------------- Meetup requests

  @override
  Stream<List<MeetupRequest>> watchRequests(String uid) {
    return _requests
        .where('participantIds', arrayContains: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snap) => List<MeetupRequest>.unmodifiable(
            snap.docs.map((doc) => MeetupRequest.fromMap(doc.id, doc.data())),
          ),
        );
  }

  @override
  Future<MeetupRequest> sendMeetupRequest(MeetupRequest draft) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    if (draft.fromUserId != uid) {
      throw const SathException(
        'You can only send requests from your own account.',
      );
    }
    try {
      final now = DateTime.now();
      final sender = await fetchProfile(uid);
      final target = await fetchProfile(draft.toUserId);
      if (sender == null) throw const SathException('Profile not found.');
      if (target == null) {
        throw const SathException('This user no longer exists.');
      }
      if (target.uid == uid) {
        throw const SathException(
          'You cannot send a meetup request to yourself.',
        );
      }
      if (target.suspended) {
        throw const SathException('This account is currently unavailable.');
      }
      if (await _hasBlocked(uid, target.uid)) {
        throw const SathException('You can\'t send a request to this user.');
      }

      ActivityPost? sourcePost;
      if (draft.postId.isNotEmpty) {
        final postSnap = await _activities.doc(draft.postId).get();
        if (postSnap.exists && postSnap.data() != null) {
          final candidate = ActivityPost.fromMap(postSnap.id, postSnap.data()!);
          if (candidate.ownerId == target.uid &&
              candidate.activityId == draft.activityId &&
              candidate.isLiveAt(now)) {
            sourcePost = candidate;
          }
        }
      }
      final availabilitySnap = await _availability.doc(target.uid).get();
      final targetAvailability =
          availabilitySnap.exists && availabilitySnap.data() != null
          ? Availability.fromMap(availabilitySnap.id, availabilitySnap.data()!)
          : null;
      final hasLiveAvailability =
          targetAvailability != null &&
          targetAvailability.isLiveAt(now) &&
          targetAvailability.activityId == draft.activityId;
      if (sourcePost == null && !hasLiveAvailability) {
        throw SathException(
          '${target.fullName} is no longer available for this activity. Try someone else nearby.',
        );
      }

      final docId = MeetupRequest.docId(uid, target.uid, draft.activityId);
      final existing = await _requests.doc(docId).get();
      if (existing.exists && existing.data() != null) {
        final existingRequest = MeetupRequest.fromMap(
          existing.id,
          existing.data()!,
        );
        final effective = existingRequest.effectiveStatus(now);
        if (effective == MeetupRequestStatus.pending) {
          throw SathException(
            'You already have a pending request with ${target.fullName} for this activity.',
          );
        }
        if (effective == MeetupRequestStatus.accepted &&
            existingRequest.meetupId != null) {
          final meetupSnap = await _meetups.doc(existingRequest.meetupId).get();
          if (meetupSnap.exists && meetupSnap.data() != null) {
            final meetup = Meetup.fromMap(meetupSnap.id, meetupSnap.data()!);
            if (meetup.isActive) {
              throw SathException(
                'You already have a meetup planned with ${target.fullName} for this activity.',
              );
            }
          }
        }
      }

      // Basic spam protection: pending cap + hourly rate limit.
      final recent = await _requests
          .where('fromUserId', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .get();
      var pendingCount = 0;
      var lastHourCount = 0;
      for (final doc in recent.docs) {
        final item = MeetupRequest.fromMap(doc.id, doc.data());
        if (item.effectiveStatus(now) == MeetupRequestStatus.pending) {
          pendingCount++;
        }
        if (now.difference(item.createdAt) < const Duration(hours: 1)) {
          lastHourCount++;
        }
      }
      if (pendingCount >= 5) {
        throw const SathException(
          'You already have 5 pending requests. Wait for replies or cancel one first.',
        );
      }
      if (lastHourCount >= 12) {
        throw const SathException(
          'You\'re sending requests very quickly. Please try again a little later.',
        );
      }

      final cleanMessage = draft.message.trim();
      if (cleanMessage.length > 140) {
        throw const SathException(
          'Keep your intro message under 140 characters.',
        );
      }

      final request = MeetupRequest(
        id: docId,
        participantIds: [uid, target.uid],
        fromUserId: uid,
        fromName: sender.fullName,
        fromPhotoUrl: sender.photoUrl,
        fromAge: sender.age,
        toUserId: target.uid,
        toName: target.fullName,
        toPhotoUrl: target.photoUrl,
        toAge: target.age,
        activityId: draft.activityId,
        postId: draft.postId,
        areaName:
            sourcePost?.areaName ??
            targetAvailability?.areaName ??
            draft.areaName,
        city: sourcePost?.city ?? targetAvailability?.city ?? draft.city,
        message: cleanMessage,
        status: MeetupRequestStatus.pending,
        createdAt: now,
        expiresAt: now.add(const Duration(minutes: 30)),
        lat: sourcePost?.lat ?? targetAvailability?.lat ?? draft.lat,
        lng: sourcePost?.lng ?? targetAvailability?.lng ?? draft.lng,
        isDemo: false,
      );
      await _requests.doc(docId).set(request.toMap());
      final activity = ActivityCatalog.byId(draft.activityId);
      await _sendNotification(
        userId: target.uid,
        title: 'New meetup request',
        body:
            '${sender.fullName} wants to ${activity.shortTitle.toLowerCase()} together. Tap to respond.',
        type: AppNotificationType.request,
        data: {'requestId': docId, 'activityId': draft.activityId},
      );
      return request;
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not send your request. Please try again.',
      );
    }
  }

  @override
  Future<void> respondToRequest(
    String requestId, {
    required bool accept,
  }) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      final reqRef = _requests.doc(requestId);
      late MeetupRequest request;
      late Meetup meetup;
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(reqRef);
        if (!snap.exists || snap.data() == null) {
          throw const SathException('This request no longer exists.');
        }
        request = MeetupRequest.fromMap(snap.id, snap.data()!);
        if (request.toUserId != uid) {
          throw const SathException(
            'Only the recipient can respond to this request.',
          );
        }
        final now = DateTime.now();
        if (request.effectiveStatus(now) != MeetupRequestStatus.pending) {
          throw const SathException(
            'This request has already expired or been answered.',
          );
        }
        if (!accept) {
          tx.update(reqRef, {
            'status': MeetupRequestStatus.declined.name,
            'respondedAt': now,
          });
          return;
        }
        if (await _hasBlocked(uid, request.fromUserId)) {
          throw const SathException(
            'You can\'t accept a request from this user.',
          );
        }
        ActivityPost? post;
        if (request.postId.isNotEmpty) {
          final postSnap = await tx.get(_activities.doc(request.postId));
          if (postSnap.exists && postSnap.data() != null) {
            post = ActivityPost.fromMap(postSnap.id, postSnap.data()!);
          }
        }
        final duration = post?.durationMinutes ?? 30;
        final agreedTime =
            post != null &&
                post.startsAt.isAfter(now.subtract(const Duration(minutes: 15)))
            ? post.startsAt
            : now;
        final meetupRef = _meetups.doc();
        final chatRef = _chats.doc(meetupRef.id);
        meetup = Meetup(
          id: meetupRef.id,
          requestId: requestId,
          chatId: chatRef.id,
          activityId: request.activityId,
          participantIds: [request.fromUserId, request.toUserId],
          participantNames: {
            request.fromUserId: request.fromName,
            request.toUserId: request.toName,
          },
          participantPhotos: {
            request.fromUserId: request.fromPhotoUrl,
            request.toUserId: request.toPhotoUrl,
          },
          participantAges: {
            request.fromUserId: request.fromAge,
            request.toUserId: request.toAge,
          },
          areaName: request.areaName,
          city: request.city,
          agreedTime: agreedTime,
          durationMinutes: duration,
          status: MeetupStatus.scheduled,
          confirmedBy: const [],
          createdBy: uid,
          createdAt: now,
          updatedAt: now,
          lat: request.lat,
          lng: request.lng,
          reminderSent: false,
          isDemo: false,
        );
        final chat = Chat(
          id: chatRef.id,
          meetupId: meetupRef.id,
          participantIds: [request.fromUserId, request.toUserId],
          participantNames: {
            request.fromUserId: request.fromName,
            request.toUserId: request.toName,
          },
          participantPhotos: {
            request.fromUserId: request.fromPhotoUrl,
            request.toUserId: request.toPhotoUrl,
          },
          createdAt: now,
        );
        tx.set(meetupRef, {
          ...meetup.toMap(),
          // Used by the scheduled Cloud Function to auto-expire stale meetups.
          'expiresAt': agreedTime.add(Duration(minutes: duration + 30)),
        });
        tx.set(chatRef, chat.toMap());
        tx.update(reqRef, {
          'status': MeetupRequestStatus.accepted.name,
          'respondedAt': now,
          'meetupId': meetup.id,
          'chatId': chatRef.id,
        });
      });

      final activity = ActivityCatalog.byId(request.activityId);
      if (accept) {
        await _sendNotification(
          userId: request.fromUserId,
          title: 'Meetup confirmed!',
          body:
              '${request.toName} accepted your ${activity.title} request. Say hi and agree on a public spot.',
          type: AppNotificationType.accepted,
          data: {
            'meetupId': meetup.id,
            'chatId': meetup.chatId,
            'requestId': requestId,
          },
        );
      } else {
        await _sendNotification(
          userId: request.fromUserId,
          title: 'Request declined',
          body:
              '${request.toName} can\'t make it for ${activity.title} right now. Plenty of others are free nearby.',
          type: AppNotificationType.declined,
          data: {'requestId': requestId},
        );
      }
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not respond to this request. Please try again.',
      );
    }
  }

  @override
  Future<void> cancelRequest(String requestId) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      final reqRef = _requests.doc(requestId);
      late MeetupRequest request;
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(reqRef);
        if (!snap.exists || snap.data() == null) {
          throw const SathException('This request no longer exists.');
        }
        request = MeetupRequest.fromMap(snap.id, snap.data()!);
        if (request.fromUserId != uid) {
          throw const SathException(
            'Only the sender can withdraw this request.',
          );
        }
        if (request.effectiveStatus(DateTime.now()) !=
            MeetupRequestStatus.pending) {
          throw const SathException('Only pending requests can be withdrawn.');
        }
        tx.update(reqRef, {
          'status': MeetupRequestStatus.cancelled.name,
          'respondedAt': DateTime.now(),
        });
      });
      await _sendNotification(
        userId: request.toUserId,
        title: 'Request withdrawn',
        body:
            '${request.fromName} withdrew their ${ActivityCatalog.byId(request.activityId).title} request.',
        type: AppNotificationType.cancelled,
        data: {'requestId': requestId},
      );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not withdraw this request. Please try again.',
      );
    }
  }

  // --------------------------------------------------------------- Meetups

  @override
  Stream<List<Meetup>> watchMeetups(String uid) {
    return _meetups
        .where('participantIds', arrayContains: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((doc) => Meetup.fromMap(doc.id, doc.data()))
              .toList();
          list.sort((a, b) {
            if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
            if (a.isActive) return a.agreedTime.compareTo(b.agreedTime);
            return b.updatedAt.compareTo(a.updatedAt);
          });
          return List<Meetup>.unmodifiable(list);
        });
  }

  @override
  Stream<Meetup?> watchMeetup(String meetupId) => _meetups
      .doc(meetupId)
      .snapshots()
      .map(
        (snap) => snap.exists && snap.data() != null
            ? Meetup.fromMap(snap.id, snap.data()!)
            : null,
      );

  @override
  Future<Meetup?> fetchMeetup(String meetupId) async {
    try {
      final snap = await _meetups.doc(meetupId).get();
      if (!snap.exists || snap.data() == null) return null;
      return Meetup.fromMap(snap.id, snap.data()!);
    } catch (error) {
      _throwFriendly(error, fallback: 'Could not load this meetup.');
    }
  }

  Future<void> _disableMyLocationShare(String meetupId, String uid) async {
    try {
      final ref = _db
          .collection('meetups')
          .doc(meetupId)
          .collection('location_shares')
          .doc(uid);
      final snap = await ref.get();
      if (!snap.exists || snap.data() == null) return;
      final share = LocationShare.fromMap(uid, snap.data()!);
      await ref.set(share.disabled(DateTime.now()).toMap());
    } catch (error) {
      debugPrint('Alongside: could not stop location sharing: $error');
    }
  }

  @override
  Future<void> confirmMeetup(String meetupId) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      final ref = _meetups.doc(meetupId);
      Meetup? updated;
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) {
          throw const SathException('This meetup no longer exists.');
        }
        final meetup = Meetup.fromMap(snap.id, snap.data()!);
        if (!meetup.participantIds.contains(uid)) {
          throw const SathException(
            'Only participants can confirm this meetup.',
          );
        }
        if (!meetup.isActive || meetup.isConfirmedBy(uid)) return;
        final confirmedBy = [...meetup.confirmedBy, uid];
        final both = meetup.participantIds.every(confirmedBy.contains);
        updated = meetup.copyWith(
          confirmedBy: confirmedBy,
          status: both ? MeetupStatus.confirmed : MeetupStatus.scheduled,
          updatedAt: DateTime.now(),
        );
        tx.update(ref, {
          'confirmedBy': confirmedBy,
          'status':
              (both ? MeetupStatus.confirmed : MeetupStatus.scheduled).name,
          'updatedAt': updated!.updatedAt,
        });
      });
      final result = updated;
      if (result == null) return;
      final otherUid = result.otherUid(uid);
      final activity = ActivityCatalog.byId(result.activityId);
      await _sendNotification(
        userId: otherUid,
        title: result.bothConfirmed ? 'Meetup confirmed' : 'Meetup update',
        body: result.bothConfirmed
            ? 'You and ${result.nameOf(uid)} are all set for ${activity.title}.'
            : '${result.nameOf(uid)} confirmed your ${activity.title} meetup.',
        type: AppNotificationType.system,
        data: {'meetupId': meetupId},
      );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not confirm this meetup. Please try again.',
      );
    }
  }

  @override
  Future<void> cancelMeetup(String meetupId) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      final ref = _meetups.doc(meetupId);
      late Meetup result;
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) {
          throw const SathException('This meetup no longer exists.');
        }
        final meetup = Meetup.fromMap(snap.id, snap.data()!);
        if (!meetup.participantIds.contains(uid)) {
          throw const SathException(
            'Only participants can cancel this meetup.',
          );
        }
        if (!meetup.isActive) {
          throw const SathException('This meetup is already closed.');
        }
        final now = DateTime.now();
        result = meetup.copyWith(
          status: MeetupStatus.cancelled,
          cancelledBy: uid,
          updatedAt: now,
        );
        tx.update(ref, {
          'status': MeetupStatus.cancelled.name,
          'cancelledBy': uid,
          'updatedAt': now,
        });
      });
      await _disableMyLocationShare(meetupId, uid);
      final activity = ActivityCatalog.byId(result.activityId);
      await _sendNotification(
        userId: result.otherUid(uid),
        title: 'Meetup cancelled',
        body: '${result.nameOf(uid)} cancelled your ${activity.title} meetup.',
        type: AppNotificationType.cancelled,
        data: {'meetupId': meetupId},
      );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not cancel this meetup. Please try again.',
      );
    }
  }

  @override
  Future<void> completeMeetup(String meetupId) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    try {
      final ref = _meetups.doc(meetupId);
      late Meetup result;
      await _db.runTransaction<void>((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) {
          throw const SathException('This meetup no longer exists.');
        }
        final meetup = Meetup.fromMap(snap.id, snap.data()!);
        if (!meetup.participantIds.contains(uid)) {
          throw const SathException(
            'Only participants can complete this meetup.',
          );
        }
        if (!meetup.isActive) {
          throw const SathException('This meetup is already closed.');
        }
        final now = DateTime.now();
        result = meetup.copyWith(
          status: MeetupStatus.completed,
          completedBy: uid,
          updatedAt: now,
        );
        tx.update(ref, {
          'status': MeetupStatus.completed.name,
          'completedBy': uid,
          'updatedAt': now,
        });
      });
      await _disableMyLocationShare(meetupId, uid);
      final activity = ActivityCatalog.byId(result.activityId);
      await _sendNotification(
        userId: result.otherUid(uid),
        title: 'Meetup completed',
        body:
            'Hope your ${activity.title} meetup went well! If anything felt off, you can report it from the meetup page.',
        type: AppNotificationType.completed,
        data: {'meetupId': meetupId},
      );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not complete this meetup. Please try again.',
      );
    }
  }

  // ------------------------------------------------------------------ Chat

  @override
  Stream<Chat?> watchChat(String chatId) => _chats
      .doc(chatId)
      .snapshots()
      .map(
        (snap) => snap.exists && snap.data() != null
            ? Chat.fromMap(snap.id, snap.data()!)
            : null,
      );

  @override
  Stream<List<ChatMessage>> watchMessages(String chatId, {int limit = 60}) {
    return _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('sentAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((doc) => ChatMessage.fromMap(doc.id, doc.data()))
              .toList()
              .reversed
              .toList();
          return List<ChatMessage>.unmodifiable(list);
        });
  }

  @override
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  }) async {
    final uid = currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    if (senderId != uid) {
      throw const SathException(
        'You can only send messages from your account.',
      );
    }
    final clean = text.trim();
    if (clean.isEmpty) return;
    if (clean.length > 500) {
      throw const SathException('Messages are limited to 500 characters.');
    }
    try {
      final chatRef = _chats.doc(chatId);
      final chatSnap = await chatRef.get();
      if (!chatSnap.exists || chatSnap.data() == null) {
        throw const SathException('You don\'t have access to this chat.');
      }
      final chat = Chat.fromMap(chatSnap.id, chatSnap.data()!);
      if (!chat.participantIds.contains(uid)) {
        throw const SathException('You don\'t have access to this chat.');
      }
      final otherUid = chat.participantIds.firstWhere(
        (id) => id != uid,
        orElse: () => uid,
      );
      if (await _hasBlocked(uid, otherUid)) {
        throw const SathException('You can\'t message this user.');
      }
      final meetupSnap = await _meetups.doc(chat.meetupId).get();
      if (!meetupSnap.exists || meetupSnap.data() == null) {
        throw const SathException(
          'This meetup is closed, so the chat is read-only.',
        );
      }
      final meetup = Meetup.fromMap(meetupSnap.id, meetupSnap.data()!);
      if (!meetup.isActive) {
        throw const SathException(
          'This meetup is closed, so the chat is read-only.',
        );
      }

      final now = DateTime.now();
      final msgRef = chatRef.collection('messages').doc();
      final message = ChatMessage(
        id: msgRef.id,
        senderId: uid,
        text: clean,
        sentAt: now,
        readBy: [uid],
      );
      final shouldNotify =
          chat.lastNotifiedAt == null ||
          now.difference(chat.lastNotifiedAt!) >= const Duration(minutes: 3);
      final lastNotifiedAt = shouldNotify ? now : chat.lastNotifiedAt;
      final batch = _db.batch();
      batch.set(msgRef, message.toMap());
      batch.update(chatRef, {
        'lastMessage': clean,
        'lastMessageAt': now,
        'lastSenderId': uid,
        'lastNotifiedAt': lastNotifiedAt,
      });
      await batch.commit();

      if (shouldNotify) {
        await _sendNotification(
          userId: otherUid,
          title:
              'New message from ${chat.participantNames[uid] ?? 'Alongside member'}',
          body: clean.length > 90 ? '${clean.substring(0, 90)}…' : clean,
          type: AppNotificationType.message,
          data: {'chatId': chatId, 'meetupId': chat.meetupId},
        );
      }
    } catch (error) {
      _throwFriendly(error, fallback: 'Message not sent. Please try again.');
    }
  }

  @override
  Future<void> markChatRead(String chatId, String uid) async {
    if (currentUid != uid) return;
    try {
      final chatRef = _chats.doc(chatId);
      final chatSnap = await chatRef.get();
      if (!chatSnap.exists || chatSnap.data() == null) return;
      final chat = Chat.fromMap(chatSnap.id, chatSnap.data()!);
      if (!chat.participantIds.contains(uid)) return;
      final snap = await chatRef
          .collection('messages')
          .orderBy('sentAt', descending: true)
          .limit(50)
          .get();
      final batch = _db.batch();
      var changed = false;
      for (final doc in snap.docs) {
        final message = ChatMessage.fromMap(doc.id, doc.data());
        if (!message.isReadBy(uid)) {
          batch.update(doc.reference, {
            'readBy': FieldValue.arrayUnion([uid]),
          });
          changed = true;
        }
      }
      if (changed) await batch.commit();
    } catch (error) {
      debugPrint('Alongside: markChatRead skipped: $error');
    }
  }

  // ------------------------------------------- Explicit location sharing

  @override
  Stream<LocationShare?> watchLocationShare(String meetupId, String uid) {
    return _meetups
        .doc(meetupId)
        .collection('location_shares')
        .doc(uid)
        .snapshots()
        .map(
          (snap) => snap.exists && snap.data() != null
              ? LocationShare.fromMap(snap.id, snap.data()!)
              : null,
        );
  }

  @override
  Future<LocationShare?> fetchLocationShare(String meetupId, String uid) async {
    try {
      final snap = await _meetups
          .doc(meetupId)
          .collection('location_shares')
          .doc(uid)
          .get();
      if (!snap.exists || snap.data() == null) return null;
      return LocationShare.fromMap(snap.id, snap.data()!);
    } catch (_) {
      // Mutual-consent rules deliberately deny access until both participants
      // opt in; treat a denied read as "not shared".
      return null;
    }
  }

  @override
  Future<void> sharePreciseLocation({
    required String meetupId,
    required String uid,
    required double lat,
    required double lng,
    required Duration duration,
  }) async {
    final current = currentUid;
    if (current == null || current != uid) {
      throw const SathException('You can only share your own location.');
    }
    if (duration > const Duration(minutes: 30)) {
      throw const SathException(
        'Location sharing is limited to 30 minutes at a time.',
      );
    }
    try {
      final meetupSnap = await _meetups.doc(meetupId).get();
      if (!meetupSnap.exists || meetupSnap.data() == null) {
        throw const SathException('This meetup no longer exists.');
      }
      final meetup = Meetup.fromMap(meetupSnap.id, meetupSnap.data()!);
      if (!meetup.participantIds.contains(uid) || !meetup.isActive) {
        throw const SathException(
          'Location sharing is only available for active meetups.',
        );
      }
      final now = DateTime.now();
      await _meetups
          .doc(meetupId)
          .collection('location_shares')
          .doc(uid)
          .set(
            LocationShare(
              uid: uid,
              enabled: true,
              lat: lat,
              lng: lng,
              updatedAt: now,
              expiresAt: now.add(duration),
            ).toMap(),
          );
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not share your location. Please try again.',
      );
    }
  }

  @override
  Future<void> stopSharingLocation({
    required String meetupId,
    required String uid,
  }) async {
    final current = currentUid;
    if (current == null || current != uid) {
      throw const SathException('You can only stop sharing your own location.');
    }
    try {
      final ref = _meetups.doc(meetupId).collection('location_shares').doc(uid);
      final snap = await ref.get();
      if (!snap.exists || snap.data() == null) return;
      final share = LocationShare.fromMap(uid, snap.data()!);
      await ref.set(share.disabled(DateTime.now()).toMap());
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not stop sharing your location. Please try again.',
      );
    }
  }

  // --------------------------------------------------------- Notifications

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) {
    return _users
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snap) => List<AppNotification>.unmodifiable(
            snap.docs.map((doc) => AppNotification.fromMap(doc.id, doc.data())),
          ),
        );
  }

  @override
  Future<void> markNotificationRead(String uid, String notificationId) async {
    if (currentUid != uid) return;
    try {
      await _users
          .doc(uid)
          .collection('notifications')
          .doc(notificationId)
          .update({'read': true});
    } catch (error) {
      debugPrint('Alongside: could not mark notification read: $error');
    }
  }

  @override
  Future<void> markAllNotificationsRead(String uid) async {
    if (currentUid != uid) return;
    try {
      final snap = await _users
          .doc(uid)
          .collection('notifications')
          .where('read', isEqualTo: false)
          .limit(400)
          .get();
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'read': true});
      }
      await batch.commit();
    } catch (error) {
      debugPrint('Alongside: could not mark all notifications read: $error');
    }
  }

  // ---------------------------------------------------------------- Safety

  @override
  Stream<List<BlockedUser>> watchBlockedUsers(String uid) {
    return _db
        .collection('blocked_users')
        .doc(uid)
        .collection('blocked')
        .snapshots()
        .map((snap) {
          final list =
              snap.docs
                  .map((doc) => BlockedUser.fromMap(doc.id, doc.data()))
                  .toList()
                ..sort((a, b) => b.blockedAt.compareTo(a.blockedAt));
          return List<BlockedUser>.unmodifiable(list);
        });
  }

  @override
  Future<void> blockUser({
    required String uid,
    required String blockedUid,
    required String blockedName,
  }) async {
    final current = currentUid;
    if (current == null || uid != current) {
      throw const SathException('You can only manage your own blocked list.');
    }
    if (uid == blockedUid) {
      throw const SathException('You cannot block yourself.');
    }
    try {
      final now = DateTime.now();
      await _db
          .collection('blocked_users')
          .doc(uid)
          .collection('blocked')
          .doc(blockedUid)
          .set(
            BlockedUser(
              uid: blockedUid,
              name: blockedName,
              blockedAt: now,
            ).toMap(),
          );
      // Withdraw pending requests between the two accounts.
      final pending = await _requests
          .where('participantIds', arrayContains: uid)
          .where('status', isEqualTo: MeetupRequestStatus.pending.name)
          .get();
      final batch = _db.batch();
      var changed = false;
      for (final doc in pending.docs) {
        final request = MeetupRequest.fromMap(doc.id, doc.data());
        if (request.participantIds.contains(blockedUid)) {
          batch.update(doc.reference, {
            'status': MeetupRequestStatus.cancelled.name,
            'respondedAt': now,
          });
          changed = true;
        }
      }
      if (changed) await batch.commit();
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not block this user. Please try again.',
      );
    }
  }

  @override
  Future<void> unblockUser({
    required String uid,
    required String blockedUid,
  }) async {
    final current = currentUid;
    if (current == null || uid != current) {
      throw const SathException('You can only manage your own blocked list.');
    }
    try {
      await _db
          .collection('blocked_users')
          .doc(uid)
          .collection('blocked')
          .doc(blockedUid)
          .delete();
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not unblock this user. Please try again.',
      );
    }
  }

  @override
  Future<void> report({required UserReport report}) async {
    final uid = currentUid;
    if (uid == null || report.reporterId != uid) {
      throw const SathException('Please sign in to submit a report.');
    }
    try {
      final ref = _reports.doc();
      final stored = UserReport(
        id: ref.id,
        reporterId: uid,
        targetType: report.targetType,
        targetUserId: report.targetUserId,
        targetId: report.targetId,
        reason: report.reason,
        details: report.details.trim(),
        status: 'open',
        createdAt: DateTime.now(),
      );
      await ref.set(stored.toMap());
    } catch (error) {
      _throwFriendly(
        error,
        fallback: 'Could not submit your report. Please try again.',
      );
    }
  }

  @override
  Future<void> resetDemoData() async {
    // No-op in production — there is no demo data here.
  }
}
