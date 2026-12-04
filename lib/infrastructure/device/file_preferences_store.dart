import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../app/app_state.dart';

/// JSON file in the app support folder. No preferences plugin needed.
class FilePreferencesStore implements PreferencesStore {
  const FilePreferencesStore();

  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/preferences.json');

  @override
  Future<Map<String, Object?>> read() async {
    try {
      final f = await _file();
      if (!f.existsSync()) return const {};
      final data = jsonDecode(await f.readAsString());
      return data is Map<String, Object?> ? data : const {};
    } catch (_) {
      return const {}; // Corrupt or unreadable: fall back to defaults.
    }
  }

  @override
  Future<void> write(Map<String, Object> values) async {
    try {
      final f = await _file();
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode(values));
    } catch (_) {
      // Not fatal: the preference simply is not remembered.
    }
  }
}
