import 'package:flutter/material.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import 'package:zt_doctor_engine/finding.dart';

/// The colour of a kind of finding, readable on the theme's surface in
/// light and dark.
Color severityColor(BuildContext context, Severity severity) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  return switch (severity) {
    Severity.problem => scheme.error,
    Severity.warning =>
      dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
    Severity.info => scheme.primary,
    Severity.ok => dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
  };
}

IconData severityIcon(Severity severity) => switch (severity) {
  Severity.problem => Icons.error_outline,
  Severity.warning => Icons.warning_amber_rounded,
  Severity.info => Icons.info_outline,
  Severity.ok => Icons.check_circle_outline,
};

IconData areaIcon(CheckArea area) => switch (area) {
  CheckArea.remote => Icons.settings_remote_outlined,
  CheckArea.printing => Icons.print_outlined,
  CheckArea.network => Icons.lan_outlined,
  CheckArea.services => Icons.miscellaneous_services_outlined,
  CheckArea.system => Icons.memory_outlined,
  CheckArea.battery => Icons.battery_std_outlined,
};

/// A small outlined label in the finding's colour: "Problem", "Fine".
class SeverityBadge extends StatelessWidget {
  const SeverityBadge(this.severity, this.label, {super.key});

  final Severity severity;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(context, severity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// The heading over a group of rows.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      20,
      ZtSpacing.lg,
      20,
      ZtSpacing.xs,
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}
