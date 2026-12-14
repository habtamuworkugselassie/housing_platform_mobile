import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/market_model.dart';
import '../../../core/models/order_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../widgets/order_widgets.dart';
import 'product_order_detail_screen.dart';

/// "Order now" for a fixed-price product: quantity, where to deliver, how to pay.
/// The server prices the order; the total here is an estimate.
class ProductOrderCreateScreen extends ConsumerStatefulWidget {
  final MarketListing listing;
  const ProductOrderCreateScreen({super.key, required this.listing});

  @override
  ConsumerState<ProductOrderCreateScreen> createState() => _ProductOrderCreateScreenState();
}

class _ProductOrderCreateScreenState extends ConsumerState<ProductOrderCreateScreen> {
  late final _quantity = TextEditingController(text: marketMoney(widget.listing.minOrderQty ?? 1).replaceAll(',', ''));
  final _address = TextEditingController();
  final _region = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  String _payment = 'ON_DELIVERY';
  bool _attempted = false;
  bool _busy = false;
  String? _error;

  MarketListing get l => widget.listing;

  @override
  void initState() {
    super.initState();
    _phone.text = ref.read(authProvider).user?.phoneNumber ?? '';
  }

  @override
  void dispose() {
    for (final c in [_quantity, _address, _region, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _qty => double.tryParse(_quantity.text.trim());

  String? get _quantityError {
    final q = _qty;
    if (q == null || q <= 0) return 'Enter how many you need.';
    if (l.minOrderQty != null && q < l.minOrderQty!) return 'The minimum order is ${marketMoney(l.minOrderQty!)}${l.unit == null ? '' : ' ${l.unit}'}.';
    if (l.stockQty != null && q > l.stockQty!) return 'Only ${marketMoney(l.stockQty!)} in stock.';
    return null;
  }

  String? get _addressError => _address.text.trim().length < 3 ? 'Enter where to deliver.' : null;
  String? get _phoneError => _phone.text.trim().length < 7 ? 'Enter a phone number the seller can reach.' : null;

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _error = null;
    });
    if (_quantityError != null || _addressError != null || _phoneError != null) return;
    setState(() => _busy = true);
    try {
      final order = await ref.read(orderServiceProvider).place(
            listingId: l.id,
            quantity: _qty!,
            paymentMethod: _payment,
            deliveryAddress: _address.text,
            deliveryRegion: _region.text,
            contactPhone: _phone.text,
            contactEmail: ref.read(authProvider).user?.email,
            notes: _notes.text,
          );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ProductOrderDetailScreen(orderId: order.id, initial: order, justPlaced: true)),
      );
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
    final qty = _qty ?? 0;
    final goods = (l.unitPrice ?? 0) * qty;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Order'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(l.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text('${l.priceLabel} · ${l.vatInclusive ? 'VAT included' : 'VAT not included'} · ${l.seller.name}',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          const SizedBox(height: 20),
          TextField(
            key: const Key('order-quantity'),
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: orderField('Quantity', error: _attempted ? _quantityError : null, suffix: l.unit),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('order-address'),
            controller: _address,
            decoration: orderField('Delivery address', error: _attempted ? _addressError : null),
          ),
          const SizedBox(height: 12),
          TextField(controller: _region, decoration: orderField('City or region (optional)')),
          const SizedBox(height: 12),
          TextField(
            key: const Key('order-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: orderField('Contact phone', error: _attempted ? _phoneError : null),
          ),
          const SizedBox(height: 12),
          TextField(controller: _notes, minLines: 2, maxLines: 4, decoration: orderField('Notes for the seller (optional)')),
          const SizedBox(height: 20),
          const Text('How will you pay?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          PaymentMethodPicker(value: _payment, onChanged: (v) => setState(() => _payment = v)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              children: [
                _row('Goods', orderMoney(goods, l.currency)),
                if (!l.vatInclusive) _row('VAT (15%)', orderMoney(goods * 0.15, l.currency)),
                if (l.deliveryFee != null) _row('Delivery', l.deliveryFee == 0 ? 'Free' : orderMoney(l.deliveryFee!, l.currency)),
                const Divider(height: 18),
                Row(
                  children: [
                    const Expanded(child: Text('Estimated total', style: TextStyle(fontWeight: FontWeight.w800))),
                    Text(
                      orderMoney(orderEstimate(l, qty) + (l.deliveryFee ?? 0), l.currency),
                      key: const Key('order-estimate'),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppTheme.primaryColorDark),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('The seller confirms the final amount when accepting the order.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ],
            ),
          ),
          if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
          const SizedBox(height: 16),
          ElevatedButton(
            key: const Key('order-submit'),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Place order'),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13))),
            Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
