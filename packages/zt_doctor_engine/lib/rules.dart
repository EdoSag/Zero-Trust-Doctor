import 'facts.dart';
import 'finding.dart';
import 'format.dart';

/// Turns what was read from a device into findings, heaviest first.
///
/// Every rule names what it saw as evidence. A value that could not be
/// read (null) never fires a rule: Doctor says "could not check" for that
/// part and stays silent about the rest of it.
List<Finding> findFindings(DeviceFacts facts, {DateTime? now}) {
  // Nothing at all could be read: say only that, and judge nothing.
  final nothing = facts.errors['all'];
  if (nothing != null) {
    return [
      Finding(
        Rule.couldNotCheck,
        subject: 'all',
        values: const {'part': 'all'},
        evidence: [nothing],
      ),
    ];
  }
  final found = <Finding>[
    ..._remote(facts),
    ..._printing(facts),
    ..._network(facts),
    ..._services(facts),
    ..._system(facts, now ?? DateTime.now()),
    ..._battery(facts),
    for (final error in facts.errors.entries)
      Finding(
        Rule.couldNotCheck,
        area: _areaOf(error.key),
        subject: error.key,
        values: {'part': error.key},
        evidence: [error.value],
      ),
  ];
  return found..sort(compareFindings);
}

CheckArea _areaOf(String part) {
  final name = part.split('.').first;
  for (final area in CheckArea.values) {
    if (area.name == name) return area;
  }
  return CheckArea.system;
}

/// True when nothing in [area] needs a look and all of it could be read,
/// so the area may say "looks fine".
bool _clean(List<Finding> found, DeviceFacts facts, CheckArea area) =>
    !found.any(
      (f) => f.severity == Severity.problem || f.severity == Severity.warning,
    ) &&
    !facts.errors.keys.any((k) => _areaOf(k) == area && k != 'all') &&
    !facts.errors.containsKey('all');

// ---------------------------------------------------------------- remote

const Map<String, (String, int)> _networkKinds = {
  'Public': ('Public', 4),
  'Private': ('Private', 2),
  'DomainAuthenticated': ('Domain', 1),
};

List<Finding> _remote(DeviceFacts facts) {
  final r = facts.remote;
  if (r == null) return const [];
  return facts.platform == DoctorPlatform.windows
      ? _remoteDesktop(facts, r)
      : _remoteLinux(facts, r);
}

List<Finding> _remoteDesktop(DeviceFacts facts, RemoteFacts r) {
  final found = <Finding>[];
  final port = r.rdpPort ?? 3389;

  if (r.licensingEvents.isNotEmpty) {
    found.add(
      Finding(
        Rule.rdpLicensingEvents,
        values: {'count': '${r.licensingEvents.length}'},
        evidence: [for (final e in r.licensingEvents.take(5)) e.line],
      ),
    );
  }

  if (r.rdpDeniedByPolicy == true) {
    return found..add(
      const Finding(
        Rule.rdpOffByPolicy,
        evidence: [
          r'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services: '
              'fDenyTSConnections = 1',
        ],
      ),
    );
  }
  if (r.rdpEnabled == false) {
    return found..add(
      const Finding(
        Rule.rdpOff,
        evidence: [
          r'HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server: '
              'fDenyTSConnections = 1',
        ],
      ),
    );
  }
  if (r.rdpEnabled != true) return found;

  final service = r.rdpService;
  if (service != null && service.running == false) {
    found.add(
      Finding(
        Rule.rdpServiceStopped,
        values: {'service': service.name},
        evidence: [service.line],
      ),
    );
  } else if (r.rdpListening == false) {
    found.add(
      Finding(
        Rule.rdpNotListening,
        values: {'port': '$port'},
        evidence: [
          'No listener on TCP port $port',
          if (service != null) service.line,
        ],
      ),
    );
  }

  final rules = r.firewallRules;
  if (rules != null) {
    final blocked = <String>[];
    for (final category in facts.network.categories) {
      final kind = _networkKinds[category];
      if (kind == null) continue;
      final (name, flag) = kind;
      // A firewall that is switched off for this kind of network blocks
      // nothing. Unknown counts as on.
      if (r.firewallOnFor[name] == false) continue;
      if (!rules.any((rule) => rule.enabled && rule.covers(flag))) {
        if (!blocked.contains(name)) blocked.add(name);
      }
    }
    if (blocked.isNotEmpty) {
      found.add(
        Finding(
          Rule.rdpFirewallBlocked,
          values: {'network': blocked.join(', ')},
          evidence: [
            'Connected network: ${facts.network.categories.join(', ')}',
            for (final e in r.firewallOnFor.entries)
              'Windows Firewall, ${e.key} networks: ${e.value ? 'on' : 'off'}',
            if (rules.isEmpty) 'No rule in the Remote Desktop group',
            for (final rule in rules) rule.line,
          ],
        ),
      );
    }
  }

  if (port != 3389) {
    found.add(
      Finding(
        Rule.rdpCustomPort,
        values: {'port': '$port'},
        evidence: [
          r'HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server'
              r'\WinStations\RDP-Tcp: '
              'PortNumber = $port',
        ],
      ),
    );
  }
  if (r.nla == false) {
    found.add(
      const Finding(
        Rule.rdpNlaOff,
        evidence: [
          r'HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server'
              r'\WinStations\RDP-Tcp: '
              'UserAuthentication = 0',
        ],
      ),
    );
  }

  if (_clean(found, facts, CheckArea.remote)) {
    found.add(
      Finding(
        Rule.remoteOk,
        evidence: [
          'Remote Desktop: on, port $port',
          if (service != null) service.line,
          if (r.rdpListening == true) 'Listening on TCP port $port',
          if (r.nla == true) 'Network Level Authentication: required',
        ],
      ),
    );
  }
  return found;
}

List<Finding> _remoteLinux(DeviceFacts facts, RemoteFacts r) {
  final found = <Finding>[];
  final installed = [
    for (final u in r.units)
      if (u.installed) u,
  ];
  final running = [
    for (final u in installed)
      if (u.running == true) u,
  ];

  for (final unit in installed) {
    // Enabled means "meant to run". A unit somebody disabled is off on
    // purpose.
    if (unit.running == false && unit.startMode == 'enabled') {
      found.add(
        Finding(
          Rule.remoteServiceStopped,
          subject: unit.name,
          values: {'service': unit.name},
          evidence: [unit.line],
        ),
      );
    }
  }

  if (running.isEmpty && found.isEmpty) {
    return [
      Finding(
        Rule.remoteNone,
        evidence: installed.isEmpty
            ? const ['No ssh, sshd or xrdp service was found']
            : [for (final u in installed) u.line],
      ),
    ];
  }

  if (running.isNotEmpty && r.firewall != null) {
    found.add(
      Finding(
        Rule.remoteFirewallOn,
        values: {'firewall': r.firewall!},
        evidence: ['Firewall: ${r.firewall} is on'],
      ),
    );
  }
  if (running.isNotEmpty && _clean(found, facts, CheckArea.remote)) {
    final ports = r.listeningPorts;
    found.add(
      Finding(
        Rule.remoteOk,
        evidence: [
          for (final u in running) u.line,
          if (ports != null && ports.contains(22)) 'Listening on TCP port 22',
          if (ports != null && ports.contains(3389))
            'Listening on TCP port 3389',
        ],
      ),
    );
  }
  return found;
}

// -------------------------------------------------------------- printing

List<Finding> _printing(DeviceFacts facts) {
  final p = facts.printing;
  if (p == null) return const [];
  if (!p.installed) {
    return const [
      Finding(
        Rule.printingNotInstalled,
        evidence: ['No print service (CUPS) was found'],
      ),
    ];
  }

  final service = p.service;
  if (service != null && service.running == false) {
    return [
      Finding(
        Rule.spoolerStopped,
        values: {'service': service.name},
        evidence: [service.line],
      ),
    ];
  }

  final found = <Finding>[];
  final printers = p.printers;
  if (printers != null) {
    if (printers.isEmpty) {
      found.add(
        Finding(
          Rule.noPrinters,
          evidence: [if (service != null) service.line, 'Printers: 0'],
        ),
      );
    } else {
      for (final printer in printers) {
        if (printer.offline) {
          found.add(
            Finding(
              Rule.printerOffline,
              subject: printer.name,
              values: {'printer': printer.name},
              evidence: [printer.line],
            ),
          );
        } else if (printer.paused) {
          found.add(
            Finding(
              Rule.printerPaused,
              subject: printer.name,
              values: {'printer': printer.name},
              evidence: [printer.line],
            ),
          );
        }
      }
      if (!printers.any((printer) => printer.isDefault)) {
        found.add(
          Finding(
            Rule.noDefaultPrinter,
            evidence: [for (final printer in printers.take(10)) printer.line],
          ),
        );
      }
    }
  }

  final jobs = p.jobsWaiting ?? 0;
  if (jobs > 0) {
    final age = p.oldestJobAge;
    if (age != null && age >= const Duration(hours: 1)) {
      found.add(
        Finding(
          Rule.printJobsStuck,
          values: {'count': '$jobs'},
          evidence: [
            'Jobs in the queue: $jobs',
            'Oldest job: ${formatAge(age)} old',
          ],
        ),
      );
    } else {
      found.add(
        Finding(
          Rule.printJobsWaiting,
          values: {'count': '$jobs'},
          evidence: ['Jobs in the queue: $jobs'],
        ),
      );
    }
  }

  if (p.errors.isNotEmpty) {
    found.add(
      Finding(
        Rule.printErrorsLogged,
        values: {'count': '${p.errors.length}'},
        evidence: [for (final e in p.errors.take(5)) e.line],
      ),
    );
  }

  if (_clean(found, facts, CheckArea.printing) &&
      printers != null &&
      printers.isNotEmpty) {
    found.add(
      Finding(
        Rule.printingOk,
        evidence: [
          if (service != null) service.line,
          'Printers: ${printers.length}',
          'Jobs in the queue: $jobs',
        ],
      ),
    );
  }
  return found;
}

// --------------------------------------------------------------- network

List<Finding> _network(DeviceFacts facts) {
  final n = facts.network;
  final found = <Finding>[];
  final android = facts.platform == DoctorPlatform.android;

  if (n.airplaneMode == true) {
    found.add(
      const Finding(Rule.airplaneMode, evidence: ['Airplane mode: on']),
    );
  }

  final addresses = n.addresses.toList();
  final connected = android
      ? (n.transport != null && n.transport != 'none')
      : addresses.isNotEmpty;
  final couldReadAdapters = !facts.errors.containsKey('network.interfaces');

  if (!connected) {
    // Not read is not "none": the part is named as unread and nothing is
    // said about the connection.
    if (!couldReadAdapters || (android && n.transport == null)) return found;
    // In airplane mode "not connected" is no news.
    if (n.airplaneMode != true) {
      found.add(
        Finding(
          Rule.noNetwork,
          evidence: [
            if (android) 'Active network: none',
            for (final i in n.interfaces)
              'Adapter ${i.name}: ${i.up ? 'up' : 'down'}, '
                  '${i.addresses.isEmpty ? 'no address' : i.addresses.join(', ')}',
            if (!android && n.interfaces.isEmpty) 'No network adapter found',
          ],
        ),
      );
    }
    return found;
  }

  var hasRealAddress = android;
  // An IPv4 address that a router gave out.
  var hasRealIpv4 = false;
  for (final adapter in n.interfaces) {
    if (!adapter.up) continue;
    final selfAssigned = [
      for (final a in adapter.addresses)
        if (a.startsWith('169.254.')) a,
    ];
    if (selfAssigned.length < adapter.addresses.length) hasRealAddress = true;
    // Only when it is the adapter's one IPv4 address: Windows keeps a
    // 169.254 address beside a real one on some virtual adapters.
    final ipv4 = adapter.addresses.where((a) => a.contains('.')).toList();
    if (selfAssigned.length < ipv4.length) hasRealIpv4 = true;
    if (selfAssigned.isNotEmpty && selfAssigned.length == ipv4.length) {
      found.add(
        Finding(
          Rule.selfAssignedAddress,
          subject: adapter.name,
          values: {'adapter': adapter.name},
          evidence: ['Adapter ${adapter.name}: ${selfAssigned.join(', ')}'],
        ),
      );
    }
  }

  // Only with an IPv4 address: on an IPv6-only connection the router
  // announces itself, and a list without it is not a missing gateway.
  if (hasRealIpv4 &&
      n.gateways.isEmpty &&
      !android &&
      !facts.errors.containsKey('network.gateway')) {
    found.add(
      Finding(
        Rule.noGateway,
        evidence: [
          'Default gateway: none',
          'Addresses: ${addresses.join(', ')}',
        ],
      ),
    );
  }
  if (n.dnsServers.isEmpty &&
      hasRealAddress &&
      !facts.errors.containsKey('network.dns')) {
    found.add(
      const Finding(Rule.noDnsServers, evidence: ['DNS servers: none']),
    );
  }

  var offline = false;
  if (!n.tested) {
    found.add(const Finding(Rule.internetNotTested));
  } else {
    final tests = [
      if (n.dnsWorks != null)
        'Name lookup of zerotrust.bz: ${n.dnsWorks! ? 'worked' : 'failed'}',
      if (n.reachableByName != null)
        'Connection to zerotrust.bz, port 443: '
            '${n.reachableByName! ? 'opened' : 'failed'}',
      if (n.reachableByAddress != null)
        'Connection to 9.9.9.9, port 443: '
            '${n.reachableByAddress! ? 'opened' : 'failed'}',
      if (n.gateways.isNotEmpty && n.gatewayReachable != null)
        'Ping to gateway ${n.gateways.first}: '
            '${n.gatewayReachable! ? 'answered' : 'no answer'}',
      'DNS servers: ${n.dnsServers.isEmpty ? 'none' : n.dnsServers.join(', ')}',
    ];
    if (n.dnsWorks == false && n.reachableByAddress == true) {
      found.add(Finding(Rule.dnsFailing, evidence: tests));
    } else if (n.reachableByName == false &&
        n.reachableByAddress == false &&
        // Behind a proxy, direct connections are often closed on purpose
        // while the web works: not a finding. The proxy is named below.
        (n.proxy == null || n.proxy!.isEmpty)) {
      offline = true;
      if (n.gatewayReachable == false && n.gateways.isNotEmpty) {
        found.add(
          Finding(
            Rule.gatewayUnreachable,
            values: {'gateway': n.gateways.first},
            evidence: tests,
          ),
        );
      } else if (!found.any(
        (f) => f.rule == Rule.noGateway || f.rule == Rule.selfAssignedAddress,
      )) {
        found.add(Finding(Rule.noInternet, evidence: tests));
      }
    }
  }

  if (n.proxy != null && n.proxy!.isNotEmpty) {
    found.add(
      Finding(
        Rule.proxySet,
        values: {'proxy': n.proxy!},
        evidence: ['System proxy: ${n.proxy}'],
      ),
    );
  }

  if (android) {
    if (n.captivePortal == true) {
      found.add(
        const Finding(
          Rule.captivePortal,
          evidence: ['NET_CAPABILITY_CAPTIVE_PORTAL: yes'],
        ),
      );
    } else if (n.validated == false && !offline) {
      found.add(
        Finding(
          Rule.notValidated,
          evidence: [
            'Active network: ${n.transport}',
            'NET_CAPABILITY_VALIDATED: no',
          ],
        ),
      );
    }
    if (n.privateDnsMode == 'hostname' && n.privateDnsActive == false) {
      found.add(
        const Finding(
          Rule.privateDnsFailing,
          evidence: ['Private DNS mode: hostname', 'Private DNS active: no'],
        ),
      );
    }
    if (n.vpn == true) {
      found.add(const Finding(Rule.vpnOn, evidence: ['VPN: active']));
    }
    final signal = n.wifiSignalDbm;
    if (n.transport == 'wifi' && signal != null && signal <= -75) {
      found.add(
        Finding(
          Rule.weakWifi,
          values: {'signal': '$signal'},
          evidence: ['Wi-Fi signal: $signal dBm'],
        ),
      );
    }
    if (n.dataSaver == true) {
      found.add(const Finding(Rule.dataSaverOn, evidence: ['Data Saver: on']));
    }
  }

  if (n.tested && _clean(found, facts, CheckArea.network)) {
    found.add(
      Finding(
        Rule.networkOk,
        evidence: [
          if (android && n.transport != null) 'Active network: ${n.transport}',
          if (addresses.isNotEmpty) 'Addresses: ${addresses.join(', ')}',
          if (n.gateways.isNotEmpty) 'Gateway: ${n.gateways.join(', ')}',
          if (n.dnsServers.isNotEmpty)
            'DNS servers: ${n.dnsServers.join(', ')}',
          if (n.dnsWorks == true) 'Name lookup of zerotrust.bz: worked',
          if (n.reachableByName == true)
            'Connection to zerotrust.bz, port 443: opened',
        ],
      ),
    );
  }
  return found;
}

// -------------------------------------------------------------- services

/// Windows' "no attempt to start the service has been made since the last
/// boot": not an error.
const int _neverStarted = 1077;

List<Finding> _services(DeviceFacts facts) {
  final s = facts.services;
  if (s == null) return const [];
  if (!s.supported) return const [Finding(Rule.servicesNotChecked)];

  final found = <Finding>[];
  final linux = facts.platform == DoctorPlatform.linux;
  final failed = [
    for (final service in s.stopped)
      if (linux ||
          (service.exitCode != null &&
              service.exitCode != 0 &&
              service.exitCode != _neverStarted))
        service,
  ];
  final quiet = [
    for (final service in s.stopped)
      if (!failed.contains(service)) service,
  ];

  if (failed.isNotEmpty) {
    found.add(
      Finding(
        Rule.servicesFailed,
        values: {'count': '${failed.length}'},
        evidence: [
          for (final service in failed.take(15)) _serviceLine(service),
        ],
      ),
    );
  }
  if (quiet.isNotEmpty) {
    found.add(
      Finding(
        Rule.servicesNotRunning,
        values: {'count': '${quiet.length}'},
        evidence: [for (final service in quiet.take(15)) _serviceLine(service)],
      ),
    );
  }
  if (s.errors.isNotEmpty) {
    found.add(
      Finding(
        Rule.serviceErrorsLogged,
        values: {'count': '${s.errors.length}'},
        evidence: [for (final e in s.errors.take(5)) e.line],
      ),
    );
  }
  if (_clean(found, facts, CheckArea.services)) {
    found.add(
      Finding(
        Rule.servicesOk,
        evidence: [
          linux
              ? 'Failed units: 0'
              : 'Automatic services that stopped with an error: 0',
        ],
      ),
    );
  }
  return found;
}

String _serviceLine(ServiceFacts service) {
  final display = service.displayName;
  return display == null || display == service.name
      ? service.line
      : '${service.line} ($display)';
}

// ---------------------------------------------------------------- system

const int _gib = 1024 * 1024 * 1024;

/// `C` for `C:`, so that a line reads "Disk C: 200 GB free".
String _diskLabel(DiskFacts disk) => disk.name.replaceFirst(RegExp(r':$'), '');

List<Finding> _system(DeviceFacts facts, DateTime now) {
  final s = facts.system;
  final found = <Finding>[];

  for (final disk in s.disks) {
    if (disk.totalBytes <= 0) continue;
    final line =
        'Disk ${_diskLabel(disk)}: ${formatBytes(disk.freeBytes)} free of '
        '${formatBytes(disk.totalBytes)} '
        '(${(disk.freeShare * 100).toStringAsFixed(1)}%)';
    final values = {'disk': disk.name, 'free': formatBytes(disk.freeBytes)};
    // A big disk with a few free gigabytes still works; a small one with
    // less than one does not.
    final full =
        disk.freeShare < 0.05 &&
        (disk.freeBytes < 5 * _gib || disk.freeShare < 0.02);
    if (full) {
      found.add(
        Finding(
          Rule.diskFull,
          subject: disk.name,
          values: values,
          evidence: [line],
        ),
      );
    } else if (disk.freeShare < 0.10 && disk.freeBytes < 50 * _gib) {
      found.add(
        Finding(
          Rule.diskLow,
          subject: disk.name,
          values: values,
          evidence: [line],
        ),
      );
    }
  }

  if (s.pendingRestart == true) {
    found.add(
      Finding(
        Rule.pendingRestart,
        evidence: s.pendingRestartReasons.isEmpty
            ? const ['The system reports a pending restart']
            : s.pendingRestartReasons,
      ),
    );
  }

  final uptime = s.uptime;
  if (uptime != null && uptime.inDays >= 30) {
    found.add(
      Finding(
        Rule.longUptime,
        values: {'days': '${uptime.inDays}'},
        evidence: ['Uptime: ${uptime.inDays} days'],
      ),
    );
  }

  final total = s.memoryTotal;
  final available = s.memoryAvailable;
  final tight =
      total != null &&
      available != null &&
      total > 0 &&
      available / total < 0.08;
  if (tight || s.lowMemory == true) {
    found.add(
      Finding(
        Rule.lowMemory,
        values: {'free': available == null ? '?' : formatBytes(available)},
        evidence: [
          if (total != null && available != null)
            'Memory: ${formatBytes(available)} available of '
                '${formatBytes(total)}',
          if (s.lowMemory == true) 'The system reports low memory',
        ],
      ),
    );
  }

  final patch = s.securityPatch;
  final patchDate = patch == null ? null : DateTime.tryParse(patch);
  if (patchDate != null && now.difference(patchDate).inDays > 180) {
    found.add(
      Finding(
        Rule.oldSecurityPatch,
        values: {'date': patch!},
        evidence: ['Security patch level: $patch'],
      ),
    );
  }
  if (s.autoTime == false) {
    found.add(
      const Finding(Rule.autoTimeOff, evidence: ['Automatic time: off']),
    );
  }

  if (_clean(found, facts, CheckArea.system)) {
    found.add(
      Finding(
        Rule.systemOk,
        evidence: [
          [s.osName, if (s.osVersion != null) s.osVersion!].join(' '),
          for (final disk in s.disks)
            'Disk ${_diskLabel(disk)}: ${formatBytes(disk.freeBytes)} free of '
                '${formatBytes(disk.totalBytes)}',
          if (total != null && available != null)
            'Memory: ${formatBytes(available)} available of '
                '${formatBytes(total)}',
          if (s.pendingRestart == false) 'Pending restart: no',
          if (patch != null) 'Security patch level: $patch',
        ],
      ),
    );
  }
  return found;
}

// --------------------------------------------------------------- battery

List<Finding> _battery(DeviceFacts facts) {
  final b = facts.battery;
  if (b == null) return const [];
  final found = <Finding>[];
  final health = b.health;
  if (health != null && health != 'good' && health != 'unknown') {
    found.add(
      Finding(
        Rule.batteryUnhealthy,
        values: {'health': health},
        evidence: ['Battery health: $health'],
      ),
    );
  }
  final temperature = b.temperatureC;
  if (temperature != null && temperature >= 45) {
    found.add(
      Finding(
        Rule.batteryHot,
        values: {'temperature': temperature.toStringAsFixed(0)},
        evidence: ['Battery temperature: ${temperature.toStringAsFixed(1)} °C'],
      ),
    );
  }
  if (b.powerSave == true) {
    found.add(
      const Finding(Rule.batterySaverOn, evidence: ['Battery Saver: on']),
    );
  }
  if (_clean(found, facts, CheckArea.battery)) {
    found.add(
      Finding(
        Rule.batteryOk,
        evidence: [
          if (b.level != null) 'Charge: ${b.level}%',
          if (health != null) 'Battery health: $health',
          if (temperature != null)
            'Battery temperature: ${temperature.toStringAsFixed(1)} °C',
          if (b.cycles != null) 'Charge cycles: ${b.cycles}',
        ],
      ),
    );
  }
  return found;
}
