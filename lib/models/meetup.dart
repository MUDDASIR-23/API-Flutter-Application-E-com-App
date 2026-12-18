import 'sath_user.dart';

enum MeetupStatus { scheduled, confirmed, completed, cancelled, expired }

MeetupStatus parseMeetupStatus(String? value) {
  return MeetupStatus.values.firstWhere(
    (status) => status.name == value,
    orElse: () => MeetupStatus.scheduled,
  );
}

/// An accepted meetup session shared by two participants. Stored in `meetups`.
/// The chat for a meetup uses the same id so `chats/{meetupId}` is predictable.
class Meetup {
  const Meetup({
    required this.id,
    required this.requestId,
    required this.chatId,
    required this.activityId,
    required this.participantIds,
    required this.participantNames,
    required this.participantPhotos,
    required this.participantAges,
    required this.areaName,
    required this.city,
    required this.agreedTime,
    required this.durationMinutes,
    required this.status,
    required this.confirmedBy,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.lat,
    this.lng,
    this.completedBy,
    this.cancelledBy,
    this.reminderSent = false,
    this.isDemo = false,
  });

  final String id;
  final String requestId;
  final String chatId;
  final String activityId;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final Map<String, String> participantPhotos;
  final Map<String, int> participantAges;
  final String areaName;
  final String city;
  final DateTime agreedTime;
  final int durationMinutes;
  final MeetupStatus status;
  final List<String> confirmedBy;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final double? lat;
  final double? lng;
  final String? completedBy;
  final String? cancelledBy;
  final bool reminderSent;
  final bool isDemo;

  String otherUid(String uid) =>
      participantIds.firstWhere((id) => id != uid, orElse: () => uid);
  String nameOf(String uid) => participantNames[uid] ?? 'Alongside member';
  String photoOf(String uid) => participantPhotos[uid] ?? '';
  int ageOf(String uid) => participantAges[uid] ?? 0;

  bool isConfirmedBy(String uid) => confirmedBy.contains(uid);
  bool get bothConfirmed =>
      participantIds.isNotEmpty && participantIds.every(confirmedBy.contains);

  bool get isActive =>
      status == MeetupStatus.scheduled || status == MeetupStatus.confirmed;

  String get locationLabel {
    if (areaName.trim().isNotEmpty && city.trim().isNotEmpty) {
      return '$areaName, $city';
    }
    return city.isNotEmpty ? city : areaName;
  }

  String get statusLabel {
    switch (status) {
      case MeetupStatus.scheduled:
        return 'Scheduled';
      case MeetupStatus.confirmed:
        return 'Confirmed';
      case MeetupStatus.completed:
        return 'Completed';
      case MeetupStatus.cancelled:
        return 'Cancelled';
      case MeetupStatus.expired:
        return 'Expired';
    }
  }

  Meetup copyWith({
    MeetupStatus? status,
    List<String>? confirmedBy,
    String? completedBy,
    String? cancelledBy,
    DateTime? updatedAt,
    DateTime? agreedTime,
    bool? reminderSent,
  }) {
    return Meetup(
      id: id,
      requestId: requestId,
      chatId: chatId,
      activityId: activityId,
      participantIds: participantIds,
      participantNames: participantNames,
      participantPhotos: participantPhotos,
      participantAges: participantAges,
      areaName: areaName,
      city: city,
      agreedTime: agreedTime ?? this.agreedTime,
      durationMinutes: durationMinutes,
      status: status ?? this.status,
      confirmedBy: confirmedBy ?? this.confirmedBy,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lat: lat,
      lng: lng,
      completedBy: completedBy ?? this.completedBy,
      cancelledBy: cancelledBy ?? this.cancelledBy,
      reminderSent: reminderSent ?? this.reminderSent,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'requestId': requestId,
    'chatId': chatId,
    'activityId': activityId,
    'participantIds': participantIds,
    'participantNames': participantNames,
    'participantPhotos': participantPhotos,
    'participantAges': participantAges,
    'areaName': areaName,
    'city': city,
    'agreedTime': agreedTime,
    'durationMinutes': durationMinutes,
    'status': status.name,
    'confirmedBy': confirmedBy,
    'createdBy': createdBy,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'lat': lat,
    'lng': lng,
    'completedBy': completedBy,
    'cancelledBy': cancelledBy,
    'reminderSent': reminderSent,
    'isDemo': isDemo,
  };

  factory Meetup.fromMap(String id, Map<String, dynamic> map) {
    return Meetup(
      id: id,
      requestId: (map['requestId'] ?? '').toString(),
      chatId: (map['chatId'] ?? id).toString(),
      activityId: (map['activityId'] ?? '').toString(),
      participantIds: asStringList(map['participantIds']),
      participantNames: asStringMap(map['participantNames']),
      participantPhotos: asStringMap(map['participantPhotos']),
      participantAges: asIntMap(map['participantAges']),
      areaName: (map['areaName'] ?? '').toString(),
      city: (map['city'] ?? '').toString(),
      agreedTime: asDateTime(map['agreedTime']),
      durationMinutes: asInt(map['durationMinutes'], fallback: 30),
      status: parseMeetupStatus(map['status']?.toString()),
      confirmedBy: asStringList(map['confirmedBy']),
      createdBy: (map['createdBy'] ?? '').toString(),
      createdAt: asDateTime(map['createdAt']),
      updatedAt: asDateTime(map['updatedAt']),
      lat: asDoubleOrNull(map['lat']),
      lng: asDoubleOrNull(map['lng']),
      completedBy: map['completedBy']?.toString(),
      cancelledBy: map['cancelledBy']?.toString(),
      reminderSent: map['reminderSent'] == true,
      isDemo: map['isDemo'] == true,
    );
  }
}
