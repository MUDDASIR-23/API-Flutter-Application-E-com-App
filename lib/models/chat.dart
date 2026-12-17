import 'sath_user.dart';

/// Chat room metadata stored at `chats/{chatId}`. Messages live in the
/// `messages` subcollection to keep the parent document small.
class Chat {
  const Chat({
    required this.id,
    required this.meetupId,
    required this.participantIds,
    required this.participantNames,
    required this.participantPhotos,
    required this.createdAt,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastSenderId = '',
    this.lastNotifiedAt,
  });

  final String id;
  final String meetupId;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final Map<String, String> participantPhotos;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String lastSenderId;
  final DateTime createdAt;

  /// Used to throttle "new message" notifications to at most one every 3 min.
  final DateTime? lastNotifiedAt;

  Chat copyWith({
    String? lastMessage,
    DateTime? lastMessageAt,
    String? lastSenderId,
    DateTime? lastNotifiedAt,
  }) {
    return Chat(
      id: id,
      meetupId: meetupId,
      participantIds: participantIds,
      participantNames: participantNames,
      participantPhotos: participantPhotos,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastSenderId: lastSenderId ?? this.lastSenderId,
      createdAt: createdAt,
      lastNotifiedAt: lastNotifiedAt ?? this.lastNotifiedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'meetupId': meetupId,
    'participantIds': participantIds,
    'participantNames': participantNames,
    'participantPhotos': participantPhotos,
    'lastMessage': lastMessage,
    'lastMessageAt': lastMessageAt,
    'lastSenderId': lastSenderId,
    'lastNotifiedAt': lastNotifiedAt,
    'createdAt': createdAt,
  };

  factory Chat.fromMap(String id, Map<String, dynamic> map) {
    return Chat(
      id: id,
      meetupId: (map['meetupId'] ?? id).toString(),
      participantIds: asStringList(map['participantIds']),
      participantNames: asStringMap(map['participantNames']),
      participantPhotos: asStringMap(map['participantPhotos']),
      lastMessage: (map['lastMessage'] ?? '').toString(),
      lastMessageAt: asDateTimeOrNull(map['lastMessageAt']),
      lastSenderId: (map['lastSenderId'] ?? '').toString(),
      lastNotifiedAt: asDateTimeOrNull(map['lastNotifiedAt']),
      createdAt: asDateTime(map['createdAt']),
    );
  }
}

/// A message in `chats/{chatId}/messages/{messageId}`.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
    required this.readBy,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime sentAt;
  final List<String> readBy;

  bool isReadBy(String uid) => readBy.contains(uid);

  ChatMessage copyWith({List<String>? readBy}) {
    return ChatMessage(
      id: id,
      senderId: senderId,
      text: text,
      sentAt: sentAt,
      readBy: readBy ?? this.readBy,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'senderId': senderId,
    'text': text,
    'sentAt': sentAt,
    'readBy': readBy,
  };

  factory ChatMessage.fromMap(String id, Map<String, dynamic> map) {
    return ChatMessage(
      id: id,
      senderId: (map['senderId'] ?? '').toString(),
      text: (map['text'] ?? '').toString(),
      sentAt: asDateTime(map['sentAt']),
      readBy: asStringList(map['readBy']),
    );
  }
}

/// Explicit, temporary precise-location consent. Stored per participant at
/// `meetups/{meetupId}/location_shares/{uid}`. Never created automatically.
class LocationShare {
  const LocationShare({
    required this.uid,
    required this.enabled,
    required this.updatedAt,
    required this.expiresAt,
    this.lat,
    this.lng,
  });

  final String uid;
  final bool enabled;
  final double? lat;
  final double? lng;
  final DateTime updatedAt;
  final DateTime expiresAt;

  bool isActiveAt(DateTime now) =>
      enabled && lat != null && lng != null && expiresAt.isAfter(now);

  LocationShare disabled(DateTime now) => LocationShare(
    uid: uid,
    enabled: false,
    updatedAt: now,
    expiresAt: now,
    lat: lat,
    lng: lng,
  );

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'enabled': enabled,
    'lat': lat,
    'lng': lng,
    'updatedAt': updatedAt,
    'expiresAt': expiresAt,
  };

  factory LocationShare.fromMap(String uid, Map<String, dynamic> map) {
    return LocationShare(
      uid: uid,
      enabled: map['enabled'] == true,
      lat: asDoubleOrNull(map['lat']),
      lng: asDoubleOrNull(map['lng']),
      updatedAt: asDateTime(map['updatedAt']),
      expiresAt: asDateTime(map['expiresAt']),
    );
  }
}
