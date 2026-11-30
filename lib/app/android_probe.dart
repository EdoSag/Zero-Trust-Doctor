import 'package:flutter/services.dart';

import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/probe/net_tests.dart';
import 'package:zt_doctor_engine/probe/probe.dart';

/// Reads an Android phone through the app's own Kotlin code
/// (`DeviceHealth.kt`), which uses only what Android lets any app read.
class AndroidProbe implements DeviceProbe {
  AndroidProbe({
    this.net = const SystemNetTester(),
    MethodChannel? channel,
    DateTime Function()? now,
  }) : _channel = channel ?? const MethodChannel('zt_doctor/device'),
       _now = now ?? DateTime.now;

  final NetTester net;
  final MethodChannel _channel;
  final DateTime Function() _now;

  @override
  Future<DeviceFacts> read({bool testInternet = true}) async {
    final test = testInternet ? net.run() : Future<NetTestResult?>.value();
    Map<Object?, Object?>? data;
    String? failure;
    try {
      data = await _channel.invokeMapMethod<Object?, Object?>('read');
    } on Object catch (e) {
      failure = '$e';
    }
    return androidFacts(
      data,
      await test,
      tested: testInternet,
      readAt: _now(),
      failure: failure,
    );
  }
}

/// Builds the facts from what the phone answered. Apart from the probe so
/// that tests can feed it a phone of their own.
DeviceFacts androidFacts(
  Map<Object?, Object?>? data,
  NetTestResult? net, {
  required bool tested,
  required DateTime readAt,
  String? failure,
}) {
  final errors = <String, String>{};
  if (data == null) errors['all'] = failure ?? 'The phone gave no answer.';
  final all = data ?? const {};
  final reported = all['errors'];
  if (reported is Map) {
    reported.forEach((key, value) => errors['$key'] = '$value');
  }

  final system = _map(all['system']);
  final memory = _map(all['memory']);
  final network = _map(all['network']);
  final battery = all['battery'] == null ? null : _map(all['battery']);
  final uptime = _int(system['uptimeSeconds']);

  return DeviceFacts(
    platform: DoctorPlatform.android,
    readAt: readAt,
    errors: errors,
    system: SystemFacts(
      osName: _string(system['osName']) ?? 'Android',
      osVersion: _string(system['osVersion']),
      deviceName: _string(system['deviceName']),
      uptime: uptime == null ? null : Duration(seconds: uptime),
      disks: [
        for (final d in _maps(all['disks']))
          DiskFacts(
            name: _string(d['name']) ?? 'storage',
            totalBytes: _int(d['totalBytes']) ?? 0,
            freeBytes: _int(d['freeBytes']) ?? 0,
          ),
      ],
      memoryTotal: _int(memory['total']),
      memoryAvailable: _int(memory['available']),
      lowMemory: _bool(memory['low']),
      securityPatch: _string(system['securityPatch']),
      autoTime: _bool(system['autoTime']),
    ),
    network: NetworkFacts(
      interfaces: [
        for (final i in _maps(network['interfaces']))
          InterfaceFacts(
            name: _string(i['name']) ?? 'network',
            up: i['up'] != false,
            addresses: _strings(i['addresses']),
          ),
      ],
      gateways: _strings(network['gateways']),
      dnsServers: _strings(network['dnsServers']),
      dnsWorks: net?.dnsWorks,
      reachableByName: net?.byName,
      reachableByAddress: net?.byAddress,
      tested: tested,
      transport: _string(network['transport']),
      validated: _bool(network['validated']),
      captivePortal: _bool(network['captivePortal']),
      vpn: _bool(network['vpn']),
      privateDnsMode: _string(network['privateDnsMode']),
      privateDnsActive: _bool(network['privateDnsActive']),
      wifiSignalDbm: _int(network['wifiSignalDbm']),
      airplaneMode: _bool(network['airplaneMode']),
      dataSaver: _bool(network['dataSaver']),
    ),
    battery: battery == null
        ? null
        : BatteryFacts(
            level: _int(battery['level']),
            health: _string(battery['health']),
            temperatureC: switch (battery['temperatureC']) {
              final num n => n.toDouble(),
              _ => null,
            },
            charging: _bool(battery['charging']),
            powerSave: _bool(battery['powerSave']),
            cycles: _int(battery['cycles']),
          ),
  );
}

Map<Object?, Object?> _map(Object? value) =>
    value is Map<Object?, Object?> ? value : const {};

List<Map<Object?, Object?>> _maps(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is Map<Object?, Object?>) item,
];

List<String> _strings(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item != null && '$item'.isNotEmpty) '$item',
];

String? _string(Object? value) {
  if (value == null) return null;
  final text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int? _int(Object? value) => value is num ? value.round() : null;

bool? _bool(Object? value) => value is bool ? value : null;
