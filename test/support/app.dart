import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_doctor/app/doctor_config.dart';
import 'package:zerotrust_doctor/app/providers.dart';
import 'package:zerotrust_doctor/app/save_report.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/probe/probe.dart';
import 'package:zt_doctor_engine/texts.dart';
import 'package:zerotrust_doctor/l10n/l10n.dart';
import 'package:zerotrust_doctor/ui/doctor_home.dart';

/// Logical sizes: a Pixel 10 Pro, the smallest phone still in use, and a
/// laptop window.
const pixel = Size(412, 915);
const smallPhone = Size(320, 568);
const laptop = Size(1280, 800);

const hebrew = Locale('he');

void window(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// A device that answers with [facts]. With [gate], only once the test
/// lets it.
class FakeProbe implements DeviceProbe {
  FakeProbe(this.facts, {this.gate, this.error});

  DeviceFacts facts;
  Completer<void>? gate;
  Object? error;

  /// The `testInternet` of every read.
  final List<bool> reads = [];

  @override
  Future<DeviceFacts> read({bool testInternet = true}) async {
    reads.add(testInternet);
    await gate?.future;
    if (error != null) throw error!;
    return facts;
  }
}

/// Keeps what would have been written to a file or shared.
class FakeSaver implements ReportSaver {
  FakeSaver({this.shares = false, this.error});

  final bool shares;
  final Object? error;
  String? name;
  String? content;
  ReportFormat? format;
  final List<String> opened = [];

  @override
  Future<SavedReport> save({
    required String name,
    required String content,
    required ReportFormat format,
  }) async {
    if (error != null) throw error!;
    this.name = name;
    this.content = content;
    this.format = format;
    return shares
        ? const SavedReport.shared()
        : SavedReport.file('/home/dana/Downloads/$name.${format.extension}');
  }

  @override
  Future<void> open(String path) async => opened.add(path);
}

/// The app's home (or [home]) inside the suite's theme and languages, on a
/// fake device.
Widget testApp(
  DeviceProbe? probe, {
  Widget home = const DoctorHome(),
  Locale? locale,
  double textScale = 1,
  bool phone = false,
  DoctorPlatform? platform = DoctorPlatform.windows,
  ReportSaver? saver,
  PreferencesStore? prefs,
  Brightness brightness = Brightness.light,
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: [
    ...overrides,
    deviceProbeProvider.overrideWithValue(probe),
    isPhoneProvider.overrideWithValue(phone),
    doctorPlatformProvider.overrideWithValue(platform),
    userNamesProvider.overrideWithValue(const ['dana']),
    reportSaverProvider.overrideWithValue(saver ?? FakeSaver()),
    ztAppConfigProvider.overrideWithValue(doctorAppConfig),
    ztPreferencesStoreProvider.overrideWithValue(
      prefs ?? InMemoryPreferencesStore(),
    ),
    accountServiceProvider.overrideWithValue(
      AccountService(const ZtNoAccountBackend()),
    ),
    // As the app does it from the language chosen in Settings.
    doctorTextsProvider.overrideWithValue(DoctorTexts.of(locale?.languageCode)),
  ],
  child: MaterialApp(
    theme: brightness == Brightness.light
        ? ZtTheme.light(accent: doctorAccent)
        : ZtTheme.dark(accent: doctorAccent),
    locale: locale,
    supportedLocales: ZtLanguages.supported,
    localizationsDelegates: const [AppL10n.delegate, ...ZtLanguages.delegates],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  ),
);

/// Scrolls the nearest list until [finder] is on screen.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// The whole of [finder] is inside the window, with room at both sides.
void expectInsideWindow(WidgetTester tester, Finder finder) {
  final rect = tester.getRect(finder);
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  expect(rect.left, greaterThanOrEqualTo(0), reason: '$finder');
  expect(rect.right, lessThanOrEqualTo(width), reason: '$finder');
  expect(rect.width, greaterThan(40), reason: '$finder');
}
