import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../app/providers.dart';
import '../app_info.dart';
import '../l10n/l10n.dart';
import 'reads_page.dart';

/// The suite's settings screen. Doctor has no account, so it shows what
/// needs none (language, theme, About) and Doctor's own two rows.
class DoctorSettingsPage extends ConsumerWidget {
  const DoctorSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return ZtSettingsPage(
      accountOptional: true,
      version: appVersion,
      onSignedOut: () => Navigator.of(context).popUntil((r) => r.isFirst),
      privacyPolicyUrl: Uri.parse('https://zerotrust.bz/privacy'),
      termsUrl: Uri.parse('https://zerotrust.bz/terms'),
      supportUrl: Uri.parse('https://zerotrust.bz/support'),
      // Doctor's own two rows, on the settings home under its name.
      groups: [
        ZtSettingsGroup(
          id: 'doctor',
          icon: Icons.troubleshoot,
          title: ref.watch(ztAppConfigProvider).displayName,
          inline: true,
          rows: [
            ZtSettingsRow.tile(
              SwitchListTile(
                key: const Key('settings-internet-test'),
                secondary: const Icon(Icons.public),
                title: Text(l.internetTest),
                subtitle: Text(l.internetTestHint),
                value: ref.watch(internetTestProvider),
                onChanged: (on) =>
                    ref.read(internetTestProvider.notifier).set(on),
              ),
            ),
            ZtSettingsRow.tile(
              ListTile(
                key: const Key('settings-reads'),
                leading: const Icon(Icons.fact_check_outlined),
                title: Text(l.whatDoctorReads),
                subtitle: Text(l.whatDoctorReadsHint),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const ReadsPage()),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
