import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/screens/global_search_popup.dart';
import 'package:up_bhulekh_windows/screens/home_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/desktop_lifecycle.dart';
import 'package:up_bhulekh_windows/utils/live_sync_engine.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:windows_single_instance/windows_single_instance.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (args.contains('--sync-only')) {
    await OfflineCache.instance.init();
    await BhulekhApi.instance.init();
    await LiveSyncEngine.instance.loadPrefs();
    await LiveSyncEngine.instance.syncAll(reason: 'scheduled', headless: true);
    exit(0);
  }
  if (Platform.isWindows) {
    await WindowsSingleInstance.ensureSingleInstance(
      args,
      'up_info_hub_windows_single_instance',
      onSecondWindow: (_) {
        unawaited(DesktopLifecycle.instance.bringToFront());
      },
    );
    await DesktopLifecycle.instance.init();
  }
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
    OfflineCache.instance.init();
    BhulekhApi.instance.init().then((_) => BhulekhApi.instance.warmUp());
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

  void _triggerManualSyncShortcut() {
    unawaited(LiveSyncEngine.instance.syncAll(reason: 'shortcut'));
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: AnimatedBuilder(
        animation: _themeController,
        builder: (_, __) => CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                _openGlobalSearchShortcut,
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
                _openGlobalSearchShortcut,
            const SingleActivator(
              LogicalKeyboardKey.keyS,
              control: true,
              shift: true,
            ): _triggerManualSyncShortcut,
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
