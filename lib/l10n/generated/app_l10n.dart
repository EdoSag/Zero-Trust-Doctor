import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_l10n_en.dart';
import 'app_l10n_he.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('he'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ZT Doctor'**
  String get appTitle;

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @introTitleComputer.
  ///
  /// In en, this message translates to:
  /// **'Find out why this computer misbehaves'**
  String get introTitleComputer;

  /// No description provided for @introTitlePhone.
  ///
  /// In en, this message translates to:
  /// **'Find out why this phone misbehaves'**
  String get introTitlePhone;

  /// No description provided for @introBody.
  ///
  /// In en, this message translates to:
  /// **'Doctor reads how this device is set up and how it is doing. It tells you what looks wrong, why, and what to do about it. It only reads: nothing is changed.'**
  String get introBody;

  /// No description provided for @introChecksComputer.
  ///
  /// In en, this message translates to:
  /// **'It checks remote access, printing, the network, services and the system.'**
  String get introChecksComputer;

  /// No description provided for @introChecksPhone.
  ///
  /// In en, this message translates to:
  /// **'It checks the network, storage, the system and the battery.'**
  String get introChecksPhone;

  /// No description provided for @introInternetOn.
  ///
  /// In en, this message translates to:
  /// **'The internet test looks up one name and opens two connections. No data is sent. You can switch it off in Settings.'**
  String get introInternetOn;

  /// No description provided for @introInternetOff.
  ///
  /// In en, this message translates to:
  /// **'The internet test is off. Nothing leaves this device.'**
  String get introInternetOff;

  /// No description provided for @runCheck.
  ///
  /// In en, this message translates to:
  /// **'Run the check'**
  String get runCheck;

  /// No description provided for @runAgain.
  ///
  /// In en, this message translates to:
  /// **'Run again'**
  String get runAgain;

  /// No description provided for @readingComputer.
  ///
  /// In en, this message translates to:
  /// **'Reading this computer…'**
  String get readingComputer;

  /// No description provided for @readingPhone.
  ///
  /// In en, this message translates to:
  /// **'Reading this phone…'**
  String get readingPhone;

  /// No description provided for @readingHint.
  ///
  /// In en, this message translates to:
  /// **'This takes up to a minute.'**
  String get readingHint;

  /// No description provided for @readFailed.
  ///
  /// In en, this message translates to:
  /// **'The check could not run: {error}'**
  String readFailed(String error);

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @notSupported.
  ///
  /// In en, this message translates to:
  /// **'ZT Doctor cannot check this kind of device yet.'**
  String get notSupported;

  /// No description provided for @checkedAt.
  ///
  /// In en, this message translates to:
  /// **'Checked at {time}'**
  String checkedAt(String time);

  /// No description provided for @sectionLook.
  ///
  /// In en, this message translates to:
  /// **'Look at these first'**
  String get sectionLook;

  /// No description provided for @sectionInfo.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get sectionInfo;

  /// No description provided for @sectionFine.
  ///
  /// In en, this message translates to:
  /// **'Checked and fine'**
  String get sectionFine;

  /// No description provided for @pickFinding.
  ///
  /// In en, this message translates to:
  /// **'Pick a line on the list to see what Doctor saw and what to do.'**
  String get pickFinding;

  /// No description provided for @copyEvidence.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyEvidence;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @saveReport.
  ///
  /// In en, this message translates to:
  /// **'Save report'**
  String get saveReport;

  /// No description provided for @shareReport.
  ///
  /// In en, this message translates to:
  /// **'Share report'**
  String get shareReport;

  /// No description provided for @saveTitle.
  ///
  /// In en, this message translates to:
  /// **'Save the report'**
  String get saveTitle;

  /// No description provided for @formatHtml.
  ///
  /// In en, this message translates to:
  /// **'Web page'**
  String get formatHtml;

  /// No description provided for @formatHtmlHint.
  ///
  /// In en, this message translates to:
  /// **'To read, print or send to someone'**
  String get formatHtmlHint;

  /// No description provided for @formatJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get formatJson;

  /// No description provided for @formatJsonHint.
  ///
  /// In en, this message translates to:
  /// **'For other tools'**
  String get formatJsonHint;

  /// No description provided for @withoutNames.
  ///
  /// In en, this message translates to:
  /// **'Leave names out'**
  String get withoutNames;

  /// No description provided for @withoutNamesHint.
  ///
  /// In en, this message translates to:
  /// **'The names of this device, its user and its printers are replaced. Addresses stay, because whoever helps you needs them.'**
  String get withoutNamesHint;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @savedTo.
  ///
  /// In en, this message translates to:
  /// **'Saved to {path}'**
  String savedTo(String path);

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'The report could not be saved: {error}'**
  String saveFailed(String error);

  /// No description provided for @internetTest.
  ///
  /// In en, this message translates to:
  /// **'Internet test'**
  String get internetTest;

  /// No description provided for @internetTestHint.
  ///
  /// In en, this message translates to:
  /// **'Looks up the name zerotrust.bz, then opens and closes one connection to zerotrust.bz and one to 9.9.9.9. No data is sent. On a computer it also pings the router of your own network once. With this off, a check sends nothing at all.'**
  String get internetTestHint;

  /// No description provided for @whatDoctorReads.
  ///
  /// In en, this message translates to:
  /// **'What Doctor reads'**
  String get whatDoctorReads;

  /// No description provided for @whatDoctorReadsHint.
  ///
  /// In en, this message translates to:
  /// **'Every check, and what it looks at'**
  String get whatDoctorReadsHint;

  /// No description provided for @readsIntro.
  ///
  /// In en, this message translates to:
  /// **'Doctor only reads. It changes no setting, stops no service and writes nothing but the reports you save yourself. What it reads stays on this device.'**
  String get readsIntro;

  /// No description provided for @readsUpdates.
  ///
  /// In en, this message translates to:
  /// **'Apart from a check: when you open Settings, the app asks GitHub whether a newer ZT Doctor is out. \"Check for updates\" in Settings switches that off.'**
  String get readsUpdates;

  /// No description provided for @readsRights.
  ///
  /// In en, this message translates to:
  /// **'A few parts need administrator rights. Without them the report says which parts are missing.'**
  String get readsRights;

  /// No description provided for @readsRemoteWindows.
  ///
  /// In en, this message translates to:
  /// **'Whether Remote Desktop is on and whether a policy turns it off, its port, Network Level Authentication, the Remote Desktop service, whether anything listens on the port, the Windows Firewall rules for that port, and licensing messages of the last 7 days.'**
  String get readsRemoteWindows;

  /// No description provided for @readsPrintingWindows.
  ///
  /// In en, this message translates to:
  /// **'The Print Spooler service, the printers with their status, port and driver, the jobs that are waiting, and the print service\'s errors of the last 7 days.'**
  String get readsPrintingWindows;

  /// No description provided for @readsNetworkWindows.
  ///
  /// In en, this message translates to:
  /// **'The connected adapters and their addresses, the gateway and whether it answers a ping, the DNS servers, the kind of network (public, private or domain) and the system proxy.'**
  String get readsNetworkWindows;

  /// No description provided for @readsServicesWindows.
  ///
  /// In en, this message translates to:
  /// **'Services set to start automatically that are not running, with their exit codes, and the Service Control Manager\'s errors of the last 7 days.'**
  String get readsServicesWindows;

  /// No description provided for @readsSystemWindows.
  ///
  /// In en, this message translates to:
  /// **'The Windows version, how long the computer has been running, free space on each disk, free memory, and whether a restart is waiting.'**
  String get readsSystemWindows;

  /// No description provided for @readsRemoteLinux.
  ///
  /// In en, this message translates to:
  /// **'Whether the SSH server and xrdp are installed, enabled and running, which ports are listened on, and whether a firewall (ufw or firewalld) is on.'**
  String get readsRemoteLinux;

  /// No description provided for @readsPrintingLinux.
  ///
  /// In en, this message translates to:
  /// **'The CUPS service, the printers and their state, the default printer, and the jobs that are waiting.'**
  String get readsPrintingLinux;

  /// No description provided for @readsNetworkLinux.
  ///
  /// In en, this message translates to:
  /// **'The connected adapters and their addresses, the gateway and whether it answers a ping, the DNS servers and the proxy set for this session.'**
  String get readsNetworkLinux;

  /// No description provided for @readsServicesLinux.
  ///
  /// In en, this message translates to:
  /// **'The systemd services that are in the failed state.'**
  String get readsServicesLinux;

  /// No description provided for @readsSystemLinux.
  ///
  /// In en, this message translates to:
  /// **'The system\'s name and kernel, how long the computer has been running, free space on each disk, free memory, and whether a restart is waiting.'**
  String get readsSystemLinux;

  /// No description provided for @readsNetworkAndroid.
  ///
  /// In en, this message translates to:
  /// **'The active network and whether Android found internet on it, sign-in pages, Private DNS, VPN, the Wi-Fi signal, airplane mode and Data Saver.'**
  String get readsNetworkAndroid;

  /// No description provided for @readsSystemAndroid.
  ///
  /// In en, this message translates to:
  /// **'The Android version, the date of the security update, free storage, memory, how long the phone has been running, and whether the clock is set automatically.'**
  String get readsSystemAndroid;

  /// No description provided for @readsBatteryAndroid.
  ///
  /// In en, this message translates to:
  /// **'Charge, health, temperature, charge cycles and Battery Saver.'**
  String get readsBatteryAndroid;
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'he'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppL10nEn();
    case 'he':
      return AppL10nHe();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
