import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/models/seller_model.dart';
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
import '../widgets/workspace_widgets.dart';
import 'seller_order_detail_screen.dart';

/// Quote requests the company received: the inbox, newest first. A request opens on its own page
/// where the seller sends a price or declines.
class SellerQuotesScreen extends ConsumerStatefulWidget {
  const SellerQuotesScreen({super.key});

  @override
  ConsumerState<SellerQuotesScreen> createState() => _SellerQuotesScreenState();
}

class _SellerQuotesScreenState extends ConsumerState<SellerQuotesScreen> {
  List<QuoteRequest>? _rows;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(sellerServiceProvider).quotes();
      rows.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the quote requests.'));
    }
  }

  void _replace(QuoteRequest q) {
    if (!mounted || _rows == null) return;
    setState(() => _rows = [for (final r in _rows!) r.id == q.id ? q : r]);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Quote requests'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null && rows == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: rows.isEmpty
                      ? ListView(children: const [SizedBox(height: 120), EmptyView(icon: LucideIcons.fileQuestion, message: 'No quote requests yet.')])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [for (final q in rows) _row(q)],
                        ),
                ),
    );
  }

  Widget _row(QuoteRequest q) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('quote-${q.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => SellerQuoteDetailScreen(request: q, onChanged: _replace)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(q.listingTitle, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
                  const SizedBox(width: 8),
                  SellerQuoteStatusChip(q.status),
                ]),
                const SizedBox(height: 4),
                Text(
                  [
                    if (q.buyer != null) q.buyer!.display,
                    if (q.quantity != null) '${marketMoneyQty(q.quantity!)}${q.unit == null ? '' : ' ${q.unit}'}',
                    if (q.createdAt != null) shortDay(q.createdAt!),
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A quote request's status as the seller reads it: "Waiting for your quote" rather than the
/// buyer's "Waiting for a quote".
class SellerQuoteStatusChip extends StatelessWidget {
  final String status;
  const SellerQuoteStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    if (status == 'OPEN') return const TagChip('Waiting for your quote', background: Color(0xFFFEF3C7), foreground: AppTheme.goldText);
    if (status == 'QUOTED') return const TagChip('Quote sent', background: Color(0xFFDBEAFE), foreground: Color(0xFF1D4ED8));
    return OrderStatusChip(status);
  }
}

const _quoteStatusLabels = {'SENT': 'Open', 'ACCEPTED': 'Accepted', 'REJECTED': 'Not taken', 'WITHDRAWN': 'Replaced', 'EXPIRED': 'Expired'};

/// One quote request: what the buyer asked for, the quotes already sent, and (while the request
/// is open or quoted) the form to send a price or decline.
class SellerQuoteDetailScreen extends ConsumerStatefulWidget {
  final QuoteRequest request;
  final ValueChanged<QuoteRequest>? onChanged;
  const SellerQuoteDetailScreen({super.key, required this.request, this.onChanged});

  @override
  ConsumerState<SellerQuoteDetailScreen> createState() => _SellerQuoteDetailScreenState();
}

class _SellerQuoteDetailScreenState extends ConsumerState<SellerQuoteDetailScreen> {
  late QuoteRequest _q = widget.request;
  late final _unitPrice = TextEditingController(text: _q.listingUnitPrice == null ? '' : marketMoneyQty(_q.listingUnitPrice!));
  late final _quantity = TextEditingController(text: _q.quantity == null ? '' : marketMoneyQty(_q.quantity!));
  final _leadTime = TextEditingController();
  final _notes = TextEditingController();
  late bool _vat = _q.listingVatInclusive;
  DateTime? _validUntil;
  bool _busy = false;
  String? _error;
  String? _notice;
  String? _priceError;
  String? _quantityError;

  @override
  void initState() {
    super.initState();
    _unitPrice.addListener(_refresh);
    _quantity.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [_unitPrice, _quantity, _leadTime, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _answerable => _q.status == 'OPEN' || _q.status == 'QUOTED';

  void _updated(QuoteRequest q, String notice) {
    setState(() {
      _q = q;
      _notice = notice;
      _error = null;
    });
    widget.onChanged?.call(q);
  }

  Future<void> _send() async {
    final price = parseAmount(_unitPrice.text);
    final qty = parseAmount(_quantity.text);
    setState(() {
      _priceError = price == null || price <= 0 ? 'Enter a price above 0.' : null;
      _quantityError = qty == null || qty <= 0 ? 'Enter a quantity above 0.' : null;
      _notice = null;
    });
    if (_priceError != null || _quantityError != null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final q = await ref.read(sellerServiceProvider).sendQuote(
            _q.id,
            QuoteCreate(
              unitPrice: price!,
              quantity: qty!,
              vatInclusive: _vat,
              leadTimeDays: parseWhole(_leadTime.text),
              validUntil: _validUntil == null ? null : isoDay(_validUntil!),
              notes: _notes.text,
            ),
          );
      if (mounted) _updated(q, 'Quote sent. The buyer has been told.');
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not send the quote. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    final q = await showActionSheet<QuoteRequest>(
      context,
      title: 'Decline this request',
      help: 'The buyer is told you will not quote.',
      fieldLabel: 'Reason for declining (optional)',
      submitLabel: 'Decline the request',
      danger: true,
      fallbackError: 'Could not decline the request.',
      submit: (reason) => ref.read(sellerServiceProvider).declineQuote(_q.id, reason: reason),
    );
    if (q != null && mounted) _updated(q, 'Request declined.');
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _validUntil ?? now.add(const Duration(days: 14)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _validUntil = picked);
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final price = parseAmount(_unitPrice.text) ?? 0;
    final qty = parseAmount(_quantity.text) ?? 0;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Quote request'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(q.listingTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            const SizedBox(width: 8),
            SellerQuoteStatusChip(q.status),
          ]),
          const SizedBox(height: 12),
          FactRows({
            'Buyer': [q.buyer?.name ?? '—', if (q.buyer?.organizationName != null) q.buyer!.organizationName!].join(' · '),
            if (q.buyer?.email != null) 'Email': q.buyer!.email!,
            if (q.buyer?.phone != null) 'Phone': q.buyer!.phone!,
            'Quantity': q.quantity == null ? '—' : '${marketMoneyQty(q.quantity!)}${q.unit == null ? '' : ' ${q.unit}'}',
            'Needed by': q.neededBy ?? '—',
            'Delivery region': q.deliveryRegion ?? '—',
            if (q.declineReason != null) 'Declined because': q.declineReason!,
          }),
          if (q.message != null) ...[
            const SectionTitle('Message'),
            Text(q.message!, style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
          ],
          if (q.quotes.isNotEmpty) ...[
            const SectionTitle('Quotes sent'),
            for (final x in q.quotes)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: x.status == 'SENT' || x.status == 'ACCEPTED' ? AppTheme.violet50 : AppTheme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${orderMoney(x.total, x.currency)} · ${_quoteStatusLabels[x.status] ?? x.status}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                  Text('${marketMoneyQty(x.quantity)} × ${orderMoney(x.unitPrice, x.currency)}${x.vatInclusive ? ', VAT included' : ', plus VAT'}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  if (x.orderId != null)
                    TextButton(
                      key: Key('quote-order-${x.orderId}'),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SellerOrderDetailScreen(orderId: x.orderId!))),
                      child: const Text('View the order'),
                    ),
                ]),
              ),
          ],
          if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
          // Waiting for the company admin's approval: shown, nothing can be changed.
          if (_answerable && ref.watch(myJoinRequestProvider).valueOrNull == null) ...[
            SectionTitle(q.status == 'QUOTED' ? 'Send a new quote' : 'Send a quote'),
            TextField(
              key: const Key('quote-unit-price'),
              controller: _unitPrice,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: orderField('Unit price (${q.listingCurrency})', error: _priceError),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('quote-quantity'),
              controller: _quantity,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: orderField('Quantity', error: _quantityError, suffix: q.unit),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('quote-lead-time'),
              controller: _leadTime,
              keyboardType: TextInputType.number,
              decoration: orderField('Lead time (days)'),
            ),
            const SizedBox(height: 12),
            InkWell(
              key: const Key('quote-valid-until'),
              onTap: _pickDate,
              child: InputDecorator(
                decoration: orderField('Valid until (optional)'),
                child: Text(_validUntil == null ? 'Choose a date' : shortDay(_validUntil!),
                    style: TextStyle(color: _validUntil == null ? AppTheme.textMuted : AppTheme.textPrimary)),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Price includes VAT'),
              value: _vat,
              onChanged: (v) => setState(() => _vat = v),
            ),
            TextField(controller: _notes, minLines: 2, maxLines: 4, decoration: orderField('Notes for the buyer (optional)')),
            const SizedBox(height: 12),
            Text('Total: ${orderMoney(price * qty, q.listingCurrency)}',
                key: const Key('quote-total'), style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
            const SizedBox(height: 14),
            PrimaryAction(key: const Key('quote-send'), label: 'Send the quote', icon: LucideIcons.send, loading: _busy, onPressed: _send),
            const SizedBox(height: 10),
            SecondaryAction(key: const Key('quote-decline'), label: 'Decline', danger: true, onPressed: _busy ? null : _decline),
          ],
        ],
      ),
    );
  }
}
