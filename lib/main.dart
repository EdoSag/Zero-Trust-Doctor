import 'dart:io';

import 'package:flutter/material.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import 'app/doctor_config.dart';
import 'app/file_preferences.dart';
import 'l10n/l10n.dart';
import 'ui/doctor_home.dart';

Future<void> main() {
  // On Linux the settings are a file in the app's folder, so that they
  // also hold on a desktop without a keyring. Windows and Android use the
  // suite's own store.
  final settings = Platform.isLinux ? FilePreferencesStore() : null;
  // No server: Doctor has no account, reads this device and keeps nothing.
  // The language picked in Settings loads from [settings] before the first
  // frame.
  return ztRunApp(
    config: doctorAppConfig,
    languageStore: settings,
    overrides: [
      if (settings != null)
        ztPreferencesStoreProvider.overrideWithValue(settings),
    ],
    app: const ZeroTrustDoctorApp(),
  );
}

class ZeroTrustDoctorApp extends StatelessWidget {
  const ZeroTrustDoctorApp({super.key, this.home = const DoctorHome()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return ZtAppFrame(
      // On-device task switcher and window label; the store name is
      // Zero-Trust Doctor.
      title: 'ZT Doctor',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [AppL10n.delegate],
      // No account and nothing to lock.
      signInHandoff: false,
      autoLock: false,
      home: home,
    );
  }
}
