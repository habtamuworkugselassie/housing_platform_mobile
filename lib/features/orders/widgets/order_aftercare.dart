import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import 'order_widgets.dart';

/// What happens to a product order after it is placed or delivered: cancelling with the refund
/// shown first, returning the goods, the refund itself, and reporting a problem.
/// The server's `actions` decide what is offered.

String _message(Object e, String fallback) => e is ApiException && e.message.isNotEmpty ? e.message : fallback;

const _amber = (Color(0xFFFEF3C7), Color(0xFF92400E));
const _green = (Color(0xFFD1FAE5), Color(0xFF047857));
const _grey = (Color(0xFFE5E7EB), Color(0xFF374151));

/// Shows what cancelling would refund, then cancels. Returns the cancelled order, or null
/// when the buyer keeps it.
Future<ProductOrder?> showCancelOrderSheet(BuildContext context, ProductOrder order) => showModalBottomSheet<ProductOrder>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => CancelOrderSheet(order: order),
    );

class CancelOrderSheet extends ConsumerStatefulWidget {
  final ProductOrder order;
  const CancelOrderSheet({super.key, required this.order});

  @override
  ConsumerState<CancelOrderSheet> createState() => _CancelOrderSheetState();
}

class _CancelOrderSheetState extends ConsumerState<CancelOrderSheet> {
  final _reason = TextEditingController();
  CancellationOutcome? _outcome;
  String? _loadError;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final outcome = await ref.read(orderServiceProvider).cancellationPreview(widget.order.id);
      if (mounted) setState(() => _outcome = outcome);
    } catch (e) {
      if (mounted) setState(() => _loadError = _message(e, 'Could not work out the refund. Please try again.'));
    }
  }

  Future<void> _cancel() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final reason = _reason.text.trim();
      final order = await ref.read(orderServiceProvider).cancel(widget.order.id, reason: reason.isEmpty ? null : reason);
      if (mounted) Navigator.pop(context, order);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _message(e, 'Could not cancel the order.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    final currency = widget.order.currency;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Cancel this order?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 12),
            if (_loadError != null) ...[
              InlineError(_loadError!),
              const SizedBox(height: 12),
              SecondaryAction(key: const Key('cancel-preview-retry'), label: 'Try again', icon: LucideIcons.refreshCw, onPressed: _load),
            ] else if (outcome == null)
              const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(child: CircularProgressIndicator()))
            else ...[
              Container(
                key: const Key('cancel-outcome'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: outcome.keepsSomething ? _amber.$1 : _green.$1,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  outcome.explanation,
                  style: TextStyle(fontWeight: FontWeight.w600, height: 1.35, color: outcome.keepsSomething ? _amber.$2 : const Color(0xFF065F46)),
                ),
              ),
              if (outcome.paid > 0) ...[
                const SizedBox(height: 10),
                FactRows({
                  'You paid': orderMoney(outcome.paid, currency),
                  'You get back': orderMoney(outcome.refundAmount, currency),
                  if (outcome.keepsSomething) 'Not refunded': orderMoney(outcome.retainedAmount, currency),
                }),
              ],
              const SizedBox(height: 14),
              TextField(
                key: const Key('cancel-reason'),
                controller: _reason,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: orderField('Reason (optional)').copyWith(hintText: trn('Tell the seller why you are cancelling.')),
              ),
              if (_error != null) ...[const SizedBox(height: 4), InlineError(_error!)],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: SecondaryAction(key: const Key('cancel-keep'), label: 'Keep the order', onPressed: _busy ? null : () => Navigator.pop(context)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SecondaryAction(key: const Key('cancel-confirm'), label: _busy ? 'Cancelling...' : 'Cancel the order', danger: true, onPressed: _busy ? null : _cancel),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// A sheet with one text box that sends what was typed. A failure is shown in the sheet and
/// the text stays. Returns the order as the server answered, or null when closed.
Future<ProductOrder?> showOrderTextSheet(
  BuildContext context, {
  required String title,
  String? help,
  required String label,
  String? hint,
  required String submitLabel,
  required String keyPrefix,
  required String fallback,
  required Future<ProductOrder> Function(String text) send,
  String initial = '',
  int maxLength = 2000,
  int lines = 3,
}) =>
    showModalBottomSheet<ProductOrder>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _OrderTextSheet(
        title: title,
        help: help,
        label: label,
        hint: hint,
        submitLabel: submitLabel,
        keyPrefix: keyPrefix,
        fallback: fallback,
        send: send,
        initial: initial,
        maxLength: maxLength,
        lines: lines,
      ),
    );

class _OrderTextSheet extends StatefulWidget {
  final String title;
  final String? help;
  final String label;
  final String? hint;
  final String submitLabel;
  final String keyPrefix;
  final String fallback;
  final Future<ProductOrder> Function(String text) send;
  final String initial;
  final int maxLength;
  final int lines;
  const _OrderTextSheet({
    required this.title,
    this.help,
    required this.label,
    this.hint,
    required this.submitLabel,
    required this.keyPrefix,
    required this.fallback,
    required this.send,
    required this.initial,
    required this.maxLength,
    required this.lines,
  });

  @override
  State<_OrderTextSheet> createState() => _OrderTextSheetState();
}

class _OrderTextSheetState extends State<_OrderTextSheet> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Please write something first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await widget.send(text);
      if (mounted) Navigator.pop(context, order);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _message(e, widget.fallback);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            if (widget.help != null) ...[
              const SizedBox(height: 4),
              Text(widget.help!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.35)),
            ],
            const SizedBox(height: 16),
            TextField(
              key: Key('${widget.keyPrefix}-text'),
              controller: _text,
              minLines: widget.lines,
              maxLines: widget.lines + 3,
              maxLength: widget.maxLength,
              decoration: orderField(widget.label).copyWith(hintText: trn(widget.hint), alignLabelWithHint: true),
            ),
            if (_error != null) ...[const SizedBox(height: 4), InlineError(_error!)],
            const SizedBox(height: 12),
            PrimaryAction(key: Key('${widget.keyPrefix}-submit'), label: widget.submitLabel, loading: _busy, onPressed: _send),
          ],
        ),
      ),
    );
  }
}

/// The return, refund and dispute sections of a buyer's order page. Each form opens in a
/// sheet; [onChanged] receives the order as the server answered.
class OrderAftercare extends ConsumerWidget {
  final ProductOrder order;
  final ValueChanged<ProductOrder> onChanged;
  const OrderAftercare({super.key, required this.order, required this.onChanged});

  static const _returnStates = {
    'REQUESTED': 'Return requested',
    'APPROVED': 'Return approved: send the goods back',
    'DECLINED': 'Return declined',
    'RECEIVED': 'Goods returned',
  };
  static const _refundStates = {'PENDING': 'Refund on its way', 'REFUNDED': 'Refunded', 'FORFEITED': 'Not refundable'};
  static const _refundHelp = {
    'PENDING': 'The platform team sends refunds by hand. Tell us where to send it and we will record the reference here.',
    'REFUNDED': 'The refund has been sent.',
    'FORFEITED': 'Under the terms of this order nothing is refunded when the buyer cancels at this stage.',
  };
  static const _parties = {'BUYER': 'the buyer', 'SELLER': 'the seller', 'ADMIN': 'the platform', 'SYSTEM': 'the platform'};

  Future<void> _open(Future<ProductOrder?> sheet) async {
    final updated = await sheet;
    if (updated != null) onChanged(updated);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final service = ref.read(orderServiceProvider);
    final refund = o.refundState;
    final showReturn = o.returnStatus != null || o.can('requestReturn') || (o.delivered && o.returnPermitted == false);
    final showDispute = o.disputeStatus != null || o.can('openDispute');
    // Waiting for the company admin's approval: shown, nothing can be changed.
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showReturn) ...[
          const SectionTitle('Return'),
          if (o.returnStatus != null)
            _Panel(key: const Key('return-card'), children: [
              _state(_returnStates[o.returnStatus] ?? o.returnStatus!, switch (o.returnStatus) { 'DECLINED' => _grey, 'RECEIVED' => _green, _ => _amber }),
              if (o.returnReason != null) ..._quoted('Your reason', o.returnReason!),
              if (o.returnDecisionNote != null) ..._quoted("Seller's note", o.returnDecisionNote!),
            ])
          else if (o.can('requestReturn'))
            _Panel(children: [
              Text(_returnPolicy(o), key: const Key('return-policy'), style: _help),
              if (!readOnly) ...[
                const SizedBox(height: 12),
                SecondaryAction(
                  key: const Key('return-open'),
                  label: 'Request a return',
                  icon: LucideIcons.undo2,
                  onPressed: () => _open(showOrderTextSheet(
                    context,
                    title: 'Request a return',
                    help: _returnPolicy(o),
                    label: 'Why are you returning it?',
                    submitLabel: 'Ask to return',
                    keyPrefix: 'return',
                    fallback: 'Could not send the return request. Please try again.',
                    send: (reason) => service.requestReturn(o.id, reason),
                  )),
                ),
              ],
            ])
          else
            const _Panel(key: Key('no-returns'), children: [
              Text('This seller does not accept returns. If something is wrong with the order, report a problem.', style: _help),
            ]),
        ],
        if (refund != null || o.can('setRefundAccount')) ...[
          const SectionTitle('Refund'),
          _Panel(key: const Key('refund-card'), children: [
            if (refund != null) ...[
              _state(_refundStates[refund]!, switch (refund) { 'REFUNDED' => _green, 'FORFEITED' => _grey, _ => _amber }),
              const SizedBox(height: 10),
              FactRows({
                if (refund == 'FORFEITED') 'Refund amount': orderMoney(0, o.currency) else if (o.refundAmount != null) 'Refund amount': orderMoney(o.refundAmount!, o.currency),
                if ((o.retainedAmount ?? 0) > 0) 'Not refunded': orderMoney(o.retainedAmount!, o.currency),
                if (o.refundReference != null) 'Refund reference': o.refundReference!,
                if (o.refundAccount != null) 'Refund account': o.refundAccount!,
              }),
              const SizedBox(height: 10),
              Text(_refundHelp[refund]!, style: _help),
            ] else if (o.refundAccount != null)
              FactRows({'Refund account': o.refundAccount!}),
            if (o.can('setRefundAccount') && !readOnly) ...[
              const SizedBox(height: 12),
              SecondaryAction(
                key: const Key('refund-account-open'),
                label: o.refundAccount == null ? 'Add a refund account' : 'Change the refund account',
                icon: LucideIcons.landmark,
                onPressed: () => _open(showOrderTextSheet(
                  context,
                  title: 'Refund account',
                  help: 'Where should we send your refund?',
                  label: 'Refund account',
                  hint: 'Bank and account number, or a wallet number',
                  submitLabel: 'Save',
                  keyPrefix: 'refund-account',
                  fallback: 'Could not save the refund account. Please try again.',
                  initial: o.refundAccount ?? '',
                  maxLength: 500,
                  lines: 2,
                  send: (account) => service.setRefundAccount(o.id, account),
                )),
              ),
            ],
          ]),
        ],
        if (showDispute) ...[
          const SectionTitle('Problem with this order'),
          _Panel(key: const Key('dispute-card'), children: [
            if (o.disputeStatus != null) ...[
              _state(o.disputeStatus == 'OPEN' ? 'Under review' : 'Resolved', o.disputeStatus == 'OPEN' ? _amber : _green),
              if (o.disputeReason != null) ..._quoted('Reported by ${_parties[o.disputeOpenedBy] ?? 'the buyer'}', o.disputeReason!),
              if (o.disputeResolution != null)
                ..._quoted('Decision', o.disputeResolution!)
              else ...[
                const SizedBox(height: 10),
                const Text('The platform team is reviewing this.', style: _help),
              ],
            ],
            if (o.can('openDispute') && o.disputeStatus != 'OPEN' && !readOnly) ...[
              if (o.disputeStatus != null) const SizedBox(height: 12),
              const Text(_disputeHelp, style: _help),
              const SizedBox(height: 12),
              SecondaryAction(
                key: const Key('dispute-open'),
                label: 'Open a dispute',
                icon: LucideIcons.flag,
                onPressed: () => _open(showOrderTextSheet(
                  context,
                  title: 'Open a dispute',
                  help: _disputeHelp,
                  label: 'What went wrong?',
                  submitLabel: 'Send to the platform team',
                  keyPrefix: 'dispute',
                  fallback: 'Could not open the dispute. Please try again.',
                  send: (reason) => service.openDispute(o.id, reason),
                )),
              ),
            ],
          ]),
        ],
      ],
    );
  }

  static const _disputeHelp =
      'A completed sale cannot be cancelled. If something went wrong, tell us and the platform team will review it with both sides.';
  static const _help = TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.4);

  static String _returnPolicy(ProductOrder o) {
    final days = o.returnWindowDays;
    final until = o.returnWindowEndsAt;
    return [
      days == null ? 'This seller accepts returns after delivery.' : 'This seller accepts returns for $days days after delivery.',
      if (until != null) 'You can ask until ${orderDay(until)}.',
    ].join(' ');
  }

  static Widget _state(String text, (Color, Color) tone) =>
      Align(alignment: Alignment.centerLeft, child: TagChip(text, background: tone.$1, foreground: tone.$2));

  static List<Widget> _quoted(String label, String text) => [
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
        const SizedBox(height: 2),
        Text(text, style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
      ];
}

class _Panel extends StatelessWidget {
  final List<Widget> children;
  const _Panel({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}
