import 'dart:io';

import '../facts.dart';
import 'linux_probe.dart';
import 'windows_probe.dart';

/// Reads one device. Reading is all a probe ever does: no setting is
/// changed, no file is written, no service is touched.
abstract interface class DeviceProbe {
  /// [testInternet] false skips the one part that sends anything off the
  /// device (see `net_tests.dart`).
  Future<DeviceFacts> read({bool testInternet = true});
}

/// The probe for the computer this runs on. Null on a platform that needs
/// the app's own code to read it (Android), or that has none yet.
DeviceProbe? desktopProbe() {
  if (Platform.isWindows) return WindowsProbe();
  if (Platform.isLinux) return LinuxProbe();
  return null;
}
