import 'sath_user.dart';

enum MeetupRequestStatus {
  pending,
  accepted,
  declined,
  cancelled,
  completed,
  expired,
}

MeetupRequestStatus parseRequestStatus(String? value) {
  return MeetupRequestStatus.values.firstWhere(
    (status) => status.name == value,
    orElse: () => MeetupRequestStatus.expired,
  );
}

/// Stored in `meetup_requests/{requestId}`.
///
/// The document id is deterministic (sorted pair + activity) which makes it
/// impossible to create two simultaneous pending requests between the same two
/// people for the same activity — even from two devices.
class MeetupRequest {
  const MeetupRequest({
    required this.id,
    required this.participantIds,
    required this.fromUserId,
    required this.fromName,
    required this.fromPhotoUrl,
    required this.fromAge,
    required this.toUserId,
    required this.toName,
    required this.toPhotoUrl,
    required this.toAge,
    required this.activityId,
    required this.areaName,
    required this.city,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.postId = '',
    this.lat,
    this.lng,
    this.respondedAt,
    this.meetupId,
    this.chatId,
    this.isDemo = false,
  });

  final String id;
  final List<String> participantIds;
  final String fromUserId;
  final String fromName;
  final String fromPhotoUrl;
  final int fromAge;
  final String toUserId;
  final String toName;
  final String toPhotoUrl;
  final int toAge;
  final String activityId;
  final String postId;
  final String areaName;
  final String city;
  final String message;
  final MeetupRequestStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final double? lat;
  final double? lng;
  final DateTime? respondedAt;
  final String? meetupId;
  final String? chatId;
  final bool isDemo;

  static String docId(String fromUserId, String toUserId, String activityId) {
    final pair = [fromUserId, toUserId]..sort();
    return '${pair[0]}__${pair[1]}__$activityId';
  }

  bool isIncomingFor(String uid) => toUserId == uid;
  bool isOutgoingFor(String uid) => fromUserId == uid;

  String otherName(String uid) => uid == fromUserId ? toName : fromName;
  String otherPhoto(String uid) =>
      uid == fromUserId ? toPhotoUrl : fromPhotoUrl;
  int otherAge(String uid) => uid == fromUserId ? toAge : fromAge;
  String otherUid(String uid) => uid == fromUserId ? toUserId : fromUserId;

  /// Pending requests automatically become expired after [expiresAt].
  MeetupRequestStatus effectiveStatus(DateTime now) {
    if (status == MeetupRequestStatus.pending && !expiresAt.isAfter(now)) {
      return MeetupRequestStatus.expired;
    }
    return status;
  }

  String get locationLabel {
    if (areaName.trim().isNotEmpty && city.trim().isNotEmpty) {
      return '$areaName, $city';
    }
    return city.isNotEmpty ? city : areaName;
  }

  MeetupRequest copyWith({
    String? id,
    MeetupRequestStatus? status,
    DateTime? respondedAt,
    DateTime? expiresAt,
    String? meetupId,
    String? chatId,
  }) {
    return MeetupRequest(
      id: id ?? this.id,
      participantIds: participantIds,
      fromUserId: fromUserId,
      fromName: fromName,
      fromPhotoUrl: fromPhotoUrl,
      fromAge: fromAge,
      toUserId: toUserId,
      toName: toName,
      toPhotoUrl: toPhotoUrl,
      toAge: toAge,
      activityId: activityId,
      postId: postId,
      areaName: areaName,
      city: city,
      message: message,
      status: status ?? this.status,
      createdAt: createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      lat: lat,
      lng: lng,
      respondedAt: respondedAt ?? this.respondedAt,
      meetupId: meetupId ?? this.meetupId,
      chatId: chatId ?? this.chatId,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'participantIds': participantIds,
    'fromUserId': fromUserId,
    'fromName': fromName,
    'fromPhotoUrl': fromPhotoUrl,
    'fromAge': fromAge,
    'toUserId': toUserId,
    'toName': toName,
    'toPhotoUrl': toPhotoUrl,
    'toAge': toAge,
    'activityId': activityId,
    'postId': postId,
    'areaName': areaName,
    'city': city,
    'message': message,
    'status': status.name,
    'createdAt': createdAt,
    'expiresAt': expiresAt,
    'lat': lat,
    'lng': lng,
    'respondedAt': respondedAt,
    'meetupId': meetupId,
    'chatId': chatId,
    'isDemo': isDemo,
  };

  factory MeetupRequest.fromMap(String id, Map<String, dynamic> map) {
    return MeetupRequest(
      id: id,
      participantIds: asStringList(map['participantIds']),
      fromUserId: (map['fromUserId'] ?? '').toString(),
      fromName: (map['fromName'] ?? '').toString(),
      fromPhotoUrl: (map['fromPhotoUrl'] ?? '').toString(),
      fromAge: asInt(map['fromAge']),
      toUserId: (map['toUserId'] ?? '').toString(),
      toName: (map['toName'] ?? '').toString(),
      toPhotoUrl: (map['toPhotoUrl'] ?? '').toString(),
      toAge: asInt(map['toAge']),
      activityId: (map['activityId'] ?? '').toString(),
      postId: (map['postId'] ?? '').toString(),
      areaName: (map['areaName'] ?? '').toString(),
      city: (map['city'] ?? '').toString(),
      message: (map['message'] ?? '').toString(),
      status: parseRequestStatus(map['status']?.toString()),
      createdAt: asDateTime(map['createdAt']),
      expiresAt: asDateTime(map['expiresAt']),
      lat: asDoubleOrNull(map['lat']),
      lng: asDoubleOrNull(map['lng']),
      respondedAt: asDateTimeOrNull(map['respondedAt']),
      meetupId: map['meetupId']?.toString(),
      chatId: map['chatId']?.toString(),
      isDemo: map['isDemo'] == true,
    );
  }
}
