/// The parts of a device Doctor looks at, in the order the report shows
/// them.
enum CheckArea { remote, printing, network, services, system, battery }

/// How much a finding matters. The order is the order of the report:
/// heaviest first.
enum Severity {
  /// Something is broken, and this is very likely why.
  problem,

  /// Worth a look: it may be the cause, or it will become a problem.
  warning,

  /// A fact that helps to read the rest. Nothing to fix by itself.
  info,

  /// Checked, and fine.
  ok,
}

/// How sure the check is of the cause it names.
enum Confidence { high, medium, low }

/// Every kind of thing Doctor can point out.
///
/// The name is the finding's id in the JSON report, so a name never
/// changes once released. The texts for each are in `texts_en.dart` and
/// `texts_he.dart`.
enum Rule {
  // Remote access: Windows Remote Desktop.
  rdpOff(CheckArea.remote, Severity.info, Confidence.high),
  rdpOffByPolicy(CheckArea.remote, Severity.info, Confidence.high),
  rdpServiceStopped(CheckArea.remote, Severity.problem, Confidence.high),
  rdpNotListening(CheckArea.remote, Severity.problem, Confidence.medium),
  rdpFirewallBlocked(CheckArea.remote, Severity.problem, Confidence.medium),
  rdpCustomPort(CheckArea.remote, Severity.info, Confidence.high),
  rdpNlaOff(CheckArea.remote, Severity.warning, Confidence.high),
  rdpLicensingEvents(CheckArea.remote, Severity.warning, Confidence.medium),
  // Remote access: Linux.
  remoteNone(CheckArea.remote, Severity.info, Confidence.high),
  remoteServiceStopped(CheckArea.remote, Severity.warning, Confidence.medium),
  remoteFirewallOn(CheckArea.remote, Severity.info, Confidence.low),
  remoteOk(CheckArea.remote, Severity.ok, Confidence.high),

  // Printing.
  spoolerStopped(CheckArea.printing, Severity.problem, Confidence.high),
  printingNotInstalled(CheckArea.printing, Severity.info, Confidence.high),
  noPrinters(CheckArea.printing, Severity.info, Confidence.high),
  printerOffline(CheckArea.printing, Severity.warning, Confidence.medium),
  printerPaused(CheckArea.printing, Severity.warning, Confidence.high),
  printJobsStuck(CheckArea.printing, Severity.warning, Confidence.medium),
  printJobsWaiting(CheckArea.printing, Severity.info, Confidence.high),
  printErrorsLogged(CheckArea.printing, Severity.warning, Confidence.medium),
  noDefaultPrinter(CheckArea.printing, Severity.info, Confidence.high),
  printingOk(CheckArea.printing, Severity.ok, Confidence.high),

  // Network.
  noNetwork(CheckArea.network, Severity.problem, Confidence.high),
  selfAssignedAddress(CheckArea.network, Severity.problem, Confidence.high),
  noGateway(CheckArea.network, Severity.problem, Confidence.medium),
  gatewayUnreachable(CheckArea.network, Severity.problem, Confidence.medium),
  noDnsServers(CheckArea.network, Severity.problem, Confidence.high),
  dnsFailing(CheckArea.network, Severity.problem, Confidence.high),
  noInternet(CheckArea.network, Severity.problem, Confidence.medium),
  internetNotTested(CheckArea.network, Severity.info, Confidence.high),
  proxySet(CheckArea.network, Severity.info, Confidence.high),
  notValidated(CheckArea.network, Severity.problem, Confidence.medium),
  captivePortal(CheckArea.network, Severity.warning, Confidence.high),
  privateDnsFailing(CheckArea.network, Severity.warning, Confidence.medium),
  vpnOn(CheckArea.network, Severity.info, Confidence.high),
  weakWifi(CheckArea.network, Severity.warning, Confidence.medium),
  airplaneMode(CheckArea.network, Severity.info, Confidence.high),
  dataSaverOn(CheckArea.network, Severity.info, Confidence.high),
  networkOk(CheckArea.network, Severity.ok, Confidence.high),

  // Services.
  servicesFailed(CheckArea.services, Severity.warning, Confidence.medium),
  servicesNotRunning(CheckArea.services, Severity.info, Confidence.low),
  serviceErrorsLogged(CheckArea.services, Severity.warning, Confidence.medium),
  servicesNotChecked(CheckArea.services, Severity.info, Confidence.high),
  servicesOk(CheckArea.services, Severity.ok, Confidence.high),

  // System.
  diskFull(CheckArea.system, Severity.problem, Confidence.high),
  diskLow(CheckArea.system, Severity.warning, Confidence.high),
  pendingRestart(CheckArea.system, Severity.warning, Confidence.high),
  longUptime(CheckArea.system, Severity.info, Confidence.low),
  lowMemory(CheckArea.system, Severity.warning, Confidence.medium),
  oldSecurityPatch(CheckArea.system, Severity.warning, Confidence.high),
  autoTimeOff(CheckArea.system, Severity.info, Confidence.medium),
  systemOk(CheckArea.system, Severity.ok, Confidence.high),

  // Battery (phones).
  batteryUnhealthy(CheckArea.battery, Severity.problem, Confidence.medium),
  batteryHot(CheckArea.battery, Severity.warning, Confidence.medium),
  batterySaverOn(CheckArea.battery, Severity.info, Confidence.high),
  batteryOk(CheckArea.battery, Severity.ok, Confidence.high),

  /// A part of an area could not be read. Shown in that area, with the
  /// reason as evidence, so a report never looks cleaner than it is.
  couldNotCheck(CheckArea.system, Severity.info, Confidence.high);

  const Rule(this.area, this.severity, this.confidence);

  /// Where the finding is shown. [Finding.area] can say otherwise (for
  /// [couldNotCheck]).
  final CheckArea area;
  final Severity severity;
  final Confidence confidence;
}

/// One thing pointed out, with what Doctor saw that led to it.
class Finding {
  const Finding(
    this.rule, {
    CheckArea? area,
    this.subject,
    this.values = const {},
    this.evidence = const [],
  }) : _area = area;

  final Rule rule;
  final CheckArea? _area;

  CheckArea get area => _area ?? rule.area;
  Severity get severity => rule.severity;
  Confidence get confidence => rule.confidence;

  /// What it is about when a rule can fire more than once: a printer, a
  /// disk. Part of the [id].
  final String? subject;

  /// Values for the `{placeholders}` in the rule's texts.
  final Map<String, String> values;

  /// What was read from the device, as short technical lines: a registry
  /// value, a service state, a log entry. Never translated: these are the
  /// device's own words, and a technician searches for them as they are.
  final List<String> evidence;

  /// Stable between two runs on the same device.
  String get id => subject == null ? rule.name : '${rule.name}:$subject';

  @override
  String toString() => 'Finding($id)';
}

/// Problems first, then warnings, then facts, then what was fine; inside a
/// kind, in the order of [CheckArea] and then of [Rule].
int compareFindings(Finding a, Finding b) {
  final severity = a.severity.index.compareTo(b.severity.index);
  if (severity != 0) return severity;
  final area = a.area.index.compareTo(b.area.index);
  if (area != 0) return area;
  final rule = a.rule.index.compareTo(b.rule.index);
  if (rule != 0) return rule;
  return (a.subject ?? '').compareTo(b.subject ?? '');
}
