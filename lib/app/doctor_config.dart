import 'package:flutter/material.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

/// Doctor's accent in the suite (lime). The brand seed (indigo) is shared
/// by every app.
const Color doctorAccent = Color(0xFF84CC16);

/// Doctor in the suite. Not in the core's `ZtSuite` list yet, so the other
/// apps don't link to it before it is released.
const ZtSuiteApp doctorSuiteApp = ZtSuiteApp(
  appId: 'doctor',
  name: 'Doctor',
  tagline: 'Find out why a computer or phone misbehaves',
  icon: Icons.troubleshoot,
  accent: doctorAccent,
  androidPackage: 'dev.sagron.zerotrustdoctor',
);

const ZtAppConfig doctorAppConfig = ZtAppConfig(
  appId: 'doctor',
  displayName: 'Zero-Trust Doctor',
  accent: doctorAccent,
  // Nothing to lock: Doctor keeps no data.
  autoLockAfter: null,
);

/// Doctor has no account: it reads the device it runs on and keeps
/// nothing. The shared settings screen then shows only what needs no
/// account (language, theme, the app's own rows, About), as in ZT Clock's
/// Offline edition.
class NoAccountBackend implements AccountBackend {
  const NoAccountBackend();

  @override
  String? get currentUserId => null;

  @override
  String? get currentEmail => null;

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('ZT Doctor has no account');
}
