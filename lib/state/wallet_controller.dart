import 'package:flutter/foundation.dart';

import '../models/wallet_transaction.dart';
import '../services/wallet_service.dart';

/// Shared wallet balance and history for every screen. Amounts are in sen.
class WalletController extends ChangeNotifier {
  WalletController(this._service);

  final WalletService _service;

  int? _balanceSen;
  bool _hasError = false;
  List<WalletTransaction>? _history;
  bool _historyError = false;
  bool _disposed = false;

  /// Null until the balance has loaded.
  int? get balanceSen => _balanceSen;
  bool get isLoading => _balanceSen == null && !_hasError;
  bool get hasError => _hasError;
  bool get isSample => _service.isSample;

  /// Null until the history has loaded (or when it failed).
  List<WalletTransaction>? get history => _history;
  bool get historyHasError => _historyError;

  Future<void> load() async {
    _hasError = false;
    _notify();
    try {
      _set(await _service.loadBalanceSen());
    } catch (_) {
      _hasError = true;
      _notify();
    }
  }

  /// Loads the history. Failures show in [historyHasError], never throw.
  Future<void> loadHistory() async {
    _historyError = false;
    _notify();
    try {
      _history = await _service.loadHistory();
    } catch (_) {
      _historyError = true;
    }
    _notify();
  }

  bool canAfford(int amountSen) =>
      _balanceSen != null && _balanceSen! >= amountSen;

  /// Throws when the service fails, for example with no connection.
  Future<void> topUp(int amountSen) async {
    if (amountSen <= 0) {
      throw ArgumentError.value(amountSen, 'amountSen', 'must be positive');
    }
    if (_balanceSen == null) {
      throw StateError('Wallet balance has not loaded.');
    }
    _set(await _service.topUp(amountSen));
    _refreshHistory();
  }

  /// Pays the unlock fee. Returns false, charging nothing, when the balance
  /// is too low. Throws when the service fails for another reason.
  Future<bool> pay(int amountSen) async {
    if (amountSen <= 0) {
      throw ArgumentError.value(amountSen, 'amountSen', 'must be positive');
    }
    if (!canAfford(amountSen)) return false;
    try {
      _set(await _service.payUnlockFee(amountSen));
      _refreshHistory();
      return true;
    } on InsufficientBalanceException {
      // The server's balance was lower than ours; show its number.
      await load();
      return false;
    }
  }

  /// Keeps an already-shown history list current after a change.
  void _refreshHistory() {
    if (_history != null || _historyError) loadHistory();
  }

  void _set(int balanceSen) {
    _balanceSen = balanceSen;
    _hasError = false;
    _notify();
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
