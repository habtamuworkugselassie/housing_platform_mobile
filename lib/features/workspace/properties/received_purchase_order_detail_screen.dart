import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/property_workspace_model.dart';
import '../../../core/models/purchase_model.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/providers/purchase_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/simple_markdown.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../../purchase/widgets/purchase_form_steps.dart' show money;
import '../../purchase/widgets/purchase_payment_widgets.dart' show PropertyDocumentsList;
import '../../purchase/widgets/purchase_status_badge.dart';
import '../widgets/workspace_widgets.dart';
import 'seller_balance_section.dart';

const _closedStatuses = {'CANCELLED', 'REJECTED', 'EXPIRED'};

/// An agreement's state, from the seller's side.
String _agreementStatus(String s) => const {
      'PENDING_BUYER_SIGNATURE': "Awaiting the buyer's signature",
      'PENDING_PROVIDER_SIGNATURE': 'Awaiting the provider signature',
      'FULLY_SIGNED': 'Signed',
      'VOID': 'Void',
    }[s] ??
    s;

/// One purchase order received: the buyer and how to reach them, the property, the financing,
/// the reservation deposit, the balance, the property documents and the agreements, with the
/// seller's decisions (accept, reject, complete the sale, withdraw) each asked in a sheet that
/// shows its own failure.
class ReceivedPurchaseOrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  final ReceivedPurchaseOrder? initial;
  const ReceivedPurchaseOrderDetailScreen({super.key, required this.orderId, this.initial});

  @override
  ConsumerState<ReceivedPurchaseOrderDetailScreen> createState() => _ReceivedPurchaseOrderDetailScreenState();
}

class _ReceivedPurchaseOrderDetailScreenState extends ConsumerState<ReceivedPurchaseOrderDetailScreen> {
  late ReceivedPurchaseOrder? _order = widget.initial;
  String? _loadError;
  String? _error;
  String? _notice;
  double? _balanceRemaining;
  List<PropertyDocumentItem>? _documents;
  int _balanceVersion = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final o = await ref.read(sellerPurchaseServiceProvider).order(widget.orderId);
      if (mounted) setState(() => _order = o);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load this purchase order.'));
    }
    // The documents are read quietly: the section says so when there are none.
    try {
      final docs = await ref.read(purchaseServiceProvider).orderDocuments(widget.orderId);
      if (mounted) setState(() => _documents = docs);
    } catch (_) {
      if (mounted) setState(() => _documents ??= const []);
    }
  }

  Future<void> _refresh() async {
    setState(() => _balanceVersion++);
    await _load();
  }

  Future<void> _run({
    required String title,
    String? help,
    String? field,
    bool required = false,
    required String submit,
    bool danger = false,
    required Future<ReceivedPurchaseOrder> Function(String text) action,
    required String done,
  }) async {
    final o = await showActionSheet<ReceivedPurchaseOrder>(
      context,
      title: title,
      help: help,
      fieldLabel: field,
      fieldRequired: required,
      submitLabel: submit,
      danger: danger,
      submit: action,
      fallbackError: 'The action could not be completed.',
    );
    if (o != null && mounted) {
      setState(() {
        _order = o;
        _notice = done;
        _error = null;
        _balanceVersion++;
      });
    }
  }

  Future<void> _openAgreement(PurchaseAgreement summary) async {
    setState(() => _error = null);
    PurchaseAgreement full;
    try {
      full = await ref.read(purchaseServiceProvider).getAgreement(widget.orderId, summary.id);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not open the agreement.'));
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _AgreementSheet(agreement: full),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(o?.order.orderNumber ?? 'Purchase order'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: o == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _refresh, child: _body(o)),
    );
  }

  Widget _body(ReceivedPurchaseOrder r) {
    final o = r.order;
    final f = o.financing;
    final d = o.deposit;
    final closed = _closedStatuses.contains(o.status);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(o.propertyTitle ?? 'Property', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          ),
          const SizedBox(width: 8),
          PurchaseStatusBadge(o.status),
        ]),
        Text([r.unitNumber, o.propertyCity, PurchaseOrderLabels.purchaseType(o.purchaseType)].whereType<String>().join(' · '),
            style: const TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 8),
        Text(sellerStatusHelp(o.status), key: const Key('po-status-help'), style: const TextStyle(color: AppTheme.textPrimary, height: 1.35)),
        if (o.createdAt != null) _small('Placed ${shortDay(o.createdAt!)}'),
        if (o.expiresAt != null && o.status == 'PENDING_SELLER_REVIEW') _small('Respond by ${shortDay(o.expiresAt!)}'),
        if (o.status == 'CANCELLED' && (r.cancelledBy != null || o.cancellationReason != null)) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: workspaceCard(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (r.cancelledBy != null) Text(cancelledByLabel(r.cancelledBy!), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (o.cancellationReason != null) Text(o.cancellationReason!, style: const TextStyle(color: AppTheme.textSecondary)),
            ]),
          ),
        ],
        if (o.status == 'REJECTED' && o.rejectionReason != null) _small('Your reason: ${o.rejectionReason}'),
        if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
        if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
        // Waiting for the company admin's approval: shown, nothing can be changed.
        if (ref.watch(myJoinRequestProvider).valueOrNull == null) ..._actions(r),
        const SectionTitle('Buyer'),
        Container(
          key: const Key('po-buyer'),
          padding: const EdgeInsets.all(14),
          decoration: workspaceCard(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.buyerName ?? '—', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            if (o.contactPhone.isNotEmpty)
              InkWell(
                onTap: () => callNumber(o.contactPhone),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    const Icon(LucideIcons.phone, size: 16, color: AppTheme.primaryColor),
                    const SizedBox(width: 6),
                    Text(o.contactPhone, style: const TextStyle(color: AppTheme.primaryColorDark, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            Text(o.contactEmail ?? 'No email given', style: const TextStyle(color: AppTheme.textSecondary)),
            if (o.buyerMessage != null && o.buyerMessage!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Message from the buyer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
              Text(o.buyerMessage!, style: const TextStyle(color: AppTheme.textPrimary)),
            ],
          ]),
        ),
        const SectionTitle('Property'),
        FactRows({
          'Price': money(o.listedPrice, o.currency),
          if (o.realEstateCompanyName != null) 'Company': o.realEstateCompanyName!,
          'Purchase': PurchaseOrderLabels.purchaseType(o.purchaseType),
        }),
        if (f != null) ...[
          const SectionTitle('Financing'),
          FactRows({
            if (f.bankName != null) 'Bank': f.bankName!,
            if (f.creditProductName != null) 'Product': f.creditProductName!,
            'Status': PurchaseOrderLabels.financingStatus(f.financingStatus),
            'Financed amount': money(f.financedAmount, o.currency),
            'Cash portion': money(f.cashPortionAmount, o.currency),
            'Coverage': '${(f.financingCoverageRatio * 100).toStringAsFixed(1)}%',
            'Interest rate': '${f.appliedInterestRate}%',
            'Tenure': '${f.tenureMonths} months',
            if (f.estimatedMonthlyInstallment != null) 'Estimated monthly payment': money(f.estimatedMonthlyInstallment, o.currency),
            if (f.approvedAmount != null) 'Approved amount': money(f.approvedAmount, o.currency),
          }),
        ],
        if (d != null) ...[
          const SectionTitle('Reservation deposit'),
          FactRows({
            'Amount': money(d.amount, d.currency),
            'Status': PurchaseOrderLabels.depositStatus(d.status),
            if (d.paidAt != null) 'Paid on': shortDay(d.paidAt!),
            if (d.paymentMethod != null) 'Method': d.paymentMethod!,
            if (d.dueAt != null && !d.isSettled) 'Due by': shortDay(d.dueAt!),
            if (d.refundReference != null) 'Refund reference': d.refundReference!,
          }),
        ],
        if (o.status != 'PENDING_SELLER_REVIEW')
          SellerBalanceSection(
            key: ValueKey('balance-$_balanceVersion'),
            orderId: o.id,
            closed: closed,
            onChanged: (v) {
              if (mounted && v != _balanceRemaining) setState(() => _balanceRemaining = v);
            },
          ),
        const SectionTitle('Documents'),
        if (_documents == null)
          const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
        else
          PropertyDocumentsList(
            documents: _documents!,
            loadFile: (doc) => ref.read(purchaseServiceProvider).orderDocumentFile(o.id, doc.id),
          ),
        if (o.agreements.isNotEmpty) ...[
          SectionTitle(o.pendingSignatures > 0 ? 'Agreements (${o.pendingSignatures} to sign)' : 'Agreements'),
          for (final a in o.agreements)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              decoration: workspaceCard(),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                    Text(
                      [
                        'Version ${a.templateVersion}',
                        a.providerName,
                        if (a.buyerSignedAt != null) 'signed by ${a.buyerSignatoryName ?? 'the buyer'} on ${shortDay(a.buyerSignedAt!)}',
                      ].join(' · '),
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    Text(_agreementStatus(a.status), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryColorDark)),
                  ]),
                ),
                TextButton(key: Key('po-agreement-${a.id}'), onPressed: () => _openAgreement(a), child: const Text('View')),
              ]),
            ),
        ],
        if (o.statusHistory.isNotEmpty) ...[
          const SectionTitle('History'),
          for (final h in o.statusHistory.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 5), child: Icon(Icons.circle, size: 8, color: AppTheme.primaryColor)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    [PurchaseOrderLabels.status(h.toStatus), if (h.changedAt != null) shortDay(h.changedAt!), if (h.notes != null) h.notes!].join(' · '),
                    style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                  ),
                ),
              ]),
            ),
        ],
      ],
    );
  }

  /// What the seller may do now, as on the website: accept or reject a new order; complete an
  /// order awaiting payment once nothing blocks it (saying what does); withdraw from an
  /// accepted one.
  List<Widget> _actions(ReceivedPurchaseOrder r) {
    final s = ref.read(sellerPurchaseServiceProvider);
    final id = r.id;
    final out = <Widget>[];
    void add(Widget w) => out.addAll([const SizedBox(height: 10), w]);

    if (r.status == 'PENDING_SELLER_REVIEW') {
      add(PrimaryAction(
        key: const Key('po-accept'),
        label: 'Accept order',
        icon: LucideIcons.check,
        onPressed: () => _run(
          title: 'Accept order',
          help: 'Reserves the property for this buyer. Competing orders stay open until you complete this one.',
          field: 'Note to the buyer (optional)',
          submit: 'Accept order',
          action: (t) => s.accept(id, notes: t),
          done: 'Order accepted. The property is reserved for this buyer.',
        ),
      ));
      add(SecondaryAction(
        key: const Key('po-reject'),
        label: 'Reject',
        danger: true,
        onPressed: () => _run(
          title: 'Reject this order?',
          help: 'The buyer will see your reason.',
          field: 'Reason for rejecting',
          required: true,
          submit: 'Reject',
          danger: true,
          action: (t) => s.reject(id, reason: t),
          done: 'Order rejected.',
        ),
      ));
    }

    if (r.status == 'AWAITING_PAYMENT') {
      final balanceLeft = _balanceRemaining != null && _balanceRemaining! > 0;
      final why = r.blockedBySignatures
          ? 'Cannot complete yet: the buyer still has ${r.order.pendingSignatures} agreement(s) to sign.'
          : r.blockedByDeposit
              ? 'Cannot complete yet: the reservation deposit has not been paid.'
              : balanceLeft
                  ? "The balance is not fully paid yet. Confirm the buyer's transfers or record the payments first."
                  : null;
      if (why != null) {
        out.addAll([
          const SizedBox(height: 10),
          Container(
            key: const Key('po-complete-blocked'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12)),
            child: Text(why, style: const TextStyle(color: AppTheme.goldText, fontSize: 13)),
          ),
        ]);
      }
      add(PrimaryAction(
        key: const Key('po-complete'),
        label: 'Confirm payment and complete sale',
        icon: LucideIcons.badgeCheck,
        onPressed: why != null
            ? null
            : () => _run(
                  title: 'Confirm payment and complete sale',
                  help: 'Marks the property as sold and closes the other orders on it.',
                  field: 'Payment reference (optional)',
                  submit: 'Complete sale',
                  action: (t) => s.complete(id, paymentReference: t),
                  done: 'Sale completed. The property is marked as sold.',
                ),
      ));
    }

    if (r.canWithdraw) {
      add(SecondaryAction(
        key: const Key('po-withdraw'),
        label: 'Withdraw from the sale',
        danger: true,
        onPressed: () => _run(
          title: 'Withdraw from this sale?',
          help:
              'You accepted this order. Withdrawing cancels it, releases the property and refunds everything the buyer paid. The buyer will see your reason.',
          field: 'Reason for withdrawing',
          required: true,
          submit: 'Withdraw and refund the buyer',
          danger: true,
          action: (t) => s.withdraw(id, reason: t),
          done: 'You withdrew from the sale. The buyer will be refunded.',
        ),
      ));
    }
    return out;
  }

  Widget _small(String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      );
}

/// An agreement's text, read only: the buyer signs on their side.
class _AgreementSheet extends StatelessWidget {
  final PurchaseAgreement agreement;
  const _AgreementSheet({required this.agreement});

  @override
  Widget build(BuildContext context) {
    final a = agreement;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Text(a.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          Text(_agreementStatus(a.status), style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: workspaceCard(),
            child: SimpleMarkdown(a.content ?? '', baseStyle: const TextStyle(fontSize: 14, color: AppTheme.textPrimary)),
          ),
          const SizedBox(height: 12),
          Text('Document fingerprint (SHA-256): ${a.contentHash}', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
          if (a.buyerSignedAt != null)
            Text('Signed by ${a.buyerSignatoryName ?? 'the buyer'} on ${shortDay(a.buyerSignedAt!)}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          if (a.providerSignedAt != null)
            Text('Signed for ${a.providerName} by ${a.providerSignatoryName ?? ''} on ${shortDay(a.providerSignedAt!)}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 12),
          SecondaryAction(label: 'Close', onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
  }
}
