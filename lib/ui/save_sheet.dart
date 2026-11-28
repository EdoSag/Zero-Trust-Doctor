import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../app/providers.dart';
import '../app/save_report.dart';
import 'package:zt_doctor_engine/report.dart';
import '../l10n/l10n.dart';

/// Asks how to save [report] (as a web page or JSON, with or without
/// names), saves it, and says where it went.
Future<void> saveReport(
  BuildContext context,
  WidgetRef ref,
  DoctorReport report,
) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showModalBottomSheet<(ReportFormat, bool)>(
    context: context,
    showDragHandle: true,
    // Scrolls on a small phone or with large text.
    isScrollControlled: true,
    builder: (_) => const _SaveSheet(),
  );
  if (choice == null) return;
  final (format, withoutNames) = choice;

  final texts = ref.read(doctorTextsProvider);
  final redact = withoutNames
      ? report.redactor(userNames: ref.read(userNamesProvider))
      : null;
  final saver = ref.read(reportSaverProvider);
  try {
    final saved = await saver.save(
      name: reportFileName(report.facts.readAt),
      format: format,
      content: switch (format) {
        ReportFormat.html => report.toHtml(texts, redact: redact),
        ReportFormat.json => report.toJsonText(texts, redact: redact),
      },
    );
    final path = saved.path;
    if (path == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('saved-snackbar'),
          content: Text(l.savedTo(path)),
          // A snackbar with an action stays until dismissed unless it is
          // told to leave, and how soon.
          persist: false,
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: l.open,
            onPressed: () => saver.open(path).catchError((Object _) {}),
          ),
        ),
      );
  } on Object catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.saveFailed('$e'))));
  }
}

class _SaveSheet extends ConsumerStatefulWidget {
  const _SaveSheet();

  @override
  ConsumerState<_SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends ConsumerState<_SaveSheet> {
  ReportFormat _format = ReportFormat.html;
  bool _withoutNames = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final phone = ref.watch(isPhoneProvider);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
              child: Text(l.saveTitle, style: theme.textTheme.titleMedium),
            ),
            for (final (format, title, hint) in [
              (ReportFormat.html, l.formatHtml, l.formatHtmlHint),
              (ReportFormat.json, l.formatJson, l.formatJsonHint),
            ])
              ListTile(
                key: Key('save-format-${format.name}'),
                leading: Icon(
                  format == _format
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: format == _format ? theme.colorScheme.primary : null,
                ),
                title: Text(title),
                subtitle: Text(hint),
                selected: format == _format,
                onTap: () => setState(() => _format = format),
              ),
            SwitchListTile(
              key: const Key('save-without-names'),
              title: Text(l.withoutNames),
              subtitle: Text(l.withoutNamesHint),
              value: _withoutNames,
              onChanged: (on) => setState(() => _withoutNames = on),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, ZtSpacing.sm, 20, 20),
              // The theme's filled button is as wide as it is allowed to
              // be: alone in a column it fills the sheet.
              child: FilledButton(
                key: const Key('save-confirm'),
                onPressed: () =>
                    Navigator.of(context).pop((_format, _withoutNames)),
                child: Text(phone ? l.share : l.save),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
