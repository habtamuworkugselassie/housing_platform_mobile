import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';

/// A banking record's status (loan application, credit product, financing offer) in the
/// website's colours.
class BankingStatusChip extends StatelessWidget {
  final String status;
  const BankingStatusChip(this.status, {super.key});

  static String label(String status) => const {
        'DRAFT': 'Draft',
        'SUBMITTED': 'Submitted',
        'UNDER_REVIEW': 'Under review',
        'APPROVED': 'Approved',
        'REJECTED': 'Rejected',
        'DISBURSED': 'Disbursed',
        'CLOSED': 'Closed',
        'ACTIVE': 'Active',
        'INACTIVE': 'Inactive',
        'SUSPENDED': 'Suspended',
        'EXPIRED': 'Expired',
        'PENDING_APPROVAL': 'Waiting for approval',
      }[status] ??
      status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'APPROVED' || 'ACTIVE' || 'DISBURSED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'SUBMITTED' => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      'UNDER_REVIEW' || 'PENDING_APPROVAL' => (const Color(0xFFFEF3C7), AppTheme.goldText),
      'REJECTED' || 'EXPIRED' || 'SUSPENDED' => (const Color(0xFFFEF2F2), AppTheme.error),
      _ => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
    };
    return TagChip(label(status), background: bg, foreground: fg);
  }
}

