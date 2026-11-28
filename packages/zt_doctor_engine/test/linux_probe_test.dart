import 'package:test/test.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/probe/command_runner.dart';
import 'package:zt_doctor_engine/probe/linux_probe.dart';
import 'package:zt_doctor_engine/probe/net_tests.dart';
import 'package:zt_doctor_engine/rules.dart';

import 'support/devices.dart';

/// Answers by the whole command line. A command that is not listed is "not
/// on this computer".
class FakeRunner implements CommandRunner {
  FakeRunner(this.answers);

  final Map<String, CommandResult> answers;
  final List<String> ran = [];

  @override
  Future<CommandResult?> run(
    String program,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final line = [program, ...arguments].join(' ');
    ran.add(line);
    for (final entry in answers.entries) {
      if (line.startsWith(entry.key)) return entry.value;
    }
    return null;
  }
}

class FixedNet implements NetTester {
  const FixedNet(this.result);

  final NetTestResult result;

  @override
  Future<NetTestResult> run() async => result;
}

CommandResult ok(String out) => CommandResult(0, out, '');

const osRelease = '''
PRETTY_NAME="Ubuntu 24.04.1 LTS"
NAME="Ubuntu"
ID=ubuntu
ID_LIKE=debian
''';

const meminfo = '''
MemTotal:        8029336 kB
MemFree:          412000 kB
MemAvailable:    4100000 kB
''';

const route = '''
Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT
enp3s0\t00000000\t0100000A\t0003\t0\t0\t100\t00000000\t0\t0\t0
enp3s0\t0000000A\t00000000\t0001\t0\t0\t100\t00FFFFFF\t0\t0\t0
''';

/// `/proc/net/ipv6_route` of a computer whose router is fe80::1: its own
/// prefix, the default route, and the kernel's unreachable default.
const ipv6Route =
    '20010db8000000000000000000000000 40 00000000000000000000000000000000 00 '
    '00000000000000000000000000000000 00000064 00000001 00000000 00000001 '
    'enp3s0\n'
    '00000000000000000000000000000000 00 00000000000000000000000000000000 00 '
    'fe800000000000000000000000000001 00000064 00000001 00000000 00000003 '
    'enp3s0\n'
    '00000000000000000000000000000000 00 00000000000000000000000000000000 00 '
    '00000000000000000000000000000000 ffffffff 00000001 00000000 00200200 lo';

const df = '''
Filesystem     1024-blocks      Used Available Capacity Mounted on
tmpfs               802932      1900    801032       1% /run
/dev/nvme0n1p2   244568380 120000000 112000000      52% /
/dev/nvme0n1p1     1098632      6284   1092348       1% /boot/efi
/dev/loop3           65536     65536         0     100% /snap/core22/1621
/dev/sdb1        961301832 950000000   1000000     100% /mnt/backup
/dev/sr0           4500000   4500000         0     100% /media/cdrom
''';

const mounts = '''
/dev/nvme0n1p2 / ext4 rw,relatime 0 0
/dev/sdb1 /mnt/backup ext4 rw,relatime 0 0
/dev/sr0 /media/cdrom iso9660 ro,relatime 0 0
''';

const show = '''
Id=ssh.service
LoadState=loaded
ActiveState=active
UnitFileState=enabled

Id=sshd.service
LoadState=not-found
ActiveState=inactive
UnitFileState=

Id=ssh.socket
LoadState=loaded
ActiveState=inactive
UnitFileState=disabled

Id=xrdp.service
LoadState=not-found
ActiveState=inactive
UnitFileState=

Id=cups.service
LoadState=loaded
ActiveState=active
UnitFileState=enabled

Id=cups.socket
LoadState=loaded
ActiveState=active
UnitFileState=enabled

Id=firewalld.service
LoadState=not-found
ActiveState=inactive
UnitFileState=
''';

const ss = '''
LISTEN 0      4096   127.0.0.53%lo:53        0.0.0.0:*
LISTEN 0      128          0.0.0.0:22        0.0.0.0:*
LISTEN 0      128             [::]:22           [::]:*
LISTEN 0      4096       127.0.0.1:631       0.0.0.0:*
''';

const lpstat = '''
printer Office-Laser is idle.  enabled since Sat 28 Nov 2026 08:00:00
printer Labels disabled since Fri 27 Nov 2026 17:20:11 -
\tPaused
printer Old-Inkjet is idle.  enabled since Sat 21 Nov 2026 08:00:00
\tThe printer is not connected.
''';

Map<String, String> files() => {
  '/etc/os-release': osRelease,
  '/proc/uptime': '259200.55 1000000.00\n',
  '/proc/meminfo': meminfo,
  '/proc/mounts': mounts,
  '/proc/net/route': route,
  '/proc/sys/kernel/osrelease': '6.8.0-48-generic\n',
  '/etc/hostname': 'backoffice\n',
  '/etc/resolv.conf': 'nameserver 127.0.0.53\noptions edns0\n',
  '/run/systemd/resolve/resolv.conf':
      'nameserver 10.0.0.1\nnameserver 9.9.9.9\n',
};

Map<String, CommandResult> commands() => {
  'df -P -k': ok(df),
  'systemctl show': ok(show),
  'systemctl list-units': ok(''),
  'ss -H -ltn': ok(ss),
  'lpstat -p': ok(lpstat),
  'lpstat -d': ok('system default destination: Office-Laser\n'),
  'lpstat -o': ok(''),
  'ping ': ok('1 packets transmitted, 1 received'),
};

LinuxProbe probe({
  Map<String, String>? fileSystem,
  Map<String, CommandResult>? answers,
  bool systemd = true,
  Map<String, String> environment = const {},
  NetTestResult net = const NetTestResult(
    dnsWorks: true,
    byName: true,
    byAddress: true,
  ),
  FakeRunner? runner,
}) {
  final all = fileSystem ?? files();
  return LinuxProbe(
    runner: runner ?? FakeRunner(answers ?? commands()),
    net: FixedNet(net),
    readFile: (path) => all[path],
    interfaces: () async => const [
      InterfaceFacts(name: 'enp3s0', up: true, addresses: ['10.0.0.7']),
    ],
    environment: environment,
    hasSystemd: () => systemd,
    now: () => checkTime,
  );
}

Set<Rule> rules(DeviceFacts facts) => {
  for (final f in findFindings(facts, now: checkTime)) f.rule,
};

void main() {
  group('the parsers', () {
    test('os-release, with and without quotes', () {
      final release = parseOsRelease(osRelease);
      expect(release['PRETTY_NAME'], 'Ubuntu 24.04.1 LTS');
      expect(release['ID'], 'ubuntu');
    });

    test('meminfo gives bytes', () {
      expect(parseMeminfo(meminfo), (8029336 * 1024, 4100000 * 1024));
      expect(parseMeminfo(''), (null, null));
    });

    test('the default gateway is read from hex, least byte first', () {
      expect(parseRoutes(route), ['10.0.0.1']);
      expect(parseRoutes('Iface\tDestination\tGateway\n'), isEmpty);
    });

    test('the IPv6 default gateway is read from its own table', () {
      expect(parseIpv6Routes(ipv6Route), ['fe80:0:0:0:0:0:0:1']);
      expect(parseIpv6Routes(''), isEmpty);
      // The kernel's own "unreachable" default route names no router.
      expect(parseIpv6Routes(ipv6Route.split('\n').last), isEmpty);
    });

    test('df keeps real, writable disks only', () {
      final disks = parseDf(df, mounts: mounts);
      // Not the memory disk, the EFI partition, the snap image or the CD.
      expect([for (final d in disks) d.name], ['/', '/mnt/backup']);
      expect(disks.first.totalBytes, 244568380 * 1024);
      expect(disks.first.freeBytes, 112000000 * 1024);
    });

    test('the root is kept even inside a container', () {
      final disks = parseDf(
        'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
        'overlay 100000 50000 50000 50% /\n'
        'tmpfs 1000 0 1000 0% /dev/shm\n',
      );
      expect([for (final d in disks) d.name], ['/']);
    });

    test('resolv.conf', () {
      expect(
        parseResolvConf(
          '# comment\nnameserver 10.0.0.1\nnameserver  9.9.9.9 \n',
        ),
        ['10.0.0.1', '9.9.9.9'],
      );
    });

    test('listening ports, IPv4 and IPv6', () {
      expect(parseListeningPorts(ss), [22, 53, 631]);
    });

    test('systemctl show: missing units are left out, aliases found', () {
      final units = parseSystemctlShow(show);
      expect(
        units.keys,
        containsAll(['ssh.service', 'sshd.service', 'cups.socket']),
      );
      expect(units.keys, isNot(contains('xrdp.service')));
      expect(units['ssh.service']!.active, 'active');
    });

    test('a service behind a listening socket counts as running', () {
      const service = UnitState(
        'cups.service',
        'loaded',
        'inactive',
        'disabled',
      );
      const socket = UnitState('cups.socket', 'loaded', 'active', 'enabled');
      final facts = service.facts(socket: socket);
      expect(facts.running, isTrue);
      expect(facts.state, contains('on demand'));
      expect(service.facts().running, isFalse);
    });

    test('lpstat: idle, paused, not connected, default', () {
      final printers = parseLpstatPrinters(lpstat, defaultName: 'Office-Laser');
      expect(
        [for (final p in printers) p.name],
        ['Office-Laser', 'Labels', 'Old-Inkjet'],
      );
      expect(printers[0].isDefault, isTrue);
      expect(printers[0].paused, isFalse);
      expect(printers[0].offline, isFalse);
      expect(printers[1].paused, isTrue);
      expect(printers[2].offline, isTrue);
      expect(printers[2].status, contains('not connected'));
    });

    test('failed units', () {
      final failed = parseFailedUnits(
        'nginx.service loaded failed failed A high performance web server\n'
        'backup.service loaded failed failed\n'
        '\n',
      );
      expect(
        [for (final s in failed) s.name],
        ['nginx.service', 'backup.service'],
      );
      expect(failed.first.displayName, 'A high performance web server');
      expect(failed.first.running, isFalse);
    });

    test('a proxy is shown without its name and password', () {
      expect(
        hideUserInfo('http://dana:secret@proxy.example:3128'),
        'http://proxy.example:3128',
      );
      expect(
        hideUserInfo('http://proxy.example:3128'),
        'http://proxy.example:3128',
      );
    });
  });

  group('a whole read', () {
    test('a healthy Ubuntu desktop', () async {
      final facts = await probe().read();
      expect(facts.errors, isEmpty);
      expect(facts.system.osName, 'Ubuntu 24.04.1 LTS');
      expect(facts.system.osVersion, 'kernel 6.8.0-48-generic');
      expect(facts.system.deviceName, 'backoffice');
      expect(facts.system.uptime, const Duration(seconds: 259201));
      // Ubuntu, and no marker file: no restart is waiting.
      expect(facts.system.pendingRestart, isFalse);
      expect(facts.network.gateways, ['10.0.0.1']);
      // The real servers, not systemd-resolved's local stub.
      expect(facts.network.dnsServers, ['10.0.0.1', '9.9.9.9']);
      expect(facts.network.gatewayReachable, isTrue);
      expect(facts.remote!.units.single.name, 'ssh.service');
      expect(facts.remote!.listeningPorts, contains(22));
      expect(facts.printing!.printers, hasLength(3));
      expect(facts.services!.stopped, isEmpty);
    });

    test('what it finds on that desktop', () async {
      final found = rules(await probe().read());
      expect(
        found,
        containsAll([
          Rule.remoteOk,
          Rule.networkOk,
          Rule.servicesOk,
          Rule.printerPaused,
          Rule.printerOffline,
          // /mnt/backup has 1 GB free of 917.
          Rule.diskFull,
        ]),
      );
      expect(found, isNot(contains(Rule.couldNotCheck)));
    });

    test('every command is a read, and none goes through a shell', () async {
      final runner = FakeRunner(commands());
      await probe(runner: runner).read();
      expect(
        {for (final line in runner.ran) line.split(' ').first},
        {'df', 'systemctl', 'ss', 'lpstat', 'ping'},
      );
      for (final line in runner.ran.where((l) => l.startsWith('systemctl'))) {
        expect(line, matches(RegExp(r'^systemctl (show|list-units) ')));
      }
      expect(
        runner.ran.where((l) => l.startsWith('ping')).single,
        'ping -c 1 -W 2 10.0.0.1',
      );
    });

    test('a restart is waiting when the marker file is there', () async {
      final facts = await probe(
        fileSystem: files()
          ..['/var/run/reboot-required'] = '*** System restart required ***\n'
          ..['/var/run/reboot-required.pkgs'] =
              'linux-image-6.8.0-49-generic\nlinux-base\n',
      ).read();
      expect(facts.system.pendingRestart, isTrue);
      expect(facts.system.pendingRestartReasons.last, contains('linux-base'));
      expect(rules(facts), contains(Rule.pendingRestart));
    });

    test('on Fedora no marker file says nothing either way', () async {
      final facts = await probe(
        fileSystem: files()
          ..['/etc/os-release'] = 'NAME="Fedora Linux"\nID=fedora\n',
      ).read();
      expect(facts.system.pendingRestart, isNull);
    });

    test('ufw on beside ssh is named', () async {
      final facts = await probe(
        fileSystem: files()
          ..['/etc/ufw/ufw.conf'] = '# comment\nENABLED=yes\nLOGLEVEL=low\n',
      ).read();
      expect(facts.remote!.firewall, 'ufw');
      expect(rules(facts), contains(Rule.remoteFirewallOn));
    });

    test('a failed unit', () async {
      final facts = await probe(
        answers: commands()
          ..['systemctl list-units'] = ok(
            'nginx.service loaded failed failed A high performance web server\n',
          ),
      ).read();
      expect(facts.services!.stopped.single.name, 'nginx.service');
      expect(rules(facts), contains(Rule.servicesFailed));
    });

    test('CUPS stopped: the printers are not asked for', () async {
      final runner = FakeRunner(
        commands()
          ..['systemctl show'] = ok(
            show
                .replaceFirst(
                  'Id=cups.service\nLoadState=loaded\nActiveState=active',
                  'Id=cups.service\nLoadState=loaded\nActiveState=failed',
                )
                .replaceFirst(
                  'Id=cups.socket\nLoadState=loaded\nActiveState=active',
                  'Id=cups.socket\nLoadState=loaded\nActiveState=inactive',
                ),
          ),
      );
      final facts = await probe(runner: runner).read();
      expect(facts.printing!.service!.running, isFalse);
      expect(facts.printing!.printers, isNull);
      expect(rules(facts), contains(Rule.spoolerStopped));
      expect(runner.ran, isNot(contains('lpstat -o')));
    });

    test('a server with no printing at all', () async {
      final answers = commands()
        ..remove('lpstat -p')
        ..remove('lpstat -d')
        ..remove('lpstat -o')
        ..['systemctl show'] = ok(
          show.replaceAll(
            RegExp(r'Id=cups\.(service|socket)\nLoadState=loaded'),
            'Id=cups.x\nLoadState=not-found',
          ),
        );
      final facts = await probe(answers: answers).read();
      expect(facts.printing!.installed, isFalse);
      expect(rules(facts), contains(Rule.printingNotInstalled));
    });

    test('"no destinations added" is an answer, not a failure', () async {
      final facts = await probe(
        answers: commands()
          ..['lpstat -p'] = const CommandResult(
            1,
            '',
            'lpstat: No destinations added.\n',
          )
          ..['lpstat -d'] = ok('no system default destination\n'),
      ).read();
      expect(facts.errors, isEmpty);
      expect(facts.printing!.printers, isEmpty);
      expect(rules(facts), contains(Rule.noPrinters));
    });

    test(
      'without systemd: ports show what listens, services are skipped',
      () async {
        final runner = FakeRunner(commands());
        final facts = await probe(runner: runner, systemd: false).read();
        expect(runner.ran.where((l) => l.startsWith('systemctl')), isEmpty);
        expect(facts.remote!.units.single.name, 'ssh');
        expect(facts.services!.supported, isFalse);
        expect(
          rules(facts),
          containsAll([Rule.remoteOk, Rule.servicesNotChecked]),
        );
      },
    );

    test(
      'a minimal container: missing tools are named, nothing is guessed',
      () async {
        final facts = await probe(
          answers: const {},
          systemd: false,
          fileSystem: {
            '/etc/os-release': 'PRETTY_NAME="Alpine Linux v3.20"\nID=alpine\n',
          },
        ).read();
        expect(
          facts.errors.keys,
          containsAll(['system.disks', 'network.gateway', 'network.dns']),
        );
        expect(facts.remote!.listeningPorts, isNull);
        expect(facts.printing!.installed, isFalse);
        final found = rules(facts);
        expect(found, contains(Rule.couldNotCheck));
        // No gateway and no DNS were read, so neither is called missing.
        expect(found, isNot(contains(Rule.noGateway)));
        expect(found, isNot(contains(Rule.noDnsServers)));
        expect(found, isNot(contains(Rule.networkOk)));
      },
    );

    test(
      'the proxy comes from the environment, without the password',
      () async {
        final facts = await probe(
          environment: const {
            'https_proxy': 'http://dana:secret@proxy.example:3128',
          },
          net: const NetTestResult(
            dnsWorks: true,
            byName: false,
            byAddress: false,
          ),
        ).read();
        expect(facts.network.proxy, 'http://proxy.example:3128');
        final found = rules(facts);
        expect(found, contains(Rule.proxySet));
        expect(found, isNot(contains(Rule.noInternet)));
      },
    );

    test('with the internet test off, the tester is never called', () async {
      var called = false;
      final runner = FakeRunner(commands());
      final quiet = LinuxProbe(
        runner: runner,
        net: _Calls(() => called = true),
        readFile: (path) => files()[path],
        interfaces: () async => const [
          InterfaceFacts(name: 'enp3s0', up: true, addresses: ['10.0.0.7']),
        ],
        environment: const {},
        hasSystemd: () => true,
      );
      final facts = await quiet.read(testInternet: false);
      expect(called, isFalse);
      expect(facts.network.tested, isFalse);
      expect(rules(facts), contains(Rule.internetNotTested));
      // Not even the router is pinged: nothing leaves the computer.
      expect(runner.ran.where((l) => l.startsWith('ping')), isEmpty);
      expect(facts.network.gateways, ['10.0.0.1']);
      expect(facts.network.gatewayReachable, isNull);
      expect(rules(facts), isNot(contains(Rule.gatewayUnreachable)));
    });

    test('an IPv6-only computer has a gateway, and it is not pinged', () async {
      final runner = FakeRunner(commands());
      final facts = await LinuxProbe(
        runner: runner,
        net: const FixedNet(
          NetTestResult(dnsWorks: true, byName: true, byAddress: false),
        ),
        readFile: (path) => {
          ...files(),
          '/proc/net/route': 'Iface\tDestination\tGateway\tFlags\n',
          '/proc/net/ipv6_route': ipv6Route,
        }[path],
        interfaces: () async => const [
          InterfaceFacts(name: 'enp3s0', up: true, addresses: ['2001:db8::7']),
        ],
        environment: const {},
        hasSystemd: () => true,
      ).read();
      expect(facts.network.gateways, ['fe80:0:0:0:0:0:0:1']);
      expect(runner.ran.where((l) => l.startsWith('ping')), isEmpty);
      expect(rules(facts), isNot(contains(Rule.noGateway)));
    });
  });
}

class _Calls implements NetTester {
  _Calls(this.onRun);

  final void Function() onRun;

  @override
  Future<NetTestResult> run() async {
    onRun();
    return const NetTestResult();
  }
}
