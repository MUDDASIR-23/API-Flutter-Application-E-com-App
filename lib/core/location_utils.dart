import 'dart:math' as math;

/// Location helpers that keep Alongside privacy-first.
///
/// Exact GPS coordinates are only ever used on-device. Anything sent to
/// Firestore is rounded to two decimal places (roughly a 1 km grid), and
/// distances shown in the UI are clearly labelled as approximate.
class LocationUtils {
  LocationUtils._();

  static const String _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';

  /// Rounds coordinates to two decimal places (~1.1 km precision).
  static double coarsen(double value) => (value * 100).round() / 100;

  /// Haversine distance in kilometres.
  static double? distanceKm(
    double? lat1,
    double? lng1,
    double? lat2,
    double? lng2,
  ) {
    if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) {
      return null;
    }
    const earthRadiusKm = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  /// Encodes coarse coordinates into a short geohash. Stored for future
  /// geo-query support; discovery currently filters with haversine distance.
  static String geohash(
    double latitude,
    double longitude, {
    int precision = 5,
  }) {
    var latMin = -90.0, latMax = 90.0;
    var lngMin = -180.0, lngMax = 180.0;
    var isEven = true;
    var bit = 0;
    var ch = 0;
    final buffer = StringBuffer();
    while (buffer.length < precision) {
      if (isEven) {
        final mid = (lngMin + lngMax) / 2;
        if (longitude >= mid) {
          ch = (ch << 1) | 1;
          lngMin = mid;
        } else {
          ch = ch << 1;
          lngMax = mid;
        }
      } else {
        final mid = (latMin + latMax) / 2;
        if (latitude >= mid) {
          ch = (ch << 1) | 1;
          latMin = mid;
        } else {
          ch = ch << 1;
          latMax = mid;
        }
      }
      isEven = !isEven;
      if (++bit == 5) {
        buffer.write(_base32[ch]);
        bit = 0;
        ch = 0;
      }
    }
    return buffer.toString();
  }
}
