import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_doctor/app/save_report.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/texts.dart';
import 'package:zerotrust_doctor/ui/finding_view.dart';

import '../support/app.dart';
import '../../packages/zt_doctor_engine/test/support/devices.dart';

/// A front-desk computer: the spooler is stopped (a problem), Remote
/// Desktop has no Network Level Authentication (worth a look), a proxy is
/// set (good to know), and the rest is fine.
DeviceFacts frontDesk() => windowsPc(
  network: const NetworkFacts(
    interfaces: [
      InterfaceFacts(name: 'Ethernet', up: true, addresses: ['192.168.1.20']),
    ],
    gateways: ['192.168.1.1'],
    dnsServers: ['192.168.1.1'],
    gatewayReachable: true,
    dnsWorks: true,
    reachableByName: true,
    reachableByAddress: true,
    proxy: 'proxy.office.example:3128',
    categories: ['Private'],
  ),
  remote: const RemoteFacts(
    rdpEnabled: true,
    rdpPort: 3389,
    nla: false,
    rdpService: termService,
    rdpListening: true,
    firewallRules: [rdpRule],
  ),
  printing: const PrintingFacts(
    installed: true,
    service: ServiceFacts(
      name: 'Spooler',
      displayName: 'Print Spooler',
      running: false,
      state: 'Stopped',
      startMode: 'Auto',
      exitCode: 1067,
    ),
  ),
);

final en = DoctorTexts.of('en');
final he = DoctorTexts.of('he');

Finder key(String name) => find.byKey(Key(name));

Future<void> runCheck(WidgetTester tester) async {
  await scrollTo(tester, key('run-check'));
  await tester.tap(key('run-check'));
  await tester.pumpAndSettle();
}

void main() {
  group('before the first check', () {
    for (final (name, locale) in [('English', null), ('Hebrew', hebrew)]) {
      testWidgets('small phone, large text, $name: everything fits', (
        tester,
      ) async {
        window(tester, smallPhone);
        await tester.pumpWidget(
          testApp(
            FakeProbe(phone()),
            phone: true,
            platform: DoctorPlatform.android,
            locale: locale,
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final title = tester.getRect(key('intro-title'));
        expectInsideWindow(tester, key('intro-title'));
        await scrollTo(tester, key('run-check'));
        // The one button, as wide as the page allows and fully on screen.
        final button = tester.getRect(key('run-check'));
        expectInsideWindow(tester, key('run-check'));
        expect(button.width, greaterThan(250));
        expect(button.height, greaterThanOrEqualTo(40));
        await scrollTo(tester, key('intro-internet'));
        expectInsideWindow(tester, key('intro-internet'));
        expect(tester.takeException(), isNull);
        expect(title.width, greaterThan(200));
      });
    }

    testWidgets('the title, the button and the note come in that order', (
      tester,
    ) async {
      window(tester, pixel);
      await tester.pumpWidget(
        testApp(
          FakeProbe(phone()),
          phone: true,
          platform: DoctorPlatform.android,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Find out why this phone misbehaves'), findsOneWidget);
      expect(find.textContaining('the battery'), findsOneWidget);
      final title = tester.getRect(key('intro-title'));
      final button = tester.getRect(key('run-check'));
      final note = tester.getRect(key('intro-internet'));
      expect(title.bottom, lessThan(button.top));
      expect(button.bottom, lessThan(note.top));
      // Starts where the text starts and ends where it ends.
      expect(button.left, moreOrLessEquals(title.left, epsilon: 1));
      expect(button.right, greaterThan(pixel.width - 40));
    });

    testWidgets('on a computer it speaks of a computer', (tester) async {
      window(tester, laptop);
      await tester.pumpWidget(testApp(FakeProbe(windowsPc())));
      await tester.pumpAndSettle();
      expect(
        find.text('Find out why this computer misbehaves'),
        findsOneWidget,
      );
      expect(find.textContaining('remote access, printing'), findsOneWidget);
      // On a wide window the page stays a readable column, not a banner.
      final button = tester.getRect(key('run-check'));
      expect(button.width, lessThanOrEqualTo(ZtLayout.formWidth));
      expect(button.center.dx, moreOrLessEquals(laptop.width / 2, epsilon: 2));
    });

    testWidgets('a device Doctor cannot read says so, with no button', (
      tester,
    ) async {
      window(tester, pixel);
      await tester.pumpWidget(testApp(null, platform: null));
      await tester.pumpAndSettle();
      expect(key('home-unsupported'), findsOneWidget);
      expect(key('run-check'), findsNothing);
    });
  });

  group('running the check', () {
    testWidgets('says it is reading, then shows what it found', (tester) async {
      window(tester, pixel);
      final gate = Completer<void>();
      final probe = FakeProbe(frontDesk(), gate: gate);
      await tester.pumpWidget(testApp(probe));
      await tester.pumpAndSettle();
      await tester.tap(key('run-check'));
      await tester.pump();
      expect(find.text('Reading this computer…'), findsOneWidget);
      expect(key('run-check'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(key('home-reading'), findsNothing);
      expect(
        tester.widget<Text>(key('home-summary-text')).data,
        'Problems: 1. Worth a look: 1.',
      );
      expect(probe.reads, [true]);
    });

    testWidgets('a check that cannot run offers to try again', (tester) async {
      window(tester, pixel);
      final probe = FakeProbe(frontDesk(), error: StateError('no answer'));
      await tester.pumpWidget(testApp(probe));
      await tester.pumpAndSettle();
      await runCheck(tester);
      expect(key('home-failed'), findsOneWidget);
      expect(find.textContaining('no answer'), findsOneWidget);
      expectInsideWindow(tester, key('home-retry'));

      probe.error = null;
      await tester.tap(key('home-retry'));
      await tester.pumpAndSettle();
      expect(key('home-summary'), findsOneWidget);
      expect(probe.reads, [true, true]);
    });
  });

  group('the results on a phone', () {
    for (final (name, locale, scale) in [
      ('English', null, 1.0),
      ('Hebrew, large text', hebrew, 1.3),
    ]) {
      testWidgets('$name: summary, buttons, then findings by weight', (
        tester,
      ) async {
        window(tester, const Size(360, 3000));
        final t = locale == null ? en : he;
        await tester.pumpWidget(
          testApp(FakeProbe(frontDesk()), locale: locale, textScale: scale),
        );
        await tester.pumpAndSettle();
        await runCheck(tester);
        expect(tester.takeException(), isNull);

        final summary = tester.getRect(key('home-summary'));
        final save = tester.getRect(key('save-report'));
        final again = tester.getRect(key('run-again'));
        final look = tester.getRect(key('section-look'));
        final problem = tester.getRect(key('finding-spoolerStopped'));
        final warning = tester.getRect(key('finding-rdpNlaOff'));
        final info = tester.getRect(key('section-info'));
        final proxy = tester.getRect(key('finding-proxySet'));
        final fine = tester.getRect(key('section-fine'));
        final system = tester.getRect(key('finding-systemOk'));
        final note = tester.getRect(key('read-only-note'));
        final tops = [
          summary,
          save,
          again,
          look,
          problem,
          warning,
          info,
          proxy,
          fine,
          system,
          note,
        ];
        for (var i = 1; i < tops.length; i++) {
          expect(
            tops[i].top,
            greaterThanOrEqualTo(tops[i - 1].bottom - 0.5),
            reason: 'row $i starts under row ${i - 1}',
          );
        }
        // Both buttons are whole, one under the other, the width of the
        // summary card.
        for (final button in [save, again]) {
          expect(button.left, moreOrLessEquals(summary.left, epsilon: 1));
          expect(button.right, moreOrLessEquals(summary.right, epsilon: 1));
          expect(button.height, greaterThanOrEqualTo(40));
        }
        expectInsideWindow(tester, key('home-summary-text'));
        // A finding says what it is and where.
        expect(
          find.descendant(
            of: key('finding-spoolerStopped'),
            matching: find.text(t.area(CheckArea.printing)),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('a device with nothing wrong says so and lists the checks', (
      tester,
    ) async {
      window(tester, const Size(360, 2000));
      await tester.pumpWidget(testApp(FakeProbe(windowsPc())));
      await tester.pumpAndSettle();
      await runCheck(tester);
      expect(find.text('No problems found'), findsOneWidget);
      expect(key('section-look'), findsNothing);
      expect(key('section-info'), findsNothing);
      expect(key('section-fine'), findsOneWidget);
      expect(key('finding-networkOk'), findsOneWidget);
    });

    testWidgets('a tap opens the finding on its own page', (tester) async {
      window(tester, pixel);
      await tester.pumpWidget(testApp(FakeProbe(frontDesk())));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('finding-spoolerStopped'));
      await tester.pumpAndSettle();

      expect(find.byType(FindingPage), findsOneWidget);
      final badge = tester.getRect(key('finding-severity'));
      final title = tester.getRect(key('finding-title'));
      final meaning = tester.getRect(key('finding-meaning'));
      final next = tester.getRect(key('finding-next'));
      final sure = tester.getRect(key('finding-confidence'));
      final evidence = tester.getRect(key('finding-evidence'));
      expect(badge.bottom, lessThanOrEqualTo(title.top));
      expect(title.bottom, lessThanOrEqualTo(meaning.top));
      expect(meaning.bottom, lessThanOrEqualTo(next.top));
      expect(next.bottom, lessThanOrEqualTo(sure.top));
      expect(sure.bottom, lessThanOrEqualTo(evidence.top));
      for (final name in [
        'finding-title',
        'finding-meaning',
        'finding-evidence',
      ]) {
        expectInsideWindow(tester, key(name));
      }
      expect(find.text('Problem'), findsOneWidget);
      expect(find.textContaining('exit code 1067'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(key('home-summary'), findsOneWidget);
    });

    testWidgets('the evidence is copied as it is', (tester) async {
      window(tester, pixel);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(testApp(FakeProbe(frontDesk())));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('finding-spoolerStopped'));
      await tester.pumpAndSettle();
      await tester.tap(key('finding-copy'));
      await tester.pump();
      expect(copied, 'Spooler: Stopped, start: Auto, exit code 1067');
      expect(find.text('Copied'), findsOneWidget);
      // It leaves by itself: shown, then its four seconds, then gone.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Copied'), findsNothing);
    });

    testWidgets('in Hebrew the page is right to left, the evidence is not', (
      tester,
    ) async {
      window(tester, pixel);
      await tester.pumpWidget(testApp(FakeProbe(frontDesk()), locale: hebrew));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('finding-spoolerStopped'));
      await tester.pumpAndSettle();
      expect(
        Directionality.of(tester.element(key('finding-title'))),
        TextDirection.rtl,
      );
      final evidence = find.descendant(
        of: key('finding-evidence'),
        matching: find.byType(SelectableText),
      );
      expect(Directionality.of(tester.element(evidence)), TextDirection.ltr);
      expect(
        tester.widget<Text>(key('finding-title')).data,
        he.title(check(frontDesk()).first),
      );
    });
  });

  group('the results on a wide window', () {
    testWidgets('list and finding side by side, the heaviest one open', (
      tester,
    ) async {
      window(tester, laptop);
      await tester.pumpWidget(testApp(FakeProbe(frontDesk())));
      await tester.pumpAndSettle();
      await runCheck(tester);
      expect(tester.takeException(), isNull);

      final summary = tester.getRect(key('home-summary'));
      final title = tester.getRect(key('finding-title'));
      expect(summary.right, lessThan(title.left));
      expect(
        tester.widget<Text>(key('finding-title')).data,
        en.title(check(frontDesk()).first),
      );
      expect(find.byType(FindingPage), findsNothing);

      // Another line swaps the right half; no page is pushed.
      await tester.tap(key('finding-rdpNlaOff'));
      await tester.pumpAndSettle();
      expect(find.byType(FindingPage), findsNothing);
      expect(
        tester.widget<Text>(key('finding-title')).data,
        'Network Level Authentication is off',
      );
      // The list's buttons stay inside the list's half.
      final save = tester.getRect(key('save-report'));
      expect(save.right, lessThan(title.left));
      expect(save.width, greaterThan(200));
    });

    testWidgets('in Hebrew the list is on the right', (tester) async {
      window(tester, laptop);
      await tester.pumpWidget(testApp(FakeProbe(frontDesk()), locale: hebrew));
      await tester.pumpAndSettle();
      await runCheck(tester);
      final summary = tester.getRect(key('home-summary'));
      final title = tester.getRect(key('finding-title'));
      expect(summary.left, greaterThan(title.right));
    });

    testWidgets('run again starts over with the heaviest finding', (
      tester,
    ) async {
      window(tester, laptop);
      final probe = FakeProbe(frontDesk());
      await tester.pumpWidget(testApp(probe));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('finding-rdpNlaOff'));
      await tester.pumpAndSettle();

      probe.facts = windowsPc();
      await tester.tap(key('run-again'));
      await tester.pumpAndSettle();
      expect(probe.reads, [true, true]);
      expect(find.text('No problems found'), findsOneWidget);
      expect(key('finding-rdpNlaOff'), findsNothing);
      expect(key('finding-title'), findsOneWidget);
    });
  });

  group('saving the report', () {
    testWidgets('on a computer: a web page with names, and where it went', (
      tester,
    ) async {
      window(tester, laptop);
      final saver = FakeSaver();
      await tester.pumpWidget(testApp(FakeProbe(frontDesk()), saver: saver));
      await tester.pumpAndSettle();
      await runCheck(tester);
      expect(find.text('Save report'), findsOneWidget);
      await tester.tap(key('save-report'));
      await tester.pumpAndSettle();

      // The sheet: two formats, the names switch, one button, top to
      // bottom, the button whole.
      final html = tester.getRect(key('save-format-html'));
      final json = tester.getRect(key('save-format-json'));
      final names = tester.getRect(key('save-without-names'));
      final confirm = tester.getRect(key('save-confirm'));
      expect(html.bottom, lessThanOrEqualTo(json.top));
      expect(json.bottom, lessThanOrEqualTo(names.top));
      expect(names.bottom, lessThanOrEqualTo(confirm.top));
      expect(confirm.bottom, lessThanOrEqualTo(laptop.height));
      expect(confirm.width, greaterThan(200));

      await tester.tap(key('save-confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(saver.format, ReportFormat.html);
      expect(saver.name, startsWith('zt-doctor-report-2026'));
      expect(saver.content, startsWith('<!doctype html>'));
      expect(saver.content, contains('FRONT-DESK'));
      final saved = find.text(
        'Saved to /home/dana/Downloads/${saver.name}.html',
      );
      expect(saved, findsOneWidget);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(saver.opened, ['/home/dana/Downloads/${saver.name}.html']);
    });

    testWidgets('the saved note leaves by itself', (tester) async {
      window(tester, laptop);
      await tester.pumpWidget(testApp(FakeProbe(frontDesk())));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('save-report'));
      await tester.pumpAndSettle();
      await tester.tap(key('save-confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(key('saved-snackbar'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(key('saved-snackbar'), findsNothing);
    });

    testWidgets('JSON without names', (tester) async {
      window(tester, laptop);
      final saver = FakeSaver();
      await tester.pumpWidget(testApp(FakeProbe(frontDesk()), saver: saver));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('save-report'));
      await tester.pumpAndSettle();
      await tester.tap(key('save-format-json'));
      await tester.tap(key('save-without-names'));
      await tester.pumpAndSettle();
      await tester.tap(key('save-confirm'));
      await tester.pumpAndSettle();

      expect(saver.format, ReportFormat.json);
      final json = jsonDecode(saver.content!) as Map<String, Object?>;
      expect(json['namesRemoved'], isTrue);
      expect(saver.content, isNot(contains('FRONT-DESK')));
      expect(saver.content, contains('[device]'));
      expect(saver.content, contains('192.168.1.1'));
    });

    testWidgets('on a phone it is shared, in the phone\'s words', (
      tester,
    ) async {
      window(tester, smallPhone);
      final saver = FakeSaver(shares: true);
      await tester.pumpWidget(
        testApp(
          FakeProbe(phone()),
          phone: true,
          platform: DoctorPlatform.android,
          saver: saver,
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();
      await runCheck(tester);
      expect(find.text('Share report'), findsOneWidget);
      await tester.tap(key('save-report'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollToInSheet(tester, key('save-confirm'));
      expectInsideWindow(tester, key('save-confirm'));
      expect(
        find.descendant(of: key('save-confirm'), matching: find.text('Share')),
        findsOneWidget,
      );
      await tester.tap(key('save-confirm'));
      await tester.pumpAndSettle();
      expect(saver.content, contains('Pixel 10 Pro'));
      // The share sheet is the answer: no "saved to" note.
      expect(key('saved-snackbar'), findsNothing);
    });

    testWidgets('a report that cannot be saved says why', (tester) async {
      window(tester, laptop);
      await tester.pumpWidget(
        testApp(
          FakeProbe(frontDesk()),
          saver: FakeSaver(
            error: const FileSystemExceptionLike('disk is full'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('save-report'));
      await tester.pumpAndSettle();
      await tester.tap(key('save-confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('disk is full'), findsOneWidget);
    });

    testWidgets('closing the sheet saves nothing', (tester) async {
      window(tester, laptop);
      final saver = FakeSaver();
      await tester.pumpWidget(testApp(FakeProbe(frontDesk()), saver: saver));
      await tester.pumpAndSettle();
      await runCheck(tester);
      await tester.tap(key('save-report'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(key('save-confirm'), findsNothing);
      expect(saver.content, isNull);
    });
  });

  testWidgets('dark theme: the results draw without errors', (tester) async {
    window(tester, pixel);
    await tester.pumpWidget(
      testApp(FakeProbe(frontDesk()), brightness: Brightness.dark),
    );
    await tester.pumpAndSettle();
    await runCheck(tester);
    await tester.tap(key('finding-rdpNlaOff'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Worth a look'), findsOneWidget);
  });
}

class FileSystemExceptionLike implements Exception {
  const FileSystemExceptionLike(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The save sheet scrolls by itself on a small phone.
Future<void> scrollToInSheet(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}
