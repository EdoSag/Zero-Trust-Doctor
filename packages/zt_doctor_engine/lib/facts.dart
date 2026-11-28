/// What Doctor read from one device, before any judgement. The probes fill
/// this in (`windows_probe.dart`, `linux_probe.dart`, the Android channel);
/// `rules.dart` turns it into findings.
///
/// A null value always means "could not be read", never "no" or "zero".
library;

enum DoctorPlatform { windows, linux, android }

class DeviceFacts {
  DeviceFacts({
    required this.platform,
    required this.readAt,
    required this.system,
    required this.network,
    this.remote,
    this.printing,
    this.services,
    this.battery,
    Map<String, String>? errors,
  }) : errors = errors ?? {};

  final DoctorPlatform platform;
  final DateTime readAt;
  final SystemFacts system;
  final NetworkFacts network;

  /// Null on a platform without the area (a phone has no remote desktop).
  final RemoteFacts? remote;
  final PrintingFacts? printing;
  final ServicesFacts? services;
  final BatteryFacts? battery;

  /// Parts that could not be read, by `area.part`, with the reason. Shown
  /// in the report as they are.
  final Map<String, String> errors;

  Map<String, Object?> toJson() => {
    'platform': platform.name,
    'readAt': readAt.toUtc().toIso8601String(),
    'system': system.toJson(),
    'network': network.toJson(),
    if (remote != null) 'remote': remote!.toJson(),
    if (printing != null) 'printing': printing!.toJson(),
    if (services != null) 'services': services!.toJson(),
    if (battery != null) 'battery': battery!.toJson(),
    'errors': errors,
  };
}

class SystemFacts {
  const SystemFacts({
    required this.osName,
    this.osVersion,
    this.deviceName,
    this.uptime,
    this.pendingRestart,
    this.pendingRestartReasons = const [],
    this.disks = const [],
    this.memoryTotal,
    this.memoryAvailable,
    this.lowMemory,
    this.securityPatch,
    this.autoTime,
  });

  /// "Windows 11 Pro", "Ubuntu 24.04.1 LTS", "Android 16".
  final String osName;
  final String? osVersion;

  /// The computer's or phone's name. Left out of a report made without
  /// names.
  final String? deviceName;
  final Duration? uptime;

  /// The system says it is waiting for a restart (updates, renames).
  final bool? pendingRestart;
  final List<String> pendingRestartReasons;
  final List<DiskFacts> disks;

  /// Bytes.
  final int? memoryTotal;
  final int? memoryAvailable;

  /// Android's own "running low on memory" flag.
  final bool? lowMemory;

  /// Android: the date of the security update, `2026-11-05`.
  final String? securityPatch;

  /// Android: the clock is set from the network.
  final bool? autoTime;

  Map<String, Object?> toJson() => {
    'osName': osName,
    'osVersion': osVersion,
    'deviceName': deviceName,
    'uptimeSeconds': uptime?.inSeconds,
    'pendingRestart': pendingRestart,
    'pendingRestartReasons': pendingRestartReasons,
    'disks': [for (final d in disks) d.toJson()],
    'memoryTotal': memoryTotal,
    'memoryAvailable': memoryAvailable,
    'lowMemory': lowMemory,
    'securityPatch': securityPatch,
    'autoTime': autoTime,
  };
}

class DiskFacts {
  const DiskFacts({
    required this.name,
    required this.totalBytes,
    required this.freeBytes,
  });

  /// `C:`, `/`, `/home`, "Phone storage".
  final String name;
  final int totalBytes;
  final int freeBytes;

  double get freeShare => totalBytes <= 0 ? 0 : freeBytes / totalBytes;

  Map<String, Object?> toJson() => {
    'name': name,
    'totalBytes': totalBytes,
    'freeBytes': freeBytes,
  };
}

class NetworkFacts {
  const NetworkFacts({
    this.interfaces = const [],
    this.gateways = const [],
    this.dnsServers = const [],
    this.gatewayReachable,
    this.dnsWorks,
    this.reachableByName,
    this.reachableByAddress,
    this.tested = true,
    this.proxy,
    this.categories = const [],
    this.transport,
    this.validated,
    this.captivePortal,
    this.vpn,
    this.privateDnsMode,
    this.privateDnsActive,
    this.wifiSignalDbm,
    this.airplaneMode,
    this.dataSaver,
  });

  final List<InterfaceFacts> interfaces;
  final List<String> gateways;
  final List<String> dnsServers;

  /// The first gateway answered a ping.
  final bool? gatewayReachable;

  /// A name lookup gave an address.
  final bool? dnsWorks;

  /// A connection to the test site by name opened.
  final bool? reachableByName;

  /// A connection to the test address (no name lookup) opened.
  final bool? reachableByAddress;

  /// False when the user switched the internet test off: the three values
  /// above are then null on purpose.
  final bool tested;

  /// A system proxy that is switched on, `host:port`.
  final String? proxy;

  /// Windows: the kind of each connected network (`Public`, `Private`,
  /// `DomainAuthenticated`).
  final List<String> categories;

  /// Android: `wifi`, `cellular`, `ethernet`, `none`.
  final String? transport;

  /// Android's own check that the network reaches the internet.
  final bool? validated;
  final bool? captivePortal;
  final bool? vpn;

  /// Android: `off`, `opportunistic` (automatic) or `hostname`.
  final String? privateDnsMode;

  /// Android: Private DNS is in use on the connected network right now.
  final bool? privateDnsActive;
  final int? wifiSignalDbm;
  final bool? airplaneMode;
  final bool? dataSaver;

  /// Addresses on connected interfaces, loopback and link-local IPv6 left
  /// out.
  Iterable<String> get addresses sync* {
    for (final i in interfaces) {
      if (i.up) yield* i.addresses;
    }
  }

  Map<String, Object?> toJson() => {
    'interfaces': [for (final i in interfaces) i.toJson()],
    'gateways': gateways,
    'dnsServers': dnsServers,
    'gatewayReachable': gatewayReachable,
    'dnsWorks': dnsWorks,
    'reachableByName': reachableByName,
    'reachableByAddress': reachableByAddress,
    'tested': tested,
    'proxy': proxy,
    'categories': categories,
    'transport': transport,
    'validated': validated,
    'captivePortal': captivePortal,
    'vpn': vpn,
    'privateDnsMode': privateDnsMode,
    'privateDnsActive': privateDnsActive,
    'wifiSignalDbm': wifiSignalDbm,
    'airplaneMode': airplaneMode,
    'dataSaver': dataSaver,
  };
}

class InterfaceFacts {
  const InterfaceFacts({
    required this.name,
    required this.up,
    this.addresses = const [],
  });

  final String name;
  final bool up;

  /// IPv4 and global IPv6 addresses, without the prefix length.
  final List<String> addresses;

  Map<String, Object?> toJson() => {
    'name': name,
    'up': up,
    'addresses': addresses,
  };
}

/// A Windows service or a systemd unit.
class ServiceFacts {
  const ServiceFacts({
    required this.name,
    this.displayName,
    this.installed = true,
    this.running,
    this.state,
    this.startMode,
    this.exitCode,
  });

  /// `Spooler`, `TermService`, `ssh.service`.
  final String name;
  final String? displayName;

  /// False when the device has no such service.
  final bool installed;
  final bool? running;

  /// The system's own word: `Running`, `Stopped`, `active`, `failed`.
  final String? state;

  /// `Auto`, `Manual`, `Disabled`; `enabled`, `disabled`, `static`.
  final String? startMode;

  /// Windows: the code the service stopped with. 0 is a clean stop.
  final int? exitCode;

  String get line {
    final parts = <String>[
      state ??
          (running == null ? 'unknown' : (running! ? 'running' : 'stopped')),
      if (startMode != null) 'start: $startMode',
      if (exitCode != null && exitCode != 0) 'exit code $exitCode',
    ];
    return '$name: ${parts.join(', ')}';
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'displayName': displayName,
    'installed': installed,
    'running': running,
    'state': state,
    'startMode': startMode,
    'exitCode': exitCode,
  };
}

/// An entry of the system's own log.
class EventFacts {
  const EventFacts({
    required this.time,
    required this.source,
    required this.message,
    this.id,
  });

  final DateTime? time;
  final String source;
  final int? id;
  final String message;

  String get line {
    final when = time == null ? '' : '${_stamp(time!)} ';
    final what = id == null ? source : '$source $id';
    // One line: log messages often run over several.
    final text = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    final short = text.length > 240 ? '${text.substring(0, 240)}…' : text;
    return '$when$what: $short';
  }

  Map<String, Object?> toJson() => {
    'time': time?.toUtc().toIso8601String(),
    'source': source,
    'id': id,
    'message': message,
  };
}

String _stamp(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  final l = t.toLocal();
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

class FirewallRuleFacts {
  const FirewallRuleFacts({
    required this.name,
    required this.enabled,
    required this.profiles,
  });

  final String name;
  final bool enabled;

  /// Windows' flags: 1 Domain, 2 Private, 4 Public; 0 means every kind.
  final int profiles;

  bool covers(int flag) => profiles == 0 || profiles & flag != 0;

  String get line {
    final kinds = profiles == 0
        ? 'Any'
        : [
            if (profiles & 1 != 0) 'Domain',
            if (profiles & 2 != 0) 'Private',
            if (profiles & 4 != 0) 'Public',
          ].join('+');
    return 'Firewall rule "$name": ${enabled ? 'on' : 'off'}, networks: $kinds';
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'enabled': enabled,
    'profiles': profiles,
  };
}

class RemoteFacts {
  const RemoteFacts({
    this.rdpEnabled,
    this.rdpDeniedByPolicy,
    this.rdpPort,
    this.nla,
    this.rdpService,
    this.rdpListening,
    this.firewallRules,
    this.firewallOnFor = const {},
    this.licensingEvents = const [],
    this.units = const [],
    this.listeningPorts,
    this.firewall,
  });

  // Windows.

  /// Remote Desktop is switched on in System settings.
  final bool? rdpEnabled;

  /// A group policy forces it off.
  final bool? rdpDeniedByPolicy;
  final int? rdpPort;

  /// Network Level Authentication is required.
  final bool? nla;
  final ServiceFacts? rdpService;

  /// Something listens on [rdpPort].
  final bool? rdpListening;

  /// The rules of Windows' own "Remote Desktop" group. Null when they
  /// could not be read.
  final List<FirewallRuleFacts>? firewallRules;

  /// Whether Windows Firewall is on, by kind of network (`Domain`,
  /// `Private`, `Public`).
  final Map<String, bool> firewallOnFor;
  final List<EventFacts> licensingEvents;

  // Linux.

  /// `ssh`, `sshd`, `xrdp`: only the ones installed are [ServiceFacts.installed].
  final List<ServiceFacts> units;

  /// TCP ports something listens on. Null when they could not be read.
  final List<int>? listeningPorts;

  /// The firewall that is switched on (`ufw`, `firewalld`), if one is.
  final String? firewall;

  Map<String, Object?> toJson() => {
    'rdpEnabled': rdpEnabled,
    'rdpDeniedByPolicy': rdpDeniedByPolicy,
    'rdpPort': rdpPort,
    'nla': nla,
    'rdpService': rdpService?.toJson(),
    'rdpListening': rdpListening,
    'firewallRules': firewallRules == null
        ? null
        : [for (final r in firewallRules!) r.toJson()],
    'firewallOnFor': firewallOnFor,
    'licensingEvents': [for (final e in licensingEvents) e.toJson()],
    'units': [for (final u in units) u.toJson()],
    'listeningPorts': listeningPorts,
    'firewall': firewall,
  };
}

class PrinterFacts {
  const PrinterFacts({
    required this.name,
    this.driver,
    this.port,
    this.offline = false,
    this.paused = false,
    this.isDefault = false,
    this.status,
  });

  final String name;
  final String? driver;
  final String? port;
  final bool offline;

  /// Paused, stopped or disabled: it takes jobs but prints none.
  final bool paused;
  final bool isDefault;

  /// The system's own status word or number.
  final String? status;

  String get line => [
    'Printer "$name"',
    if (status != null) 'status: $status',
    if (port != null) 'port: $port',
    if (driver != null) 'driver: $driver',
  ].join(', ');

  Map<String, Object?> toJson() => {
    'name': name,
    'driver': driver,
    'port': port,
    'offline': offline,
    'paused': paused,
    'isDefault': isDefault,
    'status': status,
  };
}

class PrintingFacts {
  const PrintingFacts({
    required this.installed,
    this.service,
    this.printers,
    this.jobsWaiting,
    this.oldestJobAge,
    this.errors = const [],
  });

  /// False when the device has no print system (a server without CUPS).
  final bool installed;

  /// The print spooler (Windows) or CUPS (Linux).
  final ServiceFacts? service;

  /// Null when the list could not be read.
  final List<PrinterFacts>? printers;
  final int? jobsWaiting;
  final Duration? oldestJobAge;

  /// Errors the print system logged in the last seven days.
  final List<EventFacts> errors;

  Map<String, Object?> toJson() => {
    'installed': installed,
    'service': service?.toJson(),
    'printers': printers == null
        ? null
        : [for (final p in printers!) p.toJson()],
    'jobsWaiting': jobsWaiting,
    'oldestJobMinutes': oldestJobAge?.inMinutes,
    'errors': [for (final e in errors) e.toJson()],
  };
}

class ServicesFacts {
  const ServicesFacts({
    this.supported = true,
    this.stopped = const [],
    this.errors = const [],
  });

  /// False when the system's services cannot be listed (a Linux without
  /// systemd).
  final bool supported;

  /// Windows: services set to start by themselves that are not running.
  /// Linux: units in the `failed` state.
  final List<ServiceFacts> stopped;

  /// Windows: what the Service Control Manager logged as errors in the
  /// last seven days.
  final List<EventFacts> errors;

  Map<String, Object?> toJson() => {
    'supported': supported,
    'stopped': [for (final s in stopped) s.toJson()],
    'errors': [for (final e in errors) e.toJson()],
  };
}

class BatteryFacts {
  const BatteryFacts({
    this.level,
    this.health,
    this.temperatureC,
    this.charging,
    this.powerSave,
    this.cycles,
  });

  /// 0 to 100.
  final int? level;

  /// Android's word: `good`, `overheat`, `dead`, `over_voltage`, `cold`,
  /// `failure`, `unknown`.
  final String? health;
  final double? temperatureC;
  final bool? charging;
  final bool? powerSave;
  final int? cycles;

  Map<String, Object?> toJson() => {
    'level': level,
    'health': health,
    'temperatureC': temperatureC,
    'charging': charging,
    'powerSave': powerSave,
    'cycles': cycles,
  };
}
