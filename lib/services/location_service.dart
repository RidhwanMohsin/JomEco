import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// A point on the map, in degrees.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

/// Why the phone's position is not available.
enum LocationProblem {
  /// Location is switched off in the phone's settings.
  serviceOff,

  /// The user said no this time; asking again is allowed.
  denied,

  /// The user said "don't ask again"; only app settings can change it.
  deniedForever,

  /// The phone could not get a fix.
  unavailable,
}

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;

  String get message => switch (problem) {
    LocationProblem.serviceOff =>
      'Location is off. Turn it on in your phone settings to see distances.',
    LocationProblem.denied =>
      'JomCharge needs your location to show how far stations are.',
    LocationProblem.deniedForever =>
      'Location is blocked for JomCharge. Allow it in app settings to see '
          'distances.',
    LocationProblem.unavailable =>
      "Couldn't find your location. Try again in a moment.",
  };

  bool get canOpenSettings =>
      problem == LocationProblem.serviceOff ||
      problem == LocationProblem.deniedForever;
}

abstract interface class LocationService {
  /// The phone's position, asking for permission when needed. Throws
  /// [LocationException].
  Future<GeoPoint> currentPosition();

  /// Opens the settings page that fixes [problem].
  Future<void> openSettings(LocationProblem problem);
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<GeoPoint> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationProblem.serviceOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        throw const LocationException(LocationProblem.denied);
      case LocationPermission.deniedForever:
        throw const LocationException(LocationProblem.deniedForever);
      case LocationPermission.whileInUse:
      case LocationPermission.always:
      case LocationPermission.unableToDetermine:
        break;
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: defaultTargetPlatform == TargetPlatform.android
            // The plain Android provider: Google's fused provider shows a
            // "Location Accuracy" prompt on every request, even after a no.
            ? AndroidSettings(
                accuracy: LocationAccuracy.medium,
                timeLimit: const Duration(seconds: 15),
                forceLocationManager: true,
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.medium,
                timeLimit: Duration(seconds: 15),
              ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return GeoPoint(last.latitude, last.longitude);
      throw const LocationException(LocationProblem.unavailable);
    }
  }

  @override
  Future<void> openSettings(LocationProblem problem) async {
    if (problem == LocationProblem.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}

/// Straight-line distance in kilometres.
double distanceKm(GeoPoint a, GeoPoint b) {
  const earthRadiusKm = 6371.0;
  double toRadians(double degrees) => degrees * math.pi / 180;
  final dLat = toRadians(b.latitude - a.latitude);
  final dLng = toRadians(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(toRadians(a.latitude)) *
          math.cos(toRadians(b.latitude)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(h)));
}

/// "850 m", "3.2 km" or "42 km".
String formatDistance(double km) {
  if (km < 1) return '${(km * 1000 / 10).round() * 10} m';
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}
