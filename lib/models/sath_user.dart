/// Shared helpers for turning loosely typed Firestore / JSON maps into models.
DateTime asDateTime(dynamic value) {
  if (value == null) return DateTime.now();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  try {
    final dynamic converted = (value as dynamic).toDate();
    if (converted is DateTime) return converted;
  } catch (_) {
    // Not a Firestore Timestamp — fall through.
  }
  return DateTime.now();
}

DateTime? asDateTimeOrNull(dynamic value) {
  if (value == null) return null;
  return asDateTime(value);
}

List<String> asStringList(dynamic value) {
  if (value is Iterable) {
    return value.map((item) => item.toString()).toList(growable: false);
  }
  return const [];
}

Map<String, String> asStringMap(dynamic value) {
  if (value is Map) {
    return value.map(
      (key, val) => MapEntry(key.toString(), val?.toString() ?? ''),
    );
  }
  return const {};
}

Map<String, int> asIntMap(dynamic value) {
  if (value is Map) {
    return value.map(
      (key, val) => MapEntry(
        key.toString(),
        val is int ? val : int.tryParse(val?.toString() ?? '') ?? 0,
      ),
    );
  }
  return const {};
}

double? asDoubleOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

int asInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

/// Public Alongside profile. Coordinates stored here are ALWAYS coarse (rounded to
/// two decimal places). Exact GPS coordinates never leave the device.
class SathUser {
  const SathUser({
    required this.uid,
    required this.fullName,
    required this.photoUrl,
    required this.age,
    required this.gender,
    required this.bio,
    required this.city,
    required this.areaName,
    required this.activityIds,
    required this.languages,
    required this.availabilityPrefs,
    required this.createdAt,
    required this.updatedAt,
    this.lat,
    this.lng,
    this.geohash = '',
    this.suspended = false,
    this.isDemo = false,
  });

  final String uid;
  final String fullName;
  final String photoUrl;
  final int age;
  final String gender;
  final String bio;
  final String city;
  final String areaName;
  final List<String> activityIds;
  final List<String> languages;
  final List<String> availabilityPrefs;
  final double? lat;
  final double? lng;
  final String geohash;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool suspended;
  final bool isDemo;

  bool get hasLocation => lat != null && lng != null;

  String get locationLabel {
    if (areaName.trim().isNotEmpty && city.trim().isNotEmpty) {
      return '${areaName.trim()}, ${city.trim()}';
    }
    return city.trim().isNotEmpty ? city.trim() : areaName.trim();
  }

  SathUser copyWith({
    String? fullName,
    String? photoUrl,
    int? age,
    String? gender,
    String? bio,
    String? city,
    String? areaName,
    List<String>? activityIds,
    List<String>? languages,
    List<String>? availabilityPrefs,
    double? lat,
    double? lng,
    String? geohash,
    DateTime? updatedAt,
    bool? suspended,
    bool? isDemo,
  }) {
    return SathUser(
      uid: uid,
      fullName: fullName ?? this.fullName,
      photoUrl: photoUrl ?? this.photoUrl,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      bio: bio ?? this.bio,
      city: city ?? this.city,
      areaName: areaName ?? this.areaName,
      activityIds: activityIds ?? this.activityIds,
      languages: languages ?? this.languages,
      availabilityPrefs: availabilityPrefs ?? this.availabilityPrefs,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      geohash: geohash ?? this.geohash,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      suspended: suspended ?? this.suspended,
      isDemo: isDemo ?? this.isDemo,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'fullName': fullName,
    'photoUrl': photoUrl,
    'age': age,
    'gender': gender,
    'bio': bio,
    'city': city,
    'areaName': areaName,
    'activityIds': activityIds,
    'languages': languages,
    'availabilityPrefs': availabilityPrefs,
    'lat': lat,
    'lng': lng,
    'geohash': geohash,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'suspended': suspended,
    'isDemo': isDemo,
  };

  factory SathUser.fromMap(String uid, Map<String, dynamic> map) {
    return SathUser(
      uid: uid,
      fullName: (map['fullName'] ?? '').toString(),
      photoUrl: (map['photoUrl'] ?? '').toString(),
      age: asInt(map['age']),
      gender: (map['gender'] ?? '').toString(),
      bio: (map['bio'] ?? '').toString(),
      city: (map['city'] ?? '').toString(),
      areaName: (map['areaName'] ?? '').toString(),
      activityIds: asStringList(map['activityIds']),
      languages: asStringList(map['languages']),
      availabilityPrefs: asStringList(map['availabilityPrefs']),
      lat: asDoubleOrNull(map['lat']),
      lng: asDoubleOrNull(map['lng']),
      geohash: (map['geohash'] ?? '').toString(),
      createdAt: asDateTime(map['createdAt']),
      updatedAt: asDateTime(map['updatedAt']),
      suspended: map['suspended'] == true,
      isDemo: map['isDemo'] == true,
    );
  }
}
