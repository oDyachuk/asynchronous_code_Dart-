import 'package:flutter/material.dart';

import 'screens/currency_screen.dart';

void main() {
  runApp(const CurrencyAggregatorApp());
}

class CurrencyAggregatorApp extends StatelessWidget {
  const CurrencyAggregatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Агрегатор курсів валют',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const CurrencyScreen(),
    );
  }
}
