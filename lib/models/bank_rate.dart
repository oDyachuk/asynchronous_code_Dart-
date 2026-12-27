/// Курс одного банку: купівля та продаж.
class BankRate {
  const BankRate({
    required this.bankName,
    required this.buy,
    required this.sell,
    required this.timestamp,
  });

  final String bankName;
  final double buy;
  final double sell;
  final DateTime timestamp;

  double percentChangeFrom(BankRate? previous) {
    if (previous == null || previous.buy == 0) return 0;
    return ((buy - previous.buy) / previous.buy) * 100;
  }

  @override
  String toString() =>
      'BankRate($bankName, buy: $buy, sell: $sell, ts: $timestamp)';
}
