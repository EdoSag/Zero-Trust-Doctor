import 'dart:convert';

import 'facts.dart';
import 'finding.dart';
import 'rules.dart';
import 'texts.dart';

/// One run of Doctor on one device: what was read, what was found, and
/// the three ways to hand it on (JSON, a web page, plain text).
class DoctorReport {
  DoctorReport({
    required this.facts,
    required this.findings,
    required this.appVersion,
  });

  factory DoctorReport.of(
    DeviceFacts facts, {
    required String appVersion,
    DateTime? now,
  }) => DoctorReport(
    facts: facts,
    findings: findFindings(facts, now: now),
    appVersion: appVersion,
  );

  final DeviceFacts facts;

  /// Heaviest first.
  final List<Finding> findings;
  final String appVersion;

  int get problems =>
      findings.where((f) => f.severity == Severity.problem).length;
  int get warnings =>
      findings.where((f) => f.severity == Severity.warning).length;

  /// The areas with at least one finding, in the report's order.
  List<CheckArea> get areas => [
    for (final area in CheckArea.values)
      if (findings.any((f) => f.area == area)) area,
  ];

  List<Finding> inArea(CheckArea area) => [
    for (final f in findings)
      if (f.area == area) f,
  ];

  /// The heaviest finding of [area], or null when it has none.
  Severity? worstIn(CheckArea area) {
    Severity? worst;
    for (final f in findings) {
      if (f.area != area) continue;
      if (worst == null || f.severity.index < worst.index) worst = f.severity;
    }
    return worst;
  }

  /// Names to leave out of a report "without names": the device's, the
  /// signed-in user's ([userNames]) and every printer's.
  Redactor redactor({Iterable<String> userNames = const []}) => Redactor({
    if (facts.system.deviceName != null) facts.system.deviceName!: '[device]',
    for (final name in userNames) name: '[user]',
    for (final (i, printer) in (facts.printing?.printers ?? const []).indexed)
      printer.name: '[printer ${i + 1}]',
  });

  String summary(DoctorTexts t) => problems == 0 && warnings == 0
      ? t.word('noProblems')
      : t.word('summary', {'problems': '$problems', 'warnings': '$warnings'});

  String _system() => [
    facts.system.osName,
    if (facts.system.osVersion != null) facts.system.osVersion!,
  ].join(', ');

  String _stamp() {
    String two(int n) => n.toString().padLeft(2, '0');
    final t = facts.readAt.toLocal();
    return '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}';
  }

  // ---------------------------------------------------------------- JSON

  /// The whole report for a program to read. `schema` rises when a field
  /// changes meaning; fields are only ever added otherwise.
  Map<String, Object?> toJson(DoctorTexts t, {Redactor? redact}) {
    final json = <String, Object?>{
      'tool': 'Zero-Trust Doctor',
      'version': appVersion,
      'schema': 1,
      'language': t.languageCode,
      'readAt': facts.readAt.toUtc().toIso8601String(),
      'readOnly': true,
      'namesRemoved': redact != null,
      'internetTest': facts.network.tested,
      'summary': {'problems': problems, 'warnings': warnings},
      'findings': [
        for (final f in findings)
          {
            'id': f.id,
            'rule': f.rule.name,
            'area': f.area.name,
            'severity': f.severity.name,
            'confidence': f.confidence.name,
            'title': t.title(f),
            'meaning': t.meaning(f),
            'next': t.next(f),
            'evidence': f.evidence,
          },
      ],
      'facts': facts.toJson(),
    };
    return redact == null ? json : redact.inJson(json) as Map<String, Object?>;
  }

  String toJsonText(DoctorTexts t, {Redactor? redact}) =>
      const JsonEncoder.withIndent('  ').convert(toJson(t, redact: redact));

  // ---------------------------------------------------------- plain text

  String toText(DoctorTexts t, {Redactor? redact, bool includeFine = false}) {
    String r(String s) => redact == null ? s : redact.apply(s);
    final out = StringBuffer()
      ..writeln(t.word('reportTitle'))
      ..writeln(t.word('madeBy', {'version': appVersion, 'date': _stamp()}))
      ..writeln('${t.word('system')}: ${_system()}');
    final name = facts.system.deviceName;
    if (name != null) out.writeln('${t.word('device')}: ${r(name)}');
    out
      ..writeln()
      ..writeln(summary(t))
      ..writeln();
    for (final f in findings) {
      if (f.severity == Severity.ok && !includeFine) continue;
      out.writeln(
        '[${t.severity(f.severity)}] ${t.area(f.area)}: ${r(t.title(f))}',
      );
      if (f.severity != Severity.ok) {
        out.writeln('  ${t.word('meaning')}: ${r(t.meaning(f))}');
        final next = t.next(f);
        if (next.isNotEmpty) out.writeln('  ${t.word('next')}: ${r(next)}');
        out.writeln('  ${t.word('confidence')}: ${t.confidence(f.confidence)}');
      }
      if (f.evidence.isNotEmpty) {
        out.writeln('  ${t.word('evidence')}:');
        for (final line in f.evidence) {
          out.writeln('    - ${r(line)}');
        }
      }
      out.writeln();
    }
    out
      ..writeln(t.word('readOnly'))
      ..writeln(t.word(facts.network.tested ? 'sentTested' : 'sentNothing'));
    if (redact != null) out.writeln(t.word('namesRemoved'));
    return out.toString();
  }

  // ---------------------------------------------------------------- HTML

  /// One self-contained page: no script, no picture, nothing loaded from
  /// anywhere, so it opens the same from a USB stick or an email.
  String toHtml(DoctorTexts t, {Redactor? redact}) {
    String e(String s) => _escape(redact == null ? s : redact.apply(s));
    final dir = t.rightToLeft ? 'rtl' : 'ltr';
    final out = StringBuffer()
      ..writeln('<!doctype html>')
      ..writeln('<html lang="${t.languageCode}" dir="$dir">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln(
        '<meta name="viewport" content="width=device-width, initial-scale=1">',
      )
      ..writeln('<title>${e(t.word('reportTitle'))}</title>')
      ..writeln('<style>$_css</style>')
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<main>')
      ..writeln('<h1>${e(t.word('reportTitle'))}</h1>')
      ..writeln(
        '<p class="meta">'
        '${e(t.word('madeBy', {'version': appVersion, 'date': _stamp()}))}'
        '</p>',
      )
      ..writeln('<table class="facts">')
      ..writeln(
        '<tr><th>${e(t.word('system'))}</th>'
        '<td dir="ltr">${e(_system())}</td></tr>',
      );
    final name = facts.system.deviceName;
    if (name != null) {
      out.writeln(
        '<tr><th>${e(t.word('device'))}</th><td dir="ltr">${e(name)}</td></tr>',
      );
    }
    out
      ..writeln('</table>')
      ..writeln('<p class="summary">${e(summary(t))}</p>');

    for (final area in areas) {
      out.writeln('<h2>${e(t.area(area))}</h2>');
      for (final f in inArea(area)) {
        out
          ..writeln('<section class="finding ${f.severity.name}">')
          ..writeln(
            '<h3><span class="badge">${e(t.severity(f.severity))}</span> '
            '${e(t.title(f))}</h3>',
          );
        if (f.severity != Severity.ok) {
          out.writeln(
            '<p><b>${e(t.word('meaning'))}.</b> ${e(t.meaning(f))}</p>',
          );
          final next = t.next(f);
          if (next.isNotEmpty) {
            out.writeln('<p><b>${e(t.word('next'))}.</b> ${e(next)}</p>');
          }
          out.writeln(
            '<p class="sure">${e(t.word('confidence'))}: '
            '${e(t.confidence(f.confidence))}</p>',
          );
        }
        if (f.evidence.isNotEmpty) {
          out
            ..writeln('<p class="label">${e(t.word('evidence'))}</p>')
            // The device's own words: always left to right.
            ..writeln('<pre dir="ltr">${e(f.evidence.join('\n'))}</pre>');
        }
        out.writeln('</section>');
      }
    }

    out
      ..writeln('<footer>')
      ..writeln('<p>${e(t.word('readOnly'))}</p>')
      ..writeln(
        '<p>${e(t.word(facts.network.tested ? 'sentTested' : 'sentNothing'))}</p>',
      );
    if (redact != null) out.writeln('<p>${e(t.word('namesRemoved'))}</p>');
    out
      ..writeln('</footer>')
      ..writeln('</main>')
      ..writeln('</body>')
      ..writeln('</html>');
    return out.toString();
  }
}

const String _css = '''
:root{color-scheme:light dark;--line:#d4d4d8;--soft:#f4f4f5;--text:#18181b;--dim:#52525b;--bg:#fff;--problem:#b91c1c;--warning:#b45309;--info:#1d4ed8;--ok:#15803d}
@media (prefers-color-scheme:dark){:root{--line:#3f3f46;--soft:#27272a;--text:#fafafa;--dim:#a1a1aa;--bg:#18181b;--problem:#f87171;--warning:#fbbf24;--info:#93c5fd;--ok:#4ade80}}
body{margin:0;background:var(--bg);color:var(--text);font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,Arial,sans-serif}
main{max-width:760px;margin:0 auto;padding:24px 16px 48px}
h1{font-size:1.6rem;margin:0 0 4px}
h2{font-size:1.2rem;margin:32px 0 8px;padding-bottom:4px;border-bottom:1px solid var(--line)}
h3{font-size:1rem;margin:0 0 8px}
.meta,.sure,.label,footer{color:var(--dim);font-size:.9rem}
.summary{font-size:1.1rem;font-weight:600}
.facts{border-collapse:collapse;margin:12px 0}
.facts th{text-align:start;font-weight:600;padding:2px 0;padding-inline-end:16px;vertical-align:top}
.facts td{padding:2px 0}
.finding{border:1px solid var(--line);border-inline-start-width:4px;border-radius:8px;padding:12px 14px;margin:10px 0;break-inside:avoid}
.finding p{margin:6px 0}
.finding.problem{border-inline-start-color:var(--problem)}
.finding.warning{border-inline-start-color:var(--warning)}
.finding.info{border-inline-start-color:var(--info)}
.finding.ok{border-inline-start-color:var(--ok)}
.badge{font-size:.8rem;font-weight:600;padding:1px 8px;border-radius:999px;border:1px solid currentColor;margin-inline-end:6px;white-space:nowrap}
.problem .badge{color:var(--problem)}.warning .badge{color:var(--warning)}.info .badge{color:var(--info)}.ok .badge{color:var(--ok)}
pre{background:var(--soft);border-radius:6px;padding:8px 10px;margin:4px 0 0;white-space:pre-wrap;overflow-wrap:anywhere;font:13px/1.45 ui-monospace,Consolas,"Cascadia Mono",Menlo,monospace;text-align:left}
footer{margin-top:32px;border-top:1px solid var(--line);padding-top:12px}
''';

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Swaps names for stand-ins everywhere in a report.
class Redactor {
  Redactor(Map<String, String> names)
    : _names = [
        // Longest first, so "OFFICE-PC-2" is not cut by "OFFICE-PC".
        for (final e
            in names.entries.where((e) => e.key.trim().length >= 2).toList()
              ..sort((a, b) => b.key.length.compareTo(a.key.length)))
          (
            // As a whole word only: a user called "print" must not
            // rewrite "printer".
            RegExp(
              '(?<![A-Za-z0-9_])${RegExp.escape(e.key.trim())}(?![A-Za-z0-9_])',
              caseSensitive: false,
            ),
            e.value,
          ),
      ];

  final List<(RegExp, String)> _names;

  String apply(String text) {
    var out = text;
    for (final (pattern, standIn) in _names) {
      out = out.replaceAll(pattern, standIn);
    }
    return out;
  }

  /// Every string inside [value], however deep.
  Object? inJson(Object? value) => switch (value) {
    final String s => apply(s),
    final List<Object?> list => [for (final item in list) inJson(item)],
    final Map<String, Object?> map => {
      for (final e in map.entries) e.key: inJson(e.value),
    },
    _ => value,
  };
}
