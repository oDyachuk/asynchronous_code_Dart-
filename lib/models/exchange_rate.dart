/// Біржовий курс у реальному часі.
class ExchangeRate {
  const ExchangeRate({
    required this.value,
    required this.timestamp,
  });

  final double value;
  final DateTime timestamp;

  double percentChangeFrom(ExchangeRate? previous) {
    if (previous == null || previous.value == 0) return 0;
    return ((value - previous.value) / previous.value) * 100;
  }
}
