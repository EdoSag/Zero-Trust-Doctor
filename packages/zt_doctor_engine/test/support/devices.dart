import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/rules.dart';

const int gib = 1024 * 1024 * 1024;

final DateTime checkTime = DateTime.utc(2026, 11, 28, 19, 5);

const termService = ServiceFacts(
  name: 'TermService',
  displayName: 'Remote Desktop Services',
  running: true,
  state: 'Running',
  startMode: 'Manual',
  exitCode: 0,
);

const spooler = ServiceFacts(
  name: 'Spooler',
  displayName: 'Print Spooler',
  running: true,
  state: 'Running',
  startMode: 'Auto',
  exitCode: 0,
);

const rdpRule = FirewallRuleFacts(
  name: 'Remote Desktop - User Mode (TCP-In)',
  enabled: true,
  // Domain 1 + Private 2 + Public 4.
  profiles: 7,
);

const officePrinter = PrinterFacts(
  name: 'Office-Laser',
  driver: 'Generic PCL',
  port: 'IP_192.168.1.50',
  isDefault: true,
  status: 'PrinterStatus 3',
);

const goodNetwork = NetworkFacts(
  interfaces: [
    InterfaceFacts(name: 'Ethernet', up: true, addresses: ['192.168.1.20']),
  ],
  gateways: ['192.168.1.1'],
  dnsServers: ['192.168.1.1'],
  gatewayReachable: true,
  dnsWorks: true,
  reachableByName: true,
  reachableByAddress: true,
  categories: ['Private'],
);

const goodSystem = SystemFacts(
  osName: 'Microsoft Windows 11 Pro',
  osVersion: '10.0.26100',
  deviceName: 'FRONT-DESK',
  uptime: Duration(days: 2),
  pendingRestart: false,
  disks: [DiskFacts(name: 'C:', totalBytes: 500 * gib, freeBytes: 200 * gib)],
  memoryTotal: 16 * gib,
  memoryAvailable: 8 * gib,
);

const goodRemote = RemoteFacts(
  rdpEnabled: true,
  rdpPort: 3389,
  nla: true,
  rdpService: termService,
  rdpListening: true,
  firewallRules: [rdpRule],
  firewallOnFor: {'Domain': true, 'Private': true, 'Public': true},
);

/// A Windows computer with nothing to point out. Each test breaks one
/// thing.
DeviceFacts windowsPc({
  SystemFacts system = goodSystem,
  NetworkFacts network = goodNetwork,
  RemoteFacts remote = goodRemote,
  PrintingFacts? printing,
  ServicesFacts? services,
  Map<String, String> errors = const {},
}) => DeviceFacts(
  platform: DoctorPlatform.windows,
  readAt: checkTime,
  system: system,
  network: network,
  remote: remote,
  printing:
      printing ??
      const PrintingFacts(
        installed: true,
        service: spooler,
        printers: [officePrinter],
        jobsWaiting: 0,
      ),
  services: services ?? const ServicesFacts(),
  errors: errors,
);

/// A Linux computer with nothing to point out.
DeviceFacts linuxPc({
  NetworkFacts? network,
  RemoteFacts? remote,
  PrintingFacts? printing,
  ServicesFacts? services,
  SystemFacts? system,
  Map<String, String> errors = const {},
}) => DeviceFacts(
  platform: DoctorPlatform.linux,
  readAt: checkTime,
  system:
      system ??
      const SystemFacts(
        osName: 'Ubuntu 24.04.1 LTS',
        osVersion: 'kernel 6.8.0-48-generic',
        deviceName: 'backoffice',
        uptime: Duration(days: 3),
        pendingRestart: false,
        disks: [
          DiskFacts(name: '/', totalBytes: 250 * gib, freeBytes: 100 * gib),
        ],
        memoryTotal: 8 * gib,
        memoryAvailable: 4 * gib,
      ),
  network:
      network ??
      const NetworkFacts(
        interfaces: [
          InterfaceFacts(name: 'enp3s0', up: true, addresses: ['10.0.0.7']),
        ],
        gateways: ['10.0.0.1'],
        dnsServers: ['10.0.0.1'],
        gatewayReachable: true,
        dnsWorks: true,
        reachableByName: true,
        reachableByAddress: true,
      ),
  remote:
      remote ??
      const RemoteFacts(
        units: [
          ServiceFacts(
            name: 'ssh.service',
            running: true,
            state: 'active',
            startMode: 'enabled',
          ),
        ],
        listeningPorts: [22],
      ),
  printing: printing ?? const PrintingFacts(installed: false),
  services: services ?? const ServicesFacts(),
  errors: errors,
);

/// An Android phone with nothing to point out.
DeviceFacts phone({
  NetworkFacts? network,
  SystemFacts? system,
  BatteryFacts? battery,
  Map<String, String> errors = const {},
}) => DeviceFacts(
  platform: DoctorPlatform.android,
  readAt: checkTime,
  system:
      system ??
      const SystemFacts(
        osName: 'Android 16',
        osVersion: 'API 36',
        deviceName: 'Pixel 10 Pro',
        uptime: Duration(days: 4),
        disks: [
          DiskFacts(
            name: 'Storage',
            totalBytes: 256 * gib,
            freeBytes: 120 * gib,
          ),
        ],
        memoryTotal: 16 * gib,
        memoryAvailable: 6 * gib,
        lowMemory: false,
        securityPatch: '2026-11-05',
        autoTime: true,
      ),
  network:
      network ??
      const NetworkFacts(
        dnsServers: ['192.168.1.1'],
        dnsWorks: true,
        reachableByName: true,
        reachableByAddress: true,
        transport: 'wifi',
        validated: true,
        captivePortal: false,
        vpn: false,
        privateDnsMode: 'opportunistic',
        privateDnsActive: true,
        wifiSignalDbm: -55,
        airplaneMode: false,
        dataSaver: false,
      ),
  battery:
      battery ??
      const BatteryFacts(
        level: 80,
        health: 'good',
        temperatureC: 29.5,
        charging: false,
        powerSave: false,
        cycles: 120,
      ),
  errors: errors,
);

List<Finding> check(DeviceFacts facts) => findFindings(facts, now: checkTime);

Set<Rule> rulesOf(DeviceFacts facts) => {for (final f in check(facts)) f.rule};

Finding one(DeviceFacts facts, Rule rule) =>
    check(facts).singleWhere((f) => f.rule == rule);
