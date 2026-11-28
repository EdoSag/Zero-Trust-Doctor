import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../app/doctor_config.dart';
import '../app/providers.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/report.dart';
import '../l10n/l10n.dart';
import 'finding_view.dart';
import 'save_sheet.dart';
import 'settings_page.dart';
import 'widgets.dart';

/// The one screen of the app: run the check, then read what it found.
class DoctorHome extends ConsumerStatefulWidget {
  const DoctorHome({super.key});

  @override
  ConsumerState<DoctorHome> createState() => _DoctorHomeState();
}

class _DoctorHomeState extends ConsumerState<DoctorHome> {
  /// The finding shown in the detail pane of a wide window.
  String? _selected;

  void _run() {
    setState(() => _selected = null);
    ref.read(checkProvider.notifier).run();
  }

  void _open(Finding finding) {
    if (ZtTwoPane.showsBoth(context)) {
      setState(() => _selected = finding.id);
    } else {
      Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => FindingPage(finding)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final check = ref.watch(checkProvider);
    final supported = ref.watch(deviceProbeProvider) != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.appTitle),
        actions: [
          IconButton(
            key: const Key('home-settings'),
            tooltip: l.settingsTooltip,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const DoctorSettingsPage()),
            ),
          ),
        ],
      ),
      body: switch (check) {
        AsyncLoading() => const _Reading(),
        AsyncError(:final error) => _Message(
          key: const Key('home-failed'),
          text: l.readFailed('$error'),
          button: l.tryAgain,
          onPressed: _run,
        ),
        AsyncData(:final value?) => _Results(
          report: value,
          selected: _selected,
          onOpen: _open,
          onRun: _run,
        ),
        _ =>
          supported
              ? _Welcome(onRun: _run)
              : _Message(
                  key: const Key('home-unsupported'),
                  text: l.notSupported,
                ),
      },
    );
  }
}

class _Welcome extends ConsumerWidget {
  const _Welcome({required this.onRun});

  final VoidCallback onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final phone = ref.watch(isPhoneProvider);
    final dim = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ZtReadableListView(
      maxWidth: ZtLayout.formWidth,
      padding: const EdgeInsets.all(ZtSpacing.lg),
      children: [
        const SizedBox(height: ZtSpacing.lg),
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZtBrandMark(app: doctorSuiteApp, size: 72),
        ),
        const SizedBox(height: ZtSpacing.lg),
        Text(
          phone ? l.introTitlePhone : l.introTitleComputer,
          key: const Key('intro-title'),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: ZtSpacing.md),
        Text(l.introBody),
        const SizedBox(height: ZtSpacing.sm),
        Text(phone ? l.introChecksPhone : l.introChecksComputer),
        const SizedBox(height: ZtSpacing.lg),
        FilledButton.icon(
          key: const Key('run-check'),
          onPressed: onRun,
          icon: const Icon(Icons.troubleshoot),
          label: Text(l.runCheck),
        ),
        const SizedBox(height: ZtSpacing.md),
        Text(
          ref.watch(internetTestProvider)
              ? l.introInternetOn
              : l.introInternetOff,
          key: const Key('intro-internet'),
          style: dim,
        ),
      ],
    );
  }
}

class _Reading extends ConsumerWidget {
  const _Reading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(ZtSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: ZtSpacing.md),
            Text(
              ref.watch(isPhoneProvider) ? l.readingPhone : l.readingComputer,
              key: const Key('home-reading'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: ZtSpacing.xs),
            Text(
              l.readingHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({super.key, required this.text, this.button, this.onPressed});

  final String text;
  final String? button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: ZtLayout.formWidth),
      child: Padding(
        padding: const EdgeInsets.all(ZtSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (button != null) ...[
              const SizedBox(height: ZtSpacing.md),
              FilledButton(
                key: const Key('home-retry'),
                onPressed: onPressed,
                child: Text(button!),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.report,
    required this.selected,
    required this.onOpen,
    required this.onRun,
  });

  final DoctorReport report;
  final String? selected;
  final void Function(Finding finding) onOpen;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final wide = ZtTwoPane.showsBoth(context);
    Finding? shown;
    if (wide) {
      for (final f in report.findings) {
        if (f.id == selected) shown = f;
      }
      // On a wide window the heaviest finding is open from the start, so
      // the right half is never an empty page.
      shown ??= report.findings.firstOrNull;
    }
    return ZtTwoPane(
      list: _FindingsList(
        report: report,
        selected: shown?.id,
        onOpen: onOpen,
        onRun: onRun,
      ),
      detail: shown == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(ZtSpacing.lg),
                child: Text(l.pickFinding, textAlign: TextAlign.center),
              ),
            )
          : FindingView(shown, key: ValueKey(shown.id)),
    );
  }
}

class _FindingsList extends ConsumerWidget {
  const _FindingsList({
    required this.report,
    required this.selected,
    required this.onOpen,
    required this.onRun,
  });

  final DoctorReport report;
  final String? selected;
  final void Function(Finding finding) onOpen;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = ref.watch(doctorTextsProvider);
    final theme = Theme.of(context);
    final phone = ref.watch(isPhoneProvider);
    List<Finding> of(bool Function(Severity) test) => [
      for (final f in report.findings)
        if (test(f.severity)) f,
    ];
    final look = of((s) => s == Severity.problem || s == Severity.warning);
    final info = of((s) => s == Severity.info);
    final fine = of((s) => s == Severity.ok);

    List<Widget> group(String key, String title, List<Finding> findings) => [
      if (findings.isNotEmpty) ...[
        SectionTitle(title, key: Key('section-$key')),
        for (final f in findings)
          ListTile(
            key: Key('finding-${f.id}'),
            leading: Icon(
              severityIcon(f.severity),
              color: severityColor(context, f.severity),
            ),
            title: Text(t.title(f)),
            subtitle: Text(t.area(f.area)),
            selected: f.id == selected,
            selectedTileColor: theme.colorScheme.secondaryContainer.withValues(
              alpha: 0.5,
            ),
            onTap: () => onOpen(f),
          ),
      ],
    ];

    return ZtReadableListView(
      padding: const EdgeInsets.symmetric(vertical: ZtSpacing.sm),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZtSpacing.md),
          child: _SummaryCard(report: report),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZtSpacing.md,
            ZtSpacing.md,
            ZtSpacing.md,
            0,
          ),
          // One under the other: side by side they would not fit a small
          // phone with large text, and the theme's buttons are as wide as
          // they are allowed to be.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const Key('save-report'),
                onPressed: () => saveReport(context, ref, report),
                icon: Icon(phone ? Icons.share_outlined : Icons.save_alt),
                label: Text(phone ? l.shareReport : l.saveReport),
              ),
              const SizedBox(height: ZtSpacing.sm),
              OutlinedButton.icon(
                key: const Key('run-again'),
                onPressed: onRun,
                icon: const Icon(Icons.refresh),
                label: Text(l.runAgain),
              ),
            ],
          ),
        ),
        ...group('look', l.sectionLook, look),
        ...group('info', l.sectionInfo, info),
        ...group('fine', l.sectionFine, fine),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            ZtSpacing.lg,
            20,
            ZtSpacing.lg,
          ),
          child: Text(
            t.word('readOnly'),
            key: const Key('read-only-note'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard({required this.report});

  final DoctorReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = ref.watch(doctorTextsProvider);
    final theme = Theme.of(context);
    final worst = report.problems > 0
        ? Severity.problem
        : report.warnings > 0
        ? Severity.warning
        : Severity.ok;
    final system = report.facts.system;
    final time = DateFormat.Hm(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(report.facts.readAt.toLocal());
    return Card(
      key: const Key('home-summary'),
      child: Padding(
        padding: const EdgeInsets.all(ZtSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              severityIcon(worst),
              size: 40,
              color: severityColor(context, worst),
            ),
            const SizedBox(width: ZtSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.summary(t),
                    key: const Key('home-summary-text'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: ZtSpacing.xs),
                  Text(
                    [
                      system.osName,
                      if (system.deviceName != null) system.deviceName!,
                    ].join(' · '),
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    l.checkedAt(time),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
