import 'dart:async';

import 'package:flutter/material.dart';

import '../models/bank_rate.dart';
import '../models/exchange_rate.dart';
import '../services/currency_service.dart';
import '../streams/exchange_rate_stream.dart';

class CurrencyScreen extends StatefulWidget {
  const CurrencyScreen({super.key, CurrencyService? service})
      : _service = service;

  final CurrencyService? _service;

  @override
  State<CurrencyScreen> createState() => _CurrencyScreenState();
}

class _CurrencyScreenState extends State<CurrencyScreen> {
  late final CurrencyService _service;
  late final ExchangeRateStream _exchangeStream;

  late Future<Map<String, BankRate>> _banksFuture;
  final List<StreamSubscription<ExchangeRate>> _subs = [];

  ExchangeRate? _currentExchange;
  ExchangeRate? _previousExchange;
  BankRate? _fastestBank;
  bool _loadingFastest = false;

  @override
  void initState() {
    super.initState();
    _service = widget._service ?? CurrencyService();
    _exchangeStream = ExchangeRateStream(_service);
    _banksFuture = _loadBanks();

    _subs.add(
      _exchangeStream.stream.listen(
        (rate) {
          if (!mounted) return;
          setState(() {
            _previousExchange = _currentExchange;
            _currentExchange = rate;
          });
        },
        onError: (Object e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Помилка потоку: $e')),
          );
        },
      ),
    );

    _subs.add(
      _exchangeStream.significantChanges.listen((rate) {
        if (!mounted) return;
        final pct = rate.percentChangeFrom(_previousExchange);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Значна зміна курсу: ${pct.toStringAsFixed(2)}%',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }),
    );
  }

  Future<Map<String, BankRate>> _loadBanks() {
    return _service.fetchAllBankRates().timeout(const Duration(seconds: 6));
  }

  Future<void> _refresh() async {
    setState(() {
      _banksFuture = _loadBanks();
      _fastestBank = null;
    });
    await _banksFuture.catchError((_) => <String, BankRate>{});
  }

  Future<void> _loadFastest() async {
    if (_loadingFastest) return;
    setState(() => _loadingFastest = true);
    try {
      final fastest = await _service.fetchFastestBankRate();
      if (!mounted) return;
      setState(() => _fastestBank = fastest);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не вдалося отримати найшвидше джерело: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingFastest = false);
      }
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _exchangeStream.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Агрегатор курсів валют'),
        actions: [
          IconButton(
            tooltip: 'Оновити',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            StreamBuilder<ExchangeRate>(
              stream: _exchangeStream.stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Помилка потоку: ${snapshot.error}'),
                    ),
                  );
                }
                return _ExchangeRateCard(
                  rate: snapshot.data ?? _currentExchange,
                  previous: _previousExchange,
                );
              },
            ),
            const SizedBox(height: 16),
            _FastestSourceSection(
              fastest: _fastestBank,
              loading: _loadingFastest,
              onPressed: _loadFastest,
            ),
            const SizedBox(height: 24),
            const Text(
              'Курси банків',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            FutureBuilder<Map<String, BankRate>>(
              future: _banksFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return _ErrorState(
                    message: snapshot.error.toString(),
                    onRetry: _refresh,
                  );
                }
                final data = snapshot.data ?? const <String, BankRate>{};
                if (data.isEmpty) {
                  return const _EmptyState();
                }
                return _BanksList(rates: data);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ExchangeRateCard extends StatelessWidget {
  const _ExchangeRateCard({this.rate, this.previous});

  final ExchangeRate? rate;
  final ExchangeRate? previous;

  @override
  Widget build(BuildContext context) {
    final value = rate?.value;
    final pct = rate?.percentChangeFrom(previous) ?? 0;
    final significant = pct.abs() >= 0.5;
    final color = significant
        ? (pct > 0 ? Colors.green : Colors.red)
        : Theme.of(context).colorScheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Біржовий курс USD',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value == null ? '—' : value.toStringAsFixed(4),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                if (rate != null)
                  Text(
                    '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(2)}%',
                    style: TextStyle(color: color, fontSize: 16),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              rate == null
                  ? 'Очікування даних...'
                  : 'Оновлено: ${rate!.timestamp.toIso8601String().substring(11, 19)}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

class _FastestSourceSection extends StatelessWidget {
  const _FastestSourceSection({
    required this.fastest,
    required this.loading,
    required this.onPressed,
  });

  final BankRate? fastest;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Найшвидше джерело',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            if (fastest != null)
              Text(
                '${fastest!.bankName}: '
                'купівля ${fastest!.buy.toStringAsFixed(2)} / '
                'продаж ${fastest!.sell.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 16),
              )
            else
              const Text('Ще не запитували'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: loading ? null : onPressed,
              icon: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bolt),
              label: const Text('Найшвидше джерело'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BanksList extends StatelessWidget {
  const _BanksList({required this.rates});

  final Map<String, BankRate> rates;

  @override
  Widget build(BuildContext context) {
    final entries = rates.values.toList()
      ..sort((a, b) => a.buy.compareTo(b.buy));

    return Column(
      children: [
        for (final r in entries)
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_balance),
              title: Text(r.bankName),
              subtitle: Text(
                'Купівля: ${r.buy.toStringAsFixed(2)}   '
                'Продаж: ${r.sell.toStringAsFixed(2)}',
              ),
            ),
          ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            const Text('Помилка завантаження'),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторити'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text('Немає даних про курси'),
          ],
        ),
      ),
    );
  }
}