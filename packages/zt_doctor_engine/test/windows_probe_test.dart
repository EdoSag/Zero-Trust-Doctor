import 'dart:convert';

import 'package:test/test.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/probe/command_runner.dart';
import 'package:zt_doctor_engine/probe/net_tests.dart';
import 'package:zt_doctor_engine/probe/windows_probe.dart';
import 'package:zt_doctor_engine/probe/windows_script.dart';
import 'package:zt_doctor_engine/rules.dart';

import 'support/devices.dart';

/// What the script prints on a healthy office computer, in the shapes
/// Windows PowerShell 5.1 gives them.
Map<String, Object?> healthy() => {
  'errors': <String, Object?>{},
  'system': {
    'osName': 'Microsoft Windows 11 Pro',
    'osVersion': '10.0.26100',
    'deviceName': 'FRONT-DESK',
    'uptimeSeconds': 172800,
    'memoryTotal': 17179869184,
    'memoryAvailable': 8589934592,
  },
  'disks': [
    {'name': 'C:', 'totalBytes': 511101108224, 'freeBytes': 214748364800},
  ],
  'pendingRestartReasons': <Object?>[],
  'interfaces': [
    {
      'name': 'Ethernet',
      'up': true,
      'addresses': ['192.168.1.20'],
    },
  ],
  'gateways': ['192.168.1.1'],
  'dnsServers': ['192.168.1.1', '9.9.9.9'],
  'gatewayReachable': true,
  'remote': {
    'deny': 0,
    'denyPolicy': null,
    'port': 3389,
    'nla': 1,
    'nlaPolicy': null,
  },
  'rdpService': {
    'name': 'TermService',
    'displayName': 'Remote Desktop Services',
    'state': 'Running',
    'startMode': 'Manual',
    'exitCode': 0,
  },
  'rdpListening': true,
  'firewallRules': [
    {
      'name': 'Remote Desktop - User Mode (TCP-In)',
      'enabled': true,
      'profiles': 7,
    },
  ],
  'categories': ['Private'],
  'firewallOnFor': {'Domain': true, 'Private': true, 'Public': true},
  'licensingEvents': <Object?>[],
  'spooler': {
    'name': 'Spooler',
    'displayName': 'Print Spooler',
    'state': 'Running',
    'startMode': 'Auto',
    'exitCode': 0,
  },
  'printers': [
    {
      'name': 'Office-Laser',
      'driver': 'Generic PCL',
      'port': 'IP_192.168.1.50',
      'workOffline': false,
      'status': 3,
      'extended': 2,
      'state': 0,
      'isDefault': true,
    },
  ],
  'jobsWaiting': 0,
  'printErrors': <Object?>[],
  'stoppedServices': <Object?>[],
  'serviceErrors': <Object?>[],
};

CommandResult printed(Map<String, Object?> data, {String before = ''}) =>
    CommandResult(
      0,
      '${before}ZT-DOCTOR-BEGIN\r\n${jsonEncode(data)}\r\nZT-DOCTOR-END\r\n',
      '',
    );

const online = NetTestResult(dnsWorks: true, byName: true, byAddress: true);

DeviceFacts read(Map<String, Object?> data) =>
    windowsFacts(printed(data), online, readAt: checkTime);

Set<Rule> found(Map<String, Object?> data) => {
  for (final f in findFindings(read(data), now: checkTime)) f.rule,
};

class RecordingRunner implements CommandRunner {
  RecordingRunner(this.answer);

  final CommandResult? answer;
  String? program;
  List<String>? arguments;

  @override
  Future<CommandResult?> run(
    String program,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    this.program = program;
    this.arguments = arguments;
    return answer;
  }
}

class FixedNet implements NetTester {
  const FixedNet();

  @override
  Future<NetTestResult> run() async => online;
}

void main() {
  group('the script', () {
    test('has no double quote: it is one command-line argument', () {
      expect(windowsScript, isNot(contains('"')));
    });

    test('is plain ASCII and fits a Windows command line', () {
      expect(windowsScript.codeUnits.every((c) => c < 128), isTrue);
      // CreateProcess takes 32,767 characters for the whole line.
      expect(windowsScript.length, lessThan(24000));
    });

    test('only reads: none of the words that change a computer', () {
      // Whole cmdlet verbs, so that $ErrorActionPreference and
      // Get-ItemProperty stay allowed.
      final writes = RegExp(
        r'\b(Set|New|Remove|Start|Stop|Restart|Enable|Disable|Clear|Add|'
        r'Rename|Move|Copy|Invoke|Register|Unregister|Install|Uninstall|'
        r'Out|Export)-[A-Za-z]+',
        caseSensitive: false,
      );
      final used = {
        for (final m in writes.allMatches(windowsScript)) m.group(0)!,
      };
      // The firewall's rules are read through its COM object.
      expect(used, {'New-Object'});
      expect(windowsScript, isNot(contains('Invoke-Expression')));
      expect(windowsScript, isNot(contains('DownloadString')));
      expect(windowsScript, isNot(contains('Net.WebClient')));
    });

    test('every part runs inside Part, with a name of area.part', () {
      final names = [
        for (final m in RegExp(
          r"^Part '([a-z]+)\.([a-z]+)'",
          multiLine: true,
        ).allMatches(windowsScript))
          m.group(1)!,
      ];
      expect(names.length, greaterThanOrEqualTo(15));
      expect(
        names.toSet().difference({for (final a in CheckArea.values) a.name}),
        isEmpty,
      );
    });
  });

  group('the probe', () {
    test('runs Windows PowerShell by full path, with no profile', () async {
      final runner = RecordingRunner(printed(healthy()));
      final probe = WindowsProbe(
        runner: runner,
        net: const FixedNet(),
        powershell:
            r'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe',
        now: () => checkTime,
      );
      final facts = await probe.read();
      expect(runner.program, endsWith(r'\v1.0\powershell.exe'));
      expect(runner.arguments, [
        '-NoLogo',
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        '\$ztTestNetwork = \$true\n$windowsScript',
      ]);
      expect(facts.platform, DoctorPlatform.windows);
      expect(facts.network.tested, isTrue);
    });

    test('with the internet test off, nothing is tested', () async {
      final runner = RecordingRunner(printed(healthy()));
      final probe = WindowsProbe(
        runner: runner,
        net: const FixedNet(),
        powershell: 'powershell.exe',
      );
      final facts = await probe.read(testInternet: false);
      expect(facts.network.tested, isFalse);
      expect(facts.network.dnsWorks, isNull);
      // The script is told, and its one ping asks before it runs.
      expect(
        runner.arguments!.last,
        '\$ztTestNetwork = \$false\n$windowsScript',
      );
    });

    test('the gateway ping is the only sender, and it asks first', () {
      final part = RegExp(
        r"Part 'network\.ping' \{(.*?)\n\}\n",
        dotAll: true,
      ).firstMatch(windowsScript)!.group(1)!;
      expect(part, contains(r'if ($ztTestNetwork -ne $false -and'));
      expect(
        'Test-Connection'.allMatches(windowsScript).length,
        'Test-Connection'.allMatches(part).length,
      );
      for (final sender in const [
        'Test-NetConnection',
        'Invoke-WebRequest',
        'Invoke-RestMethod',
        'Resolve-DnsName',
        'ping.exe',
        'nslookup',
      ]) {
        expect(windowsScript, isNot(contains(sender)), reason: sender);
      }
      for (final on in const [true, false]) {
        expect(windowsCommand(testInternet: on), isNot(contains('"')));
      }
    });
  });

  group('reading the answer', () {
    test('a healthy computer has nothing to point out', () {
      final facts = read(healthy());
      expect(facts.errors, isEmpty);
      expect(facts.system.deviceName, 'FRONT-DESK');
      expect(facts.system.uptime, const Duration(days: 2));
      expect(facts.system.pendingRestart, isFalse);
      expect(facts.system.disks.single.name, 'C:');
      expect(facts.network.addresses, ['192.168.1.20']);
      expect(facts.remote!.rdpEnabled, isTrue);
      expect(facts.remote!.nla, isTrue);
      expect(facts.printing!.printers!.single.isDefault, isTrue);
      expect(found(healthy()), {
        Rule.remoteOk,
        Rule.printingOk,
        Rule.networkOk,
        Rule.servicesOk,
        Rule.systemOk,
      });
    });

    test('lines before the markers are ignored', () {
      final facts = windowsFacts(
        printed(healthy(), before: 'WARNING: something from a module\r\n'),
        online,
        readAt: checkTime,
      );
      expect(facts.errors, isEmpty);
    });

    test('a list of one printed as the thing itself is still read', () {
      final data = healthy()
        ..['gateways'] = '192.168.1.1'
        ..['disks'] = {'name': 'C:', 'totalBytes': 100, 'freeBytes': 50}
        ..['printers'] = {
          'name': 'Office-Laser',
          'workOffline': false,
          'status': 3,
          'extended': 2,
          'state': 0,
          'isDefault': true,
        };
      final facts = read(data);
      expect(facts.network.gateways, ['192.168.1.1']);
      expect(facts.system.disks.single.freeBytes, 50);
      expect(facts.printing!.printers!.single.name, 'Office-Laser');
    });

    test('Remote Desktop off in Settings', () {
      final data = healthy();
      (data['remote']! as Map)['deny'] = 1;
      expect(read(data).remote!.rdpEnabled, isFalse);
      expect(found(data), contains(Rule.rdpOff));
    });

    test('a policy wins over the switch in Settings, both ways', () {
      final off = healthy();
      (off['remote']! as Map)
        ..['deny'] = 0
        ..['denyPolicy'] = 1;
      expect(read(off).remote!.rdpEnabled, isFalse);
      expect(found(off), contains(Rule.rdpOffByPolicy));

      final on = healthy();
      (on['remote']! as Map)
        ..['deny'] = 1
        ..['denyPolicy'] = 0
        ..['nla'] = 0
        ..['nlaPolicy'] = 1;
      expect(read(on).remote!.rdpEnabled, isTrue);
      expect(read(on).remote!.nla, isTrue);
    });

    test(
      'a printer is offline or paused by any of Windows\' three numbers',
      () {
        PrinterFacts printer(Map<String, Object?> values) {
          final data = healthy()
            ..['printers'] = [
              {
                'name': 'P',
                'workOffline': false,
                'status': 3,
                'extended': 2,
                'state': 0,
                ...values,
              },
            ];
          return read(data).printing!.printers!.single;
        }

        expect(printer({'workOffline': true}).offline, isTrue);
        expect(printer({'status': 7}).offline, isTrue);
        expect(printer({'extended': 7}).offline, isTrue);
        expect(printer({'state': 0x80}).offline, isTrue);
        expect(printer({'extended': 8}).paused, isTrue);
        expect(printer({'state': 1}).paused, isTrue);
        expect(printer({}).offline, isFalse);
        expect(printer({}).paused, isFalse);
      },
    );

    test('a stopped spooler is one finding, not three "could not read"', () {
      final data = healthy()
        ..['spooler'] = {
          'name': 'Spooler',
          'state': 'Stopped',
          'startMode': 'Auto',
          'exitCode': 1067,
        }
        ..remove('printers')
        ..remove('jobsWaiting')
        ..['errors'] = {
          'printing.printers': 'The spooler service is not running.',
          'printing.jobs': 'The spooler service is not running.',
          'services.log': 'Access is denied.',
        };
      final facts = read(data);
      expect(facts.errors.keys, ['services.log']);
      final printing = findFindings(
        facts,
        now: checkTime,
      ).where((f) => f.area == CheckArea.printing);
      expect(printing.map((f) => f.rule), [Rule.spoolerStopped]);
    });

    test('a part the script could not read is named with its reason', () {
      final data = healthy()
        ..remove('firewallRules')
        ..['errors'] = {
          'remote.firewall': 'Access  is denied.\r\n   at line 1',
        };
      final facts = read(data);
      expect(facts.remote!.firewallRules, isNull);
      expect(facts.errors['remote.firewall'], 'Access is denied. at line 1');
    });

    test('events keep their time, source and id', () {
      final data = healthy()
        ..['serviceErrors'] = [
          {
            'time': '2026-11-28T07:15:00.0000000Z',
            'id': 7031,
            'source': 'Service Control Manager',
            'message': 'The Backup Agent service terminated unexpectedly.',
          },
        ];
      final event = read(data).services!.errors.single;
      expect(event.id, 7031);
      expect(event.time, DateTime.utc(2026, 11, 28, 7, 15));
      expect(found(data), contains(Rule.serviceErrorsLogged));
    });

    test('Hebrew in a name survives as JSON escapes', () {
      final escaped = jsonEncode(
        healthy()..['gateways'] = ['192.168.1.1'],
      ).replaceFirst('Office-Laser', r'\u05de\u05d3\u05e4\u05e1\u05ea');
      final facts = windowsFacts(
        CommandResult(0, 'ZT-DOCTOR-BEGIN\n$escaped\nZT-DOCTOR-END\n', ''),
        online,
        readAt: checkTime,
      );
      expect(facts.printing!.printers!.single.name, 'מדפסת');
    });
  });

  group('when PowerShell fails', () {
    test('it did not start', () {
      final facts = windowsFacts(null, online, readAt: checkTime);
      expect(facts.errors.keys, ['all']);
      final findings = findFindings(facts, now: checkTime);
      expect(findings.map((f) => f.rule), [Rule.couldNotCheck]);
    });

    test('it printed something else', () {
      final facts = windowsFacts(
        const CommandResult(1, '', 'This program is blocked by group policy.'),
        null,
        readAt: checkTime,
      );
      expect(facts.errors['all'], contains('exit code 1'));
      expect(facts.errors['all'], contains('blocked by group policy'));
    });

    test('it was cut off before the end marker', () {
      final facts = windowsFacts(
        const CommandResult(0, 'ZT-DOCTOR-BEGIN\n{"system":{', ''),
        online,
        readAt: checkTime,
      );
      expect(facts.errors.keys, ['all']);
    });
  });
}
