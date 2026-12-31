import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/bid_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/bid_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart' show SectionTitle;
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/bid_widgets.dart';

/// A company's bid on a tender: price and time, an optional priced breakdown, and the approach.
/// It can be saved as a draft, submitted, submitted again until the deadline, and withdrawn until
/// the opening. When the server no longer takes changes the bid is shown to read.
class BidFormScreen extends ConsumerStatefulWidget {
  final String reference;
  const BidFormScreen({super.key, required this.reference});

  @override
  ConsumerState<BidFormScreen> createState() => _BidFormScreenState();
}

class _Line {
  final description = TextEditingController();
  final unit = TextEditingController();
  final quantity = TextEditingController();
  final unitPrice = TextEditingController();

  _Line([BidItem? item]) {
    if (item == null) return;
    description.text = item.description;
    unit.text = item.unit ?? '';
    quantity.text = _plain(item.quantity);
    unitPrice.text = _plain(item.unitPrice);
  }

  double get total => (_number(quantity.text) ?? 0) * (_number(unitPrice.text) ?? 0);

  BidItem get item =>
      BidItem(description: description.text.trim(), unit: _blank(unit.text), quantity: _number(quantity.text), unitPrice: _number(unitPrice.text));

  void dispose() {
    for (final c in [description, unit, quantity, unitPrice]) {
      c.dispose();
    }
  }
}

double? _number(String text) => double.tryParse(text.replaceAll(',', '').trim());
String? _blank(String text) => text.trim().isEmpty ? null : text.trim();
String _plain(num? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());

class _BidFormScreenState extends ConsumerState<BidFormScreen> {
  Tender? _tender;
  Bid? _bid;
  String? _loadError;

  final _amount = TextEditingController();
  final _duration = TextEditingController();
  final _validity = TextEditingController(text: '90');
  final _methodology = TextEditingController();
  final _team = TextEditingController();
  final _references = TextEditingController();
  final List<_Line> _lines = [];
  DateTime? _startFrom;
  bool _vatInclusive = true;

  bool _attempted = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_amount, _duration, _validity, _methodology, _team, _references]) {
      c.dispose();
    }
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final tender = await ref.read(marketServiceProvider).tender(widget.reference);
      if (!mounted) return;
      setState(() {
        _tender = tender;
        _fill(tender.myBid);
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = bidFailure(e, 'Could not load this tender.'));
    }
  }

  /// Takes the server's copy of the bid. Its details are copied into the form only when the server
  /// sent them, so a sealed answer never empties what was typed.
  void _fill(Bid? bid) {
    _bid = bid;
    if (bid == null || !bid.unsealed) return;
    _amount.text = _plain(bid.totalAmount);
    _duration.text = bid.durationDays?.toString() ?? '';
    _validity.text = (bid.validityDays ?? 90).toString();
    _startFrom = bid.startAvailableFrom;
    _vatInclusive = bid.vatInclusive;
    _methodology.text = bid.methodology ?? '';
    _team.text = bid.team ?? '';
    _references.text = bid.referencesText ?? '';
    for (final l in _lines) {
      l.dispose();
    }
    _lines
      ..clear()
      ..addAll(bid.items.map(_Line.new));
  }

  bool get _editable {
    final t = _tender;
    return t != null && t.eligibility?.canBid == true && (_bid == null || _bid!.open);
  }

  bool get _canWithdraw => _bid != null && _bid!.live && _tender?.openedAt == null;

  double get _linesTotal => _lines.fold(0, (sum, l) => sum + l.total);

  String? get _amountError => (_number(_amount.text) ?? 0) <= 0 ? 'Enter the total bid amount.' : null;
  String? get _durationError => (int.tryParse(_duration.text.trim()) ?? 0) <= 0 ? 'Enter how many days the work takes.' : null;

  BidDraft get _draft => BidDraft(
        totalAmount: _number(_amount.text),
        vatInclusive: _vatInclusive,
        durationDays: int.tryParse(_duration.text.trim()),
        startAvailableFrom: _startFrom,
        validityDays: int.tryParse(_validity.text.trim()),
        methodology: _methodology.text,
        team: _team.text,
        referencesText: _references.text,
        items: [for (final l in _lines) l.item],
      );

  /// Runs a call that answers with the bid; a failure is shown in the form and nothing typed is lost.
  Future<void> _run(Future<Bid> Function() action, String Function(Bid) done, String fallback) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final bid = await action();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _fill(bid);
        _notice = done(bid);
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = bidFailure(e, fallback);
        });
      }
    }
  }

  Future<bool> _confirm(String title, String message, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Not now')),
          TextButton(key: const Key('confirm-yes'), onPressed: () => Navigator.pop(dialog, true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _saveDraft() => _run(
      () => ref.read(bidServiceProvider).saveDraft(_tender!.id, _draft), (_) => 'Draft saved. It is not submitted yet.', 'Could not save the draft. Please try again.');

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _error = null;
      _notice = null;
    });
    if (_amountError != null || _durationError != null) {
      setState(() => _error = 'Fill in the bid amount and the duration first.');
      return;
    }
    if (!await _confirm('Submit this bid?', 'You can submit again until the deadline. Earlier versions are kept for the record.', 'Submit bid')) return;
    await _run(() => ref.read(bidServiceProvider).submit(_tender!.id, _draft), (b) => 'Bid submitted (version ${b.versionNo}).',
        'Could not submit the bid. Please try again.');
  }

  Future<void> _withdraw() async {
    if (!await _confirm('Withdraw your bid?', 'A withdrawn bid is not considered. You can submit again until the deadline.', 'Withdraw bid')) {
      return;
    }
    await _run(() => ref.read(bidServiceProvider).withdraw(_tender!.id), (_) => 'Bid withdrawn.', 'Could not withdraw the bid. Please try again.');
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startFrom != null && _startFrom!.isAfter(now) ? _startFrom! : now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) setState(() => _startFrom = picked);
  }

  @override
  Widget build(BuildContext context) {
    final tender = _tender;
    // Waiting for the company admin's approval: shown, nothing can be changed.
    final pendingReadOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My bid'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: tender == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(tender.reference, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textSecondary, fontSize: 13)),
                const SizedBox(height: 4),
                Text(tender.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                const SizedBox(height: 4),
                Text(
                  [
                    tender.developer.name,
                    if (tender.submissionDeadline != null) 'Bids close ${bidDay(tender.submissionDeadline!)}',
                  ].where((e) => e.isNotEmpty).join(' · '),
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                if (_bid != null) ...[const SizedBox(height: 14), _state(_bid!)],
                if (_editable)
                  ..._form(tender)
                else if (_bid != null)
                  ..._readOnly(_bid!)
                else ...[
                  const SizedBox(height: 16),
                  InlineError(tender.eligibility?.reason ?? 'You cannot bid on this tender.'),
                ],
                if (_notice != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('bid-notice'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(12)),
                    child: Text(_notice!, style: const TextStyle(color: Color(0xFF047857), fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ],
                if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
                if (_editable) ...[
                  const SizedBox(height: 16),
                  PrimaryAction(
                    key: const Key('bid-submit'),
                    label: _bid?.submittedAt != null ? 'Submit again' : 'Submit bid',
                    icon: LucideIcons.gavel,
                    loading: _busy,
                    onPressed: pendingReadOnly ? null : _submit,
                  ),
                  const SizedBox(height: 10),
                  SecondaryAction(key: const Key('bid-save-draft'), label: 'Save draft', onPressed: _busy || pendingReadOnly ? null : _saveDraft),
                ],
                if (_canWithdraw && !pendingReadOnly) ...[
                  const SizedBox(height: 10),
                  SecondaryAction(key: const Key('bid-withdraw'), label: 'Withdraw bid', danger: true, onPressed: _busy ? null : _withdraw),
                ],
              ],
            ),
    );
  }

  Widget _state(Bid bid) => Container(
        key: const Key('bid-state'),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BidStatusChip(bid.status),
            if (bid.submittedAt != null) ...[
              const SizedBox(height: 6),
              Text('Submitted ${bidDay(bid.submittedAt!)} (version ${bid.versionNo})', style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            ],
            if (bid.status == 'DRAFT') ...[
              const SizedBox(height: 6),
              const Text('A draft is not a bid: the developer sees it only once you submit it.', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            ],
            if (bid.status == 'AWARDED') ...[
              const SizedBox(height: 6),
              const Text('Your bid was awarded the contract.', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark)),
            ],
          ],
        ),
      );

  List<Widget> _form(Tender tender) {
    const numeric = TextInputType.numberWithOptions(decimal: true);
    final linesTotal = _linesTotal;
    return [
      const SectionTitle('Price and duration'),
      TextField(
        key: const Key('bid-amount'),
        controller: _amount,
        keyboardType: numeric,
        onChanged: (_) => setState(() {}),
        decoration: orderField('Total bid amount', error: _attempted ? _amountError : null, suffix: tender.currency),
      ),
      CheckboxListTile(
        key: const Key('bid-vat'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _vatInclusive,
        onChanged: (v) => setState(() => _vatInclusive = v ?? true),
        title: const Text('The amount includes VAT', style: TextStyle(fontSize: 14)),
      ),
      TextField(
        key: const Key('bid-duration'),
        controller: _duration,
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() {}),
        decoration: orderField('Time to complete the work', error: _attempted ? _durationError : null, suffix: 'days'),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('bid-validity'),
        controller: _validity,
        keyboardType: TextInputType.number,
        decoration: orderField('Bid stays valid for', suffix: 'days'),
      ),
      const SizedBox(height: 12),
      InkWell(
        key: const Key('bid-start'),
        onTap: _pickStart,
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        child: InputDecorator(
          decoration: orderField('Can start from (optional)').copyWith(
            suffixIcon: _startFrom == null
                ? const Icon(LucideIcons.calendar, size: 18)
                : IconButton(tooltip: trn('Clear the date'), icon: const Icon(LucideIcons.x, size: 18), onPressed: () => setState(() => _startFrom = null)),
          ),
          isEmpty: _startFrom == null,
          child: Text(_startFrom == null ? '' : bidDay(_startFrom!)),
        ),
      ),
      const SectionTitle('Breakdown'),
      const Text('Optional priced lines. Their sum can be used as the bid amount.', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
      for (final (i, line) in _lines.indexed) _lineCard(i, line, tender.currency),
      const SizedBox(height: 10),
      SecondaryAction(key: const Key('bid-add-line'), label: 'Add line', icon: LucideIcons.plus, onPressed: () => setState(() => _lines.add(_Line()))),
      if (linesTotal > 0) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text('Lines total: ${orderMoney(linesTotal, tender.currency)}',
                  key: const Key('bid-lines-total'), style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            ),
            if (linesTotal != _number(_amount.text))
              TextButton(
                key: const Key('bid-use-total'),
                onPressed: () => setState(() => _amount.text = _plain(linesTotal)),
                child: const Text('Use as bid amount'),
              ),
          ],
        ),
      ],
      const SectionTitle('Approach'),
      TextField(key: const Key('bid-methodology'), controller: _methodology, minLines: 4, maxLines: 10, decoration: orderField('How you will do the work')),
      const SizedBox(height: 12),
      TextField(controller: _team, minLines: 2, maxLines: 8, decoration: orderField('Team')),
      const SizedBox(height: 12),
      TextField(controller: _references, minLines: 2, maxLines: 8, decoration: orderField('Similar work you have done')),
      if (tender.requiredDocuments.isNotEmpty) ...[
        const SectionTitle('Documents to keep ready'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final d in tender.requiredDocuments) TagChip(d)]),
        const SizedBox(height: 8),
        const Text('The developer may ask for them before the award. They are not sent from the app.',
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
      ],
      const SizedBox(height: 16),
      const Text('Your bid stays sealed until the opening. You can submit again until the deadline; earlier versions are kept for the record.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.4)),
    ];
  }

  Widget _lineCard(int i, _Line line, String currency) {
    const numeric = TextInputType.numberWithOptions(decimal: true);
    return Container(
      key: ValueKey(line),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          TextField(key: Key('line-$i-description'), controller: line.description, decoration: orderField('Item')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(flex: 3, child: TextField(controller: line.unit, decoration: orderField('Unit'))),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  key: Key('line-$i-quantity'),
                  controller: line.quantity,
                  keyboardType: numeric,
                  onChanged: (_) => setState(() {}),
                  decoration: orderField('Quantity'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: TextField(
                  key: Key('line-$i-price'),
                  controller: line.unitPrice,
                  keyboardType: numeric,
                  onChanged: (_) => setState(() {}),
                  decoration: orderField('Unit price'),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text(orderMoney(line.total, currency), style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary))),
              TextButton(
                key: Key('line-$i-remove'),
                onPressed: () => setState(() => _lines.removeAt(i).dispose()),
                child: const Text('Remove'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _readOnly(Bid bid) {
    if (!bid.unsealed) {
      return const [
        SizedBox(height: 16),
        Text('The details of this bid are sealed.', style: TextStyle(color: AppTheme.textSecondary)),
      ];
    }
    return [
      const SectionTitle('Your bid'),
      FactRows({
        'Amount': bid.totalAmount == null ? 'Not given' : '${orderMoney(bid.totalAmount!, bid.currency)} (${bid.vatInclusive ? 'VAT included' : 'VAT not included'})',
        'Time to complete': bid.durationDays == null ? 'Not given' : '${bid.durationDays} days',
        if (bid.validityDays != null) 'Valid for': '${bid.validityDays} days',
        if (bid.startAvailableFrom != null) 'Can start from': bidDay(bid.startAvailableFrom!),
        if (bid.scoreTotal != null) 'Score': _plain(bid.scoreTotal),
      }),
      if (bid.items.isNotEmpty) ...[
        const SectionTitle('Breakdown'),
        FactRows({
          for (final (i, item) in bid.items.indexed)
            '${i + 1}. ${item.description}': item.lineTotal == null ? 'No price' : orderMoney(item.lineTotal!, bid.currency),
        }),
      ],
      for (final (title, text) in [('How you will do the work', bid.methodology), ('Team', bid.team), ('Similar work you have done', bid.referencesText)])
        if (text != null) ...[
          SectionTitle(title),
          Text(text, style: const TextStyle(color: AppTheme.textPrimary, height: 1.5)),
        ],
      if (_tender?.eligibility?.reason != null) ...[
        const SizedBox(height: 16),
        Text('This bid can no longer be changed: ${_tender!.eligibility!.reason}.', style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
      ],
    ];
  }
}
