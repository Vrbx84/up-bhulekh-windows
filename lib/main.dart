import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/screens/home_screen.dart';

void main() {
  runApp(const UpBhulekhApp());
}

class UpBhulekhApp extends StatelessWidget {
  const UpBhulekhApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UP Bhulekh (Windows)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A5276)),
      ),
      home: const HomeScreen(),
    );
  }
}
