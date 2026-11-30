import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../app/providers.dart';
import 'package:zt_doctor_engine/facts.dart';
import 'package:zt_doctor_engine/finding.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// "What Doctor reads": every check on this kind of device, in words, and
/// the one thing that is ever sent.
class ReadsPage extends ConsumerWidget {
  const ReadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = ref.watch(doctorTextsProvider);
    final theme = Theme.of(context);
    final parts = switch (ref.watch(doctorPlatformProvider)) {
      DoctorPlatform.windows => [
        (CheckArea.remote, l.readsRemoteWindows),
        (CheckArea.printing, l.readsPrintingWindows),
        (CheckArea.network, l.readsNetworkWindows),
        (CheckArea.services, l.readsServicesWindows),
        (CheckArea.system, l.readsSystemWindows),
      ],
      DoctorPlatform.linux => [
        (CheckArea.remote, l.readsRemoteLinux),
        (CheckArea.printing, l.readsPrintingLinux),
        (CheckArea.network, l.readsNetworkLinux),
        (CheckArea.services, l.readsServicesLinux),
        (CheckArea.system, l.readsSystemLinux),
      ],
      DoctorPlatform.android => [
        (CheckArea.network, l.readsNetworkAndroid),
        (CheckArea.system, l.readsSystemAndroid),
        (CheckArea.battery, l.readsBatteryAndroid),
      ],
      null => const <(CheckArea, String)>[],
    };
    final phone = ref.watch(isPhoneProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.whatDoctorReads)),
      body: ZtReadableListView(
        padding: const EdgeInsets.symmetric(vertical: ZtSpacing.sm),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(l.readsIntro, key: const Key('reads-intro')),
          ),
          for (final (area, text) in parts)
            ListTile(
              key: Key('reads-${area.name}'),
              leading: Icon(areaIcon(area)),
              title: Text(t.area(area)),
              subtitle: Text(text),
            ),
          ListTile(
            key: const Key('reads-internet'),
            leading: const Icon(Icons.public),
            title: Text(l.internetTest),
            subtitle: Text(l.internetTestHint),
          ),
          // The suite's update check, which only Android builds have.
          if (ref.watch(doctorPlatformProvider) == DoctorPlatform.android)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, ZtSpacing.sm, 20, 20),
              child: Text(
                l.readsUpdates,
                key: const Key('reads-updates'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (!phone)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, ZtSpacing.sm, 20, 20),
              child: Text(
                l.readsRights,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
