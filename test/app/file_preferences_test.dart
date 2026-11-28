import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_doctor/app/file_preferences.dart';

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('zt-doctor-test'));
  tearDown(() => folder.deleteSync(recursive: true));

  FilePreferencesStore store([Directory? where]) =>
      FilePreferencesStore(folder: () async => where ?? folder);

  test('settings are kept in one file and read back by a new start', () async {
    final first = store();
    await first.write('language', 'he');
    await first.write('doctor_internet_test', 'false');
    final next = store();
    expect(await next.read('language'), 'he');
    expect(await next.read('doctor_internet_test'), 'false');
    expect(await next.read('theme'), isNull);
    expect(File('${folder.path}/settings.json').existsSync(), isTrue);
  });

  test('no file yet, or a broken one: the defaults, and no error', () async {
    expect(await store().read('language'), isNull);
    File('${folder.path}/settings.json').writeAsStringSync('{not json');
    expect(await store().read('language'), isNull);
    // And the next write replaces the broken file.
    final fresh = store();
    await fresh.write('language', 'en');
    expect(await store().read('language'), 'en');
  });

  test('a folder that does not exist yet is made', () async {
    final deeper = Directory('${folder.path}/a/b');
    await store(deeper).write('language', 'he');
    expect(await store(deeper).read('language'), 'he');
  });

  test(
    'a folder that cannot be written keeps the setting until closing',
    () async {
      final file = File('${folder.path}/blocker')..writeAsStringSync('x');
      // A "folder" under a plain file can never be made.
      final nowhere = Directory('${file.path}/settings');
      final one = store(nowhere);
      await one.write('language', 'he');
      expect(await one.read('language'), 'he');
      expect(await store(nowhere).read('language'), isNull);
    },
  );
}
