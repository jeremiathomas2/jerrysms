import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Reads/writes JerrySMS JSON backups in the app documents directory.
///
/// Backups are plain JSON so they are portable and easy to inspect; the app
/// keeps them under `<documents>/backups/` and always restores the newest one.
class BackupService {
  BackupService._();

  static const String _folder = 'backups';
  static const String _prefix = 'jerrysms_backup_';

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _folder));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Writes [payload] as pretty-printed JSON and returns the created path.
  static Future<String> write(Map<String, dynamic> payload) async {
    final dir = await _dir();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File(p.join(dir.path, '$_prefix$stamp.json'));
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
    );
    return file.path;
  }

  /// All existing backups, newest first.
  static Future<List<File>> list() async {
    try {
      final dir = await _dir();
      final files = <File>[];
      await for (final entity in dir.list()) {
        if (entity is File &&
            p.basename(entity.path).startsWith(_prefix) &&
            entity.path.endsWith('.json')) {
          files.add(entity);
        }
      }
      files.sort((a, b) => b.path.compareTo(a.path));
      return files;
    } catch (_) {
      return const [];
    }
  }

  /// Reads the most recent readable backup, or null when none exist.
  static Future<Map<String, dynamic>?> readLatest() async {
    for (final file in await list()) {
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {
        // Corrupt file → try the next-newest.
      }
    }
    return null;
  }
}
