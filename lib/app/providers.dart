import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../app_info.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/probe/probe.dart';
import 'package:zt_doctor_engine/report.dart';
import 'package:zt_doctor_engine/texts.dart';
import 'android_probe.dart';

/// What reads this device. Null where Doctor has no reader yet. Tests give
/// their own.
final deviceProbeProvider = Provider<DeviceProbe?>((ref) {
  if (kIsWeb) return null;
  if (Platform.isAndroid) return AndroidProbe();
  return desktopProbe();
});

/// Whether this is a phone or tablet, for the words on screen ("this
/// phone" or "this computer").
final isPhoneProvider = Provider<bool>(
  (ref) => !kIsWeb && (Platform.isAndroid || Platform.isIOS),
);

/// The finding texts in the app's language.
final doctorTextsProvider = Provider<DoctorTexts>((ref) {
  final chosen = ref.watch(ztLanguageProvider);
  return DoctorTexts.of(
    chosen?.languageCode ?? PlatformDispatcher.instance.locale.languageCode,
  );
});

/// "Internet test" in Settings: on unless the user switched it off. It is
/// the one part of a check that sends anything off the device.
class InternetTest extends Notifier<bool> {
  static const _key = 'doctor_internet_test';
  bool _chosen = false;
  late Future<void> _loaded;

  @override
  bool build() {
    _loaded = _load();
    return true;
  }

  /// The choice once the stored one is read. A check waits for this, so a
  /// saved "off" holds even when the check starts first. A store that
  /// doesn't answer in time counts as off for that check: nothing leaves
  /// the device on a guess.
  Future<bool> settled() async {
    try {
      await _loaded.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      return _chosen && state;
    }
    return state;
  }

  Future<void> _load() async {
    final String? stored;
    try {
      stored = await ref.read(ztPreferencesStoreProvider).read(_key);
    } on Object {
      return; // Unreadable: keep the default.
    }
    if (stored == null || _chosen) return;
    state = stored != 'false';
  }

  Future<void> set(bool on) async {
    _chosen = true;
    state = on;
    try {
      await ref.read(ztPreferencesStoreProvider).write(_key, '$on');
    } on Object {
      // A computer without a keyring: the choice holds until the app
      // closes.
    }
  }
}

final internetTestProvider = NotifierProvider<InternetTest, bool>(
  InternetTest.new,
);

/// The last check. `AsyncData(null)` before the first one.
class CheckController extends AsyncNotifier<DoctorReport?> {
  @override
  Future<DoctorReport?> build() async => null;

  /// Reads the device and judges what was read. A second call while one
  /// runs is ignored.
  Future<void> run() async {
    if (state.isLoading) return;
    final probe = ref.read(deviceProbeProvider);
    if (probe == null) return;
    state = const AsyncLoading<DoctorReport?>();
    state = await AsyncValue.guard(() async {
      final testInternet = await ref
          .read(internetTestProvider.notifier)
          .settled();
      final facts = await probe.read(testInternet: testInternet);
      return DoctorReport.of(facts, appVersion: appVersion);
    });
  }
}

final checkProvider = AsyncNotifierProvider<CheckController, DoctorReport?>(
  CheckController.new,
);

/// Which of Doctor's three kinds of device this is. Null on any other.
final doctorPlatformProvider = Provider<DoctorPlatform?>((ref) {
  if (kIsWeb) return null;
  if (Platform.isWindows) return DoctorPlatform.windows;
  if (Platform.isLinux) return DoctorPlatform.linux;
  if (Platform.isAndroid) return DoctorPlatform.android;
  return null;
});

/// The signed-in user's name on a computer, to leave out of a report
/// "without names".
final userNamesProvider = Provider<List<String>>((ref) {
  if (kIsWeb) return const [];
  return [
    for (final name in const ['USERNAME', 'USER', 'LOGNAME'])
      ?Platform.environment[name],
  ];
});
