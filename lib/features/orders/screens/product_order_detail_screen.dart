import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/order_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../widgets/order_widgets.dart';

/// A buyer's product order: what was ordered, where it stands, and what the buyer can do now
/// (pay, send a transfer receipt, confirm delivery, cancel). The server decides which.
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

  Future<void> _sendReceipt() async {
    final picked = await (widget.pickReceipt ?? () => ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 2400))();
    if (picked == null) return;
    if (await picked.length() > 10 * 1024 * 1024) {
      setState(() => _error = 'The receipt is larger than 10 MB.');
      return;
    }
    final bytes = await picked.readAsBytes();
    await _act(
      () => ref.read(orderServiceProvider).uploadSlip(widget.orderId, bytes, picked.name.isEmpty ? 'receipt.jpg' : picked.name, reference: _order?.transferReference),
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

  static String _day(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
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
          ? (_loadError != null
              ? LoadErrorView(message: _loadError, onRetry: _load)
              : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(context, o)),
    );
  }

  Widget _body(BuildContext context, ProductOrder o) {
    final service = ref.read(orderServiceProvider);
    final webOnly = ['requestReturn', 'openDispute', 'setRefundAccount'].any(o.can);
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
          if (o.refundStatus == 'PENDING' || o.refundStatus == 'REFUNDED')
            'Refund': '${o.refundStatus == 'REFUNDED' ? 'Refunded' : 'Being refunded'}${o.refundAmount == null ? '' : ' ${orderMoney(o.refundAmount!, o.currency)}'}',
        }),
        if (o.can('uploadSlip') && o.bankAccount != null) ...[
          const SizedBox(height: 10),
          FactRows({
            'Bank': o.bankAccount!.bankName,
            if (o.bankAccount!.accountName != null) 'Account name': o.bankAccount!.accountName!,
            'Account number': o.bankAccount!.accountNumber,
            if (o.bankAccount!.branch != null) 'Branch': o.bankAccount!.branch!,
            if (o.transferReference != null) 'Reference to write': o.transferReference!,
          }),
        ],
        if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
        const SizedBox(height: 12),
        if (o.can('pay'))
          ElevatedButton.icon(
            key: const Key('order-pay'),
            onPressed: _busy ? null : _pay,
            icon: const Icon(LucideIcons.creditCard, size: 18),
            label: Text('Pay ${orderMoney(o.total, o.currency)} online'),
          ),
        if (o.can('uploadSlip'))
          ElevatedButton.icon(
            key: const Key('order-slip'),
            onPressed: _busy ? null : _sendReceipt,
            icon: const Icon(LucideIcons.upload, size: 18),
            label: Text(o.hasSlip ? 'Send a new receipt' : 'Send the transfer receipt'),
          ),
        if (o.can('confirmDelivery'))
          ElevatedButton.icon(
            key: const Key('order-delivered'),
            onPressed: _busy
                ? null
                : () => _confirm('Confirm delivery', 'Confirm that you received this order in full.', 'I received it',
                    () => service.confirmDelivery(o.id), 'Could not confirm the delivery.'),
            icon: const Icon(LucideIcons.packageCheck, size: 18),
            label: const Text('I received the order'),
          ),
        if (o.can('cancel')) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('order-cancel'),
            onPressed: _busy
                ? null
                : () => _confirm('Cancel this order?', 'The seller is told. A payment already made is refunded under the seller\'s terms.',
                    'Cancel order', () => service.cancel(o.id), 'Could not cancel the order.'),
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.error, side: const BorderSide(color: AppTheme.error)),
            child: const Text('Cancel order'),
          ),
        ],
        if (webOnly) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse('${ApiConfig.baseOrigin}/my/orders/${o.id}'), mode: LaunchMode.externalApplication),
            icon: const Icon(LucideIcons.externalLink, size: 16),
            label: const Text('Returns, refunds and disputes on the website'),
          ),
        ],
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
                    [orderStatusLabel(h.status), if (h.at != null) _day(h.at!), if (h.note != null) h.note!].join(' · '),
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
