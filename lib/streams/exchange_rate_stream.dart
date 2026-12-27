import 'dart:async';

import '../models/exchange_rate.dart';
import '../services/currency_service.dart';

/// Потік біржового курсу з оновленням кожні 2 с.
/// Значні зміни (>0.5%) відбираються через where, відсоток — через map.
class ExchangeRateStream {
  ExchangeRateStream(this._service) {
    _controller = StreamController<ExchangeRate>.broadcast(
      onListen: _start,
      onCancel: _stop,
    );

    _significantChanges = _controller.stream
        .map((rate) => rate)
        .where(_isSignificantChange);
  }

  final CurrencyService _service;
  late final StreamController<ExchangeRate> _controller;
  late final Stream<ExchangeRate> _significantChanges;

  Timer? _timer;
  ExchangeRate? _last;

  Stream<ExchangeRate> get stream => _controller.stream;

  Stream<ExchangeRate> get significantChanges => _significantChanges;

  bool get isRunning => _timer != null;

  void _start() {
    if (_timer != null) return;
    _emit();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _emit());
  }

  Future<void> _emit() async {
    try {
      final base = _last?.value ??
          await _service.fetchExchangeRate().then((r) => r.value);
      final next = ExchangeRate(
        value: _service.nextExchangeValue(base!),
        timestamp: DateTime.now(),
      );
      _last = next;
      if (!_controller.isClosed) {
        _controller.add(next);
      }
    } catch (e) {
      if (!_controller.isClosed) {
        _controller.addError(e);
      }
    }
  }

  bool _isSignificantChange(ExchangeRate rate) {
    final prev = _last;
    if (prev == null) return false;
    return rate.percentChangeFrom(prev).abs() >= 0.5;
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> dispose() async {
    _stop();
    await _controller.close();
  }
}
