import 'dart:async';
import 'dart:io';

/// The site whose name is looked up and connected to. Zero-Trust's own
/// website: no third party learns that Doctor ran.
const String testHost = 'zerotrust.bz';

/// An address to connect to without a name lookup, to tell "DNS is broken"
/// from "the internet is down". Quad9's public resolver.
const String testAddress = '9.9.9.9';

const int testPort = 443;

class NetTestResult {
  const NetTestResult({this.dnsWorks, this.byName, this.byAddress});

  final bool? dnsWorks;
  final bool? byName;
  final bool? byAddress;
}

/// The only part of Doctor that sends anything off the device. Tests
/// replace it.
abstract interface class NetTester {
  /// One name lookup and two connections that are opened and closed at
  /// once. No data is sent over them.
  Future<NetTestResult> run();
}

class SystemNetTester implements NetTester {
  const SystemNetTester({this.timeout = const Duration(seconds: 5)});

  final Duration timeout;

  @override
  Future<NetTestResult> run() async {
    final results = await Future.wait([
      _lookup(),
      _connect(testHost),
      _connect(testAddress),
    ]);
    return NetTestResult(
      dnsWorks: results[0],
      byName: results[1],
      byAddress: results[2],
    );
  }

  Future<bool> _lookup() async {
    try {
      final found = await InternetAddress.lookup(testHost).timeout(timeout);
      return found.isNotEmpty;
    } on Object {
      return false;
    }
  }

  Future<bool> _connect(String host) async {
    try {
      final socket = await Socket.connect(host, testPort, timeout: timeout);
      socket.destroy();
      return true;
    } on Object {
      return false;
    }
  }
}
