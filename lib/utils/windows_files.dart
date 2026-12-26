/// Reliable Windows desktop file opening, folder reveal, and Downloads lookup.
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

Future<Directory> getSafeDownloadsDir() async {
  final dir = (await getDownloadsDirectory()) ??
      await getApplicationDocumentsDirectory();
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

/// Opens a local file (PDF, PNG, TXT) in the system's default viewer.
Future<void> openLocalFile(String filePath) async {
  if (Platform.isWindows) {
    try {
      // explorer.exe handles spaces and Unicode Hindi filenames cleanly on Windows.
      await Process.start('explorer.exe', [filePath]);
      return;
    } catch (_) {
      try {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
        return;
      } catch (_) {}
    }
  }
  await launchUrl(Uri.file(filePath), mode: LaunchMode.externalApplication);
}

/// Opens Windows Explorer with the saved file selected.
Future<void> revealInFolder(String filePath) async {
  if (Platform.isWindows) {
    try {
      await Process.start('explorer.exe', ['/select,$filePath']);
      return;
    } catch (_) {}
  }
  final dir = File(filePath).parent;
  await launchUrl(Uri.directory(dir.path), mode: LaunchMode.externalApplication);
}
