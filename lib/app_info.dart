import 'package:zt_doctor_engine/version.dart';

/// The version shown in the app and written into reports. Kept in the
/// engine so that the command-line tool says the same.
const String appVersion = doctorVersion;

/// The build number, given by the release build.
const String appBuild = String.fromEnvironment('ZT_BUILD', defaultValue: 'dev');
