/// Windows desktop lifecycle manager:
///  - `window_manager`: persist width/height/position/maximized + optional close-to-tray
///  - `tray_manager`: System Tray icon + Hindi context menu (खोलें / अभी लाइव सिंक करें / बंद करें)
///  - `launch_at_startup`: OFF-by-default "Windows के साथ शुरू करें" toggle
import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:up_bhulekh_windows/utils/live_sync_engine.dart';
import 'package:window_manager/window_manager.dart';

class DesktopLifecycle with WindowListener, TrayListener {
  DesktopLifecycle._();
  static final DesktopLifecycle instance = DesktopLifecycle._();

  static const String _prefW = 'win_width';
  static const String _prefH = 'win_height';
  static const String _prefX = 'win_pos_x';
  static const String _prefY = 'win_pos_y';
  static const String _prefMax = 'win_maximized';
  static const String _prefCloseToTray = 'win_close_to_tray';

  bool _initialized = false;
  bool _closeToTray = false;
  Timer? _saveDebounce;

  bool get closeToTray => _closeToTray;

  /// Must be called only in interactive GUI mode (never during `--sync-only`).
  Future<void> init() async {
    if (_initialized || !Platform.isWindows) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _closeToTray = prefs.getBool(_prefCloseToTray) ?? false;

      await windowManager.ensureInitialized();
      final savedW = prefs.getDouble(_prefW) ?? 1200;
      final savedH = prefs.getDouble(_prefH) ?? 780;
      final savedX = prefs.getDouble(_prefX);
      final savedY = prefs.getDouble(_prefY);
      final savedMax = prefs.getBool(_prefMax) ?? false;

      final options = WindowOptions(
        size: Size(savedW.clamp(760, 3840), savedH.clamp(560, 2160)),
        minimumSize: const Size(760, 560),
        center: savedX == null || savedY == null,
        title: 'UP Info Hub',
      );
      await windowManager.waitUntilReadyToShow(options, () async {
        if (savedX != null && savedY != null) {
          await windowManager.setPosition(Offset(savedX, savedY));
        }
        if (savedMax) {
          await windowManager.maximize();
        }
        await windowManager.show();
        await windowManager.focus();
      });
      await windowManager.setPreventClose(_closeToTray);
      windowManager.addListener(this);

      launchAtStartup.setup(
        appName: 'UP Info Hub',
        appPath: Platform.resolvedExecutable,
      );

      await _initTray();
    } catch (_) {}
  }

  Future<void> _initTray() async {
    try {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      final iconPath = p.join(
        exeDir,
        'data',
        'flutter_assets',
        'assets',
        'app_icon.ico',
      );
      if (await File(iconPath).exists()) {
        await trayManager.setIcon(iconPath);
      } else {
        await trayManager.setIcon('assets/app_icon.ico');
      }
      await trayManager.setToolTip('UP Info Hub (Windows)');
      final menu = Menu(
        items: [
          MenuItem(key: 'show', label: 'खोलें'),
          MenuItem(key: 'sync', label: 'अभी लाइव सिंक करें'),
          MenuItem.separator(),
          MenuItem(key: 'exit', label: 'बंद करें'),
        ],
      );
      await trayManager.setContextMenu(menu);
      trayManager.addListener(this);
    } catch (_) {}
  }

  Future<void> bringToFront() async {
    if (!Platform.isWindows) return;
    try {
      if (await windowManager.isMinimized()) {
        await windowManager.restore();
      }
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  Future<void> setCloseToTray(bool enabled) async {
    _closeToTray = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefCloseToTray, enabled);
      if (Platform.isWindows) {
        await windowManager.setPreventClose(enabled);
      }
    } catch (_) {}
  }

  Future<bool> isLaunchAtStartupEnabled() async {
    if (!Platform.isWindows) return false;
    try {
      return await launchAtStartup.isEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<bool> setLaunchAtStartup(bool enabled) async {
    if (!Platform.isWindows) return false;
    try {
      if (enabled) {
        await launchAtStartup.enable();
      } else {
        await launchAtStartup.disable();
      }
      return await launchAtStartup.isEnabled();
    } catch (_) {
      return false;
    }
  }

  void _scheduleSaveBounds() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 500), _saveBounds);
  }

  Future<void> _saveBounds() async {
    if (!Platform.isWindows) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final isMax = await windowManager.isMaximized();
      await prefs.setBool(_prefMax, isMax);
      if (!isMax) {
        final size = await windowManager.getSize();
        final pos = await windowManager.getPosition();
        await prefs.setDouble(_prefW, size.width);
        await prefs.setDouble(_prefH, size.height);
        await prefs.setDouble(_prefX, pos.dx);
        await prefs.setDouble(_prefY, pos.dy);
      }
    } catch (_) {}
  }

  // ---- WindowListener ----

  @override
  void onWindowClose() {
    if (_closeToTray) {
      unawaited(windowManager.hide());
    } else {
      unawaited(_saveBounds().whenComplete(() => windowManager.destroy()));
    }
  }

  @override
  void onWindowResize() => _scheduleSaveBounds();

  @override
  void onWindowMove() => _scheduleSaveBounds();

  @override
  void onWindowMaximize() => _scheduleSaveBounds();

  @override
  void onWindowUnmaximize() => _scheduleSaveBounds();

  // ---- TrayListener ----

  @override
  void onTrayIconMouseDown() {
    unawaited(bringToFront());
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        unawaited(bringToFront());
        break;
      case 'sync':
        unawaited(LiveSyncEngine.instance.syncAll(reason: 'tray'));
        break;
      case 'exit':
        unawaited(
          _saveBounds().whenComplete(() async {
            await trayManager.destroy();
            await windowManager.destroy();
          }),
        );
        break;
    }
  }
}
