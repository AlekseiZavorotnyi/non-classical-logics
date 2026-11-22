import 'package:flutter/material.dart';

import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FisherFuzzyApp());
}

class FisherFuzzyApp extends StatelessWidget {
  const FisherFuzzyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF445BD8);
    return MaterialApp(
      title: 'Нечёткие величины — вариант 11',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
        appBarTheme: const AppBarTheme(centerTitle: false, elevation: 0),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFFFFFFFF),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        ),
      ),
      home: const HomePage(),
    );
  }
}
