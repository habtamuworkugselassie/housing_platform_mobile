import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../widgets/workspace_widgets.dart' show shortDay;

/// A status of a project, phase, task, milestone, issue or material order in the website's colours.
class ConstructionStatusChip extends StatelessWidget {
  final String status;
  const ConstructionStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'COMPLETED' || 'DELIVERED' || 'ACHIEVED' || 'RESOLVED' || 'CLOSED' || 'APPROVED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'IN_PROGRESS' || 'CONFIRMED' || 'SHIPPED' || 'PROCESSING' => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      'ON_HOLD' || 'PENDING' || 'BLOCKED' || 'PROPOSED' => (const Color(0xFFFEF3C7), AppTheme.goldText),
      'CANCELLED' || 'RETURNED' || 'MISSED' || 'REJECTED' => (const Color(0xFFFEF2F2), AppTheme.error),
      _ => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
    };
    return TagChip(enumLabel(status), background: bg, foreground: fg);
  }
}

/// A thin progress bar with its percentage.
class ProgressLine extends StatelessWidget {
  final int percent;
  const ProgressLine(this.percent, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = percent.clamp(0, 100);
    return Row(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: p / 100,
            minHeight: 6,
            backgroundColor: AppTheme.violet50,
            color: p >= 100 ? const Color(0xFF047857) : AppTheme.primaryColor,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Text('$p%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
    ]);
  }
}

/// A date the server sends as yyyy-mm-dd, shown as "14 Dec 2026".
String dayText(String? isoDate) {
  final d = isoDate == null ? null : DateTime.tryParse(isoDate);
  return d == null ? '—' : shortDay(d);
}
