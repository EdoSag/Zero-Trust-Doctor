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
