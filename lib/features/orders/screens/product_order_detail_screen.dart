import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/action_buttons.dart';
import '../../../core/models/order_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../widgets/order_aftercare.dart';
import '../widgets/order_widgets.dart';

/// A buyer's product order: what was ordered, where it stands, and what the buyer can do now
/// (pay, send a transfer receipt, confirm delivery, cancel, return it, report a problem, say
/// where a refund goes). The server decides which.
class ProductOrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  final ProductOrder? initial;
  final bool justPlaced;

  /// Picks the transfer receipt; replaced in tests.
  final Future<XFile?> Function()? pickReceipt;
  const ProductOrderDetailScreen({super.key, required this.orderId, this.initial, this.justPlaced = false, this.pickReceipt});

  @override
  ConsumerState<ProductOrderDetailScreen> createState() => _ProductOrderDetailScreenState();
}

class _ProductOrderDetailScreenState extends ConsumerState<ProductOrderDetailScreen> with WidgetsBindingObserver {
  late ProductOrder? _order = widget.initial;
  String? _loadError;
  String? _error;
  bool _busy = false;
  bool _checkoutOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the provider's checkout in the browser: ask the server what happened.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _checkoutOpen) {
      _checkoutOpen = false;
      _act(() => ref.read(orderServiceProvider).confirmPayment(widget.orderId), 'Could not check the payment. Pull down to refresh.');
    }
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final order = await ref.read(orderServiceProvider).one(widget.orderId);
      if (mounted) setState(() => _order = order);
    } catch (_) {
      if (mounted && _order == null) setState(() => _loadError = 'Could not load this order.');
    }
  }

  /// Runs one action; a failure is shown on this page and the order stays as it was.
  Future<void> _act(Future<ProductOrder> Function() action, String fallback) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await action();
      if (mounted) setState(() => _order = order);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : fallback);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = await ref.read(orderServiceProvider).checkout(widget.orderId);
      if (url == null) throw const ApiException('Online payment is not available for this order right now.');
      _checkoutOpen = true;
      if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
        _checkoutOpen = false;
        throw const ApiException('Could not open the payment page.');
      }
    } catch (e) {
      _checkoutOpen = false;
      if (mounted) setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not start the payment.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Whose account a bank transfer goes to. The seller unless the buyer says the platform.
  String _paidTo = 'SELLER';

  SellerBankAccount? _transferAccount(ProductOrder o) => _paidTo == 'PLATFORM' ? o.bankAccount : o.sellerBankAccount;

  Future<void> _sendReceipt() async {
    final picked = await (widget.pickReceipt ?? () => ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 2400))();
    if (picked == null) return;
    if (await picked.length() > 10 * 1024 * 1024) {
      setState(() => _error = 'The receipt is larger than 10 MB.');
      return;
    }
    final bytes = await picked.readAsBytes();
    await _act(
      () => ref.read(orderServiceProvider).uploadSlip(widget.orderId, bytes, picked.name.isEmpty ? 'receipt.jpg' : picked.name, reference: _order?.transferReference, paidTo: _paidTo),
      'Could not send the receipt. Please try again.',
    );
  }

  Future<void> _confirm(String title, String message, String yes, Future<ProductOrder> Function() action, String fallback) async {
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
    if (ok == true) await _act(action, fallback);
  }

  /// Cancelling shows what comes back first; a failure stays in that sheet.
  Future<void> _cancel(ProductOrder o) async {
    setState(() => _error = null);
    final cancelled = await showCancelOrderSheet(context, o);
    if (cancelled != null && mounted) setState(() => _order = cancelled);
  }

  static const _cancelledBy = {
    'BUYER': 'Cancelled by the buyer',
    'SELLER': 'Cancelled by the seller',
    'ADMIN': 'Cancelled by the platform',
    'SYSTEM': 'Closed automatically',
  };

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
          ? (_loadError != null
              ? LoadErrorView(message: _loadError, onRetry: _load)
              : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(context, o)),
    );
  }

  Widget _body(BuildContext context, ProductOrder o) {
    final service = ref.read(orderServiceProvider);
    // Waiting for the company admin's approval: shown, nothing can be changed.
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (widget.justPlaced)
          Container(
            key: const Key('order-placed'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(16)),
            child: const Row(children: [
              Icon(LucideIcons.circleCheck, color: Color(0xFF047857)),
              SizedBox(width: 10),
              Expanded(child: Text('Order placed. The seller has been told and will accept or decline it.',
                  style: TextStyle(color: Color(0xFF065F46), fontWeight: FontWeight.w600))),
            ]),
          ),
        Row(children: [
          Expanded(child: Text(o.seller.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
          OrderStatusChip(o.status),
        ]),
        if (o.rejectReason != null) _note('The seller declined: ${o.rejectReason}'),
        if (o.status == 'CANCELLED' && _cancelledBy[o.cancelledBy] != null) _note(_cancelledBy[o.cancelledBy]!),
        if (o.cancelReason != null) _note('Cancelled: ${o.cancelReason}'),
        if (o.sellerNote != null) _note('From the seller: ${o.sellerNote}'),
        const SectionTitle('Items'),
        for (final item in o.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                    Text('${marketMoneyQty(item.quantity)}${item.unit == null ? '' : ' ${item.unit}'} × ${orderMoney(item.unitPrice, o.currency)}',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  ]),
                ),
                Text(orderMoney(item.lineTotal, o.currency), style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        const SizedBox(height: 4),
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
        }),
        if (o.can('uploadSlip')) ...[
          const SizedBox(height: 10),
          const Text('Where are you sending the money?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            ChoiceChip(key: const Key('paid-to-SELLER'), label: const Text('To the seller'), selected: _paidTo == 'SELLER', onSelected: (_) => setState(() => _paidTo = 'SELLER')),
            ChoiceChip(
              key: const Key('paid-to-PLATFORM'),
              label: const Text('To Ethio Build Connect'),
              selected: _paidTo == 'PLATFORM',
              onSelected: o.bankAccount == null ? null : (_) => setState(() => _paidTo = 'PLATFORM'),
            ),
          ]),
          const SizedBox(height: 10),
          if (_transferAccount(o) != null)
            FactRows({
              'Bank': _transferAccount(o)!.bankName,
              if (_transferAccount(o)!.accountName != null) 'Account name': _transferAccount(o)!.accountName!,
              'Account number': _transferAccount(o)!.accountNumber,
              if (_transferAccount(o)!.branch != null) 'Branch': _transferAccount(o)!.branch!,
              if (o.transferReference != null) 'Reference to write': o.transferReference!,
            })
          else
            Text(
              _paidTo == 'PLATFORM'
                  ? 'Ethio Build Connect has no bank account set up for transfers yet.'
                  : 'The seller has not given their bank account here yet. Ask them for it, then send the receipt.',
              key: const Key('no-bank-account'),
              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
            ),
        ],
        if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
        const SizedBox(height: 12),
        if (o.can('pay') && !readOnly)
          PrimaryAction(
            key: const Key('order-pay'),
            label: 'Pay ${orderMoney(o.total, o.currency)} online',
            icon: LucideIcons.creditCard,
            loading: _busy,
            onPressed: _pay,
          ),
        if (o.can('uploadSlip') && !readOnly)
          PrimaryAction(
            key: const Key('order-slip'),
            label: o.hasSlip ? 'Send a new receipt' : 'Send the transfer receipt',
            icon: LucideIcons.upload,
            loading: _busy,
            onPressed: _sendReceipt,
          ),
        if (o.can('confirmDelivery') && !readOnly)
          PrimaryAction(
            key: const Key('order-delivered'),
            label: 'I received the order',
            icon: LucideIcons.packageCheck,
            loading: _busy,
            onPressed: () => _confirm('Confirm delivery', 'Confirm that you received this order in full.', 'I received it',
                () => service.confirmDelivery(o.id), 'Could not confirm the delivery.'),
          ),
        if (o.can('cancel') && !readOnly) ...[
          const SizedBox(height: 10),
          SecondaryAction(
            key: const Key('order-cancel'),
            label: 'Cancel order',
            danger: true,
            onPressed: _busy ? null : () => _cancel(o),
          ),
        ],
        OrderAftercare(order: o, onChanged: (updated) => setState(() => _order = updated)),
        if (o.deliveryAddress != null || o.contactPhone != null) ...[
          const SectionTitle('Delivery'),
          FactRows({
            if (o.deliveryAddress != null) 'Address': o.deliveryAddress!,
            if (o.deliveryRegion != null) 'City or region': o.deliveryRegion!,
            if (o.contactPhone != null) 'Phone': o.contactPhone!,
            if (o.notes != null) 'Your notes': o.notes!,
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
                  child: Text(
                    [orderStatusLabel(h.status), if (h.at != null) orderDay(h.at!), if (h.note != null) h.note!].join(' · '),
                    style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                  ),
                ),
              ]),
            ),
        ],
      ],
    );
  }

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text, style: const TextStyle(color: AppTheme.textSecondary)),
      );
}

/// A quantity without trailing zeros: 12, 2.5.
String marketMoneyQty(double q) => q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toString();
