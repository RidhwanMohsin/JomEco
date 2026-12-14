/// One change to the wallet balance. Amounts are in sen; negative is money
/// out.
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.kind,
    required this.amountSen,
    required this.balanceAfterSen,
    this.createdAt,
  });

  static const String topUpKind = 'top_up';
  static const String chargeKind = 'charge';

  final int id;
  final String kind;
  final int amountSen;
  final int balanceAfterSen;

  /// UTC time of the change, when known.
  final DateTime? createdAt;

  bool get isTopUp => kind == topUpKind;

  String get title => switch (kind) {
    topUpKind => 'Top-up',
    chargeKind => 'Charging unlock fee',
    _ => 'Wallet change',
  };

  /// Throws [FormatException] when required fields are missing.
  factory WalletTransaction.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Expected an object.');
    final id = json['id'];
    final kind = json['kind'];
    final amount = json['amount_sen'];
    final after = json['balance_after_sen'];
    if (id is! int || kind is! String || amount is! int || after is! int) {
      throw const FormatException('Malformed wallet transaction.');
    }
    final created = json['created_at'];
    return WalletTransaction(
      id: id,
      kind: kind,
      amountSen: amount,
      balanceAfterSen: after,
      createdAt: created is String ? DateTime.tryParse(created)?.toUtc() : null,
    );
  }
}
