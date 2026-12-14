import '../models/wallet_transaction.dart';
import 'account_api.dart';
import 'sample_service.dart';

/// The balance is too low for a payment. Nothing was charged.
class InsufficientBalanceException implements Exception {
  const InsufficientBalanceException();
}

/// A wallet whose balance is owned by the service. Amounts are in sen.
///
/// Every method returns the balance after the change, so the app shows the
/// service's number, not its own arithmetic.
abstract interface class WalletService implements DataSource {
  Future<int> loadBalanceSen();

  Future<int> topUp(int amountSen);

  /// Pays the connector unlock fee. Throws [InsufficientBalanceException]
  /// when the balance is too low.
  Future<int> payUnlockFee(int feeSen);

  /// The newest balance changes, newest first.
  Future<List<WalletTransaction>> loadHistory();
}

/// Per-account wallet on the JomCharge server. The money is sample money:
/// no real payment is taken.
class ApiWalletService implements WalletService {
  ApiWalletService({
    required this._api,
    required this._token,
    required this._onSessionExpired,
  });

  final AccountApi _api;
  final String _token;
  final Future<void> Function() _onSessionExpired;

  @override
  bool get isSample => true;

  @override
  Future<int> loadBalanceSen() => _guard(() => _api.walletBalance(_token));

  @override
  Future<int> topUp(int amountSen) =>
      _guard(() => _api.topUp(_token, amountSen));

  /// The server sets the fee; [feeSen] is what the app showed the user.
  @override
  Future<int> payUnlockFee(int feeSen) =>
      _guard(() => _api.startCharging(_token));

  @override
  Future<List<WalletTransaction>> loadHistory() =>
      _guard(() => _api.walletHistory(_token));

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AccountApiException catch (error) {
      if (error.isInsufficientBalance) {
        throw const InsufficientBalanceException();
      }
      if (error.isUnauthorized) await _onSessionExpired();
      rethrow;
    }
  }
}

/// Keeps the balance in memory; it resets when the app restarts. For tests
/// and offline demos.
class InMemoryWalletService implements WalletService {
  InMemoryWalletService({this.initialBalanceSen = 2550});

  final int initialBalanceSen;
  late int _balanceSen = initialBalanceSen;
  final List<WalletTransaction> _history = [];

  @override
  bool get isSample => true;

  @override
  Future<int> loadBalanceSen() async => _balanceSen;

  @override
  Future<int> topUp(int amountSen) async =>
      _record(WalletTransaction.topUpKind, amountSen);

  @override
  Future<int> payUnlockFee(int feeSen) async {
    if (_balanceSen < feeSen) throw const InsufficientBalanceException();
    return _record(WalletTransaction.chargeKind, -feeSen);
  }

  @override
  Future<List<WalletTransaction>> loadHistory() async =>
      _history.reversed.toList(growable: false);

  int _record(String kind, int amountSen) {
    _balanceSen += amountSen;
    _history.add(
      WalletTransaction(
        id: _history.length + 1,
        kind: kind,
        amountSen: amountSen,
        balanceAfterSen: _balanceSen,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    return _balanceSen;
  }
}
