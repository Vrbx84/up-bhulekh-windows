import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/screens/global_search_popup.dart';
import 'package:up_bhulekh_windows/screens/home_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_dbs.dart';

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
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _themeController.load();
    BhulekhApi.instance.init().then((_) => BhulekhApi.instance.warmUp());
    OfflineDbSync.autoSyncIfNeeded();
  }

  @override
  void dispose() {
    _themeController.dispose();
    super.dispose();
  }

  void _openGlobalSearchShortcut() {
    final overlayCtx = _navKey.currentState?.overlay?.context;
    if (overlayCtx != null) {
      showGlobalSearchPopup(overlayCtx);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: AnimatedBuilder(
        animation: _themeController,
        builder: (_, __) => CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyK, control: true): _openGlobalSearchShortcut,
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openGlobalSearchShortcut,
          },
          child: Focus(
            autofocus: true,
            child: MaterialApp(
              navigatorKey: _navKey,
              title: 'UP Info Hub (Windows)',
              debugShowCheckedModeBanner: false,
              theme: _themeController.buildThemeData(),
              builder: (context, child) => GlassBackdrop(
                child: child ?? const SizedBox.shrink(),
              ),
              home: const HomeScreen(),
            ),
          ),
        ),
      ),
    );
  }
}
