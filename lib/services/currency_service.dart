import 'dart:async';
import 'dart:math';

import '../models/bank_rate.dart';
import '../models/exchange_rate.dart';
import 'fake_api.dart';

/// Сервіс, що імітує отримання курсів трьох банків та біржового курсу.
class CurrencyService {
  CurrencyService({
    FakeApi? api,
    this.bankNames = const ['ПриватБанк', 'Ощадбанк', 'Монобанк'],
  }) : _api = api ?? FakeApi(failureRate: 0.5);

  final FakeApi _api;
  final List<String> bankNames;
  final Random _random = Random();

  /// Один банк із до 3 повторних спроб та експоненційною затримкою.
  Future<BankRate> fetchBankRate(String bankName) async {
    const maxAttempts = 3;
    int attempt = 0;

    while (true) {
      attempt++;
      try {
        return await _api
            .request<BankRate>(
              () => BankRate(
                bankName: bankName,
                buy: _randomUsd(base: 41.0),
                sell: _randomUsd(base: 41.6),
                timestamp: DateTime.now(),
              ),
              delayMs: 500 + _random.nextInt(700),
            )
            .timeout(const Duration(seconds: 2));
      } catch (e) {
        if (attempt >= maxAttempts) {
          throw StateError('$bankName: не вдалося отримати курс ($e)');
        }
        await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
      }
    }
  }

  /// Паралельне завантаження курсів усіх банків.
  /// Помилка одного банку не скасовує результати інших.
      Future<Map<String, BankRate>> fetchAllBankRates() async {
    final futures = <Future<MapEntry<String, BankRate?>>>[
      for (final name in bankNames)
        fetchBankRate(name)
            .then<MapEntry<String, BankRate?>>((r) => MapEntry(name, r))
            .catchError((_) => MapEntry(name, null)),
    ];

    final results = await Future.wait(futures);
    return {
      for (final e in results)
        if (e.value != null) e.key: e.value!,
    };
  }

  /// «Найшвидше джерело» — хто з банків відповів першим.
  Future<BankRate> fetchFastestBankRate() async {
    final futures = <Future<BankRate>>[
      for (final name in bankNames) fetchBankRate(name),
    ];

    return Future.any(futures);
  }

  /// Початкове значення біржового курсу.
  Future<ExchangeRate> fetchExchangeRate() async {
    return _api.request<ExchangeRate>(
      () => ExchangeRate(
        value: 41.3 + _random.nextDouble() * 0.4,
        timestamp: DateTime.now(),
      ),
      delayMs: 400,
    );
  }

  /// Одне оновлення біржового курсу (для потоку).
  double nextExchangeValue(double previous) {
    final delta = (_random.nextDouble() - 0.5) * 2 * 0.012 * previous;
    return double.parse((previous + delta).toStringAsFixed(4));
  }

  double _randomUsd({required double base}) {
    final v = base + (_random.nextDouble() - 0.5) * 0.6;
    return double.parse(v.toStringAsFixed(2));
  }
}
