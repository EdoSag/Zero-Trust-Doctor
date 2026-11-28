import 'dart:convert';

import 'package:test/test.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/report.dart';
import 'package:zt_doctor_engine/texts.dart';

import 'support/devices.dart';

final en = DoctorTexts.of('en');
final he = DoctorTexts.of('he');

/// A front-desk computer with a paused printer and Remote Desktop without
/// Network Level Authentication.
DoctorReport troubled() => DoctorReport.of(
  windowsPc(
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
      service: spooler,
      printers: [
        PrinterFacts(
          name: 'Dana-Printer',
          paused: true,
          isDefault: true,
          port: r'\\FRONT-DESK\Dana-Printer',
          status: 'PrinterStatus 6',
        ),
      ],
      jobsWaiting: 0,
    ),
    services: const ServicesFacts(
      stopped: [
        ServiceFacts(
          name: 'BackupAgent',
          displayName: 'Backup Agent',
          running: false,
          state: 'Stopped',
          startMode: 'Auto',
          exitCode: 1067,
        ),
      ],
    ),
    errors: const {'printing.log': r'No access for user FRONT-DESK\dana <b>'},
  ),
  appVersion: '0.1.0',
  now: checkTime,
);

DoctorReport healthy() =>
    DoctorReport.of(windowsPc(), appVersion: '0.1.0', now: checkTime);

void main() {
  group('the counts', () {
    test('problems and warnings', () {
      final report = troubled();
      expect(report.problems, 0);
      expect(report.warnings, 3);
      expect(report.summary(en), 'Problems: 0. Worth a look: 3.');
      expect(healthy().summary(en), 'No problems found');
      expect(healthy().summary(he), isNot('No problems found'));
    });

    test('areas in the order of the report, with their heaviest finding', () {
      final report = troubled();
      expect(report.areas, [
        CheckArea.remote,
        CheckArea.printing,
        CheckArea.network,
        CheckArea.services,
        CheckArea.system,
      ]);
      expect(report.worstIn(CheckArea.printing), Severity.warning);
      expect(report.worstIn(CheckArea.network), Severity.ok);
      expect(report.worstIn(CheckArea.battery), isNull);
    });
  });

  group('JSON', () {
    test('has the fields a script needs, and round-trips', () {
      final json =
          jsonDecode(troubled().toJsonText(en)) as Map<String, Object?>;
      expect(json['tool'], 'Zero-Trust Doctor');
      expect(json['version'], '0.1.0');
      expect(json['schema'], 1);
      expect(json['language'], 'en');
      expect(json['readAt'], '2026-11-28T19:05:00.000Z');
      expect(json['readOnly'], isTrue);
      expect(json['namesRemoved'], isFalse);
      expect(json['internetTest'], isTrue);
      expect(json['summary'], {'problems': 0, 'warnings': 3});

      final findings = (json['findings']! as List).cast<Map<String, Object?>>();
      final paused = findings.singleWhere(
        (f) => f['id'] == 'printerPaused:Dana-Printer',
      );
      expect(paused['rule'], 'printerPaused');
      expect(paused['area'], 'printing');
      expect(paused['severity'], 'warning');
      expect(paused['confidence'], 'high');
      expect(paused['title'], contains('Dana-Printer'));
      expect(paused['meaning'], isNotEmpty);
      expect(paused['next'], isNotEmpty);
      expect((paused['evidence']! as List).single, contains('Dana-Printer'));

      final facts = json['facts']! as Map<String, Object?>;
      expect(facts['platform'], 'windows');
      expect((facts['system']! as Map)['deviceName'], 'FRONT-DESK');
      expect(facts['errors'], {
        'printing.log': r'No access for user FRONT-DESK\dana <b>',
      });
    });

    test('ids and evidence are the same in Hebrew: only the words change', () {
      List<Map<String, Object?>> findings(DoctorTexts t) =>
          ((troubled().toJson(t)['findings']! as List)).cast();
      final a = findings(en);
      final b = findings(he);
      expect([for (final f in b) f['id']], [for (final f in a) f['id']]);
      expect(
        [for (final f in b) f['evidence']],
        [for (final f in a) f['evidence']],
      );
      expect(b.first['title'], isNot(a.first['title']));
      expect(troubled().toJson(he)['language'], 'he');
    });
  });

  group('without names', () {
    test('the device, the user and the printers are replaced everywhere', () {
      final report = troubled();
      final redact = report.redactor(userNames: ['dana']);
      for (final text in [
        report.toJsonText(en, redact: redact),
        report.toHtml(en, redact: redact),
        report.toText(en, redact: redact, includeFine: true),
      ]) {
        expect(text, isNot(contains('FRONT-DESK')));
        expect(text.toLowerCase(), isNot(contains('dana')));
        expect(text, contains('[device]'));
        expect(text, contains('[printer 1]'));
        expect(text, contains('[user]'));
        // Addresses stay: whoever helps needs them.
        expect(text, contains('192.168.1.1'));
      }
      final json = jsonDecode(report.toJsonText(en, redact: redact)) as Map;
      expect(json['namesRemoved'], isTrue);
      expect(
        report.toText(en, redact: redact),
        contains(en.word('namesRemoved')),
      );
    });

    test(
      'without the choice, nothing is replaced and nothing claims it was',
      () {
        final text = troubled().toText(en);
        expect(text, contains('FRONT-DESK'));
        expect(text, isNot(contains(en.word('namesRemoved'))));
      },
    );

    test('a name is replaced as a whole word only, in any case', () {
      final redact = Redactor({
        'print': '[user]',
        'PC': '[device]',
        'PC-2': '[other]',
      });
      expect(redact.apply('printer Print spooler'), 'printer [user] spooler');
      // The longer name first, so PC-2 is not cut into [device]-2.
      expect(redact.apply('pc-2 and PC'), '[other] and [device]');
      expect(redact.apply('EPC1'), 'EPC1');
    });

    test('a one-letter name is never used: it would eat the report', () {
      expect(
        Redactor({'a': '[user]'}).apply('a paused printer'),
        'a paused printer',
      );
    });
  });

  group('the web page', () {
    test('is one self-contained page that loads nothing', () {
      final html = troubled().toHtml(en);
      expect(html, startsWith('<!doctype html>'));
      expect(html, contains('<html lang="en" dir="ltr">'));
      expect(html, contains('<meta charset="utf-8">'));
      expect(html, isNot(contains('<script')));
      expect(html, isNot(contains('<img')));
      expect(html, isNot(contains('<link')));
      expect(html, isNot(contains('http://')));
      expect(html, isNot(contains('https://')));
      expect(html, isNot(contains('url(')));
      expect(html.trimRight(), endsWith('</html>'));
    });

    test('what was read from the device can never become markup', () {
      final html = troubled().toHtml(en);
      expect(html, isNot(contains('dana <b>')));
      expect(html, contains(r'FRONT-DESK\dana &lt;b&gt;'));
    });

    test('Hebrew reads right to left, with the evidence left to right', () {
      final html = troubled().toHtml(he);
      expect(html, contains('<html lang="he" dir="rtl">'));
      expect(html, contains('<pre dir="ltr">'));
      expect(html, contains(he.word('reportTitle')));
    });

    test('says what was sent', () {
      expect(healthy().toHtml(en), contains(en.word('sentTested')));
      final quiet = DoctorReport.of(
        windowsPc(
          network: const NetworkFacts(
            interfaces: [
              InterfaceFacts(
                name: 'Ethernet',
                up: true,
                addresses: ['192.168.1.20'],
              ),
            ],
            gateways: ['192.168.1.1'],
            dnsServers: ['192.168.1.1'],
            tested: false,
          ),
        ),
        appVersion: '0.1.0',
        now: checkTime,
      );
      expect(quiet.toHtml(en), contains(en.word('sentNothing')));
      expect(quiet.toHtml(en), isNot(contains(en.word('sentTested'))));
      expect(quiet.toJson(en)['internetTest'], isFalse);
    });
  });

  group('plain text', () {
    test('leaves out what was fine unless asked', () {
      final short = healthy().toText(en);
      expect(short, contains('No problems found'));
      expect(short, isNot(contains('[${en.severity(Severity.ok)}]')));
      final long = healthy().toText(en, includeFine: true);
      expect(long, contains('[${en.severity(Severity.ok)}]'));
    });

    test('a finding has its meaning, next step, confidence and evidence', () {
      final text = troubled().toText(en);
      final at = text.indexOf('Dana-Printer');
      expect(at, greaterThan(0));
      final block = text.substring(at, text.indexOf('\n\n', at));
      expect(block, contains('${en.word('meaning')}:'));
      expect(block, contains('${en.word('next')}:'));
      expect(block, contains('${en.word('confidence')}:'));
      expect(block, contains('    - '));
    });
  });
}
