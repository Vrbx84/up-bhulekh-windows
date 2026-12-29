/// Lightweight zero-plugin Windows Toast notification helper.
/// Uses built-in Windows 10/11 WinRT ToastNotificationManager via hidden
/// PowerShell `-EncodedCommand` (UTF-16LE Base64) — immune to AOT crashes
/// (deliberately avoids `flutter_local_notifications ^19.2.0` bug #2615).
import 'dart:convert';
import 'dart:io';

class WindowsToast {
  WindowsToast._();

  static String escapeXml(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String buildPowerShellScript({
    required String title,
    required String message,
  }) {
    final t = escapeXml(title);
    final m = escapeXml(message);
    return '''
\$ErrorActionPreference = 'SilentlyContinue'
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
\$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
\$xml.LoadXml('<toast><visual><binding template="ToastGeneric"><text>$t</text><text>$m</text></binding></visual></toast>')
\$toast = [Windows.UI.Notifications.ToastNotification]::new(\$xml)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\\WindowsPowerShell\\v1.0\\powershell.exe').Show(\$toast)
''';
  }

  static String encodeUtf16LeBase64(String script) {
    final units = script.codeUnits;
    final bytes = <int>[];
    for (final u in units) {
      bytes.add(u & 0xFF);
      bytes.add((u >> 8) & 0xFF);
    }
    return base64Encode(bytes);
  }

  /// Displays a Windows toast notification without blocking the UI thread.
  static Future<bool> show({
    required String title,
    required String message,
  }) async {
    if (!Platform.isWindows) return false;
    try {
      final script = buildPowerShellScript(title: title, message: message);
      final encoded = encodeUtf16LeBase64(script);
      await Process.start(
        'powershell.exe',
        [
          '-NoProfile',
          '-NonInteractive',
          '-WindowStyle',
          'Hidden',
          '-EncodedCommand',
          encoded,
        ],
        mode: ProcessStartMode.detached,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
