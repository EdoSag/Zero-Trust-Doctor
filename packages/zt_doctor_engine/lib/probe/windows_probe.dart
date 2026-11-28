import 'dart:convert';
import 'dart:io';

import '../facts.dart';
import 'command_runner.dart';
import 'net_tests.dart';
import 'probe.dart';
import 'windows_script.dart';

/// Reads a Windows computer by running [windowsScript] once in Windows
/// PowerShell, which every Windows 10 and 11 has.
class WindowsProbe implements DeviceProbe {
  WindowsProbe({
    this.runner = const SystemCommandRunner(),
    this.net = const SystemNetTester(),
    String? powershell,
    DateTime Function()? now,
  }) : powershell = powershell ?? _defaultPowershell(),
       _now = now ?? DateTime.now;

  final CommandRunner runner;
  final NetTester net;

  /// Full path, so that a `powershell.exe` somebody dropped into the
  /// current folder is never the one that runs.
  final String powershell;
  final DateTime Function() _now;

  static String _defaultPowershell() {
    final root = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    return '$root\\System32\\WindowsPowerShell\\v1.0\\powershell.exe';
  }

  @override
  Future<DeviceFacts> read({bool testInternet = true}) async {
    final results = await Future.wait<Object?>([
      runner.run(powershell, [
        '-NoLogo',
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        windowsCommand(testInternet: testInternet),
      ], timeout: const Duration(seconds: 90)),
      testInternet ? net.run() : Future<NetTestResult?>.value(),
    ]);
    return windowsFacts(
      results[0] as CommandResult?,
      results[1] as NetTestResult?,
      readAt: _now(),
    );
  }
}

/// Builds the facts from what the script printed. Apart from the probe so
/// that tests can feed it recorded output.
DeviceFacts windowsFacts(
  CommandResult? result,
  NetTestResult? net, {
  required DateTime readAt,
}) {
  final Map<String, Object?> data;
  final errors = <String, String>{};
  final parsed = result == null ? null : _between(result.out);
  if (parsed == null) {
    data = const {};
    errors['all'] = result == null
        ? 'Windows PowerShell did not start or did not finish in time.'
        : _oneLine(
            'Windows PowerShell gave no result (exit code '
            '${result.exitCode}). ${result.err}',
          );
  } else {
    data = parsed;
    final scriptErrors = data['errors'];
    if (scriptErrors is Map) {
      scriptErrors.forEach((key, value) => errors['$key'] = _oneLine('$value'));
    }
  }

  final system = _map(data['system']);
  final reasons = _strings(data['pendingRestartReasons']);
  final spooler = _service(data['spooler']);
  final spoolerStopped = spooler != null && spooler.running == false;
  // With the spooler stopped Windows cannot list printers or jobs; the
  // stopped spooler is the finding, not three more "could not read".
  if (spoolerStopped) {
    errors.removeWhere((key, _) => key.startsWith('printing.'));
  }
  final remote = _map(data['remote']);
  final denyPolicy = _int(remote['denyPolicy']);
  final deny = _int(remote['deny']);
  final nlaPolicy = _int(remote['nlaPolicy']);
  final nla = nlaPolicy ?? _int(remote['nla']);
  final uptime = _int(system['uptimeSeconds']);
  final oldestJob = _int(data['oldestJobMinutes']);

  return DeviceFacts(
    platform: DoctorPlatform.windows,
    readAt: readAt,
    errors: errors,
    system: SystemFacts(
      osName: _string(system['osName']) ?? 'Windows',
      osVersion: _string(system['osVersion']),
      deviceName: _string(system['deviceName']),
      uptime: uptime == null ? null : Duration(seconds: uptime),
      pendingRestart: data.containsKey('pendingRestartReasons')
          ? reasons.isNotEmpty
          : null,
      pendingRestartReasons: reasons,
      disks: [
        for (final d in _maps(data['disks']))
          DiskFacts(
            name: _string(d['name']) ?? '?',
            totalBytes: _int(d['totalBytes']) ?? 0,
            freeBytes: _int(d['freeBytes']) ?? 0,
          ),
      ],
      memoryTotal: _int(system['memoryTotal']),
      memoryAvailable: _int(system['memoryAvailable']),
    ),
    network: NetworkFacts(
      interfaces: [
        for (final i in _maps(data['interfaces']))
          InterfaceFacts(
            name: _string(i['name']) ?? '?',
            up: i['up'] != false,
            addresses: _strings(i['addresses']),
          ),
      ],
      gateways: _strings(data['gateways']),
      dnsServers: _strings(data['dnsServers']),
      gatewayReachable: _bool(data['gatewayReachable']),
      dnsWorks: net?.dnsWorks,
      reachableByName: net?.byName,
      reachableByAddress: net?.byAddress,
      tested: net != null,
      proxy: _string(data['proxy']),
      categories: _strings(data['categories']),
    ),
    remote: RemoteFacts(
      // A policy value wins over the switch in Settings, both ways.
      rdpEnabled: denyPolicy != null
          ? denyPolicy == 0
          : (deny == null ? null : deny == 0),
      rdpDeniedByPolicy: denyPolicy == null ? null : denyPolicy == 1,
      rdpPort: _int(remote['port']),
      nla: nla == null ? null : nla == 1,
      rdpService: _service(data['rdpService']),
      rdpListening: _bool(data['rdpListening']),
      firewallRules: data['firewallRules'] == null
          ? null
          : [
              for (final f in _maps(data['firewallRules']))
                FirewallRuleFacts(
                  name: _string(f['name']) ?? '?',
                  enabled: f['enabled'] == true,
                  profiles: _int(f['profiles']) ?? 0,
                ),
            ],
      firewallOnFor: {
        for (final e in _map(data['firewallOnFor']).entries)
          if (e.value is bool) e.key: e.value as bool,
      },
      licensingEvents: _events(data['licensingEvents']),
    ),
    printing: PrintingFacts(
      installed: true,
      service: spooler,
      printers: data['printers'] == null
          ? null
          : [for (final p in _maps(data['printers'])) _printer(p)],
      jobsWaiting: _int(data['jobsWaiting']),
      oldestJobAge: oldestJob == null ? null : Duration(minutes: oldestJob),
      errors: _events(data['printErrors']),
    ),
    services: ServicesFacts(
      stopped: [for (final s in _maps(data['stoppedServices'])) ?_service(s)],
      errors: _events(data['serviceErrors']),
    ),
  );
}

/// Win32_Printer's numbers, as documented by Microsoft:
/// PrinterStatus 6 stopped printing, 7 offline; ExtendedPrinterStatus
/// 7 offline, 8 paused; PrinterState bit 1 paused, bit 0x80 offline.
PrinterFacts _printer(Map<String, Object?> p) {
  final status = _int(p['status']) ?? 0;
  final extended = _int(p['extended']) ?? 0;
  final state = _int(p['state']) ?? 0;
  final offline =
      p['workOffline'] == true ||
      status == 7 ||
      extended == 7 ||
      state & 0x80 != 0;
  final paused = status == 6 || extended == 8 || state & 0x1 != 0;
  return PrinterFacts(
    name: _string(p['name']) ?? '?',
    driver: _string(p['driver']),
    port: _string(p['port']),
    offline: offline,
    paused: paused,
    isDefault: p['isDefault'] == true,
    status: [
      'PrinterStatus $status',
      if (p['workOffline'] == true) 'WorkOffline',
    ].join(', '),
  );
}

ServiceFacts? _service(Object? value) {
  if (value is! Map) return null;
  final state = _string(value['state']);
  return ServiceFacts(
    name: _string(value['name']) ?? '?',
    displayName: _string(value['displayName']),
    // Win32_Service.State is a fixed English word in every language of
    // Windows.
    running: state == null ? null : state == 'Running',
    state: state,
    startMode: _string(value['startMode']),
    exitCode: _int(value['exitCode']),
  );
}

List<EventFacts> _events(Object? value) => [
  for (final e in _maps(value))
    EventFacts(
      time: DateTime.tryParse(_string(e['time']) ?? ''),
      source: _string(e['source']) ?? '?',
      id: _int(e['id']),
      message: _string(e['message']) ?? '',
    ),
];

/// The JSON between the script's two marker lines, or null.
Map<String, Object?>? _between(String out) {
  const begin = 'ZT-DOCTOR-BEGIN';
  const end = 'ZT-DOCTOR-END';
  final from = out.indexOf(begin);
  final to = out.lastIndexOf(end);
  if (from < 0 || to <= from) return null;
  try {
    final decoded = jsonDecode(out.substring(from + begin.length, to).trim());
    return decoded is Map<String, Object?> ? decoded : null;
  } on FormatException {
    return null;
  }
}

String _oneLine(String text) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return line.length > 400 ? '${line.substring(0, 400)}…' : line;
}

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

/// PowerShell prints a list of one as the thing itself in some places;
/// both shapes are read.
List<Map<String, Object?>> _maps(Object? value) => switch (value) {
  final List<Object?> list => [
    for (final item in list)
      if (item is Map<String, Object?>) item,
  ],
  final Map<String, Object?> one => [one],
  _ => const [],
};

List<String> _strings(Object? value) => switch (value) {
  final List<Object?> list => [
    for (final item in list)
      if (item != null && '$item'.isNotEmpty) '$item',
  ],
  final String one when one.isNotEmpty => [one],
  _ => const [],
};

String? _string(Object? value) {
  if (value == null) return null;
  final text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int? _int(Object? value) => switch (value) {
  final int i => i,
  final double d => d.round(),
  final String s => int.tryParse(s),
  _ => null,
};

bool? _bool(Object? value) => value is bool ? value : null;
