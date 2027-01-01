import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../core/location_utils.dart';
import '../models/activity_post.dart';
import '../models/app_notification.dart';
import '../models/availability.dart';
import '../models/chat.dart';
import '../models/meetup.dart';
import '../models/meetup_request.dart';
import '../models/report.dart';
import '../models/sath_user.dart';
import 'demo_seed.dart';
import 'sath_repository.dart';

const String _demoStorageKey = 'sath_demo_state_v3';

class _DemoState {
  Map<String, SathUser> users = {};
  Map<String, String> uidByEmail = {};
  Map<String, String> emailByUid = {};
  Map<String, String> passwordByUid = {};
  Map<String, Availability> availability = {};
  Map<String, ActivityPost> posts = {};
  Map<String, MeetupRequest> requests = {};
  Map<String, Meetup> meetups = {};
  Map<String, Chat> chats = {};
  Map<String, List<ChatMessage>> messages = {};
  Map<String, AppNotification> notifications = {};
  Map<String, UserReport> reports = {};
  Map<String, Map<String, BlockedUser>> blocked = {};
  Map<String, Map<String, LocationShare>> locationShares = {};
  String? currentUid;
}

/// Local, clearly-labelled preview backend.
///
/// Everything is persisted in SharedPreferences on this device so every button
/// in Demo Mode performs a real, persistent action. It is NOT a substitute for
/// Firebase and is never used when Firebase credentials are configured.
class DemoRepository implements SathRepository {
  DemoRepository(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;
  final _DemoState _state = _DemoState();
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final StreamController<String?> _auth = StreamController<String?>.broadcast();
  final Random _random = Random();

  @override
  bool get isDemo => true;

  @override
  bool get supportsGoogleSignIn => false;

  @override
  String? get currentUid => _state.currentUid;

  @override
  List<DemoAccountInfo> get demoAccounts => DemoSeed.accounts;

  @override
  String get suggestedDisplayName => '';

  @override
  String get suggestedPhotoUrl => '';

  @override
  Stream<PushMessage> get foregroundMessages =>
      const Stream<PushMessage>.empty();

  // ------------------------------------------------------------ Persistence

  void _seed(DateTime now) {
    _state
      ..users = {}
      ..uidByEmail = {}
      ..emailByUid = {}
      ..passwordByUid = {}
      ..availability = {}
      ..posts = {}
      ..requests = {}
      ..meetups = {}
      ..chats = {}
      ..messages = {}
      ..notifications = {}
      ..reports = {}
      ..blocked = {}
      ..locationShares = {}
      ..currentUid = null;

    final seedUsers = DemoSeed.users(now);
    for (final user in seedUsers) {
      _state.users[user.uid] = user;
    }
    for (final account in DemoSeed.accounts) {
      _state.uidByEmail[account.email] = account.uid;
      _state.emailByUid[account.uid] = account.email;
      _state.passwordByUid[account.uid] = account.password;
    }
    _state.availability = DemoSeed.availability(seedUsers, now);
    for (final post in DemoSeed.posts(seedUsers, now)) {
      _state.posts[post.id] = post;
    }
  }

  void _load() {
    final raw = _prefs.getString(_demoStorageKey);
    if (raw == null || raw.isEmpty) {
      _seed(DateTime.now());
      unawaited(_save());
      return;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final state = _DemoState();
      final usersJson = _map(decoded['users']);
      state.users = usersJson.map(
        (key, value) => MapEntry(
          key,
          SathUser.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.uidByEmail = _stringMap(decoded['uidByEmail']);
      state.emailByUid = _stringMap(decoded['emailByUid']);
      state.passwordByUid = _stringMap(decoded['passwordByUid']);
      state.availability = _map(decoded['availability']).map(
        (key, value) => MapEntry(
          key,
          Availability.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.posts = _map(decoded['posts']).map(
        (key, value) => MapEntry(
          key,
          ActivityPost.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.requests = _map(decoded['requests']).map(
        (key, value) => MapEntry(
          key,
          MeetupRequest.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.meetups = _map(decoded['meetups']).map(
        (key, value) => MapEntry(
          key,
          Meetup.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.chats = _map(decoded['chats']).map(
        (key, value) => MapEntry(
          key,
          Chat.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.messages = _map(decoded['messages']).map((chatId, value) {
        final list = (value as List)
            .map(
              (item) => ChatMessage.fromMap(
                ((item as Map)['id'] ?? '').toString(),
                Map<String, dynamic>.from(item),
              ),
            )
            .toList();
        return MapEntry(chatId, list);
      });
      state.notifications = _map(decoded['notifications']).map(
        (key, value) => MapEntry(
          key,
          AppNotification.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.reports = _map(decoded['reports']).map(
        (key, value) => MapEntry(
          key,
          UserReport.fromMap(key, Map<String, dynamic>.from(value as Map)),
        ),
      );
      state.blocked = _map(decoded['blocked']).map((uid, value) {
        final inner = _map(value).map(
          (blockedUid, item) => MapEntry(
            blockedUid,
            BlockedUser.fromMap(
              blockedUid,
              Map<String, dynamic>.from(item as Map),
            ),
          ),
        );
        return MapEntry(uid, inner);
      });
      state.locationShares = _map(decoded['locationShares']).map((
        meetupId,
        value,
      ) {
        final inner = _map(value).map(
          (uid, item) => MapEntry(
            uid,
            LocationShare.fromMap(uid, Map<String, dynamic>.from(item as Map)),
          ),
        );
        return MapEntry(meetupId, inner);
      });
      state.currentUid = decoded['currentUid']?.toString();
      if (state.users.isEmpty || state.uidByEmail.isEmpty) {
        throw const FormatException('Demo state is empty');
      }
      _state
        ..users = state.users
        ..uidByEmail = state.uidByEmail
        ..emailByUid = state.emailByUid
        ..passwordByUid = state.passwordByUid
        ..availability = state.availability
        ..posts = state.posts
        ..requests = state.requests
        ..meetups = state.meetups
        ..chats = state.chats
        ..messages = state.messages
        ..notifications = state.notifications
        ..reports = state.reports
        ..blocked = state.blocked
        ..locationShares = state.locationShares
        ..currentUid = state.currentUid;
      _refreshSeedContent();
      unawaited(_save());
    } catch (_) {
      _seed(DateTime.now());
      unawaited(_save());
    }
  }

  /// Keeps the fictional preview population fresh across app launches.
  /// Only seed-owned documents are regenerated; user-created data is preserved.
  void _refreshSeedContent() {
    final now = DateTime.now();
    final accountsById = {
      for (final account in DemoSeed.accounts) account.uid: account,
    };
    final seedUsers = DemoSeed.users(now);
    final seedIds = seedUsers.map((user) => user.uid).toSet();
    for (final user in seedUsers) {
      // Never overwrite an account the visitor created themselves.
      final existing = _state.users[user.uid];
      if (existing != null && !existing.isDemo) continue;
      _state.users[user.uid] = user;
      final account = accountsById[user.uid];
      if (account != null) {
        _state.uidByEmail[account.email] = user.uid;
        _state.emailByUid[user.uid] = account.email;
        _state.passwordByUid[user.uid] = account.password;
      }
    }
    final freshAvailability = DemoSeed.availability(seedUsers, now);
    for (final entry in freshAvailability.entries) {
      final existing = _state.availability[entry.key];
      if (existing != null && !existing.isDemo) continue;
      // Keep a window that is still live (for example one the visitor just
      // published as a demo account); only regenerate missing/expired ones so
      // the preview stays populated.
      if (existing != null && existing.isLiveAt(now)) continue;
      _state.availability[entry.key] = entry.value;
    }
    _state.posts.removeWhere(
      (id, post) =>
          id.startsWith('demo_post_') &&
          seedIds.contains(post.ownerId) &&
          post.isDemo,
    );
    for (final post in DemoSeed.posts(seedUsers, now)) {
      _state.posts[post.id] = post;
    }
  }

  static Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return {};
  }

  static Map<String, String> _stringMap(dynamic value) {
    return _map(value).map((key, val) => MapEntry(key, val?.toString() ?? ''));
  }

  dynamic _encode(dynamic value) {
    if (value is DateTime) return value.toIso8601String();
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), _encode(val)));
    }
    if (value is List) return value.map(_encode).toList();
    return value;
  }

  Future<void> _save() async {
    final payload = _encode({
      'users': _state.users.map((key, value) => MapEntry(key, value.toMap())),
      'uidByEmail': _state.uidByEmail,
      'emailByUid': _state.emailByUid,
      'passwordByUid': _state.passwordByUid,
      'availability': _state.availability.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'posts': _state.posts.map((key, value) => MapEntry(key, value.toMap())),
      'requests': _state.requests.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'meetups': _state.meetups.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'chats': _state.chats.map((key, value) => MapEntry(key, value.toMap())),
      'messages': _state.messages.map(
        (key, value) => MapEntry(key, value.map((m) => m.toMap()).toList()),
      ),
      'notifications': _state.notifications.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'reports': _state.reports.map(
        (key, value) => MapEntry(key, value.toMap()),
      ),
      'blocked': _state.blocked.map(
        (uid, inner) => MapEntry(
          uid,
          inner.map((key, value) => MapEntry(key, value.toMap())),
        ),
      ),
      'locationShares': _state.locationShares.map(
        (meetupId, inner) => MapEntry(
          meetupId,
          inner.map((key, value) => MapEntry(key, value.toMap())),
        ),
      ),
      'currentUid': _state.currentUid,
    });
    await _prefs.setString(_demoStorageKey, jsonEncode(payload));
  }

  Future<void> _commit() async {
    await _save();
    _emit();
  }

  void _emit() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Stream<T> _watch<T>(T Function() read) {
    // Broadcast so a widget may listen, cancel and listen again (for example
    // a StreamBuilder inside a ListView child that scrolls out of view and
    // back in). A single-subscription async* stream would throw
    // "Stream has already been listened to" in that situation.
    late final StreamController<T> controller;
    StreamSubscription<void>? subscription;
    controller = StreamController<T>.broadcast(
      onListen: () {
        controller.add(read());
        subscription = _changes.stream.listen((_) => controller.add(read()));
      },
      onCancel: () {
        subscription?.cancel();
        subscription = null;
      },
    );
    return controller.stream;
  }

  String _newId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(99999)}';

  String _requireUid() {
    final uid = _state.currentUid;
    if (uid == null) throw const SathException('Please sign in to continue.');
    return uid;
  }

  bool _isBlockedEither(String a, String b) =>
      _state.blocked[a]?.containsKey(b) == true ||
      _state.blocked[b]?.containsKey(a) == true;

  void _addNotification({
    required String userId,
    required String title,
    required String body,
    required AppNotificationType type,
    Map<String, String> data = const {},
  }) {
    final id = _newId('notif');
    _state.notifications[id] = AppNotification(
      id: id,
      userId: userId,
      title: title,
      body: body,
      type: type,
      data: data,
      read: false,
      createdAt: DateTime.now(),
    );
  }

  // ------------------------------------------------------------------- Auth

  @override
  Stream<String?> authUidStream() {
    // Broadcast for the same reason as _watch: the auth StreamBuilder must be
    // able to resubscribe safely.
    late final StreamController<String?> controller;
    StreamSubscription<String?>? subscription;
    controller = StreamController<String?>.broadcast(
      onListen: () {
        controller.add(_state.currentUid);
        subscription = _auth.stream.listen(controller.add);
      },
      onCancel: () {
        subscription?.cancel();
        subscription = null;
      },
    );
    return controller.stream;
  }

  @override
  Stream<SathUser?> watchProfile(String uid) => _watch(() => _state.users[uid]);

  @override
  Future<SathUser?> fetchProfile(String uid) async => _state.users[uid];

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
    final normalizedEmail = email.trim().toLowerCase();
    if (_state.uidByEmail.containsKey(normalizedEmail)) {
      throw const SathException(
        'An account with this email already exists. Try logging in.',
      );
    }
    final now = DateTime.now();
    final uid = _newId('user');
    final lat = profile.lat ?? DemoSeed.centerLat;
    final lng = profile.lng ?? DemoSeed.centerLng;
    final user = SathUser(
      uid: uid,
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
      lat: LocationUtils.coarsen(lat),
      lng: LocationUtils.coarsen(lng),
      geohash: LocationUtils.geohash(
        LocationUtils.coarsen(lat),
        LocationUtils.coarsen(lng),
      ),
      createdAt: now,
      updatedAt: now,
      isDemo: true,
    );
    _state.users[uid] = user;
    _state.uidByEmail[normalizedEmail] = uid;
    _state.emailByUid[uid] = normalizedEmail;
    _state.passwordByUid[uid] = password;
    _addNotification(
      userId: uid,
      title: 'Welcome to Alongside 👋',
      body: 'Tap I\'m Available Now whenever you\'re free, or post a plan and see who\'s up for it.',
      type: AppNotificationType.system,
    );
    _state.currentUid = uid;
    await _save();
    _auth.add(uid);
    _emit();
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final normalizedEmail = email.trim().toLowerCase();
    final uid = _state.uidByEmail[normalizedEmail];
    if (uid == null || _state.passwordByUid[uid] != password) {
      throw const SathException('Incorrect email or password.');
    }
    final user = _state.users[uid];
    if (user == null) {
      throw const SathException('This profile no longer exists.');
    }
    if (user.suspended) {
      throw const SathException(
        'This account has been suspended. Contact support if you think this is a mistake.',
      );
    }
    _state.currentUid = uid;
    await _save();
    _auth.add(uid);
    _emit();
  }

  @override
  Future<void> signInWithGoogle() async {
    throw const SathException(
      'Google Sign-In is available when Firebase is connected. Use email or a demo account here.',
    );
  }

  @override
  Future<void> signOut() async {
    _state.currentUid = null;
    await _save();
    _auth.add(null);
    _emit();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final uid = _state.uidByEmail[email.trim().toLowerCase()];
    if (uid == null) {
      throw const SathException('No demo account was found for that email.');
    }
  }

  @override
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    required String extension,
  }) async {
    if (bytes.length > 5 * 1024 * 1024) {
      throw const SathException('Profile pictures must be smaller than 5 MB.');
    }
    final ext = extension.toLowerCase().replaceAll('.', '');
    final mime = switch (ext) {
      'png' => 'png',
      'webp' => 'webp',
      'gif' => 'gif',
      _ => 'jpeg',
    };
    return 'data:image/$mime;base64,${base64Encode(bytes)}';
  }

  @override
  Future<void> createProfile(SathUser user) async {
    final uid = _requireUid();
    final now = DateTime.now();
    final lat = user.lat ?? DemoSeed.centerLat;
    final lng = user.lng ?? DemoSeed.centerLng;
    _state.users[uid] = SathUser(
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
      lat: LocationUtils.coarsen(lat),
      lng: LocationUtils.coarsen(lng),
      geohash: LocationUtils.geohash(
        LocationUtils.coarsen(lat),
        LocationUtils.coarsen(lng),
      ),
      createdAt: now,
      updatedAt: now,
      isDemo: true,
    );
    await _commit();
  }

  @override
  Future<void> updateProfile(SathUser user) async {
    final uid = _requireUid();
    if (user.uid != uid) {
      throw const SathException('You can only edit your own profile.');
    }
    final now = DateTime.now();
    final updated = user.copyWith(updatedAt: now, isDemo: true);
    _state.users[uid] = updated;

    // Keep the live availability snapshot in sync with the public profile.
    final current = _state.availability[uid];
    if (current != null) {
      _state.availability[uid] = Availability(
        uid: uid,
        name: updated.fullName,
        age: updated.age,
        photoUrl: updated.photoUrl,
        bio: updated.bio,
        city: updated.city,
        areaName: updated.areaName,
        activityId: current.activityId,
        durationMinutes: current.durationMinutes,
        activityIds: updated.activityIds,
        languages: updated.languages,
        gender: updated.gender,
        lat: current.lat,
        lng: current.lng,
        geohash: current.geohash,
        active: current.active,
        createdAt: current.createdAt,
        expiresAt: current.expiresAt,
        isDemo: true,
      );
    }
    // Update chat participant snapshots so the new name/photo shows in chat.
    for (final entry in _state.chats.entries.toList()) {
      final chat = entry.value;
      if (!chat.participantIds.contains(uid)) continue;
      _state.chats[entry.key] = Chat(
        id: chat.id,
        meetupId: chat.meetupId,
        participantIds: chat.participantIds,
        participantNames: {...chat.participantNames, uid: updated.fullName},
        participantPhotos: {...chat.participantPhotos, uid: updated.photoUrl},
        lastMessage: chat.lastMessage,
        lastMessageAt: chat.lastMessageAt,
        lastSenderId: chat.lastSenderId,
        createdAt: chat.createdAt,
        lastNotifiedAt: chat.lastNotifiedAt,
      );
    }
    await _commit();
  }

  @override
  Future<void> updateApproximateLocation({
    required double lat,
    required double lng,
  }) async {
    final uid = _requireUid();
    final user = _state.users[uid];
    if (user == null) throw const SathException('Profile not found.');
    final coarseLat = LocationUtils.coarsen(lat);
    final coarseLng = LocationUtils.coarsen(lng);
    final geohash = LocationUtils.geohash(coarseLat, coarseLng);
    _state.users[uid] = user.copyWith(
      lat: coarseLat,
      lng: coarseLng,
      geohash: geohash,
      updatedAt: DateTime.now(),
      isDemo: true,
    );
    final current = _state.availability[uid];
    if (current != null) {
      _state.availability[uid] = Availability(
        uid: uid,
        name: current.name,
        age: current.age,
        photoUrl: current.photoUrl,
        bio: current.bio,
        city: current.city,
        areaName: current.areaName,
        activityId: current.activityId,
        durationMinutes: current.durationMinutes,
        activityIds: current.activityIds,
        languages: current.languages,
        gender: current.gender,
        lat: coarseLat,
        lng: coarseLng,
        geohash: geohash,
        active: current.active,
        createdAt: current.createdAt,
        expiresAt: current.expiresAt,
        isDemo: true,
      );
    }
    await _commit();
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    final uid = _requireUid();
    final affectedMeetups = _state.meetups.values
        .where((meetup) => meetup.participantIds.contains(uid))
        .toList();
    for (final meetup in affectedMeetups) {
      if (meetup.isActive) {
        _addNotification(
          userId: meetup.otherUid(uid),
          title: 'Meetup cancelled',
          body:
              '${meetup.nameOf(uid)} deleted their Alongside account, so this meetup was cancelled.',
          type: AppNotificationType.cancelled,
          data: {'meetupId': meetup.id},
        );
      }
    }
    _state.availability.remove(uid);
    _state.posts.removeWhere((_, post) => post.ownerId == uid);
    _state.requests.removeWhere((_, r) => r.participantIds.contains(uid));
    for (final meetup in affectedMeetups) {
      _state.meetups.remove(meetup.id);
      _state.chats.remove(meetup.id);
      _state.messages.remove(meetup.id);
      _state.locationShares.remove(meetup.id);
    }
    _state.notifications.removeWhere((_, n) => n.userId == uid);
    _state.reports.removeWhere((_, r) => r.reporterId == uid);
    _state.blocked.remove(uid);
    for (final inner in _state.blocked.values) {
      inner.remove(uid);
    }
    final email = _state.emailByUid.remove(uid);
    if (email != null) _state.uidByEmail.remove(email);
    _state.passwordByUid.remove(uid);
    _state.users.remove(uid);
    _state.currentUid = null;
    await _save();
    _auth.add(null);
    _emit();
  }

  @override
  Future<List<SathUser>> fetchRecentlyJoined({int limit = 8}) async {
    final list = _state.users.values.where((user) => !user.suspended).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList();
  }

  // ----------------------------------------------------------- Availability

  List<Availability> _liveAvailability({String? excludeUid}) {
    final now = DateTime.now();
    return _state.availability.values.where((item) {
      if (!item.isLiveAt(now)) return false;
      if (item.uid == excludeUid) return false;
      if (_state.users[item.uid]?.suspended == true) return false;
      if (excludeUid != null && _isBlockedEither(excludeUid, item.uid)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<AvailabilityPage> fetchAvailabilityPage({
    int limit = 8,
    Object? cursor,
    String? activityId,
  }) async {
    final uid = _state.currentUid;
    var list = _liveAvailability(excludeUid: uid);
    if (activityId != null && activityId.isNotEmpty) {
      list = list.where((item) => item.activityId == activityId).toList();
    }
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final start = cursor is int ? cursor : 0;
    if (start >= list.length) {
      return const AvailabilityPage(items: [], hasMore: false);
    }
    final end = min(start + limit, list.length);
    return AvailabilityPage(
      items: list.sublist(start, end),
      hasMore: end < list.length,
      nextCursor: end,
    );
  }

  @override
  Future<List<Availability>> fetchMatches({
    required String activityId,
    double? lat,
    double? lng,
    List<String> myActivities = const [],
    int limit = 20,
  }) async {
    final uid = _state.currentUid;
    final now = DateTime.now();
    final candidates = _liveAvailability(excludeUid: uid)
        .where((item) => item.activityId == activityId)
        .toList();

    double score(Availability item) {
      final distance = LocationUtils.distanceKm(lat, lng, item.lat, item.lng);
      final proximity = distance == null ? 0.0 : max(0.0, 40.0 - distance * 2);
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
    // Touch now in case future ranking uses time-decay.
    assert(now.year > 2000);
    return candidates.take(limit).toList();
  }

  @override
  Stream<List<Availability>> watchNearbyAvailability(String uid) => _watch(() {
    final me = _state.users[uid];
    final now = DateTime.now();
    final list = _state.availability.values.where((item) {
      if (!item.isLiveAt(now) || item.uid == uid) return false;
      if (_state.users[item.uid]?.suspended == true) return false;
      if (_isBlockedEither(uid, item.uid)) return false;
      final distance = LocationUtils.distanceKm(
        me?.lat,
        me?.lng,
        item.lat,
        item.lng,
      );
      return distance == null || distance <= 50;
    }).toList();
    list.sort((a, b) {
      final da =
          LocationUtils.distanceKm(me?.lat, me?.lng, a.lat, a.lng) ?? 9999;
      final db =
          LocationUtils.distanceKm(me?.lat, me?.lng, b.lat, b.lng) ?? 9999;
      return da.compareTo(db);
    });
    return List<Availability>.unmodifiable(list);
  });

  @override
  Stream<Availability?> watchMyAvailability(String uid) =>
      _watch(() => _state.availability[uid]);

  @override
  Future<void> publishAvailability(Availability availability) async {
    final uid = _requireUid();
    if (availability.uid != uid) {
      throw const SathException(
        'You cannot change someone else\'s availability.',
      );
    }
    final user = _state.users[uid];
    if (user == null) throw const SathException('Profile not found.');
    final now = DateTime.now();
    final lat = availability.lat ?? user.lat ?? DemoSeed.centerLat;
    final lng = availability.lng ?? user.lng ?? DemoSeed.centerLng;
    final coarseLat = LocationUtils.coarsen(lat);
    final coarseLng = LocationUtils.coarsen(lng);
    _state.availability[uid] = Availability(
      uid: uid,
      name: user.fullName,
      age: user.age,
      photoUrl: user.photoUrl,
      bio: user.bio,
      city: availability.city.trim().isEmpty
          ? user.city
          : availability.city.trim(),
      areaName: availability.areaName.trim().isEmpty
          ? user.areaName
          : availability.areaName.trim(),
      activityId: availability.activityId,
      durationMinutes: availability.durationMinutes,
      activityIds: user.activityIds,
      languages: user.languages,
      gender: user.gender,
      lat: coarseLat,
      lng: coarseLng,
      geohash: LocationUtils.geohash(coarseLat, coarseLng),
      active: true,
      createdAt: now,
      expiresAt: now.add(Duration(minutes: availability.durationMinutes)),
      isDemo: true,
    );
    await _commit();
  }

  @override
  Future<void> deactivateAvailability(String uid) async {
    final currentUid = _requireUid();
    if (currentUid != uid) {
      throw const SathException(
        'You cannot modify another user\'s availability.',
      );
    }
    final existing = _state.availability[uid];
    if (existing == null || !existing.active) return;
    _state.availability[uid] = existing.copyWith(active: false);
    await _commit();
  }

  @override
  Future<void> expireAvailabilityIfDue(String uid) async {
    final existing = _state.availability[uid];
    if (existing == null || !existing.active) return;
    final now = DateTime.now();
    if (existing.expiresAt.isAfter(now)) return;
    _state.availability[uid] = existing.copyWith(active: false);
    if (_state.currentUid == uid) {
      _addNotification(
        userId: uid,
        title: 'Your availability has ended',
        body:
            'Your ${ActivityCatalog.byId(existing.activityId).title} window just expired. Tap I\'m Available Now whenever you\'re free again.',
        type: AppNotificationType.availability,
      );
    }
    await _commit();
  }

  // ---------------------------------------------------------- Activity posts

  @override
  Future<ActivityPost> createActivityPost(ActivityPost draft) async {
    final uid = _requireUid();
    final owner = _state.users[uid];
    if (owner == null) throw const SathException('Profile not found.');
    final now = DateTime.now();
    final lat = draft.lat ?? owner.lat ?? DemoSeed.centerLat;
    final lng = draft.lng ?? owner.lng ?? DemoSeed.centerLng;
    final id = _newId('post');
    final post = ActivityPost(
      id: id,
      ownerId: uid,
      ownerName: owner.fullName,
      ownerPhotoUrl: owner.photoUrl,
      ownerAge: owner.age,
      activityId: draft.activityId,
      areaName: draft.areaName.trim().isEmpty
          ? owner.areaName
          : draft.areaName.trim(),
      city: draft.city.trim().isEmpty ? owner.city : draft.city.trim(),
      startsAt: draft.startsAt,
      durationMinutes: draft.durationMinutes,
      peopleNeeded: draft.peopleNeeded,
      description: draft.description.trim(),
      status: 'active',
      createdAt: now,
      expiresAt: draft.startsAt.add(Duration(minutes: draft.durationMinutes)),
      lat: LocationUtils.coarsen(lat),
      lng: LocationUtils.coarsen(lng),
      geohash: LocationUtils.geohash(
        LocationUtils.coarsen(lat),
        LocationUtils.coarsen(lng),
      ),
      isDemo: true,
    );
    _state.posts[id] = post;
    await _commit();
    return post;
  }

  @override
  Future<void> cancelActivityPost(String postId) async {
    final uid = _requireUid();
    final post = _state.posts[postId];
    if (post == null) throw const SathException('This plan no longer exists.');
    if (post.ownerId != uid) {
      throw const SathException('Only the creator can cancel this plan.');
    }
    _state.posts[postId] = post.copyWith(status: 'cancelled');
    await _commit();
  }

  @override
  Stream<List<ActivityPost>> watchActivePosts() => _watch(() {
    final now = DateTime.now();
    final list =
        _state.posts.values.where((post) => post.isLiveAt(now)).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<ActivityPost>.unmodifiable(list);
  });

  @override
  Stream<List<ActivityPost>> watchMyPosts(String uid) => _watch(() {
    final list =
        _state.posts.values.where((post) => post.ownerId == uid).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<ActivityPost>.unmodifiable(list);
  });

  // -------------------------------------------------------- Meetup requests

  @override
  Stream<List<MeetupRequest>> watchRequests(String uid) => _watch(() {
    final list =
        _state.requests.values
            .where((request) => request.participantIds.contains(uid))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<MeetupRequest>.unmodifiable(list);
  });

  @override
  Future<MeetupRequest> sendMeetupRequest(MeetupRequest draft) async {
    final uid = _requireUid();
    if (draft.fromUserId != uid) {
      throw const SathException(
        'You can only send requests from your own account.',
      );
    }
    final now = DateTime.now();
    final sender = _state.users[uid];
    final target = _state.users[draft.toUserId];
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
    if (_isBlockedEither(uid, target.uid)) {
      throw const SathException('You can\'t send a request to this user.');
    }
    ActivityPost? sourcePost;
    if (draft.postId.isNotEmpty) {
      final candidate = _state.posts[draft.postId];
      if (candidate != null &&
          candidate.ownerId == target.uid &&
          candidate.activityId == draft.activityId &&
          candidate.isLiveAt(now)) {
        sourcePost = candidate;
      }
    }
    final targetAvailability = _state.availability[target.uid];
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
    final existing = _state.requests[docId];
    if (existing != null) {
      final effective = existing.effectiveStatus(now);
      if (effective == MeetupRequestStatus.pending) {
        throw SathException(
          'You already have a pending request with ${target.fullName} for this activity.',
        );
      }
      if (effective == MeetupRequestStatus.accepted) {
        final meetup = existing.meetupId == null
            ? null
            : _state.meetups[existing.meetupId];
        if (meetup != null && meetup.isActive) {
          throw SathException(
            'You already have a meetup planned with ${target.fullName} for this activity.',
          );
        }
      }
    }

    // Basic spam protection: pending cap + hourly rate limit.
    final outgoingPending = _state.requests.values
        .where(
          (r) =>
              r.fromUserId == uid &&
              r.effectiveStatus(now) == MeetupRequestStatus.pending,
        )
        .length;
    if (outgoingPending >= 5) {
      throw const SathException(
        'You already have 5 pending requests. Wait for replies or cancel one first.',
      );
    }
    final lastHourCount = _state.requests.values
        .where(
          (r) =>
              r.fromUserId == uid &&
              now.difference(r.createdAt) < const Duration(hours: 1),
        )
        .length;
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
      isDemo: true,
    );
    _state.requests[docId] = request;
    final activity = ActivityCatalog.byId(draft.activityId);
    _addNotification(
      userId: target.uid,
      title: 'New meetup request',
      body:
          '${sender.fullName} wants to ${activity.shortTitle.toLowerCase()} together. Tap to respond.',
      type: AppNotificationType.request,
      data: {'requestId': docId, 'activityId': draft.activityId},
    );
    await _commit();
    return request;
  }

  @override
  Future<void> respondToRequest(
    String requestId, {
    required bool accept,
  }) async {
    final uid = _requireUid();
    final request = _state.requests[requestId];
    if (request == null) {
      throw const SathException('This request no longer exists.');
    }
    if (request.toUserId != uid) {
      throw const SathException(
        'Only the recipient can respond to this request.',
      );
    }
    final now = DateTime.now();
    if (request.effectiveStatus(now) != MeetupRequestStatus.pending) {
      if (request.status == MeetupRequestStatus.pending) {
        _state.requests[requestId] = request.copyWith(
          status: MeetupRequestStatus.expired,
          respondedAt: now,
        );
        await _commit();
      }
      throw const SathException(
        'This request has already expired or been answered.',
      );
    }
    if (!accept) {
      _state.requests[requestId] = request.copyWith(
        status: MeetupRequestStatus.declined,
        respondedAt: now,
      );
      _addNotification(
        userId: request.fromUserId,
        title: 'Request declined',
        body:
            '${request.toName} can\'t make it for ${ActivityCatalog.byId(request.activityId).title} right now. Plenty of others are free nearby.',
        type: AppNotificationType.declined,
        data: {'requestId': requestId},
      );
      await _commit();
      return;
    }
    if (_isBlockedEither(uid, request.fromUserId)) {
      throw const SathException('You can\'t accept a request from this user.');
    }
    final activity = ActivityCatalog.byId(request.activityId);
    final post = request.postId.isEmpty ? null : _state.posts[request.postId];
    final duration = post?.durationMinutes ?? 30;
    final agreedTime =
        post != null &&
            post.startsAt.isAfter(now.subtract(const Duration(minutes: 15)))
        ? post.startsAt
        : now;
    final meetupId = _newId('meet');
    final meetup = Meetup(
      id: meetupId,
      requestId: requestId,
      chatId: meetupId,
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
      isDemo: true,
    );
    _state.meetups[meetupId] = meetup;
    _state.chats[meetupId] = Chat(
      id: meetupId,
      meetupId: meetupId,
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
    _state.messages[meetupId] = [];
    _state.requests[requestId] = request.copyWith(
      status: MeetupRequestStatus.accepted,
      respondedAt: now,
      meetupId: meetupId,
      chatId: meetupId,
    );
    _addNotification(
      userId: request.fromUserId,
      title: 'Meetup confirmed!',
      body:
          '${request.toName} accepted your ${activity.title} request. Say hi and agree on a public spot.',
      type: AppNotificationType.accepted,
      data: {'meetupId': meetupId, 'chatId': meetupId, 'requestId': requestId},
    );
    await _commit();
  }

  @override
  Future<void> cancelRequest(String requestId) async {
    final uid = _requireUid();
    final request = _state.requests[requestId];
    if (request == null) {
      throw const SathException('This request no longer exists.');
    }
    if (request.fromUserId != uid) {
      throw const SathException('Only the sender can withdraw this request.');
    }
    if (request.effectiveStatus(DateTime.now()) !=
        MeetupRequestStatus.pending) {
      throw const SathException('Only pending requests can be withdrawn.');
    }
    _state.requests[requestId] = request.copyWith(
      status: MeetupRequestStatus.cancelled,
      respondedAt: DateTime.now(),
    );
    _addNotification(
      userId: request.toUserId,
      title: 'Request withdrawn',
      body:
          '${request.fromName} withdrew their ${ActivityCatalog.byId(request.activityId).title} request.',
      type: AppNotificationType.cancelled,
      data: {'requestId': requestId},
    );
    await _commit();
  }

  // --------------------------------------------------------------- Meetups

  @override
  Stream<List<Meetup>> watchMeetups(String uid) => _watch(() {
    final list = _state.meetups.values
        .where((meetup) => meetup.participantIds.contains(uid))
        .toList();
    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      if (a.isActive) return a.agreedTime.compareTo(b.agreedTime);
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return List<Meetup>.unmodifiable(list);
  });

  @override
  Stream<Meetup?> watchMeetup(String meetupId) =>
      _watch(() => _state.meetups[meetupId]);

  @override
  Future<Meetup?> fetchMeetup(String meetupId) async =>
      _state.meetups[meetupId];

  @override
  Future<void> confirmMeetup(String meetupId) async {
    final uid = _requireUid();
    final meetup = _state.meetups[meetupId];
    if (meetup == null) {
      throw const SathException('This meetup no longer exists.');
    }
    if (!meetup.participantIds.contains(uid)) {
      throw const SathException('Only participants can confirm this meetup.');
    }
    if (!meetup.isActive) return;
    if (meetup.isConfirmedBy(uid)) return;
    final now = DateTime.now();
    final confirmedBy = [...meetup.confirmedBy, uid];
    final both = meetup.participantIds.every(confirmedBy.contains);
    final updated = meetup.copyWith(
      confirmedBy: confirmedBy,
      status: both ? MeetupStatus.confirmed : MeetupStatus.scheduled,
      updatedAt: now,
    );
    _state.meetups[meetupId] = updated;
    final activity = ActivityCatalog.byId(meetup.activityId);
    _addNotification(
      userId: meetup.otherUid(uid),
      title: both ? 'Meetup confirmed' : 'Meetup update',
      body: both
          ? 'You and ${meetup.nameOf(uid)} are all set for ${activity.title}.'
          : '${meetup.nameOf(uid)} confirmed your ${activity.title} meetup.',
      type: AppNotificationType.system,
      data: {'meetupId': meetupId},
    );
    await _commit();
  }

  @override
  Future<void> cancelMeetup(String meetupId) async {
    final uid = _requireUid();
    final meetup = _state.meetups[meetupId];
    if (meetup == null) {
      throw const SathException('This meetup no longer exists.');
    }
    if (!meetup.participantIds.contains(uid)) {
      throw const SathException('Only participants can cancel this meetup.');
    }
    if (!meetup.isActive) {
      throw const SathException('This meetup is already closed.');
    }
    final now = DateTime.now();
    final updated = meetup.copyWith(
      status: MeetupStatus.cancelled,
      cancelledBy: uid,
      updatedAt: now,
    );
    _state.meetups[meetupId] = updated;
    final share = _state.locationShares[meetupId]?[uid];
    if (share != null) {
      _state.locationShares[meetupId]![uid] = share.disabled(now);
    }
    final activity = ActivityCatalog.byId(meetup.activityId);
    _addNotification(
      userId: meetup.otherUid(uid),
      title: 'Meetup cancelled',
      body: '${meetup.nameOf(uid)} cancelled your ${activity.title} meetup.',
      type: AppNotificationType.cancelled,
      data: {'meetupId': meetupId},
    );
    await _commit();
  }

  @override
  Future<void> completeMeetup(String meetupId) async {
    final uid = _requireUid();
    final meetup = _state.meetups[meetupId];
    if (meetup == null) {
      throw const SathException('This meetup no longer exists.');
    }
    if (!meetup.participantIds.contains(uid)) {
      throw const SathException('Only participants can complete this meetup.');
    }
    if (!meetup.isActive) {
      throw const SathException('This meetup is already closed.');
    }
    final now = DateTime.now();
    _state.meetups[meetupId] = meetup.copyWith(
      status: MeetupStatus.completed,
      completedBy: uid,
      updatedAt: now,
    );
    final share = _state.locationShares[meetupId]?[uid];
    if (share != null) {
      _state.locationShares[meetupId]![uid] = share.disabled(now);
    }
    final activity = ActivityCatalog.byId(meetup.activityId);
    _addNotification(
      userId: meetup.otherUid(uid),
      title: 'Meetup completed',
      body:
          'Hope your ${activity.title} meetup went well! If anything felt off, you can report it from the meetup page.',
      type: AppNotificationType.completed,
      data: {'meetupId': meetupId},
    );
    await _commit();
  }

  // ------------------------------------------------------------------ Chat

  @override
  Stream<Chat?> watchChat(String chatId) => _watch(() => _state.chats[chatId]);

  @override
  Stream<List<ChatMessage>> watchMessages(String chatId, {int limit = 60}) =>
      _watch(() {
        final all = [...?_state.messages[chatId]]
          ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
        final start = max(0, all.length - limit);
        return List<ChatMessage>.unmodifiable(all.sublist(start));
      });

  @override
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  }) async {
    final uid = _requireUid();
    if (senderId != uid) {
      throw const SathException(
        'You can only send messages from your account.',
      );
    }
    final chat = _state.chats[chatId];
    if (chat == null || !chat.participantIds.contains(uid)) {
      throw const SathException('You don\'t have access to this chat.');
    }
    final clean = text.trim();
    if (clean.isEmpty) return;
    if (clean.length > 500) {
      throw const SathException('Messages are limited to 500 characters.');
    }
    final meetup = _state.meetups[chat.meetupId];
    if (meetup == null || !meetup.isActive) {
      throw const SathException(
        'This meetup is closed, so the chat is read-only.',
      );
    }
    final otherUid = chat.participantIds.firstWhere(
      (id) => id != uid,
      orElse: () => uid,
    );
    if (_isBlockedEither(uid, otherUid)) {
      throw const SathException('You can\'t message this user.');
    }
    final now = DateTime.now();
    final message = ChatMessage(
      id: _newId('msg'),
      senderId: uid,
      text: clean,
      sentAt: now,
      readBy: [uid],
    );
    _state.messages.putIfAbsent(chatId, () => []).add(message);

    var lastNotifiedAt = chat.lastNotifiedAt;
    final shouldNotify =
        lastNotifiedAt == null ||
        now.difference(lastNotifiedAt) >= const Duration(minutes: 3);
    if (shouldNotify) {
      lastNotifiedAt = now;
      _addNotification(
        userId: otherUid,
        title:
            'New message from ${chat.participantNames[uid] ?? 'Alongside member'}',
        body: clean.length > 90 ? '${clean.substring(0, 90)}…' : clean,
        type: AppNotificationType.message,
        data: {'chatId': chatId, 'meetupId': chat.meetupId},
      );
    }
    _state.chats[chatId] = chat.copyWith(
      lastMessage: clean,
      lastMessageAt: now,
      lastSenderId: uid,
      lastNotifiedAt: lastNotifiedAt,
    );
    await _commit();
  }

  @override
  Future<void> markChatRead(String chatId, String uid) async {
    final chat = _state.chats[chatId];
    if (chat == null || !chat.participantIds.contains(uid)) return;
    final list = _state.messages[chatId];
    if (list == null) return;
    var changed = false;
    for (var i = 0; i < list.length; i++) {
      final message = list[i];
      if (!message.isReadBy(uid)) {
        list[i] = message.copyWith(readBy: [...message.readBy, uid]);
        changed = true;
      }
    }
    if (changed) await _commit();
  }

  // ------------------------------------------------------ Location sharing

  @override
  Stream<LocationShare?> watchLocationShare(String meetupId, String uid) =>
      _watch(() => _state.locationShares[meetupId]?[uid]);

  @override
  Future<LocationShare?> fetchLocationShare(
    String meetupId,
    String uid,
  ) async => _state.locationShares[meetupId]?[uid];

  @override
  Future<void> sharePreciseLocation({
    required String meetupId,
    required String uid,
    required double lat,
    required double lng,
    required Duration duration,
  }) async {
    final currentUid = _requireUid();
    if (currentUid != uid) {
      throw const SathException('You can only share your own location.');
    }
    final meetup = _state.meetups[meetupId];
    if (meetup == null ||
        !meetup.participantIds.contains(uid) ||
        !meetup.isActive) {
      throw const SathException(
        'Location sharing is only available for active meetups.',
      );
    }
    if (duration > const Duration(minutes: 30)) {
      throw const SathException(
        'Location sharing is limited to 30 minutes at a time.',
      );
    }
    final now = DateTime.now();
    _state.locationShares.putIfAbsent(meetupId, () => {})[uid] = LocationShare(
      uid: uid,
      enabled: true,
      lat: lat,
      lng: lng,
      updatedAt: now,
      expiresAt: now.add(duration),
    );
    await _commit();
  }

  @override
  Future<void> stopSharingLocation({
    required String meetupId,
    required String uid,
  }) async {
    final currentUid = _requireUid();
    if (currentUid != uid) {
      throw const SathException('You can only stop sharing your own location.');
    }
    final share = _state.locationShares[meetupId]?[uid];
    if (share == null) return;
    _state.locationShares[meetupId]![uid] = share.disabled(DateTime.now());
    await _commit();
  }

  // --------------------------------------------------------- Notifications

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) => _watch(() {
    final list =
        _state.notifications.values
            .where((notification) => notification.userId == uid)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<AppNotification>.unmodifiable(list);
  });

  @override
  Future<void> markNotificationRead(String uid, String notificationId) async {
    final notification = _state.notifications[notificationId];
    if (notification == null ||
        notification.userId != uid ||
        notification.read) {
      return;
    }
    _state.notifications[notificationId] = notification.copyWith(read: true);
    await _commit();
  }

  @override
  Future<void> markAllNotificationsRead(String uid) async {
    var changed = false;
    for (final entry in _state.notifications.entries.toList()) {
      final notification = entry.value;
      if (notification.userId == uid && !notification.read) {
        _state.notifications[entry.key] = notification.copyWith(read: true);
        changed = true;
      }
    }
    if (changed) await _commit();
  }

  // ---------------------------------------------------------------- Safety

  @override
  Stream<List<BlockedUser>> watchBlockedUsers(String uid) => _watch(() {
    final list = (_state.blocked[uid] ?? {}).values.toList()
      ..sort((a, b) => b.blockedAt.compareTo(a.blockedAt));
    return List<BlockedUser>.unmodifiable(list);
  });

  @override
  Future<void> blockUser({
    required String uid,
    required String blockedUid,
    required String blockedName,
  }) async {
    final currentUid = _requireUid();
    if (currentUid != uid) {
      throw const SathException('You can only manage your own blocked list.');
    }
    if (uid == blockedUid) {
      throw const SathException('You cannot block yourself.');
    }
    final now = DateTime.now();
    _state.blocked.putIfAbsent(uid, () => {})[blockedUid] = BlockedUser(
      uid: blockedUid,
      name: blockedName,
      blockedAt: now,
    );
    // Withdraw any pending requests between the two accounts.
    for (final entry in _state.requests.entries.toList()) {
      final request = entry.value;
      final involvesBoth =
          request.participantIds.contains(uid) &&
          request.participantIds.contains(blockedUid);
      if (involvesBoth &&
          request.effectiveStatus(now) == MeetupRequestStatus.pending) {
        _state.requests[entry.key] = request.copyWith(
          status: MeetupRequestStatus.cancelled,
          respondedAt: now,
        );
      }
    }
    await _commit();
  }

  @override
  Future<void> unblockUser({
    required String uid,
    required String blockedUid,
  }) async {
    final currentUid = _requireUid();
    if (currentUid != uid) {
      throw const SathException('You can only manage your own blocked list.');
    }
    _state.blocked[uid]?.remove(blockedUid);
    await _commit();
  }

  @override
  Future<void> report({required UserReport report}) async {
    final uid = _requireUid();
    if (report.reporterId != uid) {
      throw const SathException('Invalid report.');
    }
    final now = DateTime.now();
    final id = _newId('report');
    _state.reports[id] = UserReport(
      id: id,
      reporterId: uid,
      targetType: report.targetType,
      targetUserId: report.targetUserId,
      targetId: report.targetId,
      reason: report.reason,
      details: report.details.trim(),
      status: 'open',
      createdAt: now,
    );
    await _commit();
  }

  @override
  Future<void> resetDemoData() async {
    await _prefs.remove(_demoStorageKey);
    _seed(DateTime.now());
    await _save();
    _auth.add(null);
    _emit();
  }
}
