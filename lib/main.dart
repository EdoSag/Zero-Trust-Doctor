import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import 'app/doctor_config.dart';
import 'app/file_preferences.dart';
import 'l10n/l10n.dart';
import 'ui/doctor_home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // On Linux the settings are a file in the app's folder, so that they
  // also hold on a desktop without a keyring. Windows and Android use the
  // suite's own store.
  final settings = Platform.isLinux ? FilePreferencesStore() : null;
  // English or Hebrew, as picked in Settings, from the first frame.
  await ZtLanguageController.preload(settings);
  runApp(
    ProviderScope(
      overrides: [
        ztAppConfigProvider.overrideWithValue(doctorAppConfig),
        if (settings != null)
          ztPreferencesStoreProvider.overrideWithValue(settings),
        // No account and no server: Doctor reads this device and keeps
        // nothing.
        accountServiceProvider.overrideWithValue(
          AccountService(const NoAccountBackend()),
        ),
      ],
      child: const ZeroTrustDoctorApp(),
    ),
  );
}

class ZeroTrustDoctorApp extends ConsumerWidget {
  const ZeroTrustDoctorApp({super.key, this.home = const DoctorHome()});

  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZtThemeBuilder(
      builder: (context, theme, darkTheme, mode) => MaterialApp(
        // On-device task switcher and window label; the store name is
        // Zero-Trust Doctor.
        title: 'ZT Doctor',
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: darkTheme,
        themeMode: mode,
        // English (default) or Hebrew, from Settings → Appearance → Language.
        locale: ref.watch(ztLanguageProvider),
        supportedLocales: ZtLanguages.supported,
        localizationsDelegates: const [
          AppL10n.delegate,
          ...ZtLanguages.delegates,
        ],
        home: home,
      ),
    );
  }
}
