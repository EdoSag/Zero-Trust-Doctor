import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../app/providers.dart';
import 'package:zt_doctor_engine/finding.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// One finding in full: what it means, what to do, how sure Doctor is, and
/// what it saw. Used as the detail pane on a wide window and as the body
/// of [FindingPage] on a narrow one.
class FindingView extends ConsumerWidget {
  const FindingView(this.finding, {super.key});

  final Finding finding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = ref.watch(doctorTextsProvider);
    final theme = Theme.of(context);
    final next = t.next(finding);
    final fine = finding.severity == Severity.ok;
    return ZtReadableListView(
      padding: const EdgeInsets.all(20),
      children: [
        // A Wrap, so that with large text the area moves under the badge
        // in place of running off the screen.
        Wrap(
          spacing: ZtSpacing.sm,
          runSpacing: ZtSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SeverityBadge(
              finding.severity,
              t.severity(finding.severity),
              key: const Key('finding-severity'),
            ),
            Text(
              t.area(finding.area),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: ZtSpacing.sm),
        Text(
          t.title(finding),
          key: const Key('finding-title'),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: ZtSpacing.md),
        if (!fine) _Label(t.word('meaning')),
        Text(t.meaning(finding), key: const Key('finding-meaning')),
        if (next.isNotEmpty) ...[
          const SizedBox(height: ZtSpacing.md),
          _Label(t.word('next')),
          Text(next, key: const Key('finding-next')),
        ],
        if (!fine) ...[
          const SizedBox(height: ZtSpacing.md),
          Text(
            '${t.word('confidence')}: ${t.confidence(finding.confidence)}',
            key: const Key('finding-confidence'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (finding.evidence.isNotEmpty) ...[
          const SizedBox(height: ZtSpacing.lg),
          Row(
            children: [
              Expanded(child: _Label(t.word('evidence'))),
              IconButton(
                key: const Key('finding-copy'),
                tooltip: l.copyEvidence,
                icon: const Icon(Icons.copy_outlined, size: 20),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: finding.evidence.join('\n')),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(l.copied)));
                },
              ),
            ],
          ),
          Container(
            key: const Key('finding-evidence'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            // The device's own words: registry values, service names, log
            // lines. Always left to right, also in Hebrew.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                finding.evidence.join('\n'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ZtSpacing.xs),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// [FindingView] as a page of its own, for a phone or a narrow window.
class FindingPage extends ConsumerWidget {
  const FindingPage(this.finding, {super.key});

  final Finding finding;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(ref.watch(doctorTextsProvider).area(finding.area)),
    ),
    body: FindingView(finding),
  );
}
