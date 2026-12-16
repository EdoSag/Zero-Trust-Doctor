import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_doctor/app/providers.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zerotrust_doctor/ui/reads_page.dart';
import 'package:zerotrust_doctor/ui/settings_page.dart';

import '../support/app.dart';
import '../../packages/zt_doctor_engine/test/support/devices.dart';

Finder key(String name) => find.byKey(Key(name));

void main() {
  testWidgets('settings: no account, Doctor\'s two rows, in order', (
    tester,
  ) async {
    window(tester, const Size(412, 3000));
    await tester.pumpWidget(
      testApp(FakeProbe(windowsPc()), home: const DoctorSettingsPage()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Doctor has no account: nothing offers one.
    expect(find.text('Sign in or create an account'), findsNothing);
    expect(find.text('Account'), findsNothing);
    expect(find.text('Sign out'), findsNothing);

    final section = tester.getRect(find.text('Zero-Trust Doctor').first);
    final internet = tester.getRect(key('settings-internet-test'));
    final reads = tester.getRect(key('settings-reads'));
    expect(section.bottom, lessThanOrEqualTo(internet.top));
    expect(internet.bottom, lessThanOrEqualTo(reads.top));
    expectInsideWindow(tester, key('settings-internet-test'));
    expect(
      tester.widget<SwitchListTile>(key('settings-internet-test')).value,
      isTrue,
    );
    // The suite's own groups are there too, with the app's version on
    // About; the language sits in its group.
    expect(find.textContaining('Version 0.1.3'), findsOneWidget);
    await tester.tap(find.text('Appearance and language'));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
  });

  testWidgets('settings in Hebrew on a small phone with large text', (
    tester,
  ) async {
    window(tester, smallPhone);
    await tester.pumpWidget(
      testApp(
        FakeProbe(phone()),
        home: const DoctorSettingsPage(),
        locale: hebrew,
        textScale: 1.3,
        phone: true,
        platform: DoctorPlatform.android,
      ),
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, key('settings-internet-test'));
    expectInsideWindow(tester, key('settings-internet-test'));
    await scrollTo(tester, key('settings-reads'));
    expectInsideWindow(tester, key('settings-reads'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('with the internet test off, a check sends nothing', (
    tester,
  ) async {
    window(tester, pixel);
    final probe = FakeProbe(windowsPc());
    final prefs = InMemoryPreferencesStore();
    await tester.pumpWidget(testApp(probe, prefs: prefs));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('You can switch it off in Settings'),
      findsOneWidget,
    );

    await tester.tap(key('home-settings'));
    await tester.pumpAndSettle();
    await scrollTo(tester, key('settings-internet-test'));
    await tester.tap(key('settings-internet-test'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(key('settings-internet-test')).value,
      isFalse,
    );
    expect(await prefs.read('doctor_internet_test'), 'false');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.text('The internet test is off. Nothing leaves this device.'),
      findsOneWidget,
    );

    await tester.tap(key('run-check'));
    await tester.pumpAndSettle();
    expect(probe.reads, [false]);
  });

  test('the choice is remembered by the next start', () async {
    final prefs = InMemoryPreferencesStore();
    await prefs.write('doctor_internet_test', 'false');
    final container = ProviderContainer(
      overrides: [ztPreferencesStoreProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    // On until the stored choice is read, then off.
    expect(container.read(internetTestProvider), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(internetTestProvider), isFalse);
  });

  test(
    'a choice made before the stored one is read is not overwritten',
    () async {
      final prefs = InMemoryPreferencesStore();
      await prefs.write('doctor_internet_test', 'false');
      final container = ProviderContainer(
        overrides: [ztPreferencesStoreProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      container.read(internetTestProvider);
      await container.read(internetTestProvider.notifier).set(true);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(internetTestProvider), isTrue);
      expect(await prefs.read('doctor_internet_test'), 'true');
    },
  );

  test(
    'a check started before the stored "off" is read still keeps off',
    () async {
      final prefs = _SlowPreferences();
      prefs.values['doctor_internet_test'] = 'false';
      final probe = FakeProbe(windowsPc());
      final container = ProviderContainer(
        overrides: [
          ztPreferencesStoreProvider.overrideWithValue(prefs),
          deviceProbeProvider.overrideWithValue(probe),
        ],
      );
      addTearDown(container.dispose);
      // The default shows "on" while the store is still reading.
      expect(container.read(internetTestProvider), isTrue);
      await container.read(checkProvider.future); // Ready, as on screen.
      final run = container.read(checkProvider.notifier).run();
      await Future<void>.delayed(Duration.zero);
      expect(probe.reads, isEmpty);
      prefs.gate.complete();
      await run;
      expect(probe.reads, [false]);
    },
  );

  group('What Doctor reads', () {
    for (final (platform, phone, areas, missing) in [
      (
        DoctorPlatform.windows,
        false,
        ['remote', 'printing', 'network', 'services', 'system'],
        'battery',
      ),
      (
        DoctorPlatform.linux,
        false,
        ['remote', 'printing', 'network', 'services', 'system'],
        'battery',
      ),
      (
        DoctorPlatform.android,
        true,
        ['network', 'system', 'battery'],
        'printing',
      ),
    ]) {
      testWidgets('${platform.name}: its own areas, then the internet test', (
        tester,
      ) async {
        window(tester, const Size(412, 3000));
        await tester.pumpWidget(
          testApp(
            FakeProbe(windowsPc()),
            home: const ReadsPage(),
            platform: platform,
            phone: phone,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        var last = tester.getRect(key('reads-intro'));
        for (final area in [...areas, 'internet']) {
          final rect = tester.getRect(key('reads-$area'));
          expect(
            rect.top,
            greaterThanOrEqualTo(last.bottom - 0.5),
            reason: area,
          );
          last = rect;
        }
        expect(key('reads-$missing'), findsNothing);
        // Only the phone app has the suite's update check.
        expect(
          key('reads-updates'),
          platform == DoctorPlatform.android ? findsOneWidget : findsNothing,
        );
        // Administrator rights are a computer's matter.
        expect(
          find.textContaining('administrator rights'),
          phone ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('each platform is told what is really read on it', (
      tester,
    ) async {
      window(tester, const Size(412, 3000));
      await tester.pumpWidget(
        testApp(
          FakeProbe(windowsPc()),
          home: const ReadsPage(),
          platform: DoctorPlatform.linux,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('SSH server'), findsOneWidget);
      expect(find.textContaining('CUPS'), findsOneWidget);
      expect(find.textContaining('Remote Desktop'), findsNothing);
    });

    testWidgets('opens from settings', (tester) async {
      window(tester, const Size(412, 3000));
      await tester.pumpWidget(
        testApp(FakeProbe(windowsPc()), home: const DoctorSettingsPage()),
      );
      await tester.pumpAndSettle();
      await tester.tap(key('settings-reads'));
      await tester.pumpAndSettle();
      expect(find.byType(ReadsPage), findsOneWidget);
      expect(key('reads-remote'), findsOneWidget);
    });
  });
}

/// A store whose reads wait for [gate], like a slow keyring.
class _SlowPreferences extends InMemoryPreferencesStore {
  final gate = Completer<void>();

  @override
  Future<String?> read(String key) async {
    await gate.future;
    return super.read(key);
  }
}
