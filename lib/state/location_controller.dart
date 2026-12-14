import 'package:flutter/foundation.dart';

import '../models/station.dart';
import '../services/location_service.dart';

/// The phone's position, fetched only when the user asks for it.
class LocationController extends ChangeNotifier {
  LocationController(this._service);

  final LocationService _service;

  GeoPoint? _position;
  LocationException? _error;
  bool _locating = false;

  GeoPoint? get position => _position;
  LocationException? get error => _error;
  bool get isLocating => _locating;

  /// Asks for the position. Returns it, or null with [error] set.
  Future<GeoPoint?> locate() async {
    if (_locating) return _position;
    _locating = true;
    _error = null;
    notifyListeners();
    try {
      _position = await _service.currentPosition();
    } on LocationException catch (error) {
      _error = error;
    } catch (_) {
      _error = const LocationException(LocationProblem.unavailable);
    }
    _locating = false;
    notifyListeners();
    return _position;
  }

  Future<void> openSettings() async {
    final problem = _error?.problem;
    if (problem != null) await _service.openSettings(problem);
  }

  /// Straight-line distance to [station], or null without a position.
  double? distanceTo(Station station) {
    final here = _position;
    if (here == null) return null;
    return distanceKm(here, GeoPoint(station.latitude, station.longitude));
  }

  /// [stations] sorted nearest first. Unchanged without a position.
  List<Station> nearestFirst(List<Station> stations) {
    final here = _position;
    if (here == null) return stations;
    final withDistance = [
      for (final s in stations)
        (s, distanceKm(here, GeoPoint(s.latitude, s.longitude))),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final entry in withDistance) entry.$1];
  }
}
