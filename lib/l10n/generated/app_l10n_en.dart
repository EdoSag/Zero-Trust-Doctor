// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ZT Doctor';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get introTitleComputer => 'Find out why this computer misbehaves';

  @override
  String get introTitlePhone => 'Find out why this phone misbehaves';

  @override
  String get introBody =>
      'Doctor reads how this device is set up and how it is doing. It tells you what looks wrong, why, and what to do about it. It only reads: nothing is changed.';

  @override
  String get introChecksComputer =>
      'It checks remote access, printing, the network, services and the system.';

  @override
  String get introChecksPhone =>
      'It checks the network, storage, the system and the battery.';

  @override
  String get introInternetOn =>
      'The internet test looks up one name and opens two connections. No data is sent. You can switch it off in Settings.';

  @override
  String get introInternetOff =>
      'The internet test is off. Nothing leaves this device.';

  @override
  String get runCheck => 'Run the check';

  @override
  String get runAgain => 'Run again';

  @override
  String get readingComputer => 'Reading this computer…';

  @override
  String get readingPhone => 'Reading this phone…';

  @override
  String get readingHint => 'This takes up to a minute.';

  @override
  String readFailed(String error) {
    return 'The check could not run: $error';
  }

  @override
  String get tryAgain => 'Try again';

  @override
  String get notSupported => 'ZT Doctor cannot check this kind of device yet.';

  @override
  String checkedAt(String time) {
    return 'Checked at $time';
  }

  @override
  String get sectionLook => 'Look at these first';

  @override
  String get sectionInfo => 'Good to know';

  @override
  String get sectionFine => 'Checked and fine';

  @override
  String get pickFinding =>
      'Pick a line on the list to see what Doctor saw and what to do.';

  @override
  String get copyEvidence => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get saveReport => 'Save report';

  @override
  String get shareReport => 'Share report';

  @override
  String get saveTitle => 'Save the report';

  @override
  String get formatHtml => 'Web page';

  @override
  String get formatHtmlHint => 'To read, print or send to someone';

  @override
  String get formatJson => 'JSON';

  @override
  String get formatJsonHint => 'For other tools';

  @override
  String get withoutNames => 'Leave names out';

  @override
  String get withoutNamesHint =>
      'The names of this device, its user and its printers are replaced. Addresses stay, because whoever helps you needs them.';

  @override
  String get save => 'Save';

  @override
  String get share => 'Share';

  @override
  String get cancel => 'Cancel';

  @override
  String savedTo(String path) {
    return 'Saved to $path';
  }

  @override
  String get open => 'Open';

  @override
  String saveFailed(String error) {
    return 'The report could not be saved: $error';
  }

  @override
  String get internetTest => 'Internet test';

  @override
  String get internetTestHint =>
      'Looks up the name zerotrust.bz, then opens and closes one connection to zerotrust.bz and one to 9.9.9.9. No data is sent. On a computer it also pings the router of your own network once. With this off, a check sends nothing at all.';

  @override
  String get whatDoctorReads => 'What Doctor reads';

  @override
  String get whatDoctorReadsHint => 'Every check, and what it looks at';

  @override
  String get readsIntro =>
      'Doctor only reads. It changes no setting, stops no service and writes nothing but the reports you save yourself. What it reads stays on this device.';

  @override
  String get readsUpdates =>
      'Apart from a check: when you open Settings, the app asks GitHub whether a newer ZT Doctor is out. \"Check for updates\" in Settings switches that off.';

  @override
  String get readsRights =>
      'A few parts need administrator rights. Without them the report says which parts are missing.';

  @override
  String get readsRemoteWindows =>
      'Whether Remote Desktop is on and whether a policy turns it off, its port, Network Level Authentication, the Remote Desktop service, whether anything listens on the port, the Windows Firewall rules for that port, and licensing messages of the last 7 days.';

  @override
  String get readsPrintingWindows =>
      'The Print Spooler service, the printers with their status, port and driver, the jobs that are waiting, and the print service\'s errors of the last 7 days.';

  @override
  String get readsNetworkWindows =>
      'The connected adapters and their addresses, the gateway and whether it answers a ping, the DNS servers, the kind of network (public, private or domain) and the system proxy.';

  @override
  String get readsServicesWindows =>
      'Services set to start automatically that are not running, with their exit codes, and the Service Control Manager\'s errors of the last 7 days.';

  @override
  String get readsSystemWindows =>
      'The Windows version, how long the computer has been running, free space on each disk, free memory, and whether a restart is waiting.';

  @override
  String get readsRemoteLinux =>
      'Whether the SSH server and xrdp are installed, enabled and running, which ports are listened on, and whether a firewall (ufw or firewalld) is on.';

  @override
  String get readsPrintingLinux =>
      'The CUPS service, the printers and their state, the default printer, and the jobs that are waiting.';

  @override
  String get readsNetworkLinux =>
      'The connected adapters and their addresses, the gateway and whether it answers a ping, the DNS servers and the proxy set for this session.';

  @override
  String get readsServicesLinux =>
      'The systemd services that are in the failed state.';

  @override
  String get readsSystemLinux =>
      'The system\'s name and kernel, how long the computer has been running, free space on each disk, free memory, and whether a restart is waiting.';

  @override
  String get readsNetworkAndroid =>
      'The active network and whether Android found internet on it, sign-in pages, Private DNS, VPN, the Wi-Fi signal, airplane mode and Data Saver.';

  @override
  String get readsSystemAndroid =>
      'The Android version, the date of the security update, free storage, memory, how long the phone has been running, and whether the clock is set automatically.';

  @override
  String get readsBatteryAndroid =>
      'Charge, health, temperature, charge cycles and Battery Saver.';
}
