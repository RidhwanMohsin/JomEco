import 'package:flutter/foundation.dart';

import '../services/wallet_service.dart';

/// Shared wallet balance for every screen. Amounts are in sen.
class WalletController extends ChangeNotifier {
  WalletController(this._service);

  final WalletService _service;

  int? _balanceSen;
  bool _hasError = false;

  /// Null until the balance has loaded.
  int? get balanceSen => _balanceSen;
  bool get isLoading => _balanceSen == null && !_hasError;
  bool get hasError => _hasError;
  bool get isSample => _service.isSample;

  Future<void> load() async {
    _hasError = false;
    notifyListeners();
    try {
      _balanceSen = await _service.loadBalanceSen();
    } catch (_) {
      _hasError = true;
    }
    notifyListeners();
  }

  bool canAfford(int amountSen) =>
      _balanceSen != null && _balanceSen! >= amountSen;

  Future<void> topUp(int amountSen) async {
    if (amountSen <= 0) {
      throw ArgumentError.value(amountSen, 'amountSen', 'must be positive');
    }
    final current = _balanceSen;
    if (current == null) throw StateError('Wallet balance has not loaded.');
    await _service.saveBalanceSen(current + amountSen);
    _balanceSen = current + amountSen;
    notifyListeners();
  }

  /// Deducts [amountSen]. Returns false, changing nothing, when the
  /// balance is too low.
  Future<bool> pay(int amountSen) async {
    if (amountSen <= 0) {
      throw ArgumentError.value(amountSen, 'amountSen', 'must be positive');
    }
    final current = _balanceSen;
    if (current == null || current < amountSen) return false;
    await _service.saveBalanceSen(current - amountSen);
    _balanceSen = current - amountSen;
    notifyListeners();
    return true;
  }
}
