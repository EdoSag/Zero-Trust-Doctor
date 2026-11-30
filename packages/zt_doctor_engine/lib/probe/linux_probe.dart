import 'dart:io';

import '../facts.dart';
import 'command_runner.dart';
import 'net_tests.dart';
import 'probe.dart';

/// Reads files of a Linux computer. Tests give their own.
typedef FileReader = String? Function(String path);

/// systemd's own test for "this system was started by systemd".
bool _startedBySystemd() => Directory('/run/systemd/system').existsSync();

String? _readFile(String path) {
  try {
    return File(path).readAsStringSync();
  } on Object {
    return null;
  }
}

/// Reads a Linux computer from `/proc`, `/etc` and the system's own
/// tools (`systemctl`, `df`, `ss`, `lpstat`, `ping`), all without
/// administrator rights. A tool that is missing leaves its part out,
/// named in the report.
class LinuxProbe implements DeviceProbe {
  LinuxProbe({
    this.runner = const SystemCommandRunner(),
    this.net = const SystemNetTester(),
    this.readFile = _readFile,
    Future<List<InterfaceFacts>> Function()? interfaces,
    Map<String, String>? environment,
    bool Function()? hasSystemd,
    DateTime Function()? now,
  }) : _interfaces = interfaces ?? systemInterfaces,
       _hasSystemd = hasSystemd ?? _startedBySystemd,
       _environment = environment ?? Platform.environment,
       _now = now ?? DateTime.now;

  final CommandRunner runner;
  final NetTester net;
  final FileReader readFile;
  final Future<List<InterfaceFacts>> Function() _interfaces;
  final Map<String, String> _environment;
  final bool Function() _hasSystemd;
  final DateTime Function() _now;

  static const _units = [
    'ssh.service',
    'sshd.service',
    'ssh.socket',
    'xrdp.service',
    'cups.service',
    'cups.socket',
    'firewalld.service',
  ];

  @override
  Future<DeviceFacts> read({bool testInternet = true}) async {
    final errors = <String, String>{};
    final systemd = _hasSystemd();

    final netTest = testInternet ? net.run() : Future<NetTestResult?>.value();
    final units = systemd ? await _showUnits(errors) : <String, UnitState>{};
    final ports = await _listeningPorts(errors);
    final network = await _network(errors, await netTest, testInternet);

    return DeviceFacts(
      platform: DoctorPlatform.linux,
      readAt: _now(),
      errors: errors,
      system: await _system(errors),
      network: network,
      remote: _remote(systemd, units, ports),
      printing: await _printing(systemd, units, errors),
      services: await _services(systemd, errors),
    );
  }

  // ------------------------------------------------------------ system

  Future<SystemFacts> _system(Map<String, String> errors) async {
    final release = parseOsRelease(readFile('/etc/os-release') ?? '');
    final uptime = double.tryParse(
      (readFile('/proc/uptime') ?? '').split(' ').first,
    );
    final memory = parseMeminfo(readFile('/proc/meminfo') ?? '');

    var disks = const <DiskFacts>[];
    final df = await runner.run('df', const ['-P', '-k']);
    if (df == null || !df.ok && df.out.trim().isEmpty) {
      errors['system.disks'] = df == null
          ? 'The df tool is not on this computer.'
          : _oneLine(df.err);
    } else {
      disks = parseDf(df.out, mounts: readFile('/proc/mounts') ?? '');
    }

    // Debian and Ubuntu leave this file when a package wants a restart.
    // Elsewhere its absence says nothing.
    final marker = readFile('/var/run/reboot-required');
    final debianLike = '${release['ID']} ${release['ID_LIKE']}'.contains(
      RegExp('debian|ubuntu'),
    );
    final packages = (readFile('/var/run/reboot-required.pkgs') ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toSet();

    return SystemFacts(
      osName: release['PRETTY_NAME'] ?? release['NAME'] ?? 'Linux',
      osVersion: (readFile('/proc/sys/kernel/osrelease') ?? '').trim().isEmpty
          ? null
          : 'kernel ${readFile('/proc/sys/kernel/osrelease')!.trim()}',
      deviceName: (readFile('/etc/hostname') ?? '').trim().isEmpty
          ? null
          : readFile('/etc/hostname')!.trim(),
      uptime: uptime == null ? null : Duration(seconds: uptime.round()),
      pendingRestart: marker != null ? true : (debianLike ? false : null),
      pendingRestartReasons: [
        if (marker != null) '/var/run/reboot-required exists',
        if (packages.isNotEmpty)
          'Packages that asked for it: ${packages.take(8).join(', ')}',
      ],
      disks: disks,
      memoryTotal: memory.$1,
      memoryAvailable: memory.$2,
    );
  }

  // ----------------------------------------------------------- network

  Future<NetworkFacts> _network(
    Map<String, String> errors,
    NetTestResult? test,
    bool tested,
  ) async {
    var interfaces = const <InterfaceFacts>[];
    try {
      interfaces = await _interfaces();
    } on Object catch (e) {
      errors['network.interfaces'] = _oneLine('$e');
    }

    final routes = readFile('/proc/net/route');
    final gateways = [
      // IPv4 first: it is the one that is pinged.
      if (routes != null) ...parseRoutes(routes),
      ...parseIpv6Routes(readFile('/proc/net/ipv6_route') ?? ''),
    ];
    if (routes == null) {
      errors['network.gateway'] = '/proc/net/route could not be read.';
    }

    // With systemd-resolved, /etc/resolv.conf only names the local stub
    // (127.0.0.53); the servers really asked are in the other file.
    var dns = parseResolvConf(readFile('/etc/resolv.conf') ?? '');
    if (dns.every((s) => s.startsWith('127.'))) {
      final real = parseResolvConf(
        readFile('/run/systemd/resolve/resolv.conf') ?? '',
      );
      if (real.isNotEmpty) dns = real;
    }
    if (readFile('/etc/resolv.conf') == null) {
      errors['network.dns'] = '/etc/resolv.conf could not be read.';
    }

    // Part of the internet test: with the test off, not even the router
    // in the same room gets a packet. IPv4 only: an IPv6 router's address
    // is only valid together with the adapter's name.
    bool? gatewayReachable;
    if (tested && gateways.isNotEmpty && gateways.first.contains('.')) {
      final ping = await runner.run('ping', [
        '-c',
        '1',
        '-W',
        '2',
        gateways.first,
      ], timeout: const Duration(seconds: 6));
      gatewayReachable = ping?.ok;
    }

    String? proxy;
    for (final name in const [
      'https_proxy',
      'HTTPS_PROXY',
      'http_proxy',
      'HTTP_PROXY',
    ]) {
      final value = _environment[name];
      if (value != null && value.trim().isNotEmpty) {
        proxy = hideUserInfo(value.trim());
        break;
      }
    }

    return NetworkFacts(
      interfaces: interfaces,
      gateways: gateways,
      dnsServers: dns,
      gatewayReachable: gatewayReachable,
      dnsWorks: test?.dnsWorks,
      reachableByName: test?.byName,
      reachableByAddress: test?.byAddress,
      tested: tested,
      proxy: proxy,
    );
  }

  // ------------------------------------------------------------ remote

  Future<Map<String, UnitState>> _showUnits(Map<String, String> errors) async {
    final shown = await runner.run('systemctl', [
      'show',
      ..._units,
      '--property=Id,LoadState,ActiveState,UnitFileState',
      '--no-pager',
    ]);
    if (shown == null || shown.out.trim().isEmpty) {
      errors['remote.services'] = shown == null
          ? 'The systemctl tool is not on this computer.'
          : _oneLine(shown.err);
      return {};
    }
    return parseSystemctlShow(shown.out);
  }

  Future<List<int>?> _listeningPorts(Map<String, String> errors) async {
    final ss = await runner.run('ss', const ['-H', '-ltn']);
    if (ss == null || !ss.ok) return null;
    return parseListeningPorts(ss.out);
  }

  RemoteFacts _remote(
    bool systemd,
    Map<String, UnitState> units,
    List<int>? ports,
  ) {
    final found = <ServiceFacts>[];
    if (systemd) {
      // Debian names it ssh, others sshd; one is often an alias of the
      // other and then shows the same Id.
      final ssh = units['ssh.service'] ?? units['sshd.service'];
      final socket = units['ssh.socket'];
      if (ssh != null) found.add(ssh.facts(socket: socket));
      final xrdp = units['xrdp.service'];
      if (xrdp != null) found.add(xrdp.facts());
    } else if (ports != null) {
      // Without systemd the open ports are what can be seen.
      if (ports.contains(22)) {
        found.add(
          const ServiceFacts(
            name: 'ssh',
            running: true,
            state: 'listening on port 22',
          ),
        );
      }
      if (ports.contains(3389)) {
        found.add(
          const ServiceFacts(
            name: 'xrdp',
            running: true,
            state: 'listening on port 3389',
          ),
        );
      }
    }

    String? firewall;
    if (RegExp(
      r'^\s*ENABLED\s*=\s*yes',
      multiLine: true,
      caseSensitive: false,
    ).hasMatch(readFile('/etc/ufw/ufw.conf') ?? '')) {
      firewall = 'ufw';
    } else if (units['firewalld.service']?.active == 'active') {
      firewall = 'firewalld';
    }

    return RemoteFacts(units: found, listeningPorts: ports, firewall: firewall);
  }

  // ---------------------------------------------------------- printing

  Future<PrintingFacts> _printing(
    bool systemd,
    Map<String, UnitState> units,
    Map<String, String> errors,
  ) async {
    final service = units['cups.service'];
    final socket = units['cups.socket'];
    final lpstat = await runner.run('lpstat', const ['-p']);
    if (service == null && socket == null && lpstat == null) {
      return const PrintingFacts(installed: false);
    }

    final facts = service?.facts(socket: socket) ?? socket?.facts();
    if (facts != null && facts.running == false) {
      return PrintingFacts(installed: true, service: facts);
    }
    if (lpstat == null) {
      errors['printing.printers'] = 'The lpstat tool is not on this computer.';
      return PrintingFacts(installed: true, service: facts);
    }
    // "No destinations added" is an answer, not a failure.
    if (!lpstat.ok && !lpstat.err.contains('No destinations')) {
      errors['printing.printers'] = _oneLine(lpstat.err);
      return PrintingFacts(installed: true, service: facts);
    }

    final fallback = await runner.run('lpstat', const ['-d']);
    final defaultName = RegExp(
      r'system default destination:\s*(\S+)',
    ).firstMatch(fallback?.out ?? '')?.group(1);
    final jobs = await runner.run('lpstat', const ['-o']);
    return PrintingFacts(
      installed: true,
      service: facts,
      printers: parseLpstatPrinters(lpstat.out, defaultName: defaultName),
      jobsWaiting: jobs == null || !jobs.ok
          ? null
          : jobs.out.split('\n').where((l) => l.trim().isNotEmpty).length,
    );
  }

  // ---------------------------------------------------------- services

  Future<ServicesFacts> _services(
    bool systemd,
    Map<String, String> errors,
  ) async {
    if (!systemd) return const ServicesFacts(supported: false);
    final failed = await runner.run('systemctl', const [
      'list-units',
      '--type=service',
      '--state=failed',
      '--no-legend',
      '--plain',
      '--no-pager',
    ]);
    if (failed == null || !failed.ok) {
      errors['services.list'] = failed == null
          ? 'The systemctl tool is not on this computer.'
          : _oneLine(failed.err);
      return const ServicesFacts();
    }
    return ServicesFacts(stopped: parseFailedUnits(failed.out));
  }
}

/// The computer's connected adapters with their addresses, from Dart's own
/// list. Loopback and link-local IPv6 are left out; a 169.254 address is
/// kept, because it is a finding.
Future<List<InterfaceFacts>> systemInterfaces() async {
  final list = await NetworkInterface.list(includeLinkLocal: true);
  return [
    for (final i in list)
      InterfaceFacts(
        name: i.name,
        up: true,
        addresses: [
          for (final a in i.addresses)
            if (!a.isLoopback &&
                !(a.type == InternetAddressType.IPv6 && a.isLinkLocal))
              a.address,
        ],
      ),
  ].where((i) => i.addresses.isNotEmpty).toList();
}

/// One systemd unit as `systemctl show` describes it.
class UnitState {
  const UnitState(this.id, this.load, this.active, this.enabled);

  final String id;
  final String load;
  final String active;
  final String enabled;

  /// [socket]: a service started on demand by its socket counts as
  /// running while the socket listens, even before the first connection.
  ServiceFacts facts({UnitState? socket}) {
    final onDemand = active != 'active' && socket?.active == 'active';
    return ServiceFacts(
      name: id,
      running: active == 'active' || onDemand,
      state: onDemand ? '$active, started on demand by ${socket!.id}' : active,
      startMode: onDemand ? 'enabled' : (enabled.isEmpty ? null : enabled),
    );
  }
}

/// `systemctl show a b c --property=…`: one block of `Key=Value` lines
/// per unit, blocks separated by an empty line. Units the system does not
/// have (`LoadState=not-found`) are left out.
Map<String, UnitState> parseSystemctlShow(String out) {
  final units = <String, UnitState>{};
  for (final block in out.split(RegExp(r'\n\s*\n'))) {
    final values = <String, String>{};
    for (final line in block.split('\n')) {
      final at = line.indexOf('=');
      if (at > 0) {
        values[line.substring(0, at).trim()] = line.substring(at + 1).trim();
      }
    }
    final id = values['Id'];
    if (id == null || values['LoadState'] != 'loaded') continue;
    units[id] = UnitState(
      id,
      values['LoadState'] ?? '',
      values['ActiveState'] ?? '',
      values['UnitFileState'] ?? '',
    );
  }
  // An alias answers with the real unit's Id: make both names find it.
  final ssh = units['ssh.service'] ?? units['sshd.service'];
  if (ssh != null) {
    units.putIfAbsent('ssh.service', () => ssh);
    units.putIfAbsent('sshd.service', () => ssh);
  }
  return units;
}

Map<String, String> parseOsRelease(String text) {
  final values = <String, String>{};
  for (final line in text.split('\n')) {
    final at = line.indexOf('=');
    if (at <= 0 || line.trimLeft().startsWith('#')) continue;
    var value = line.substring(at + 1).trim();
    if (value.length >= 2 &&
        (value.startsWith('"') && value.endsWith('"') ||
            value.startsWith("'") && value.endsWith("'"))) {
      value = value.substring(1, value.length - 1);
    }
    values[line.substring(0, at).trim()] = value;
  }
  return values;
}

/// (total, available) in bytes from `/proc/meminfo`.
(int?, int?) parseMeminfo(String text) {
  int? read(String key) {
    final match = RegExp(
      '^$key:\\s+(\\d+)\\s*kB',
      multiLine: true,
    ).firstMatch(text);
    return match == null ? null : int.parse(match.group(1)!) * 1024;
  }

  return (read('MemTotal'), read('MemAvailable'));
}

/// `df -P -k`: real disks only. Memory file systems, read-only images
/// (snap, squashfs) and container layers are always "100% full" and would
/// be false alarms; the root is kept whatever it is on. [mounts] is
/// `/proc/mounts`: a disk mounted read-only is left out too, since nobody
/// can free space on it.
List<DiskFacts> parseDf(String out, {String mounts = ''}) {
  final readOnly = <String>{};
  for (final line in mounts.split('\n')) {
    final parts = line.split(' ');
    if (parts.length < 4) continue;
    final type = parts[2];
    if (parts[3].split(',').contains('ro') ||
        const {'squashfs', 'erofs', 'iso9660', 'udf'}.contains(type)) {
      // /proc/mounts writes a space in a path as \040.
      readOnly.add(parts[1].replaceAll(r'\040', ' '));
    }
  }
  final disks = <DiskFacts>[];
  final seen = <String>{};
  for (final line in out.split('\n').skip(1)) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length < 6) continue;
    final source = parts[0];
    final mount = parts.sublist(5).join(' ');
    final total = int.tryParse(parts[1]);
    final free = int.tryParse(parts[3]);
    if (total == null || free == null || total == 0) continue;
    final real = source.startsWith('/dev/') && !source.startsWith('/dev/loop');
    if (!real && mount != '/') continue;
    if (readOnly.contains(mount) ||
        mount.startsWith('/snap/') ||
        mount.startsWith('/boot/efi') ||
        mount.startsWith('/var/lib/docker')) {
      continue;
    }
    // One disk mounted twice is one disk.
    if (!seen.add(source) && mount != '/') continue;
    disks.add(
      DiskFacts(name: mount, totalBytes: total * 1024, freeBytes: free * 1024),
    );
  }
  return disks;
}

/// Default gateways from `/proc/net/route`, whose addresses are hex in the
/// machine's byte order (little-endian on everything Doctor runs on).
List<String> parseRoutes(String text) {
  final gateways = <String>[];
  for (final line in text.split('\n').skip(1)) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length < 4 || parts[1] != '00000000') continue;
    final flags = int.tryParse(parts[3], radix: 16) ?? 0;
    final hex = parts[2];
    // 0x2 is RTF_GATEWAY.
    if (flags & 0x2 == 0 || hex.length != 8) continue;
    final bytes = [
      for (var i = 6; i >= 0; i -= 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
    final address = bytes.join('.');
    if (!gateways.contains(address)) gateways.add(address);
  }
  return gateways;
}

/// IPv6 default gateways from `/proc/net/ipv6_route`: ten columns of hex
/// with no header. A default route has an all-zero destination with
/// prefix length 00; its fifth column is the router.
List<String> parseIpv6Routes(String text) {
  final gateways = <String>[];
  for (final line in text.split('\n')) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length < 10) continue;
    final hop = parts[4];
    final flags = int.tryParse(parts[8], radix: 16) ?? 0;
    if (parts[0] != '0' * 32 || parts[1] != '00') continue;
    // 0x2 is RTF_GATEWAY.
    if (flags & 0x2 == 0 || hop.length != 32 || hop == '0' * 32) continue;
    final groups = <String>[];
    for (var i = 0; i < 32; i += 4) {
      final group = int.tryParse(hop.substring(i, i + 4), radix: 16);
      if (group == null) break;
      groups.add(group.toRadixString(16));
    }
    if (groups.length != 8) continue;
    final address = groups.join(':');
    if (!gateways.contains(address)) gateways.add(address);
  }
  return gateways;
}

List<String> parseResolvConf(String text) => [
  for (final line in text.split('\n'))
    if (line.trim().startsWith('nameserver'))
      if (line.trim().split(RegExp(r'\s+')) case [_, final server, ...]) server,
];

/// Ports from `ss -H -ltn`, whose fourth column is `address:port`.
List<int> parseListeningPorts(String out) {
  final ports = <int>{};
  for (final line in out.split('\n')) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length < 4) continue;
    final port = int.tryParse(
      parts[3].substring(parts[3].lastIndexOf(':') + 1),
    );
    if (port != null) ports.add(port);
  }
  return ports.toList()..sort();
}

/// `lpstat -p` in English (`LC_ALL=C`):
/// `printer Office is idle.  enabled since …` or
/// `printer Office disabled since … -` followed by an indented reason.
List<PrinterFacts> parseLpstatPrinters(String out, {String? defaultName}) {
  final printers = <PrinterFacts>[];
  final lines = out.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final match = RegExp(r'^printer (\S+) (.*)$').firstMatch(lines[i]);
    if (match == null) continue;
    final name = match.group(1)!;
    final rest = match.group(2)!;
    final reason = <String>[];
    while (i + 1 < lines.length && lines[i + 1].startsWith(RegExp(r'\s+\S'))) {
      reason.add(lines[++i].trim());
    }
    final words = '$rest ${reason.join(' ')}'.toLowerCase();
    printers.add(
      PrinterFacts(
        name: name,
        paused: rest.startsWith('disabled') || rest.contains(' disabled'),
        offline:
            words.contains('unplugged') ||
            words.contains('offline') ||
            words.contains('not connected'),
        isDefault: name == defaultName,
        status: [
          rest.replaceAll(RegExp(r'\s+'), ' ').trim(),
          ...reason,
        ].join(' | '),
      ),
    );
  }
  return printers;
}

/// `systemctl list-units --state=failed --no-legend --plain`:
/// `name.service loaded failed failed Description words`.
List<ServiceFacts> parseFailedUnits(String out) => [
  for (final line in out.split('\n'))
    if (line.trim().split(RegExp(r'\s+')) case [
      final name,
      _,
      final active,
      _,
      ...final description,
    ])
      ServiceFacts(
        name: name,
        displayName: description.isEmpty ? null : description.join(' '),
        running: false,
        state: active,
      ),
];

/// `http://user:secret@proxy:3128` without the name and password.
String hideUserInfo(String url) => url.replaceFirst(RegExp(r'//[^/@]*@'), '//');

String _oneLine(String text) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return line.length > 400 ? '${line.substring(0, 400)}…' : line;
}
