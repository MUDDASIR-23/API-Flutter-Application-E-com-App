import 'sath_user.dart';

/// A temporary, public activity request created by a user.
class ActivityPost {
  const ActivityPost({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.ownerPhotoUrl,
    required this.ownerAge,
    required this.activityId,
    required this.areaName,
    required this.city,
    required this.startsAt,
    required this.durationMinutes,
    required this.peopleNeeded,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.lat,
    this.lng,
    this.geohash = '',
    this.isDemo = false,
  });

  final String id;
  final String ownerId;
  final String ownerName;
  final String ownerPhotoUrl;
  final int ownerAge;
  final String activityId;
  final String areaName;
  final String city;
  final DateTime startsAt;
  final int durationMinutes;
  final int peopleNeeded;
  final String description;

  /// Stored status: active / cancelled / expired / closed.
  final String status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final double? lat;
  final double? lng;
  final String geohash;
  final bool isDemo;

  bool get isExpiredAt =>
      status == 'active' && !expiresAt.isAfter(DateTime.now());

  bool isLiveAt(DateTime now) => status == 'active' && expiresAt.isAfter(now);

  String effectiveStatus(DateTime now) {
    if (status == 'active' && !expiresAt.isAfter(now)) return 'expired';
    return status;
  }

  String get locationLabel {
    if (areaName.trim().isNotEmpty && city.trim().isNotEmpty) {
      return '$areaName, $city';
    }
    return city.isNotEmpty ? city : areaName;
  }

  ActivityPost copyWith({
    String? id,
    String? status,
    DateTime? expiresAt,
    DateTime? createdAt,
  }) {
    return ActivityPost(
      id: id ?? this.id,
      ownerId: ownerId,
      ownerName: ownerName,
      ownerPhotoUrl: ownerPhotoUrl,
      ownerAge: ownerAge,
      activityId: activityId,
      areaName: areaName,
      city: city,
      startsAt: startsAt,
      durationMinutes: durationMinutes,
      peopleNeeded: peopleNeeded,
      description: description,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      lat: lat,
      lng: lng,
      geohash: geohash,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'ownerId': ownerId,
    'ownerName': ownerName,
    'ownerPhotoUrl': ownerPhotoUrl,
    'ownerAge': ownerAge,
    'activityId': activityId,
    'areaName': areaName,
    'city': city,
    'startsAt': startsAt,
    'durationMinutes': durationMinutes,
    'peopleNeeded': peopleNeeded,
    'description': description,
    'status': status,
    'createdAt': createdAt,
    'expiresAt': expiresAt,
    'lat': lat,
    'lng': lng,
    'geohash': geohash,
    'isDemo': isDemo,
  };

  factory ActivityPost.fromMap(String id, Map<String, dynamic> map) {
    return ActivityPost(
      id: id,
      ownerId: (map['ownerId'] ?? '').toString(),
      ownerName: (map['ownerName'] ?? '').toString(),
      ownerPhotoUrl: (map['ownerPhotoUrl'] ?? '').toString(),
      ownerAge: asInt(map['ownerAge']),
      activityId: (map['activityId'] ?? '').toString(),
      areaName: (map['areaName'] ?? '').toString(),
      city: (map['city'] ?? '').toString(),
      startsAt: asDateTime(map['startsAt']),
      durationMinutes: asInt(map['durationMinutes'], fallback: 30),
      peopleNeeded: asInt(map['peopleNeeded'], fallback: 1),
      description: (map['description'] ?? '').toString(),
      status: (map['status'] ?? 'active').toString(),
      createdAt: asDateTime(map['createdAt']),
      expiresAt: asDateTime(map['expiresAt']),
      lat: asDoubleOrNull(map['lat']),
      lng: asDoubleOrNull(map['lng']),
      geohash: (map['geohash'] ?? '').toString(),
      isDemo: map['isDemo'] == true,
    );
  }
}
