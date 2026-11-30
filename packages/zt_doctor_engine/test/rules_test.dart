import 'package:test/test.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/texts.dart';

import 'support/devices.dart';

/// Every value a text asks for must be given by the rule that fires it,
/// or the screen would show a question mark in its place.
void expectReadable(DeviceFacts facts) {
  for (final f in check(facts)) {
    for (final t in [DoctorTexts.of('en'), DoctorTexts.of('he')]) {
      final text = t.rules[f.rule]!;
      for (final template in [text.title, text.meaning, text.next]) {
        expect(
          f.values.keys,
          containsAll(placeholdersOf(template)),
          reason: '${f.rule.name} (${t.languageCode}): $template',
        );
      }
    }
  }
}

void main() {
  group('a healthy device', () {
    test('Windows: every area says it is fine, nothing else', () {
      final facts = windowsPc();
      expect(rulesOf(facts), {
        Rule.remoteOk,
        Rule.printingOk,
        Rule.networkOk,
        Rule.servicesOk,
        Rule.systemOk,
      });
      expectReadable(facts);
    });

    test('Linux: fine, with printing named as not installed', () {
      final facts = linuxPc();
      expect(rulesOf(facts), {
        Rule.remoteOk,
        Rule.printingNotInstalled,
        Rule.networkOk,
        Rule.servicesOk,
        Rule.systemOk,
      });
      expectReadable(facts);
    });

    test('Android: fine, with a battery line', () {
      final facts = phone();
      expect(rulesOf(facts), {Rule.networkOk, Rule.systemOk, Rule.batteryOk});
      expectReadable(facts);
    });
  });

  group('Remote Desktop', () {
    test('switched off is a fact, and nothing else is judged', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: false,
          rdpService: ServiceFacts(name: 'TermService', running: false),
          rdpListening: false,
          firewallRules: [],
        ),
      );
      final remote = check(facts).where((f) => f.area == CheckArea.remote);
      expect(remote.map((f) => f.rule), [Rule.rdpOff]);
      expect(remote.single.severity, Severity.info);
    });

    test('switched off by policy names the policy', () {
      final facts = windowsPc(
        remote: const RemoteFacts(rdpEnabled: false, rdpDeniedByPolicy: true),
      );
      final finding = one(facts, Rule.rdpOffByPolicy);
      expect(finding.evidence.single, contains('Policies'));
      expect(rulesOf(facts), isNot(contains(Rule.rdpOff)));
    });

    test('on with the service stopped is a problem', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: true,
          rdpPort: 3389,
          nla: true,
          rdpService: ServiceFacts(
            name: 'TermService',
            running: false,
            state: 'Stopped',
            startMode: 'Disabled',
            exitCode: 0,
          ),
          rdpListening: false,
          firewallRules: [rdpRule],
        ),
      );
      final finding = one(facts, Rule.rdpServiceStopped);
      expect(finding.severity, Severity.problem);
      expect(finding.evidence.single, contains('Stopped'));
      // The stopped service explains the missing listener: say it once.
      expect(rulesOf(facts), isNot(contains(Rule.rdpNotListening)));
      expect(rulesOf(facts), isNot(contains(Rule.remoteOk)));
      expectReadable(facts);
    });

    test('on, service running, nothing listening', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: true,
          rdpPort: 3389,
          nla: true,
          rdpService: termService,
          rdpListening: false,
          firewallRules: [rdpRule],
        ),
      );
      expect(one(facts, Rule.rdpNotListening).values['port'], '3389');
      expectReadable(facts);
    });

    test('the firewall blocks it on the kind of network in use', () {
      final facts = windowsPc(
        network: const NetworkFacts(
          interfaces: [
            InterfaceFacts(name: 'Wi-Fi', up: true, addresses: ['10.1.1.9']),
          ],
          gateways: ['10.1.1.1'],
          dnsServers: ['10.1.1.1'],
          gatewayReachable: true,
          dnsWorks: true,
          reachableByName: true,
          reachableByAddress: true,
          categories: ['Public'],
        ),
        remote: const RemoteFacts(
          rdpEnabled: true,
          nla: true,
          rdpService: termService,
          rdpListening: true,
          // Allowed on Domain and Private only.
          firewallRules: [
            FirewallRuleFacts(
              name: 'Remote Desktop',
              enabled: true,
              profiles: 3,
            ),
          ],
          firewallOnFor: {'Domain': true, 'Private': true, 'Public': true},
        ),
      );
      final finding = one(facts, Rule.rdpFirewallBlocked);
      expect(finding.values['network'], 'Public');
      expect(finding.evidence.first, 'Connected network: Public');
      expectReadable(facts);
    });

    test('a disabled rule does not count as allowed', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: true,
          nla: true,
          rdpService: termService,
          rdpListening: true,
          firewallRules: [
            FirewallRuleFacts(
              name: 'Remote Desktop',
              enabled: false,
              profiles: 7,
            ),
          ],
          firewallOnFor: {'Private': true},
        ),
      );
      expect(rulesOf(facts), contains(Rule.rdpFirewallBlocked));
    });

    test('a firewall that is off for this network blocks nothing', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: true,
          nla: true,
          rdpService: termService,
          rdpListening: true,
          firewallRules: [],
          firewallOnFor: {'Private': false},
        ),
      );
      expect(rulesOf(facts), isNot(contains(Rule.rdpFirewallBlocked)));
      expect(rulesOf(facts), contains(Rule.remoteOk));
    });

    test('firewall rules that could not be read never fire the rule', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: true,
          nla: true,
          rdpService: termService,
          rdpListening: true,
        ),
        errors: const {'remote.firewall': 'Access is denied.'},
      );
      expect(rulesOf(facts), isNot(contains(Rule.rdpFirewallBlocked)));
      // And the area does not claim to be fine either.
      expect(rulesOf(facts), isNot(contains(Rule.remoteOk)));
      final missing = one(facts, Rule.couldNotCheck);
      expect(missing.area, CheckArea.remote);
      expect(missing.evidence.single, 'Access is denied.');
      expectReadable(facts);
    });

    test('a custom port and no NLA are named', () {
      final facts = windowsPc(
        remote: const RemoteFacts(
          rdpEnabled: true,
          rdpPort: 3390,
          nla: false,
          rdpService: termService,
          rdpListening: true,
          firewallRules: [rdpRule],
        ),
      );
      expect(one(facts, Rule.rdpCustomPort).values['port'], '3390');
      expect(one(facts, Rule.rdpNlaOff).severity, Severity.warning);
      expectReadable(facts);
    });

    test('licensing events are shown even when Remote Desktop is off', () {
      final facts = windowsPc(
        remote: RemoteFacts(
          rdpEnabled: false,
          licensingEvents: [
            EventFacts(
              time: DateTime.utc(2026, 11, 27, 8),
              source: 'TerminalServices-RemoteConnectionManager',
              id: 1128,
              message: 'The RD Licensing grace period has expired.',
            ),
          ],
        ),
      );
      final finding = one(facts, Rule.rdpLicensingEvents);
      expect(finding.evidence.single, contains('1128'));
      expectReadable(facts);
    });
  });

  group('remote access on Linux', () {
    test('an enabled ssh that is not running is worth a look', () {
      final facts = linuxPc(
        remote: const RemoteFacts(
          units: [
            ServiceFacts(
              name: 'ssh.service',
              running: false,
              state: 'failed',
              startMode: 'enabled',
            ),
          ],
          listeningPorts: [],
        ),
      );
      expect(one(facts, Rule.remoteServiceStopped).subject, 'ssh.service');
      expectReadable(facts);
    });

    test('a disabled ssh is off on purpose', () {
      final facts = linuxPc(
        remote: const RemoteFacts(
          units: [
            ServiceFacts(
              name: 'ssh.service',
              running: false,
              state: 'inactive',
              startMode: 'disabled',
            ),
          ],
        ),
      );
      expect(rulesOf(facts), contains(Rule.remoteNone));
      expect(rulesOf(facts), isNot(contains(Rule.remoteServiceStopped)));
    });

    test('a firewall beside a running ssh is named, not judged', () {
      final facts = linuxPc(
        remote: const RemoteFacts(
          units: [
            ServiceFacts(name: 'ssh.service', running: true, state: 'active'),
          ],
          listeningPorts: [22],
          firewall: 'ufw',
        ),
      );
      expect(one(facts, Rule.remoteFirewallOn).severity, Severity.info);
      expect(rulesOf(facts), contains(Rule.remoteOk));
      expectReadable(facts);
    });
  });

  group('printing', () {
    test('a stopped spooler is the one finding of the area', () {
      final facts = windowsPc(
        printing: const PrintingFacts(
          installed: true,
          service: ServiceFacts(
            name: 'Spooler',
            running: false,
            state: 'Stopped',
            startMode: 'Auto',
            exitCode: 1067,
          ),
        ),
      );
      final printing = check(facts).where((f) => f.area == CheckArea.printing);
      expect(printing.map((f) => f.rule), [Rule.spoolerStopped]);
      expect(printing.single.evidence.single, contains('1067'));
      expectReadable(facts);
    });

    test('offline, paused, stuck jobs and logged errors', () {
      final facts = windowsPc(
        printing: PrintingFacts(
          installed: true,
          service: spooler,
          printers: const [
            PrinterFacts(name: 'Office-Laser', offline: true, isDefault: true),
            PrinterFacts(name: 'Labels', paused: true),
          ],
          jobsWaiting: 3,
          oldestJobAge: const Duration(hours: 5),
          errors: [
            EventFacts(
              time: DateTime.utc(2026, 11, 28, 9),
              source: 'Microsoft-Windows-PrintService',
              id: 372,
              message: 'The document failed to print.',
            ),
          ],
        ),
      );
      expect(one(facts, Rule.printerOffline).subject, 'Office-Laser');
      expect(one(facts, Rule.printerPaused).subject, 'Labels');
      expect(one(facts, Rule.printJobsStuck).values['count'], '3');
      expect(rulesOf(facts), isNot(contains(Rule.printJobsWaiting)));
      expect(
        one(facts, Rule.printErrorsLogged).evidence.single,
        contains('372'),
      );
      expect(rulesOf(facts), isNot(contains(Rule.printingOk)));
      expectReadable(facts);
    });

    test('fresh jobs are only a fact', () {
      final facts = windowsPc(
        printing: const PrintingFacts(
          installed: true,
          service: spooler,
          printers: [officePrinter],
          jobsWaiting: 1,
          oldestJobAge: Duration(minutes: 2),
        ),
      );
      expect(one(facts, Rule.printJobsWaiting).severity, Severity.info);
      expect(rulesOf(facts), contains(Rule.printingOk));
      expectReadable(facts);
    });

    test('no printer, and no default printer', () {
      expect(
        rulesOf(
          windowsPc(
            printing: const PrintingFacts(
              installed: true,
              service: spooler,
              printers: [],
            ),
          ),
        ),
        contains(Rule.noPrinters),
      );
      expect(
        rulesOf(
          windowsPc(
            printing: const PrintingFacts(
              installed: true,
              service: spooler,
              printers: [PrinterFacts(name: 'Labels')],
            ),
          ),
        ),
        contains(Rule.noDefaultPrinter),
      );
    });
  });

  group('network', () {
    test('no address at all', () {
      final facts = windowsPc(
        network: const NetworkFacts(
          interfaces: [],
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: false,
        ),
      );
      final network = check(facts).where((f) => f.area == CheckArea.network);
      expect(network.map((f) => f.rule), [Rule.noNetwork]);
    });

    test('adapters that could not be read are not "no network"', () {
      final facts = windowsPc(
        network: const NetworkFacts(interfaces: []),
        errors: const {'network.interfaces': 'Access is denied.'},
      );
      expect(rulesOf(facts), isNot(contains(Rule.noNetwork)));
      expect(rulesOf(facts), isNot(contains(Rule.networkOk)));
    });

    test('a phone whose network could not be read is not "no network"', () {
      final facts = phone(
        network: const NetworkFacts(),
        errors: const {'network.interfaces': 'java.lang.SecurityException'},
      );
      final found = rulesOf(facts);
      expect(found, isNot(contains(Rule.noNetwork)));
      expect(found, isNot(contains(Rule.networkOk)));
      final missing = check(
        facts,
      ).where((f) => f.rule == Rule.couldNotCheck).single;
      expect(missing.area, CheckArea.network);
    });

    test('a phone that says "none" has no network', () {
      final facts = phone(
        network: const NetworkFacts(transport: 'none', airplaneMode: false),
      );
      expect(rulesOf(facts), contains(Rule.noNetwork));
    });

    test('an IPv4 address without a gateway is a finding', () {
      final facts = linuxPc(
        network: const NetworkFacts(
          interfaces: [
            InterfaceFacts(name: 'enp3s0', up: true, addresses: ['10.0.0.7']),
          ],
          dnsServers: ['10.0.0.1'],
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: false,
        ),
      );
      expect(rulesOf(facts), contains(Rule.noGateway));
    });

    test('an IPv6-only connection is not "no gateway"', () {
      final facts = linuxPc(
        network: const NetworkFacts(
          interfaces: [
            InterfaceFacts(
              name: 'enp3s0',
              up: true,
              addresses: ['2001:db8::7', 'fe80::a00:27ff:fe4e:66a1'],
            ),
          ],
          dnsServers: ['2001:db8::53'],
          dnsWorks: true,
          reachableByName: true,
          reachableByAddress: false,
        ),
      );
      expect(rulesOf(facts), isNot(contains(Rule.noGateway)));
    });

    test('a 169.254 address means no answer from the router', () {
      final facts = windowsPc(
        network: const NetworkFacts(
          interfaces: [
            InterfaceFacts(
              name: 'Ethernet',
              up: true,
              addresses: ['169.254.7.9'],
            ),
          ],
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: false,
        ),
      );
      expect(one(facts, Rule.selfAssignedAddress).subject, 'Ethernet');
      // One cause, said once.
      expect(rulesOf(facts), isNot(contains(Rule.noInternet)));
      expectReadable(facts);
    });

    test('a 169.254 address beside a real one is not a finding', () {
      final facts = windowsPc(
        network: const NetworkFacts(
          interfaces: [
            InterfaceFacts(
              name: 'vEthernet',
              up: true,
              addresses: ['192.168.1.20', '169.254.7.9'],
            ),
          ],
          gateways: ['192.168.1.1'],
          dnsServers: ['192.168.1.1'],
          gatewayReachable: true,
          dnsWorks: true,
          reachableByName: true,
          reachableByAddress: true,
          categories: ['Private'],
        ),
      );
      expect(rulesOf(facts), isNot(contains(Rule.selfAssignedAddress)));
      expect(rulesOf(facts), contains(Rule.networkOk));
    });

    test('names fail while addresses work: DNS', () {
      final facts = windowsPc(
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
          gatewayReachable: true,
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: true,
          categories: ['Private'],
        ),
      );
      final finding = one(facts, Rule.dnsFailing);
      expect(finding.severity, Severity.problem);
      expect(finding.evidence, contains('Name lookup of zerotrust.bz: failed'));
      expect(rulesOf(facts), isNot(contains(Rule.noInternet)));
    });

    test('nothing reachable and the router silent: the router', () {
      final facts = windowsPc(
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
          gatewayReachable: false,
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: false,
          categories: ['Private'],
        ),
      );
      expect(
        one(facts, Rule.gatewayUnreachable).values['gateway'],
        '192.168.1.1',
      );
      expect(rulesOf(facts), isNot(contains(Rule.noInternet)));
      expectReadable(facts);
    });

    test('nothing reachable and the router answers: the line', () {
      final facts = windowsPc(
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
          gatewayReachable: true,
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: false,
          categories: ['Private'],
        ),
      );
      expect(rulesOf(facts), contains(Rule.noInternet));
    });

    test('behind a proxy, closed direct connections are not a finding', () {
      final facts = windowsPc(
        network: const NetworkFacts(
          interfaces: [
            InterfaceFacts(
              name: 'Ethernet',
              up: true,
              addresses: ['10.2.0.20'],
            ),
          ],
          gateways: ['10.2.0.1'],
          dnsServers: ['10.2.0.2'],
          gatewayReachable: true,
          dnsWorks: true,
          reachableByName: false,
          reachableByAddress: false,
          proxy: 'proxy.office.example:3128',
          categories: ['DomainAuthenticated'],
        ),
      );
      expect(rulesOf(facts), isNot(contains(Rule.noInternet)));
      expect(one(facts, Rule.proxySet).values['proxy'], contains('3128'));
      expectReadable(facts);
    });

    test('with the internet test off, nothing is said about the internet', () {
      final facts = windowsPc(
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
          categories: ['Private'],
        ),
      );
      final rules = rulesOf(facts);
      expect(rules, contains(Rule.internetNotTested));
      expect(rules, isNot(contains(Rule.networkOk)));
      expect(rules, isNot(contains(Rule.noInternet)));
    });

    test('Android: sign-in page, weak Wi-Fi, VPN, Private DNS', () {
      final facts = phone(
        network: const NetworkFacts(
          dnsServers: ['192.168.1.1'],
          dnsWorks: true,
          reachableByName: true,
          reachableByAddress: true,
          transport: 'wifi',
          validated: false,
          captivePortal: true,
          vpn: true,
          privateDnsMode: 'hostname',
          privateDnsActive: false,
          wifiSignalDbm: -82,
          airplaneMode: false,
          dataSaver: true,
        ),
      );
      final rules = rulesOf(facts);
      expect(
        rules,
        containsAll([
          Rule.captivePortal,
          Rule.privateDnsFailing,
          Rule.vpnOn,
          Rule.weakWifi,
          Rule.dataSaverOn,
        ]),
      );
      // The sign-in page is why Android has not validated the network.
      expect(rules, isNot(contains(Rule.notValidated)));
      expectReadable(facts);
    });

    test('Android: airplane mode explains "not connected"', () {
      final facts = phone(
        network: const NetworkFacts(
          transport: 'none',
          airplaneMode: true,
          dnsWorks: false,
          reachableByName: false,
          reachableByAddress: false,
        ),
      );
      final network = check(facts).where((f) => f.area == CheckArea.network);
      expect(network.map((f) => f.rule), [Rule.airplaneMode]);
    });
  });

  group('services', () {
    test('Windows: an error code is a failure, a clean stop is a fact', () {
      final facts = windowsPc(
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
            ServiceFacts(
              name: 'Updater',
              running: false,
              state: 'Stopped',
              startMode: 'Auto',
              exitCode: 0,
            ),
            ServiceFacts(
              name: 'NeverRan',
              running: false,
              state: 'Stopped',
              startMode: 'Auto',
              exitCode: 1077,
            ),
          ],
        ),
      );
      final failed = one(facts, Rule.servicesFailed);
      expect(failed.values['count'], '1');
      expect(failed.evidence.single, contains('Backup Agent'));
      expect(one(facts, Rule.servicesNotRunning).values['count'], '2');
      expect(rulesOf(facts), isNot(contains(Rule.servicesOk)));
      expectReadable(facts);
    });

    test('Linux: every failed unit is a failure', () {
      final facts = linuxPc(
        services: const ServicesFacts(
          stopped: [
            ServiceFacts(
              name: 'nginx.service',
              running: false,
              state: 'failed',
            ),
          ],
        ),
      );
      expect(one(facts, Rule.servicesFailed).values['count'], '1');
    });

    test('a Linux without systemd says services were not checked', () {
      final facts = linuxPc(services: const ServicesFacts(supported: false));
      final services = check(facts).where((f) => f.area == CheckArea.services);
      expect(services.map((f) => f.rule), [Rule.servicesNotChecked]);
    });
  });

  group('system', () {
    SystemFacts withDisk(int total, int free) => SystemFacts(
      osName: 'Microsoft Windows 11 Pro',
      pendingRestart: false,
      disks: [DiskFacts(name: 'C:', totalBytes: total, freeBytes: free)],
      memoryTotal: 16 * gib,
      memoryAvailable: 8 * gib,
    );

    test('a small disk with almost nothing free is full', () {
      final facts = windowsPc(system: withDisk(120 * gib, 2 * gib));
      expect(one(facts, Rule.diskFull).subject, 'C:');
      expectReadable(facts);
    });

    test('a huge disk at 3% with 60 GB free still works', () {
      final rules = rulesOf(windowsPc(system: withDisk(2000 * gib, 60 * gib)));
      expect(rules, isNot(contains(Rule.diskFull)));
      expect(rules, isNot(contains(Rule.diskLow)));
    });

    test('8% free of 250 GB is low, not full', () {
      final facts = windowsPc(system: withDisk(250 * gib, 20 * gib));
      expect(rulesOf(facts), contains(Rule.diskLow));
      expect(rulesOf(facts), isNot(contains(Rule.diskFull)));
    });

    test('pending restart, long uptime, low memory', () {
      final facts = windowsPc(
        system: const SystemFacts(
          osName: 'Microsoft Windows 11 Pro',
          uptime: Duration(days: 45),
          pendingRestart: true,
          pendingRestartReasons: ['Windows Update: RebootRequired'],
          memoryTotal: 8 * gib,
          memoryAvailable: gib ~/ 4,
        ),
      );
      expect(one(facts, Rule.pendingRestart).evidence, [
        'Windows Update: RebootRequired',
      ]);
      expect(one(facts, Rule.longUptime).values['days'], '45');
      expect(rulesOf(facts), contains(Rule.lowMemory));
      expect(rulesOf(facts), isNot(contains(Rule.systemOk)));
      expectReadable(facts);
    });

    test('Android: an old security patch and manual time', () {
      final facts = phone(
        system: const SystemFacts(
          osName: 'Android 13',
          securityPatch: '2025-01-05',
          autoTime: false,
        ),
      );
      expect(one(facts, Rule.oldSecurityPatch).values['date'], '2025-01-05');
      expect(rulesOf(facts), contains(Rule.autoTimeOff));
      expectReadable(facts);
    });

    test('a patch from last month is fine', () {
      expect(rulesOf(phone()), isNot(contains(Rule.oldSecurityPatch)));
    });
  });

  group('battery', () {
    test('worn, hot and on Battery Saver', () {
      final facts = phone(
        battery: const BatteryFacts(
          level: 40,
          health: 'overheat',
          temperatureC: 47.2,
          powerSave: true,
        ),
      );
      expect(one(facts, Rule.batteryUnhealthy).values['health'], 'overheat');
      expect(one(facts, Rule.batteryHot).values['temperature'], '47');
      expect(rulesOf(facts), contains(Rule.batterySaverOn));
      expect(rulesOf(facts), isNot(contains(Rule.batteryOk)));
      expectReadable(facts);
    });
  });

  group('what could not be read', () {
    test('when nothing could be read, that is the only finding', () {
      final facts = windowsPc(
        network: const NetworkFacts(),
        errors: const {'all': 'Windows PowerShell did not start.'},
      );
      final found = check(facts);
      expect(found.map((f) => f.rule), [Rule.couldNotCheck]);
      expect(found.single.evidence, ['Windows PowerShell did not start.']);
      expectReadable(facts);
    });

    test('a part that failed is shown in its own area', () {
      final facts = windowsPc(
        errors: const {
          'printing.log': 'The event log could not be opened.',
          'services.log': 'Access is denied.',
        },
      );
      final missing = check(facts).where((f) => f.rule == Rule.couldNotCheck);
      expect(missing.map((f) => f.area), [
        CheckArea.printing,
        CheckArea.services,
      ]);
      // Neither area claims to be fine.
      expect(rulesOf(facts), isNot(contains(Rule.printingOk)));
      expect(rulesOf(facts), isNot(contains(Rule.servicesOk)));
    });
  });

  test('findings come heaviest first, then in the order of the areas', () {
    final facts = windowsPc(
      remote: const RemoteFacts(
        rdpEnabled: true,
        nla: false,
        rdpService: termService,
        rdpListening: true,
        firewallRules: [rdpRule],
      ),
      printing: const PrintingFacts(
        installed: true,
        service: ServiceFacts(
          name: 'Spooler',
          running: false,
          state: 'Stopped',
        ),
      ),
    );
    final found = check(facts);
    expect(found.first.rule, Rule.spoolerStopped);
    expect(found[1].rule, Rule.rdpNlaOff);
    final severities = [for (final f in found) f.severity.index];
    expect(severities, [...severities]..sort());
  });

  test('a finding keeps its id from one run to the next', () {
    final a = check(
      windowsPc(
        printing: const PrintingFacts(
          installed: true,
          service: spooler,
          printers: [PrinterFacts(name: 'Labels', paused: true)],
        ),
      ),
    );
    expect(
      a.map((f) => f.id),
      containsAll(['printerPaused:Labels', 'noDefaultPrinter']),
    );
  });
}
