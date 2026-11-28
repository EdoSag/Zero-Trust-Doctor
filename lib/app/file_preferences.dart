import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

/// The app's few settings (language, theme, the internet test) in one small
/// file in the app's own folder.
///
/// For Linux, where the suite's usual place for settings is the desktop's
/// keyring: a computer without one (a bare window manager, a remote
/// session) could then keep no setting at all. Nothing kept here is a
/// secret.
class FilePreferencesStore implements PreferencesStore {
  FilePreferencesStore({Future<Directory> Function()? folder})
    : _folder = folder ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _folder;
  Map<String, String>? _values;

  Future<File> _file() async =>
      File('${(await _folder()).path}${Platform.pathSeparator}settings.json');

  Future<Map<String, String>> _load() async {
    final cached = _values;
    if (cached != null) return cached;
    final values = <String, String>{};
    try {
      final decoded = jsonDecode(await (await _file()).readAsString());
      if (decoded is Map) {
        decoded.forEach((key, value) {
          if (value is String) values['$key'] = value;
        });
      }
    } on Object {
      // No file yet, or one that cannot be read: the defaults.
    }
    return _values = values;
  }

  @override
  Future<String?> read(String key) async => (await _load())[key];

  @override
  Future<void> write(String key, String value) async {
    final values = await _load();
    values[key] = value;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(values));
    } on Object {
      // A folder that cannot be written: the setting holds until the app
      // closes.
    }
  }
}
