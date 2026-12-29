/// Per-user Windows Task Scheduler manager for optional closed-app background sync.
/// Uses `schtasks` with current user permissions (no Administrator elevation required).
/// OFF by default — only enabled when the user explicitly toggles it in Settings.
import 'dart:io';

class WindowsScheduler {
  WindowsScheduler._();

  static const String taskName = 'UPInfoHubBackgroundSync';

  static List<String> buildCreateArgs({
    required String exePath,
    required int intervalMinutes,
  }) {
    final safeInterval = intervalMinutes <= 0 ? 30 : intervalMinutes.clamp(15, 1440);
    return [
      '/Create',
      '/F',
      '/SC',
      'MINUTE',
      '/MO',
      '$safeInterval',
      '/TN',
      taskName,
      '/TR',
      '"$exePath" --sync-only',
    ];
  }

  static List<String> buildDeleteArgs() => [
        '/Delete',
        '/F',
        '/TN',
        taskName,
      ];

  static List<String> buildQueryArgs() => [
        '/Query',
        '/TN',
        taskName,
      ];

  static Future<bool> isEnabled() async {
    if (!Platform.isWindows) return false;
    try {
      final res = await Process.run('schtasks', buildQueryArgs());
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<({bool ok, String message})> enable({
    int intervalMinutes = 30,
    String? exePath,
  }) async {
    if (!Platform.isWindows) {
      return (ok: false, message: 'बैकग्राउंड शेड्यूलर केवल Windows पर उपलब्ध है।');
    }
    try {
      final path = exePath ?? Platform.resolvedExecutable;
      final res = await Process.run(
        'schtasks',
        buildCreateArgs(exePath: path, intervalMinutes: intervalMinutes),
      );
      if (res.exitCode == 0) {
        return (
          ok: true,
          message: 'बैकग्राउंड सिंक चालू हो गया (हर $intervalMinutes मिनट में)।',
        );
      }
      final err = res.stderr.toString().trim();
      return (
        ok: false,
        message: 'शेड्यूल बनाने में त्रुटि: ${err.isEmpty ? "exit ${res.exitCode}" : err}',
      );
    } catch (e) {
      return (ok: false, message: 'schtasks त्रुटि: $e');
    }
  }

  static Future<({bool ok, String message})> disable() async {
    if (!Platform.isWindows) {
      return (ok: false, message: 'केवल Windows पर उपलब्ध।');
    }
    try {
      final res = await Process.run('schtasks', buildDeleteArgs());
      if (res.exitCode == 0) {
        return (ok: true, message: 'बैकग्राउंड सिंक बंद कर दिया गया।');
      }
      // If task already doesn't exist, treat as disabled cleanly.
      final out = '${res.stdout} ${res.stderr}'.toLowerCase();
      if (out.contains('cannot find') || out.contains('exist')) {
        return (ok: true, message: 'बैकग्राउंड सिंक पहले से बंद है।');
      }
      return (ok: false, message: 'बंद करने में त्रुटि: ${res.stderr}');
    } catch (e) {
      return (ok: false, message: 'schtasks त्रुटि: $e');
    }
  }
}
