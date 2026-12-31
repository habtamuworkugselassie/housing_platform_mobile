import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../../purchase/widgets/purchase_payment_widgets.dart' show openFileBytes;
import '../widgets/workspace_widgets.dart';

const _returnLabels = {
  'REQUESTED': 'Return requested',
  'APPROVED': 'Return approved: the buyer sends the goods back',
  'DECLINED': 'Return declined',
  'RECEIVED': 'Goods returned',
};

/// An order as the seller sees it: the buyer, what was ordered, the payment, and the actions the
/// server allows now (`order.actions`). Each action asks for its note or reason in a sheet and
/// shows a failure there.
class SellerOrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  final ProductOrder? initial;
  const SellerOrderDetailScreen({super.key, required this.orderId, this.initial});

  @override
  ConsumerState<SellerOrderDetailScreen> createState() => _SellerOrderDetailScreenState();
}

class _SellerOrderDetailScreenState extends ConsumerState<SellerOrderDetailScreen> {
  late ProductOrder? _order = widget.initial;
  String? _loadError;
  String? _error;
  String? _notice;
  bool _openingSlip = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final o = await ref.read(sellerServiceProvider).order(widget.orderId);
      if (mounted) setState(() => _order = o);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load this order.'));
    }
  }

  /// Opens the sheet for one action; the page shows the order the server sends back.
  Future<void> _run({
    required String title,
    String? help,
    String? field,
    bool required = false,
    required String submit,
    bool danger = false,
    required Future<ProductOrder> Function(String text) action,
    required String done,
    String fallback = 'Could not update the order. Please try again.',
  }) async {
    final o = await showActionSheet<ProductOrder>(
      context,
      title: title,
      help: help,
      fieldLabel: field,
      fieldRequired: required,
      submitLabel: submit,
      danger: danger,
      submit: action,
      fallbackError: fallback,
    );
    if (o != null && mounted) {
      setState(() {
        _order = o;
        _notice = done;
        _error = null;
      });
    }
  }

  Future<void> _viewSlip(ProductOrder o) async {
    setState(() {
      _openingSlip = true;
      _error = null;
    });
    try {
      final bytes = await ref.read(sellerServiceProvider).slip(o.id);
      if (mounted) await openFileBytes(context, bytes, o.slipFileName ?? 'receipt');
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not open the receipt.'));
    } finally {
      if (mounted) setState(() => _openingSlip = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(o?.orderNumber ?? 'Order'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: o == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(o)),
    );
  }

  Widget _body(ProductOrder o) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(children: [
          Expanded(
            child: Text(o.buyer?.display ?? 'Buyer', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          ),
          OrderStatusChip(o.status),
        ]),
        if (o.buyer?.organizationName != null) _note(o.buyer!.organizationName!),
        if (o.rejectReason != null) _note('Declined: ${o.rejectReason}'),
        if (o.cancelReason != null) _note('Cancelled: ${o.cancelReason}'),
        if (o.sellerNote != null) _note('Your note: ${o.sellerNote}'),
        if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
        if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
        // Waiting for the company admin's approval: shown, nothing can be changed.
        if (ref.watch(myJoinRequestProvider).valueOrNull == null) ..._actions(o),
        const SectionTitle('Items'),
        for (final item in o.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                  Text('${marketMoneyQty(item.quantity)}${item.unit == null ? '' : ' ${item.unit}'} × ${orderMoney(item.unitPrice, o.currency)}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                ]),
              ),
              Text(orderMoney(item.lineTotal, o.currency), style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        FactRows({
          'Subtotal': orderMoney(o.subtotal, o.currency),
          if (o.vatAmount > 0) 'VAT': orderMoney(o.vatAmount, o.currency),
          if (o.feeTotal > 0) 'Service fee': orderMoney(o.feeTotal, o.currency),
          'Total': orderMoney(o.total, o.currency),
        }),
        const SectionTitle('Payment'),
        FactRows({
          'Method': paymentMethodLabels[o.paymentMethod] ?? o.paymentMethod,
          'Status': o.paymentStatusLabel,
          if (o.transferReference != null && o.paymentMethod == 'BANK_TRANSFER') 'Transfer reference': o.transferReference!,
          if (o.paymentReference != null) 'Payment reference': o.paymentReference!,
          if (o.refundStatus == 'PENDING' || o.refundStatus == 'REFUNDED')
            'Refund': '${o.refundStatus == 'REFUNDED' ? 'Refunded' : 'Being refunded'}${o.refundAmount == null ? '' : ' ${orderMoney(o.refundAmount!, o.currency)}'}',
        }),
        if (o.hasSlip) ...[
          const SizedBox(height: 10),
          SecondaryAction(
            key: const Key('order-view-slip'),
            label: _openingSlip ? 'Opening…' : 'View the transfer receipt',
            icon: LucideIcons.receipt,
            onPressed: _openingSlip ? null : () => _viewSlip(o),
          ),
        ],
        if (o.returnStatus != null) ...[
          const SectionTitle('Return'),
          FactRows({
            'Status': _returnLabels[o.returnStatus] ?? o.returnStatus!,
            if (o.returnReason != null) "Buyer's reason": o.returnReason!,
            if (o.returnDecisionNote != null) 'Your note': o.returnDecisionNote!,
          }),
        ],
        if (o.disputeStatus != null) ...[
          const SectionTitle('Problem reported'),
          FactRows({
            'Status': o.disputeStatus == 'OPEN' ? 'Under review by the platform team' : 'Resolved',
            if (o.disputeReason != null) 'What went wrong': o.disputeReason!,
            if (o.disputeResolution != null) 'Decision': o.disputeResolution!,
          }),
        ],
        if (o.deliveryAddress != null || o.contactPhone != null || o.notes != null) ...[
          const SectionTitle('Delivery'),
          FactRows({
            if (o.deliveryAddress != null) 'Address': o.deliveryAddress!,
            if (o.deliveryRegion != null) 'City or region': o.deliveryRegion!,
            if (o.contactPhone != null) 'Phone': o.contactPhone!,
            if (o.notes != null) "Buyer's notes": o.notes!,
          }),
        ],
        if (o.history.isNotEmpty) ...[
          const SectionTitle('History'),
          for (final h in o.history)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 5), child: Icon(Icons.circle, size: 8, color: AppTheme.primaryColor)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text([orderStatusLabel(h.status), if (h.at != null) shortDay(h.at!), if (h.note != null) h.note!].join(' · '),
                      style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
                ),
              ]),
            ),
        ],
      ],
    );
  }

  /// The buttons for what the server allows now, main actions first.
  List<Widget> _actions(ProductOrder o) {
    final s = ref.read(sellerServiceProvider);
    final buttons = <Widget>[];
    void add(Widget w) => buttons.addAll([const SizedBox(height: 10), w]);

    if (o.can('decideReturn')) {
      buttons.addAll([
        const SizedBox(height: 12),
        FactRows({"Buyer's reason for returning": o.returnReason ?? '—'}),
      ]);
      add(PrimaryAction(
        key: const Key('order-return-approve'),
        label: 'Approve the return',
        icon: LucideIcons.undo2,
        onPressed: () => _run(
          title: 'Approve the return',
          help: 'The buyer is told to send the goods back.',
          field: 'Note for the buyer (optional)',
          submit: 'Approve the return',
          action: (t) => s.approveReturn(o.id, note: t),
          done: 'Return approved.',
        ),
      ));
      add(SecondaryAction(
        key: const Key('order-return-decline'),
        label: 'Decline the return',
        danger: true,
        onPressed: () => _run(
          title: 'Decline the return',
          field: 'Reason for declining',
          required: true,
          submit: 'Decline the return',
          danger: true,
          action: (t) => s.declineReturn(o.id, reason: t),
          done: 'Return declined.',
        ),
      ));
    }
    if (o.can('confirmReturnReceived')) {
      add(PrimaryAction(
        key: const Key('order-return-received'),
        label: 'I have the goods back',
        icon: LucideIcons.packageCheck,
        onPressed: () => _run(
          title: 'The goods are back',
          help: "Confirming this makes the buyer's full refund due.",
          submit: 'I have the goods back',
          action: (_) => s.returnReceived(o.id),
          done: 'Return received. The refund is now due.',
        ),
      ));
    }
    if (o.can('accept')) {
      add(PrimaryAction(
        key: const Key('order-accept'),
        label: 'Accept order',
        icon: LucideIcons.check,
        onPressed: () => _run(
          title: 'Accept this order',
          help: 'The buyer is told and can pay.',
          field: 'Note for the buyer (optional)',
          submit: 'Accept order',
          action: (t) => s.accept(o.id, note: t),
          done: 'Order accepted.',
        ),
      ));
    }
    if (o.can('confirmPayment')) {
      add(PrimaryAction(
        key: const Key('order-confirm-payment'),
        label: 'Confirm payment',
        icon: LucideIcons.badgeCheck,
        onPressed: () => _run(
          title: 'Confirm the payment',
          help: 'Confirm only once the money is in your account.',
          field: 'Payment reference (optional)',
          submit: 'Confirm payment',
          action: (t) => s.confirmPayment(o.id, reference: t),
          done: 'Payment confirmed.',
        ),
      ));
    }
    if (o.can('dispatch')) {
      add(PrimaryAction(
        key: const Key('order-dispatch'),
        label: 'Mark dispatched',
        icon: LucideIcons.truck,
        onPressed: () => _run(
          title: 'Mark as dispatched',
          help: 'The buyer is told the order is on the way.',
          field: 'Note for the buyer (optional)',
          submit: 'Mark dispatched',
          action: (t) => s.dispatch(o.id, note: t),
          done: 'Marked as dispatched.',
        ),
      ));
    }
    if (o.can('reject')) {
      add(SecondaryAction(
        key: const Key('order-reject'),
        label: 'Decline order',
        danger: true,
        onPressed: () => _run(
          title: 'Decline this order?',
          help: 'The buyer is told and the order is closed.',
          field: 'Reason (optional)',
          submit: 'Decline order',
          danger: true,
          action: (t) => s.reject(o.id, reason: t),
          done: 'Order declined.',
        ),
      ));
    }
    if (o.can('sellerCancel')) {
      add(SecondaryAction(
        key: const Key('order-seller-cancel'),
        label: 'Withdraw from the sale',
        danger: true,
        onPressed: () => _run(
          title: 'Withdraw from this sale?',
          help: 'The buyer already paid. Withdrawing cancels the order and refunds everything the buyer paid. The buyer will see your reason.',
          field: 'Reason for withdrawing',
          required: true,
          submit: 'Withdraw and refund the buyer',
          danger: true,
          action: (t) => s.reject(o.id, reason: t),
          done: 'You withdrew from the sale. The buyer will be refunded.',
        ),
      ));
    }
    if (o.can('openDispute')) {
      add(SecondaryAction(
        key: const Key('order-dispute'),
        label: 'Report a problem',
        icon: LucideIcons.flag,
        onPressed: () => _run(
          title: 'Report a problem',
          help: 'A completed sale cannot be cancelled. If something went wrong, tell us and the platform team will review it with both sides.',
          field: 'What went wrong?',
          required: true,
          submit: 'Send to the platform team',
          action: (t) => s.openDispute(o.id, reason: t),
          done: 'Sent. The platform team will review it.',
        ),
      ));
    }
    return buttons;
  }

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: const TextStyle(color: AppTheme.textSecondary)),
      );
}
