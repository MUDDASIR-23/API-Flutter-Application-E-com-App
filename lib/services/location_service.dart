import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../core/location_utils.dart';
import '../data/demo_seed.dart';
import '../models/report.dart';

class CoarsePlace {
  const CoarsePlace({
    required this.lat,
    required this.lng,
    required this.geohash,
    this.fromDevice = false,
  });

  final double lat;
  final double lng;
  final String geohash;
  final bool fromDevice;
}

/// Wraps geolocator with privacy-preserving helpers.
///
/// * [currentCoarse] returns coordinates rounded to ~1 km. This is the only
///   location data ever written to Firestore profiles / availability / posts.
/// * [currentPrecise] is called ONLY when the user explicitly turns on
///   temporary precise location sharing for an active meetup.
class LocationService {
  LocationService._();

  static Future<CoarsePlace> currentCoarse({required bool demoMode}) async {
    if (demoMode) {
      // Demo Mode never asks for real GPS. It uses the fictional demo area so
      // preview profiles stay nearby on every device.
      return CoarsePlace(
        lat: DemoSeed.centerLat,
        lng: DemoSeed.centerLng,
        geohash: LocationUtils.geohash(DemoSeed.centerLat, DemoSeed.centerLng),
      );
    }
    try {
      final position = await _position(
        LocationAccuracy.low,
        const Duration(seconds: 12),
      );
      final lat = LocationUtils.coarsen(position.latitude);
      final lng = LocationUtils.coarsen(position.longitude);
      return CoarsePlace(
        lat: lat,
        lng: lng,
        geohash: LocationUtils.geohash(lat, lng),
        fromDevice: true,
      );
    } catch (_) {
      // Location is optional — callers fall back to the typed area name.
      rethrow;
    }
  }

  static Future<Position> currentPrecise() =>
      _position(LocationAccuracy.high, const Duration(seconds: 18));

  static Future<Position> _position(
    LocationAccuracy accuracy,
    Duration timeout,
  ) async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const SathException(
        'Location services are turned off. Enable GPS or share just your area name.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const SathException(
        'Location permission was denied. You can still publish using your area name.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const SathException(
        'Location permission is blocked in system settings. Enable it there or publish with your area name.',
      );
    }
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && accuracy == LocationAccuracy.low) {
        // A recent cached fix is plenty for ~1 km approximate matching.
        final age = DateTime.now().difference(last.timestamp);
        if (age.inMinutes < 10) return last;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: accuracy,
          timeLimit: timeout,
        ),
      );
    } on TimeoutException {
      throw const SathException(
        'Could not get a location fix in time. Try again near a window or use your area name.',
      );
    } on LocationServiceDisabledException {
      throw const SathException(
        'Location services are turned off. Enable GPS or publish with your area name.',
      );
    } on PermissionDeniedException {
      throw const SathException(
        'Location permission was denied. You can still publish using your area name.',
      );
    }
  }
}
