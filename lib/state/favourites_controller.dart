import 'package:flutter/foundation.dart';

import '../models/station.dart';
import '../services/favourites_service.dart';

/// The account's saved stations, shared by Home, the map and station sheets.
class FavouritesController extends ChangeNotifier {
  FavouritesController(this._service);

  final FavouritesService _service;

  List<Station>? _stations;
  bool _hasError = false;
  final Set<int> _saving = {};
  bool _disposed = false;

  /// Null until loaded (or when loading failed).
  List<Station>? get stations => _stations;
  bool get hasError => _hasError;

  /// Only stations with a server id can be saved.
  bool canSave(Station station) => station.id != null;

  bool isFavourite(Station station) =>
      station.id != null &&
      (_stations?.any((s) => s.id == station.id) ?? false);

  /// True while [station]'s change is being saved.
  bool isSaving(Station station) => _saving.contains(station.id);

  /// Loads the list. Failures show in [hasError], never throw.
  Future<void> load() async {
    _hasError = false;
    _notify();
    try {
      _stations = await _service.load();
    } catch (_) {
      _hasError = true;
    }
    _notify();
  }

  /// Saves or removes [station]. The change shows at once and is undone if
  /// the server refuses; the error is rethrown so the caller can say so.
  Future<void> toggle(Station station) async {
    final id = station.id;
    if (id == null || _saving.contains(id)) return;
    final before = _stations ?? const <Station>[];
    final favourite = !isFavourite(station);
    _saving.add(id);
    _stations = favourite
        ? [station, ...before]
        : [
            for (final s in before)
              if (s.id != station.id) s,
          ];
    _notify();
    try {
      _stations = await _service.set(station, favourite: favourite);
      _hasError = false;
    } catch (_) {
      _stations = before;
      rethrow;
    } finally {
      _saving.remove(id);
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
