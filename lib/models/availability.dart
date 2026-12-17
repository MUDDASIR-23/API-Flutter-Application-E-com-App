import 'sath_user.dart';

/// A temporary "I'm Available Now" broadcast. Lives at `availability/{uid}`.
class Availability {
  const Availability({
    required this.uid,
    required this.name,
    required this.age,
    required this.photoUrl,
    required this.bio,
    required this.city,
    required this.areaName,
    required this.activityId,
    required this.durationMinutes,
    required this.activityIds,
    required this.languages,
    required this.gender,
    required this.active,
    required this.createdAt,
    required this.expiresAt,
    this.lat,
    this.lng,
    this.geohash = '',
    this.isDemo = false,
  });

  final String uid;
  final String name;
  final int age;
  final String photoUrl;
  final String bio;
  final String city;
  final String areaName;
  final String activityId;
  final int durationMinutes;

  /// The user's preferred activities, used to highlight common interests.
  final List<String> activityIds;
  final List<String> languages;
  final String gender;
  final double? lat;
  final double? lng;
  final String geohash;
  final bool active;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool isDemo;

  bool isLiveAt(DateTime now) => active && expiresAt.isAfter(now);

  Duration remainingAt(DateTime now) {
    final diff = expiresAt.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  String get locationLabel {
    if (areaName.trim().isNotEmpty && city.trim().isNotEmpty) {
      return '$areaName, $city';
    }
    return city.isNotEmpty ? city : areaName;
  }

  Availability copyWith({
    bool? active,
    DateTime? expiresAt,
    String? activityId,
    int? durationMinutes,
  }) {
    return Availability(
      uid: uid,
      name: name,
      age: age,
      photoUrl: photoUrl,
      bio: bio,
      city: city,
      areaName: areaName,
      activityId: activityId ?? this.activityId,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      activityIds: activityIds,
      languages: languages,
      gender: gender,
      lat: lat,
      lng: lng,
      geohash: geohash,
      active: active ?? this.active,
      createdAt: createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'age': age,
    'photoUrl': photoUrl,
    'bio': bio,
    'city': city,
    'areaName': areaName,
    'activityId': activityId,
    'durationMinutes': durationMinutes,
    'activityIds': activityIds,
    'languages': languages,
    'gender': gender,
    'lat': lat,
    'lng': lng,
    'geohash': geohash,
    'active': active,
    'createdAt': createdAt,
    'expiresAt': expiresAt,
    'isDemo': isDemo,
  };

  factory Availability.fromMap(String uid, Map<String, dynamic> map) {
    return Availability(
      uid: uid,
      name: (map['name'] ?? '').toString(),
      age: asInt(map['age']),
      photoUrl: (map['photoUrl'] ?? '').toString(),
      bio: (map['bio'] ?? '').toString(),
      city: (map['city'] ?? '').toString(),
      areaName: (map['areaName'] ?? '').toString(),
      activityId: (map['activityId'] ?? '').toString(),
      durationMinutes: asInt(map['durationMinutes'], fallback: 30),
      activityIds: asStringList(map['activityIds']),
      languages: asStringList(map['languages']),
      gender: (map['gender'] ?? '').toString(),
      lat: asDoubleOrNull(map['lat']),
      lng: asDoubleOrNull(map['lng']),
      geohash: (map['geohash'] ?? '').toString(),
      active: map['active'] == true,
      createdAt: asDateTime(map['createdAt']),
      expiresAt: asDateTime(map['expiresAt']),
      isDemo: map['isDemo'] == true,
    );
  }
}

/// One page of discovery results. [nextCursor] is opaque to the UI.
class AvailabilityPage {
  const AvailabilityPage({
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final List<Availability> items;
  final bool hasMore;
  final Object? nextCursor;
}
