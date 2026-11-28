// The command-line Zero-Trust Doctor, for computers without a screen and
// for scripts. Same checks, same texts and same report as the app.
//
//   dart run bin/zt_doctor.dart --html report.html
//   dart compile exe bin/zt_doctor.dart -o zt-doctor
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:zt_doctor_engine/probe/probe.dart';
import 'package:zt_doctor_engine/report.dart';
import 'package:zt_doctor_engine/texts.dart';
import 'package:zt_doctor_engine/version.dart';

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption(
      'json',
      valueHelp: 'file',
      help: 'Also write the report as JSON. "-" prints only the JSON.',
    )
    ..addOption(
      'html',
      valueHelp: 'file',
      help: 'Also write the report as a web page.',
    )
    ..addOption(
      'lang',
      allowed: ['en', 'he'],
      help: 'Language of the report. Default: the system\'s, else English.',
    )
    ..addFlag(
      'no-names',
      negatable: false,
      help: 'Leave the names of the device, its user and its printers out.',
    )
    ..addFlag(
      'no-internet-test',
      negatable: false,
      help: 'Send nothing off this computer: skip the internet test.',
    )
    ..addFlag(
      'all',
      negatable: false,
      help: 'Also list what was checked and found fine.',
    )
    ..addFlag('version', negatable: false, help: 'Print the version.')
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Show this help.');

  final ArgResults options;
  try {
    options = parser.parse(arguments);
  } on FormatException catch (e) {
    stderr
      ..writeln(e.message)
      ..writeln()
      ..writeln(_usage(parser));
    exitCode = 64;
    return;
  }
  if (options.flag('help')) {
    stdout.writeln(_usage(parser));
    return;
  }
  if (options.flag('version')) {
    stdout.writeln('Zero-Trust Doctor $doctorVersion');
    return;
  }

  final probe = desktopProbe();
  if (probe == null) {
    stderr.writeln(
      'Zero-Trust Doctor checks Windows and Linux computers from the '
      'command line. On a phone, use the app.',
    );
    exitCode = 1;
    return;
  }

  final texts = DoctorTexts.of(
    options.option('lang') ?? Platform.localeName.split(RegExp('[_.-]')).first,
  );
  final facts = await probe.read(
    testInternet: !options.flag('no-internet-test'),
  );
  final report = DoctorReport.of(facts, appVersion: doctorVersion);
  final redact = options.flag('no-names')
      ? report.redactor(
          userNames: [
            for (final name in const ['USERNAME', 'USER', 'LOGNAME'])
              ?Platform.environment[name],
          ],
        )
      : null;

  final json = options.option('json');
  final html = options.option('html');
  if (json == '-') {
    stdout.writeln(report.toJsonText(texts, redact: redact));
  } else {
    stdout.write(
      report.toText(texts, redact: redact, includeFine: options.flag('all')),
    );
    if (json != null) {
      // UTF-8 with no byte order mark, the form every JSON reader takes.
      File(json).writeAsStringSync(
        report.toJsonText(texts, redact: redact),
        encoding: utf8,
      );
    }
  }
  if (html != null) {
    File(
      html,
    ).writeAsStringSync(report.toHtml(texts, redact: redact), encoding: utf8);
  }
  // For scripts: 2 says the computer could not be read at all. Findings,
  // however heavy, are not a failure of the tool.
  if (facts.errors.containsKey('all')) exitCode = 2;
}

String _usage(ArgParser parser) =>
    'Zero-Trust Doctor $doctorVersion\n'
    'Read-only checks of this computer: remote access, printing, network, '
    'services and system.\n'
    'It changes nothing. Some checks see more when run as administrator.\n'
    'Exit code: 0 when the computer was read, 2 when it could not be read.\n\n'
    'Usage: zt-doctor [options]\n\n'
    '${parser.usage}';
