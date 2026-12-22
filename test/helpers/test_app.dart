import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jomcharge/app.dart';
import 'package:jomcharge/screens/home_shell.dart';
import 'package:jomcharge/services/favourites_service.dart';
import 'package:jomcharge/services/station_report_service.dart';
import 'package:jomcharge/services/account_api.dart';
import 'package:jomcharge/services/air_quality_service.dart';
import 'package:jomcharge/services/app_services.dart';
import 'package:jomcharge/services/charging_service.dart';
import 'package:jomcharge/services/grid_service.dart';
import 'package:jomcharge/services/station_api.dart';
import 'package:jomcharge/services/directions_service.dart';
import 'package:jomcharge/services/location_service.dart';
import 'package:jomcharge/services/token_store.dart';
import 'package:jomcharge/services/vehicle_service.dart';
import 'package:jomcharge/services/wallet_service.dart';
import 'package:jomcharge/state/auth_controller.dart';
import 'package:jomcharge/state/wallet_controller.dart';
import 'package:provider/provider.dart';

const twoStationsJson =
    '[{"id":"1","name":"Lotus\'s Parit Raja","latitude":"1.85",'
    '"longitude":"103.08","status":"Operational"},'
    '{"id":"2","name":"Mersing Harbour Centre","latitude":"2.43",'
    '"longitude":"103.84","status":"Operational",'
    '"address_line1":"Jalan Abu Bakar","address_line2":null,'
    '"town":"Mersing","state":"Johor","postcode":"86800",'
    '"operator":"ChargeSini","usage_type":"Public - Pay At Location",'
    '"usage_cost":"RM1.20/kWh","number_of_points":2,"max_power_kw":60.0,'
    '"connectors":[{"type":"CCS (Type 2)","current_type":"DC",'
    '"power_kw":60.0,"quantity":1,"status":"Operational"},'
    '{"type":"Type 2 (Socket Only)","current_type":"AC","power_kw":22.0,'
    '"quantity":2,"status":null}],'
    '"status_updated_at":"2026-09-10T03:51:00Z"}]';

/// Near Mersing Harbour Centre (about 1 km away).
const nearMersing = GeoPoint(2.439, 103.84);

http.Response okStations([String body = twoStationsJson]) =>
    http.Response(body, 200);

http.Response serverError() =>
    http.Response('{"error":"Could not load stations."}', 500);

/// Serves queued responses in order; the last one repeats. No real network.
class FakeBackend {
  FakeBackend(this._responses);

  final List<http.Response> _responses;
  int requests = 0;
  bool offline = false;

  StationApi get api => StationApi(
    client: MockClient((_) async {
      if (offline) throw http.ClientException('offline');
      final index = requests < _responses.length
          ? requests
          : _responses.length - 1;
      requests++;
      return _responses[index];
    }),
    endpoint: Uri.parse('https://api.test/get_stations.php'),
  );
}

const testEmail = 'aina@example.com';
const testPassword = 'charge-123';
const testToken = 'test-token-aina-0000000000000000000000';

/// An in-memory JomEco account server that answers like the PHP one.
/// No real network.
class FakeAccountServer {
  FakeAccountServer() {
    _users[testEmail] = _FakeUser(1, 'Aina Rahman', testEmail, testPassword);
    _balances[1] = 2550;
    tokens[testToken] = 1;
  }

  final Map<String, _FakeUser> _users = {};
  final Map<int, int> _balances = {};
  final Map<String, int> tokens = {};
  final List<FakeTransaction> history = [];

  /// Saved station ids per user id, newest first.
  final Map<int, List<int>> favourites = {};

  /// When true, saving or removing a favourite fails with a server error.
  bool failFavourites = false;

  /// Driver reports by (user id, station id).
  final Map<(int, int), String> reports = {};

  /// When true, sending a driver report fails with a server error.
  bool failReports = false;

  /// Hand-set station statuses by station id.
  final Map<int, String> overrides = {};

  void makeAdmin(String email) => _users[email]!.isAdmin = true;

  void revokeAdmin(String email) => _users[email]!.isAdmin = false;

  /// Stations the favourites endpoint can return, by id.
  final Map<int, Object?> _stationsById = {
    for (final s in jsonDecode(twoStationsJson) as List)
      int.parse((s as Map)['id'] as String): s,
  };

  bool hasUser(String email) => _users.containsKey(email);

  String passwordOf(String email) => _users[email]!.password;

  void _record(int userId, String kind, int amountSen) => history.add(
    FakeTransaction(
      userId: userId,
      id: history.length + 1,
      kind: kind,
      amountSen: amountSen,
      balanceAfterSen: _balances[userId]!,
      // 2 pm Malaysia time on 15 Dec 2026, a minute apart.
      createdAt: DateTime.utc(2026, 12, 15, 6, history.length),
    ),
  );

  /// When true, every request fails as if the phone were offline.
  bool offline = false;
  final List<String> calls = [];

  void setBalance(int sen, {String email = testEmail}) =>
      _balances[_users[email]!.id] = sen;

  int balanceOf(String email) => _balances[_users[email]!.id]!;

  AccountApi get api => AccountApi(
    client: MockClient(_handle),
    baseEndpoint: Uri.parse('https://api.test/get_stations.php'),
  );

  Future<http.Response> _handle(http.Request request) async {
    final file = request.url.pathSegments.last;
    calls.add(file);
    if (offline) throw http.ClientException('offline');

    final body = request.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    final auth = request.headers['Authorization'];
    final userId = auth == null
        ? null
        : tokens[auth.replaceFirst('Bearer ', '')];
    final user = userId == null
        ? null
        : _users.values.firstWhere((u) => u.id == userId);

    http.Response json(int status, Object data) =>
        http.Response(jsonEncode(data), status);
    http.Response error(int status, String message) =>
        json(status, {'error': message});
    String issue(_FakeUser u) {
      final token = 'token-${u.id}-${tokens.length}-0000000000000000';
      tokens[token] = u.id;
      return token;
    }

    switch (file) {
      case 'auth_register.php':
        final email = (body['email'] as String).toLowerCase();
        if (_users.containsKey(email)) {
          return error(
            409,
            'An account with this email already exists. Sign in instead.',
          );
        }
        final created = _FakeUser(
          _users.length + 1,
          body['name'] as String,
          email,
          body['password'] as String,
        );
        _users[email] = created;
        _balances[created.id] = 0;
        return json(201, {'token': issue(created), 'user': created.toJson()});
      case 'auth_login.php':
        final found = _users[(body['email'] as String).toLowerCase()];
        if (found == null || found.password != body['password']) {
          return error(401, 'Email or password is incorrect.');
        }
        return json(200, {'token': issue(found), 'user': found.toJson()});
      case 'auth_logout.php':
        tokens.remove(auth?.replaceFirst('Bearer ', ''));
        return http.Response('', 204);
    }

    if (user == null) {
      return error(401, 'Your session has ended. Sign in again.');
    }
    List<Object?> savedJson() => [
      for (final id in favourites[user.id] ?? const <int>[]) _stationsById[id],
    ];
    switch (file) {
      case 'admin_overview.php':
      case 'admin_station_status.php':
      case 'admin_report_delete.php':
        if (!user.isAdmin) {
          return error(403, 'Only JomEco admins can do this.');
        }
        return _admin(file, body, json, error);
      case 'station_report.php':
        if (failReports) return error(500, 'Something went wrong.');
        final id = body['station_id'] as int;
        if (!_stationsById.containsKey(id)) {
          return error(404, 'That station is no longer listed.');
        }
        reports[(user.id, id)] = body['outcome'] as String;
        final outcomes = [
          for (final entry in reports.entries)
            if (entry.key.$2 == id) entry.value,
        ];
        return json(200, {
          'driver_reports': {
            'working': outcomes.where((o) => o == 'working').length,
            'not_working': outcomes.where((o) => o == 'not_working').length,
            'last_outcome': body['outcome'],
            'last_reported_at': '2026-12-15T06:00:00Z',
          },
        });
      case 'favourites.php':
        if (request.method == 'POST') {
          if (failFavourites) return error(500, 'Something went wrong.');
          final id = body['station_id'] as int;
          if (!_stationsById.containsKey(id)) {
            return error(404, 'That station is no longer listed.');
          }
          final list = favourites.putIfAbsent(user.id, () => [])..remove(id);
          if (body['favourite'] == true) list.insert(0, id);
        }
        return json(200, {'stations': savedJson()});
      case 'account_password.php':
        if (body['current_password'] != user.password) {
          return error(403, 'Your current password is incorrect.');
        }
        user.password = body['new_password'] as String;
        final current = auth!.replaceFirst('Bearer ', '');
        tokens.removeWhere((t, id) => id == user.id && t != current);
        return http.Response('', 204);
      case 'account_delete.php':
        if (body['password'] != user.password) {
          return error(403, 'Your current password is incorrect.');
        }
        _users.remove(user.email);
        _balances.remove(user.id);
        favourites.remove(user.id);
        history.removeWhere((entry) => entry.userId == user.id);
        tokens.removeWhere((_, id) => id == user.id);
        return http.Response('', 204);
      case 'me.php':
        return json(200, {'user': user.toJson()});
      case 'wallet.php':
        return json(200, {'balance_sen': _balances[user.id]});
      case 'wallet_history.php':
        return json(200, {
          'transactions': [
            for (final entry in history.reversed)
              if (entry.userId == user.id) entry.toJson(),
          ],
        });
      case 'wallet_top_up.php':
        _balances[user.id] = _balances[user.id]! + (body['amount_sen'] as int);
        _record(user.id, 'top_up', body['amount_sen'] as int);
        return json(200, {'balance_sen': _balances[user.id]});
      case 'charging_start.php':
        if (_balances[user.id]! < 500) {
          return error(402, 'Your balance is too low.');
        }
        _balances[user.id] = _balances[user.id]! - 500;
        _record(user.id, 'charge', -500);
        return json(200, {
          'balance_sen': _balances[user.id],
          'charged_sen': 500,
        });
    }
    return error(404, 'Not found.');
  }

  http.Response _admin(
    String file,
    Map<String, dynamic> body,
    http.Response Function(int, Object) json,
    http.Response Function(int, String) error,
  ) {
    switch (file) {
      case 'admin_station_status.php':
        final id = body['station_id'] as int;
        if (!_stationsById.containsKey(id)) {
          return error(404, 'That station is no longer listed.');
        }
        final status = body['status'] as String?;
        if (status == null) {
          overrides.remove(id);
        } else {
          overrides[id] = status;
        }
        return json(200, {
          'station_id': id,
          'status': status ?? (_stationsById[id] as Map)['status'],
        });
      case 'admin_report_delete.php':
        reports.remove((body['user_id'] as int, body['station_id'] as int));
        return http.Response('', 204);
    }
    String nameOf(int id) => '${(_stationsById[id] as Map)['name']}';
    return json(200, {
      'totals': {
        'users': _users.length,
        'stations': _stationsById.length,
        'reports_30_days': reports.length,
        'problem_reports_30_days': reports.values
            .where((o) => o == 'not_working')
            .length,
      },
      'reports': [
        for (final MapEntry(key: (userId, stationId), value: outcome)
            in reports.entries)
          {
            'station_id': stationId,
            'station_name': nameOf(stationId),
            'user_id': userId,
            'reporter_name': _users.values
                .firstWhere((u) => u.id == userId)
                .name,
            'outcome': outcome,
            'reported_at': '2026-12-15T05:00:00Z',
          },
      ],
      'overrides': [
        for (final MapEntry(key: id, value: status) in overrides.entries)
          {
            'station_id': id,
            'station_name': nameOf(id),
            'status': status,
            'source_status': (_stationsById[id] as Map)['status'],
          },
      ],
    });
  }
}

class FakeTransaction {
  const FakeTransaction({
    required this.userId,
    required this.id,
    required this.kind,
    required this.amountSen,
    required this.balanceAfterSen,
    required this.createdAt,
  });

  final int userId;
  final int id;
  final String kind;
  final int amountSen;
  final int balanceAfterSen;
  final DateTime createdAt;

  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind,
    'amount_sen': amountSen,
    'balance_after_sen': balanceAfterSen,
    'created_at': createdAt.toIso8601String(),
  };
}

/// A phone position that tests control. With neither [position] nor
/// [problem] set, the phone cannot get a fix.
class FakeLocationService implements LocationService {
  FakeLocationService({this.position, this.problem});

  GeoPoint? position;
  LocationProblem? problem;
  int requests = 0;
  final List<LocationProblem> settingsOpened = [];

  @override
  Future<GeoPoint> currentPosition() async {
    requests++;
    if (problem != null) throw LocationException(problem!);
    if (position == null) {
      throw const LocationException(LocationProblem.unavailable);
    }
    return position!;
  }

  @override
  Future<void> openSettings(LocationProblem problem) async =>
      settingsOpened.add(problem);
}

/// Records which app and point directions were opened with.
class FakeDirectionsService implements DirectionsService {
  FakeDirectionsService({
    this.apps = const [NavigationApp.waze, NavigationApp.googleMaps],
    this.opens = true,
  });

  final List<NavigationApp> apps;
  final bool opens;
  final List<(NavigationApp, double, double)> opened = [];

  @override
  Future<List<NavigationApp>> availableApps() async => apps;

  @override
  Future<bool> open(
    NavigationApp app,
    double latitude,
    double longitude,
  ) async {
    opened.add((app, latitude, longitude));
    return opens;
  }
}

class _FakeUser {
  _FakeUser(this.id, this.name, this.email, this.password);

  final int id;
  final String name;
  final String email;
  String password;
  bool isAdmin = false;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'is_admin': isAdmin,
  };
}

/// Sample services with no artificial delay, and a fixed clock (2 pm).
AppServices testServices(
  FakeBackend backend,
  FakeAccountServer accounts, {
  FakeLocationService? location,
  FakeDirectionsService? directions,
  VehicleService? vehicle,
}) {
  final accountApi = accounts.api;
  return AppServices(
    stationApi: backend.api,
    accountApi: accountApi,
    vehicle: vehicle ?? const SampleVehicleService(delay: Duration.zero),
    airQuality: const SampleAirQualityService(delay: Duration.zero),
    grid: const SampleGridService(delay: Duration.zero),
    charging: const SampleChargingService(delay: Duration.zero),
    location: location ?? FakeLocationService(),
    directions: directions ?? FakeDirectionsService(),
    walletFor: (auth) => ApiWalletService(
      api: accountApi,
      token: auth.token!,
      onSessionExpired: auth.sessionExpired,
    ),
    favouritesFor: (auth) => ApiFavouritesService(
      api: accountApi,
      token: auth.token!,
      onSessionExpired: auth.sessionExpired,
    ),
    reportsFor: (auth) => ApiStationReportService(
      api: accountApi,
      token: auth.token!,
      onSessionExpired: auth.sessionExpired,
    ),
    clock: () => DateTime(2026, 12, 15, 14),
  );
}

/// Pumps the whole app signed in as Aina and waits for data to load.
/// Returns the signed-in wallet.
Future<WalletController> pumpApp(
  WidgetTester tester, {
  FakeBackend? backend,
  FakeAccountServer? accounts,
  FakeLocationService? location,
  FakeDirectionsService? directions,
  VehicleService? vehicle,
  int balanceSen = 2550,
}) async {
  final server = accounts ?? FakeAccountServer();
  server.setBalance(balanceSen);
  await pumpAppWithToken(
    tester,
    token: testToken,
    backend: backend,
    accounts: server,
    location: location,
    directions: directions,
    vehicle: vehicle,
  );
  return tester.element(find.byType(HomeShell)).read<WalletController>();
}

/// Pumps the whole app with [token] saved (null = signed out).
Future<AuthController> pumpAppWithToken(
  WidgetTester tester, {
  required String? token,
  FakeBackend? backend,
  FakeAccountServer? accounts,
  FakeLocationService? location,
  FakeDirectionsService? directions,
  VehicleService? vehicle,
}) async {
  final server = accounts ?? FakeAccountServer();
  final services = testServices(
    backend ?? FakeBackend([okStations()]),
    server,
    location: location,
    directions: directions,
    vehicle: vehicle,
  );
  final auth = AuthController(
    api: services.accountApi,
    tokens: MemoryTokenStore(token),
  );
  await tester.pumpWidget(JomEcoApp(services: services, auth: auth));
  await auth.restore();
  await settle(tester);
  return auth;
}

/// Lets futures and short animations finish without waiting on the
/// 30-second refresh timer.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await settle(tester);
}

/// The text shown inside the widget with [key], including rich text.
String textOf(WidgetTester tester, Key key) {
  final finder = find.descendant(
    of: find.byKey(key),
    matching: find.byWidgetPredicate((w) => w is Text || w is RichText),
    matchRoot: true,
  );
  final widget = tester.widget(finder.first);
  if (widget is Text) return widget.data ?? widget.textSpan!.toPlainText();
  return (widget as RichText).text.toPlainText();
}

/// Single-station map markers (not clusters).
final Finder stationMarkers = find.byWidgetPredicate(
  (widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('station-marker-'),
);

/// Scrolls the visible tab's list (not a hidden tab's) until [finder] shows.
Future<void> scrollTo(WidgetTester tester, Finder finder, Type screen) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(of: find.byType(screen), matching: find.byType(Scrollable))
        .first,
  );
  await settle(tester);
}
