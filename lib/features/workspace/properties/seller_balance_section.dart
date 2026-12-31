import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/purchase_model.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/widgets/order_widgets.dart' show InlineError, orderField;
import '../../purchase/widgets/purchase_form_steps.dart' show money;
import '../../purchase/widgets/purchase_payment_widgets.dart' show openFileBytes;
import '../widgets/workspace_widgets.dart';

/// The balance of an order as the seller sees it (price − deposit − loan, and the service fee):
/// what is paid and left, the buyer's bank transfers to confirm or reject, and money received
/// outside the platform to record. Tells the page what is left to pay through [onChanged].
///
/// Setting the instalment schedule is done on the website.
class SellerBalanceSection extends ConsumerStatefulWidget {
  final String orderId;

  /// The order is closed (cancelled, declined, expired): nothing more is recorded.
  final bool closed;

  /// Left to pay on the balance and the fee together; null while unknown.
  final ValueChanged<double?>? onChanged;
  const SellerBalanceSection({super.key, required this.orderId, this.closed = false, this.onChanged});

  @override
  ConsumerState<SellerBalanceSection> createState() => _SellerBalanceSectionState();
}

class _SellerBalanceSectionState extends ConsumerState<SellerBalanceSection> {
  PurchaseBalance? _balance;
  bool _loading = true;
  String? _error;
  String? _notice;
  String? _openingSlip;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _set(await ref.read(sellerPurchaseServiceProvider).balance(widget.orderId));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the balance.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _set(PurchaseBalance b, {String? notice}) {
    if (!mounted) return;
    setState(() {
      _balance = b;
      _notice = notice;
      _error = null;
    });
    widget.onChanged?.call(b.remaining + (b.fees?.remaining ?? 0));
  }

  Future<void> _review(BalancePayment p, bool approve) async {
    final s = ref.read(sellerPurchaseServiceProvider);
    final b = await showActionSheet<PurchaseBalance>(
      context,
      key: Key('balance-review-sheet-${approve ? 'approve' : 'reject'}'),
      title: approve ? 'Confirm the transfer was received' : 'Reject this transfer',
      help: approve
          ? 'Confirm only once ${money(p.amount, p.currency)} is in your account.'
          : 'The buyer is told the transfer was not received and sees your note.',
      fieldLabel: approve ? 'Note (optional)' : 'Note',
      fieldRequired: !approve,
      submitLabel: approve ? 'Confirm received' : 'Reject',
      danger: !approve,
      submit: (t) => s.reviewTransfer(widget.orderId, p.id, approve: approve, note: t),
      fallbackError: 'Something went wrong. Please try again.',
    );
    if (b != null) _set(b, notice: approve ? 'Transfer confirmed.' : 'Transfer rejected.');
  }

  Future<void> _record(PurchaseBalance balance) async {
    final b = await showModalBottomSheet<PurchaseBalance>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _RecordPaymentSheet(orderId: widget.orderId, withFees: balance.fees != null),
    );
    if (b != null) _set(b, notice: 'Payment recorded.');
  }

  Future<void> _slip(BalancePayment p) async {
    setState(() {
      _openingSlip = p.id;
      _error = null;
    });
    try {
      final bytes = await ref.read(sellerPurchaseServiceProvider).slip(widget.orderId, p.id);
      if (mounted) await openFileBytes(context, bytes, 'receipt-${p.reference ?? p.id}');
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not open the receipt.'));
    } finally {
      if (mounted) setState(() => _openingSlip = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _balance;
    return Column(
      key: const Key('seller-balance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Balance'),
        if (b == null && _loading) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
        if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
        if (_error != null) ...[
          InlineError(_error!),
          if (b == null) TextButton(onPressed: _load, child: const Text('Try again')),
          const SizedBox(height: 10),
        ],
        if (b != null) ..._content(b),
      ],
    );
  }

  List<Widget> _content(PurchaseBalance b) {
    final c = b.currency;
    final submitted = b.payments.where((p) => p.status == 'SUBMITTED').toList();
    return [
      FactRows({
        'Price': money(b.listedPrice, c),
        if (b.depositCredit > 0) 'Reservation deposit': '− ${money(b.depositCredit, c)}',
        if (b.loanAmount > 0) 'Bank loan': '− ${money(b.loanAmount, c)}',
        'Balance due': money(b.balanceDue, c),
        'Paid': money(b.paid, c),
        if (b.inProgress > 0) 'Awaiting confirmation': money(b.inProgress, c),
        'Left to pay': b.fullyPaid ? 'Paid in full' : money(b.remaining, c),
        if (b.fees != null) 'Service fee left': b.fees!.fullyPaid ? 'Paid' : money(b.fees!.remaining, c),
      }),
      if (b.instalments.length > 1) ...[
        const SizedBox(height: 12),
        const Text('Payment schedule', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 6),
        FactRows({
          for (final i in b.instalments)
            '${i.label}${i.dueDate == null ? '' : ' · due ${i.dueDate}'}':
                '${money(i.amount, c)} · ${i.paid ? 'Paid' : i.overdue ? 'Overdue' : i.covered > 0 ? '${money(i.covered, c)} paid' : 'Due'}',
        }),
      ],
      if (submitted.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text('Bank transfers to confirm', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.goldText)),
        const SizedBox(height: 6),
        for (final p in submitted)
          Container(
            key: Key('balance-review-${p.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: workspaceCard(highlighted: true),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                [money(p.amount, p.currency), if (p.purpose == 'FEES') 'Service fee', if (p.reference != null) p.reference!, if (p.paidOn != null) p.paidOn!]
                    .join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
              ),
              if (p.note != null) Text(p.note!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              const SizedBox(height: 8),
              if (p.hasSlip) ...[
                SecondaryAction(
                  key: Key('balance-slip-${p.id}'),
                  label: _openingSlip == p.id ? 'Opening…' : 'View the receipt',
                  icon: LucideIcons.receipt,
                  onPressed: _openingSlip != null ? null : () => _slip(p),
                ),
                const SizedBox(height: 8),
              ],
              if (!_readOnly)
                Row(children: [
                  Expanded(
                    child: PrimaryAction(key: Key('balance-approve-${p.id}'), label: 'Confirm received', onPressed: () => _review(p, true)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SecondaryAction(key: Key('balance-reject-${p.id}'), label: 'Reject', danger: true, onPressed: () => _review(p, false)),
                  ),
                ]),
            ]),
          ),
      ],
      if (!b.fullyPaid && !widget.closed && !_readOnly) ...[
        const SizedBox(height: 10),
        SecondaryAction(
          key: const Key('balance-record'),
          label: 'Record a payment received',
          icon: LucideIcons.plus,
          onPressed: () => _record(b),
        ),
        const SizedBox(height: 4),
        const Text('Instalments are set on the website.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      ],
      if (b.payments.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text('Payments', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 6),
        for (final p in b.payments)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(
                  [
                    money(p.amount, p.currency),
                    if (p.purpose == 'FEES') 'Service fee',
                    PurchaseBalance.channel(p.channel),
                    if (p.reference != null) p.reference!,
                    if (p.paidOn != null) p.paidOn!,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              Text(PurchaseBalance.paymentStatus(p.status), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ]),
          ),
      ],
    ];
  }
}

/// Money received outside the platform: amount, bank reference, date, and (when the order has
/// a service fee) whether it pays the balance or the fee. A failure is shown here.
class _RecordPaymentSheet extends ConsumerStatefulWidget {
  final String orderId;
  final bool withFees;
  const _RecordPaymentSheet({required this.orderId, required this.withFees});

  @override
  ConsumerState<_RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends ConsumerState<_RecordPaymentSheet> {
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _note = TextEditingController();
  DateTime? _paidOn;
  String _purpose = 'BALANCE';
  bool _busy = false;
  String? _error;
  final Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _paidOn ?? now, firstDate: DateTime(now.year - 5), lastDate: now);
    if (d != null) setState(() => _paidOn = d);
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    setState(() {
      _fieldErrors.clear();
      if (amount == null || amount <= 0) _fieldErrors['amount'] = 'Enter the amount received.';
      if (_reference.text.trim().isEmpty) _fieldErrors['reference'] = 'Enter the bank reference.';
      _error = null;
    });
    if (_fieldErrors.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final b = await ref.read(sellerPurchaseServiceProvider).recordPayment(
            widget.orderId,
            amount: amount!,
            reference: _reference.text,
            paidOn: _paidOn == null ? null : isoDay(_paidOn!),
            note: _note.text,
            purpose: _purpose,
          );
      if (mounted) Navigator.pop(context, b);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Record a payment received', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 6),
            const Text('For money received outside the platform, e.g. a cheque or direct transfer.',
                style: TextStyle(color: AppTheme.textSecondary, height: 1.35)),
            const SizedBox(height: 14),
            if (widget.withFees) ...[
              DropdownButtonFormField<String>(
                key: const Key('record-purpose'),
                initialValue: _purpose,
                decoration: orderField('Pays for'),
                items: const [
                  DropdownMenuItem(value: 'BALANCE', child: Text('Balance')),
                  DropdownMenuItem(value: 'FEES', child: Text('Service fee')),
                ],
                onChanged: _busy ? null : (v) => setState(() => _purpose = v ?? 'BALANCE'),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('record-amount'),
              controller: _amount,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: orderField('Amount *', error: _fieldErrors['amount']),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('record-reference'),
              controller: _reference,
              enabled: !_busy,
              maxLength: 255,
              decoration: orderField('Bank transaction reference *', error: _fieldErrors['reference']),
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              key: const Key('record-date'),
              onPressed: _busy ? null : _pickDate,
              icon: const Icon(LucideIcons.calendar, size: 18),
              label: Text(_paidOn == null ? 'Date received (optional)' : 'Received ${shortDay(_paidOn!)}'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('record-note'),
              controller: _note,
              enabled: !_busy,
              maxLines: 3,
              minLines: 1,
              maxLength: 2000,
              decoration: orderField('Note (optional)'),
            ),
            if (_error != null) ...[const SizedBox(height: 6), InlineError(_error!)],
            const SizedBox(height: 14),
            PrimaryAction(key: const Key('record-submit'), label: 'Record payment', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
