import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_doctor/app/android_probe.dart';
import 'package:zerotrust_doctor/app/save_report.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/probe/net_tests.dart';
import 'package:zt_doctor_engine/rules.dart';

import '../../packages/zt_doctor_engine/test/support/devices.dart';

/// What `DeviceHealth.kt` answers on a healthy phone, in the types the
/// platform channel delivers.
Map<Object?, Object?> healthy() => <Object?, Object?>{
  'system': <Object?, Object?>{
    'osName': 'Android 16',
    'osVersion': 'API 36',
    'deviceName': 'Google Pixel 10 Pro',
    'uptimeSeconds': 345600,
    'securityPatch': '2026-11-05',
    'autoTime': true,
  },
  'disks': <Object?>[
    <Object?, Object?>{
      'name': 'Storage',
      'totalBytes': 256 * gib,
      'freeBytes': 120 * gib,
    },
  ],
  'memory': <Object?, Object?>{
    'total': 16 * gib,
    'available': 6 * gib,
    'low': false,
  },
  'network': <Object?, Object?>{
    'transport': 'wifi',
    'validated': true,
    'captivePortal': false,
    'vpn': false,
    'privateDnsMode': 'opportunistic',
    'privateDnsActive': true,
    'wifiSignalDbm': -58,
    'airplaneMode': false,
    'dataSaver': false,
    'dnsServers': <Object?>['192.168.1.1'],
    'gateways': <Object?>['192.168.1.1'],
    'interfaces': <Object?>[
      <Object?, Object?>{
        'name': 'wlan0',
        'up': true,
        'addresses': <Object?>['192.168.1.33'],
      },
    ],
  },
  'battery': <Object?, Object?>{
    'level': 81,
    'health': 'good',
    'temperatureC': 29.4,
    'charging': false,
    'powerSave': false,
    'cycles': 133,
  },
  'errors': <Object?, Object?>{},
};

const online = NetTestResult(dnsWorks: true, byName: true, byAddress: true);

class FixedNet implements NetTester {
  const FixedNet();

  @override
  Future<NetTestResult> run() async => online;
}

Set<Rule> rules(DeviceFacts facts) => {
  for (final f in findFindings(facts, now: checkTime)) f.rule,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a healthy phone', () {
    final facts = androidFacts(
      healthy(),
      online,
      tested: true,
      readAt: checkTime,
    );
    expect(facts.platform, DoctorPlatform.android);
    expect(facts.errors, isEmpty);
    expect(facts.system.deviceName, 'Google Pixel 10 Pro');
    expect(facts.system.uptime, const Duration(days: 4));
    expect(facts.system.securityPatch, '2026-11-05');
    expect(facts.network.transport, 'wifi');
    expect(facts.network.wifiSignalDbm, -58);
    expect(facts.battery!.temperatureC, 29.4);
    expect(facts.battery!.cycles, 133);
    // A phone has no remote desktop, printers or services to read.
    expect(facts.remote, isNull);
    expect(facts.printing, isNull);
    expect(facts.services, isNull);
    expect(rules(facts), {Rule.networkOk, Rule.systemOk, Rule.batteryOk});
  });

  test('what Android would not say stays unknown, and fires nothing', () {
    final data = healthy();
    (data['network']! as Map)
      ..remove('wifiSignalDbm')
      ..remove('privateDnsMode')
      ..remove('validated');
    (data['battery']! as Map)
      ..remove('cycles')
      ..remove('health');
    (data['system']! as Map).remove('securityPatch');
    final facts = androidFacts(data, online, tested: true, readAt: checkTime);
    expect(facts.network.wifiSignalDbm, isNull);
    expect(facts.network.validated, isNull);
    expect(facts.battery!.health, isNull);
    expect(rules(facts), {Rule.networkOk, Rule.systemOk, Rule.batteryOk});
  });

  test('a tablet without a battery has no battery area', () {
    final data = healthy()..remove('battery');
    final facts = androidFacts(data, online, tested: true, readAt: checkTime);
    expect(facts.battery, isNull);
    expect(rules(facts), isNot(contains(Rule.batteryOk)));
  });

  test('a part the phone could not read is named', () {
    final data = healthy()
      ..['errors'] = <Object?, Object?>{'battery.state': 'No battery service'};
    final facts = androidFacts(data, online, tested: true, readAt: checkTime);
    final missing = findFindings(
      facts,
      now: checkTime,
    ).singleWhere((f) => f.rule == Rule.couldNotCheck);
    expect(missing.area, CheckArea.battery);
    expect(rules(facts), isNot(contains(Rule.batteryOk)));
  });

  test('no answer at all is one finding', () {
    final facts = androidFacts(
      null,
      online,
      tested: true,
      readAt: checkTime,
      failure: 'MissingPluginException',
    );
    final found = findFindings(facts, now: checkTime);
    expect(found.map((f) => f.rule), [Rule.couldNotCheck]);
    expect(found.single.evidence, ['MissingPluginException']);
  });

  group('through the channel', () {
    const channel = MethodChannel('zt_doctor/device');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('asks the phone once, with "read"', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return healthy();
      });
      final facts = await AndroidProbe(
        net: const FixedNet(),
        now: () => checkTime,
      ).read();
      expect(calls, ['read']);
      expect(facts.readAt, checkTime);
      expect(facts.network.tested, isTrue);
      expect(facts.system.osName, 'Android 16');
    });

    test('with the internet test off, nothing is tested', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => healthy());
      final facts = await AndroidProbe(
        net: const FixedNet(),
      ).read(testInternet: false);
      expect(facts.network.tested, isFalse);
      expect(facts.network.dnsWorks, isNull);
      expect(rules(facts), contains(Rule.internetNotTested));
    });

    test('a phone that throws is reported, not crashed on', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            throw PlatformException(code: 'boom', message: 'No rights'),
      );
      final facts = await AndroidProbe(net: const FixedNet()).read();
      expect(facts.errors['all'], contains('No rights'));
    });
  });

  test('a report file is named by the time of the check', () {
    expect(
      reportFileName(DateTime(2026, 11, 28, 21, 5)),
      'zt-doctor-report-20261128-2105',
    );
    expect(ReportFormat.html.extension, 'html');
    expect(ReportFormat.json.mimeType, 'application/json');
  });
}
