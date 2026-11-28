import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_doctor/app_info.dart';

void main() {
  test('the version shown in the app is the one in pubspec.yaml', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains(RegExp('^version: $appVersion\\+', multiLine: true)),
    );
  });

  test('the engine and its command-line tool carry the same version', () {
    expect(
      File('packages/zt_doctor_engine/pubspec.yaml').readAsStringSync(),
      contains(RegExp('^version: $appVersion\$', multiLine: true)),
    );
  });

  test('the engine stays plain Dart: only "args", so the tool compiles', () {
    final pubspec = File(
      'packages/zt_doctor_engine/pubspec.yaml',
    ).readAsStringSync();
    final dependencies = RegExp(
      r'^dependencies:\n((?:[ #].*\n|\n)*)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1)!;
    final names = [
      for (final m in RegExp(
        r'^  (\w+):',
        multiLine: true,
      ).allMatches(dependencies))
        m.group(1)!,
    ];
    expect(names, ['args']);
    expect(pubspec, isNot(contains('flutter')));
  });

  test('the app never carries cryptography_flutter', () {
    // It breaks the shared core's key derivation in the other apps, and
    // the rule is the same for every Zero-Trust app.
    expect(
      File('pubspec.lock').readAsStringSync(),
      isNot(contains('cryptography_flutter')),
    );
  });

  test('Android asks for the network permissions and nothing else', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final asked = {
      for (final m in RegExp(
        r'<uses-permission[^>]*android:name="([^"]+)"[^>]*>',
      ).allMatches(manifest))
        // A line with tools:node="remove" takes a library's permission out.
        if (!m.group(0)!.contains('tools:node="remove"')) m.group(1)!,
    };
    expect(asked, {
      'android.permission.INTERNET',
      'android.permission.ACCESS_NETWORK_STATE',
    });
  });
}
