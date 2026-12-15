import '../models/station.dart';
import 'account_api.dart';

/// The signed-in account's favourite stations.
abstract interface class FavouritesService {
  /// Newest favourite first.
  Future<List<Station>> load();

  /// Saves or removes [station] (which must have an id) and returns the
  /// updated list.
  Future<List<Station>> set(Station station, {required bool favourite});
}

/// Favourites kept on the JomCharge server, so they follow the account to
/// another phone.
class ApiFavouritesService implements FavouritesService {
  ApiFavouritesService({
    required this._api,
    required this._token,
    required this._onSessionExpired,
  });

  final AccountApi _api;
  final String _token;
  final Future<void> Function() _onSessionExpired;

  @override
  Future<List<Station>> load() => _guard(() => _api.favourites(_token));

  @override
  Future<List<Station>> set(Station station, {required bool favourite}) =>
      _guard(
        () => _api.setFavourite(_token, station.id!, favourite: favourite),
      );

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AccountApiException catch (error) {
      if (error.isUnauthorized) await _onSessionExpired();
      rethrow;
    }
  }
}

/// Keeps favourites in memory, for tests and offline demos.
class InMemoryFavouritesService implements FavouritesService {
  InMemoryFavouritesService([List<Station> initial = const []])
    : _stations = [...initial];

  final List<Station> _stations;

  @override
  Future<List<Station>> load() async => List.unmodifiable(_stations);

  @override
  Future<List<Station>> set(Station station, {required bool favourite}) async {
    _stations.removeWhere((s) => s.id == station.id);
    if (favourite) _stations.insert(0, station);
    return List.unmodifiable(_stations);
  }
}
