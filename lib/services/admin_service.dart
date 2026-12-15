import '../models/admin_overview.dart';
import '../state/auth_controller.dart';
import 'account_api.dart';

/// Admin requests as the signed-in account. The server refuses them (403)
/// for anyone who is not an admin.
class AdminService {
  AdminService(this._api, this._auth);

  final AccountApi _api;
  final AuthController _auth;

  Future<AdminOverview> overview() =>
      _guard((token) => _api.adminOverview(token));

  /// Returns the status the app now shows for the station.
  Future<String> setStatus(int stationId, AdminStatus? status) =>
      _guard((token) => _api.adminSetStatus(token, stationId, status));

  Future<void> deleteReport(int stationId, int userId) =>
      _guard((token) => _api.adminDeleteReport(token, stationId, userId));

  Future<T> _guard<T>(Future<T> Function(String token) call) async {
    final token = _auth.token;
    if (token == null) {
      throw const AccountApiException('Sign in to continue.', statusCode: 401);
    }
    try {
      return await call(token);
    } on AccountApiException catch (error) {
      if (error.isUnauthorized) await _auth.sessionExpired();
      rethrow;
    }
  }
}
