# Практична робота 8 — Варіант 3: Агрегатор курсів валют

## Опис
Застосунок порівнює курси трьох банків та показує біржовий курс USD у реальному часі.


## Де в коді ключові елементи
- Future.wait — lib/services/currency_service.dart, метод fetchAllBankRates()
- Future.any — lib/services/currency_service.dart, метод fetchFastestBankRate()
- Тайм-аут і повтори (3 спроби) — lib/services/currency_service.dart
- StreamController — lib/streams/exchange_rate_stream.dart
- dispose() і mounted — lib/screens/currency_screen.dart

## Виміряний час
Послідовно: ~4.8 с. Паралельно (Future.wait): ~1.7 с.

## Декларація використання ШІ
Під час виконання роботи засоби штучного інтелекту не використовувались.
