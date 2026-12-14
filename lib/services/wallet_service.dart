import 'sample_service.dart';

/// Stores the wallet balance. Amounts are in sen.
abstract interface class WalletService implements DataSource {
  Future<int> loadBalanceSen();
  Future<void> saveBalanceSen(int balanceSen);
}

/// Keeps the balance in memory; it resets when the app restarts.
class InMemoryWalletService implements WalletService {
  InMemoryWalletService({this.initialBalanceSen = 2550});

  final int initialBalanceSen;
  late int _balanceSen = initialBalanceSen;

  @override
  bool get isSample => true;

  @override
  Future<int> loadBalanceSen() async => _balanceSen;

  @override
  Future<void> saveBalanceSen(int balanceSen) async {
    _balanceSen = balanceSen;
  }
}
