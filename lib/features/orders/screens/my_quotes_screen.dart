import '../../../core/widgets/action_buttons.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../widgets/order_widgets.dart';
import 'product_order_detail_screen.dart';

/// The signed-in buyer's quote requests and the prices sellers answered with. Accepting a quote
/// places the order it offers.
class MyQuotesScreen extends ConsumerStatefulWidget {
  const MyQuotesScreen({super.key});

  @override
  ConsumerState<MyQuotesScreen> createState() => _MyQuotesScreenState();
}

class _MyQuotesScreenState extends ConsumerState<MyQuotesScreen> {
  List<QuoteRequest>? _requests;
  String? _loadError;
  String? _error;
  String? _busyId;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final requests = await ref.read(orderServiceProvider).myQuotes();
      requests.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      if (mounted) setState(() => _requests = requests);
    } catch (_) {
      if (mounted) setState(() => _loadError = 'Could not load your quotes.');
    }
  }

  Future<void> _cancel(QuoteRequest r) async {
    setState(() {
      _busyId = r.id;
      _error = null;
    });
    try {
      final updated = await ref.read(orderServiceProvider).cancelQuote(r.id);
      if (mounted) setState(() => _requests = [for (final x in _requests!) x.id == r.id ? updated : x]);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not cancel the request.');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _accept(QuoteRequest r, Quote q) async {
    final order = await showModalBottomSheet<ProductOrder>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _AcceptQuoteForm(request: r, quote: q),
    );
    if (order == null || !mounted) return;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ProductOrderDetailScreen(orderId: order.id, initial: order, justPlaced: true)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final requests = _requests;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My quotes'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : requests == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: requests.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 120),
                          EmptyView(
                              icon: LucideIcons.fileQuestion,
                              message: 'You have not asked for a quote yet.\nOpen a product or service and tap "Request a quote".'),
                        ])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                            for (final r in requests) _card(r),
                          ],
                        ),
                ),
    );
  }

  Widget _card(QuoteRequest r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(r.listingTitle, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            const SizedBox(width: 8),
            OrderStatusChip(r.status),
          ]),
          const SizedBox(height: 4),
          Text(
            [
              r.seller.name,
              if (r.quantity != null) '${marketMoneyQty(r.quantity!)}${r.unit == null ? '' : ' ${r.unit}'}',
              if (r.deliveryRegion != null) r.deliveryRegion!,
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          if (r.declineReason != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('The seller declined: ${r.declineReason}', style: const TextStyle(color: AppTheme.textSecondary)),
            ),
          for (final q in r.quotes)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(orderMoney(q.total, q.currency),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
                  Text(
                    [
                      '${marketMoneyQty(q.quantity)} × ${orderMoney(q.unitPrice, q.currency)}',
                      q.vatInclusive ? 'VAT included' : 'VAT not included',
                      if (q.leadTimeDays != null) '${q.leadTimeDays} day lead time',
                      if (q.validUntil != null) (q.expired ? 'expired ${q.validUntil}' : 'valid until ${q.validUntil}'),
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  if (q.notes != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(q.notes!)),
                  if (q.canAccept && r.status == 'QUOTED' && !_readOnly) ...[
                    const SizedBox(height: 8),
                    PrimaryAction(
                      key: Key('accept-${q.id}'),
                      label: 'Accept and order',
                      icon: Icons.check,
                      onPressed: () => _accept(r, q),
                    ),
                  ],
                ],
              ),
            ),
          if (r.canCancel && !_readOnly)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: Key('cancel-${r.id}'),
                onPressed: _busyId == r.id ? null : () => _cancel(r),
                child: const Text('Cancel request'),
              ),
            ),
        ],
      ),
    );
  }
}

class _AcceptQuoteForm extends ConsumerStatefulWidget {
  final QuoteRequest request;
  final Quote quote;
  const _AcceptQuoteForm({required this.request, required this.quote});

  @override
  ConsumerState<_AcceptQuoteForm> createState() => _AcceptQuoteFormState();
}

class _AcceptQuoteFormState extends ConsumerState<_AcceptQuoteForm> {
  final _address = TextEditingController();
  late final _phone = TextEditingController(text: ref.read(authProvider).user?.phoneNumber ?? '');
  String _payment = 'ON_DELIVERY';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_address.text.trim().length < 3 || _phone.text.trim().length < 7) {
      setState(() => _error = 'Enter the delivery address and a phone number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await ref.read(orderServiceProvider).acceptQuote(
            widget.request.id,
            widget.quote.id,
            paymentMethod: _payment,
            deliveryAddress: _address.text,
            deliveryRegion: widget.request.deliveryRegion,
            contactPhone: _phone.text,
          );
      if (mounted) Navigator.pop(context, order);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not place the order. Please try again.';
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
            const Text('Accept and order', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 4),
            Text('${widget.request.listingTitle} · ${orderMoney(widget.quote.total, widget.quote.currency)}',
                style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            TextField(key: const Key('accept-address'), controller: _address, decoration: orderField('Delivery address')),
            const SizedBox(height: 12),
            TextField(
              key: const Key('accept-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: orderField('Contact phone'),
            ),
            const SizedBox(height: 8),
            PaymentMethodPicker(value: _payment, onChanged: (v) => setState(() => _payment = v)),
            if (_error != null) ...[const SizedBox(height: 8), InlineError(_error!)],
            const SizedBox(height: 12),
            PrimaryAction(key: const Key('accept-submit'), label: 'Place order', icon: Icons.check, loading: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
