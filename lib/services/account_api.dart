import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/admin_overview.dart';
import '../models/app_user.dart';
import '../models/driver_reports.dart';
import '../models/station.dart';
import '../models/wallet_transaction.dart';
import 'station_api.dart';

/// A failed account or wallet request. [message] is safe to show the user.
class AccountApiException implements Exception {
  const AccountApiException(this.message, {this.statusCode});

  final String message;

  /// The HTTP status, or null when the server could not be reached.
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;
  bool get isInsufficientBalance => statusCode == 402;
  bool get isNetworkError => statusCode == null;

  @override
  String toString() => 'AccountApiException($statusCode): $message';
}

const String networkErrorMessage =
    "Couldn't reach JomCharge. Check your connection and try again.";

/// A signed-in session: the token to send and who it belongs to.
class Session {
  const Session({required this.token, required this.user});

  final String token;
  final AppUser user;
}

/// Talks to the JomCharge account and wallet endpoints.
class AccountApi {
  AccountApi({http.Client? client, Uri? baseEndpoint})
    : _client = client ?? http.Client(),
      _base = baseEndpoint;

  static const Duration timeout = Duration(seconds: 10);

  final http.Client _client;
  final Uri? _base;

  /// Endpoints sit next to get_stations.php on the same server.
  Uri _uri(String file) => (_base ?? resolveApiEndpoint()).resolve(file);

  Future<Session> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final body = await _send(
      'POST',
      'auth_register.php',
      body: {'name': name, 'email': email, 'password': password},
    );
    return _session(body);
  }

  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    final body = await _send(
      'POST',
      'auth_login.php',
      body: {'email': email, 'password': password},
    );
    return _session(body);
  }

  /// Ends this device's session on the server.
  Future<void> signOut(String token) =>
      _send('POST', 'auth_logout.php', token: token);

  Future<AppUser> me(String token) async {
    final body = await _send('GET', 'me.php', token: token);
    return AppUser.fromJson(_object(body['user']));
  }

  Future<int> walletBalance(String token) async =>
      _balance(await _send('GET', 'wallet.php', token: token));

  Future<int> topUp(String token, int amountSen) async => _balance(
    await _send(
      'POST',
      'wallet_top_up.php',
      token: token,
      body: {'amount_sen': amountSen},
    ),
  );

  /// The newest wallet changes, newest first.
  Future<List<WalletTransaction>> walletHistory(String token) async {
    final body = await _send('GET', 'wallet_history.php', token: token);
    final list = body['transactions'];
    if (list is! List) {
      throw const AccountApiException('Something went wrong. Try again.');
    }
    try {
      return list.map(WalletTransaction.fromJson).toList(growable: false);
    } on FormatException {
      throw const AccountApiException('Something went wrong. Try again.');
    }
  }

  /// Pays the connector unlock fee. The server decides the fee.
  Future<int> startCharging(String token) async =>
      _balance(await _send('POST', 'charging_start.php', token: token));

  /// Sets a new password. Other devices are signed out; this one stays in.
  Future<void> changePassword(
    String token, {
    required String currentPassword,
    required String newPassword,
  }) => _send(
    'POST',
    'account_password.php',
    token: token,
    body: {'current_password': currentPassword, 'new_password': newPassword},
  );

  /// Deletes the account and everything stored with it. Cannot be undone.
  Future<void> deleteAccount(String token, {required String password}) => _send(
    'POST',
    'account_delete.php',
    token: token,
    body: {'password': password},
  );

  /// The account's favourite stations, newest favourite first.
  Future<List<Station>> favourites(String token) async =>
      _stations(await _send('GET', 'favourites.php', token: token));

  /// Saves or removes a favourite and returns the updated list.
  Future<List<Station>> setFavourite(
    String token,
    int stationId, {
    required bool favourite,
  }) async => _stations(
    await _send(
      'POST',
      'favourites.php',
      token: token,
      body: {'station_id': stationId, 'favourite': favourite},
    ),
  );

  /// Records whether charging worked at [stationId] and returns the
  /// station's updated report counts. Replaces this account's last report.
  Future<DriverReports> reportStation(
    String token,
    int stationId,
    ReportOutcome outcome,
  ) async {
    final body = await _send(
      'POST',
      'station_report.php',
      token: token,
      body: {'station_id': stationId, 'outcome': outcome.apiValue},
    );
    return DriverReports.tryParse(body['driver_reports']);
  }

  /// Admin only: totals, recent driver reports and hand-set statuses.
  Future<AdminOverview> adminOverview(String token) async {
    final body = await _send('GET', 'admin_overview.php', token: token);
    try {
      return AdminOverview.fromJson(body);
    } on FormatException {
      throw const AccountApiException('Something went wrong. Try again.');
    }
  }

  /// Admin only: sets a station's status by hand, or with null goes back
  /// to Open Charge Map's. Returns the status the app now shows.
  Future<String> adminSetStatus(
    String token,
    int stationId,
    AdminStatus? status,
  ) async {
    final body = await _send(
      'POST',
      'admin_station_status.php',
      token: token,
      body: {'station_id': stationId, 'status': status?.apiValue},
    );
    final shown = body['status'];
    if (shown is! String || shown.isEmpty) {
      throw const AccountApiException('Something went wrong. Try again.');
    }
    return shown;
  }

  /// Admin only: removes one driver's report for a station.
  Future<void> adminDeleteReport(String token, int stationId, int userId) =>
      _send(
        'POST',
        'admin_report_delete.php',
        token: token,
        body: {'station_id': stationId, 'user_id': userId},
      );

  List<Station> _stations(Map<String, dynamic> body) {
    try {
      return parseStations(body['stations']);
    } on FormatException {
      throw const AccountApiException('Something went wrong. Try again.');
    }
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String file, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final request = http.Request(method, _uri(file))
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(timeout),
      ).timeout(timeout);
    } on TimeoutException {
      throw const AccountApiException(networkErrorMessage);
    } on http.ClientException {
      throw const AccountApiException(networkErrorMessage);
    }

    if (response.statusCode == 204 || response.body.trim().isEmpty) {
      if (response.statusCode >= 400) {
        throw AccountApiException(
          'Something went wrong. Try again.',
          statusCode: response.statusCode,
        );
      }
      return const {};
    }

    Map<String, dynamic> data;
    try {
      data = _object(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      throw AccountApiException(
        'Something went wrong. Try again.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode >= 400) {
      final error = data['error'];
      throw AccountApiException(
        error is String && error.isNotEmpty
            ? error
            : 'Something went wrong. Try again.',
        statusCode: response.statusCode,
      );
    }
    return data;
  }

  Session _session(Map<String, dynamic> body) {
    final token = body['token'];
    if (token is! String || token.isEmpty) {
      throw const AccountApiException('Something went wrong. Try again.');
    }
    return Session(token: token, user: AppUser.fromJson(_object(body['user'])));
  }

  int _balance(Map<String, dynamic> body) {
    final balance = body['balance_sen'];
    if (balance is! int || balance < 0) {
      throw const AccountApiException('Something went wrong. Try again.');
    }
    return balance;
  }

  static Map<String, dynamic> _object(Object? value) {
    if (value is Map<String, dynamic>) return value;
    throw const FormatException('Expected a JSON object.');
  }
}
