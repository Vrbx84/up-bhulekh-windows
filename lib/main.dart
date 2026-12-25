import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/screens/home_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const UpBhulekhApp());
}

class UpBhulekhApp extends StatefulWidget {
  const UpBhulekhApp({super.key});

  @override
  State<UpBhulekhApp> createState() => _UpBhulekhAppState();
}

class _UpBhulekhAppState extends State<UpBhulekhApp> {
  final ThemeController _themeController = ThemeController();

  @override
  void initState() {
    super.initState();
    _themeController.load();
    BhulekhApi.instance.init().then((_) => BhulekhApi.instance.warmUp());
  }

  @override
  void dispose() {
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: AnimatedBuilder(
        animation: _themeController,
        builder: (_, __) => MaterialApp(
          title: 'UP भूलेख (Windows)',
          debugShowCheckedModeBanner: false,
          theme: _themeController.buildThemeData(),
          builder: (context, child) => GlassBackdrop(
            child: child ?? const SizedBox.shrink(),
          ),
          home: const HomeScreen(),
        ),
      ),
    );
  }
}
