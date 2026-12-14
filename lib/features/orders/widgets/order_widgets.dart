import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/action_buttons.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/models/order_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../purchase/widgets/purchase_account_step.dart';

/// True when someone is signed in, after offering the account step to a visitor. The same
/// three doors as a property order: Google, a quick sign-up, or a one-time code.
Future<bool> ensureSignedIn(BuildContext context, WidgetRef ref) async {
  if (ref.read(authProvider).isAuthenticated) return true;
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
        child: PurchaseAccountStep(onAuthenticated: (_) => Navigator.pop(sheet, true)),
      ),
    ),
  );
  return done == true;
}

/// Colours of an order or quote-request status.
class OrderStatusChip extends StatelessWidget {
  final String status;
  const OrderStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'COMPLETED' || 'DELIVERED' || 'PAID' || 'ACCEPTED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'DISPATCHED' || 'QUOTED' => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      'REJECTED' || 'CANCELLED' || 'DECLINED' || 'EXPIRED' => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
      _ => (AppTheme.violet100, AppTheme.primaryColorDark),
    };
    return TagChip(orderStatusLabel(status), background: bg, foreground: fg);
  }
}

/// The three payment methods as radio rows.
class PaymentMethodPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const PaymentMethodPicker({super.key, required this.value, required this.onChanged});

  static const _hints = {
    'ONLINE': 'telebirr, CBE Birr, M-Pesa or card, once the seller accepts',
    'BANK_TRANSFER': "Transfer to the seller's account and send the receipt",
    'ON_DELIVERY': 'Pay the seller when the goods arrive',
  };

  static const _icons = {
    'ONLINE': LucideIcons.creditCard,
    'BANK_TRANSFER': LucideIcons.landmark,
    'ON_DELIVERY': LucideIcons.truck,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final e in paymentMethodLabels.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ChoiceCard(
              key: Key('pay-${e.key}'),
              icon: _icons[e.key]!,
              title: e.value,
              subtitle: _hints[e.key]!,
              selected: value == e.key,
              onTap: () => onChanged(e.key),
            ),
          ),
      ],
    );
  }
}

/// A message box for a failure, shown inside the form or page it happened in.
class InlineError extends StatelessWidget {
  final String message;
  const InlineError(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(12)),
        child: Text(message, style: const TextStyle(color: AppTheme.error, fontSize: 13)),
      );
}

InputDecoration orderField(String label, {String? error, String? suffix}) => InputDecoration(
      labelText: trn(label),
      errorText: trn(error),
      suffixText: suffix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
    );
