import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import 'order_widgets.dart';

/// Asks the seller for a price: how much, where, and anything they should know.
/// Returns true when the request was sent.
Future<bool> showQuoteRequestSheet(BuildContext context, MarketListing listing) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: (_) => QuoteRequestForm(listing: listing),
  );
  return sent == true;
}

class QuoteRequestForm extends ConsumerStatefulWidget {
  final MarketListing listing;
  const QuoteRequestForm({super.key, required this.listing});

  @override
  ConsumerState<QuoteRequestForm> createState() => _QuoteRequestFormState();
}

class _QuoteRequestFormState extends ConsumerState<QuoteRequestForm> {
  final _quantity = TextEditingController();
  final _region = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_quantity, _region, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final text = _quantity.text.trim();
    final qty = text.isEmpty ? null : double.tryParse(text);
    if (text.isNotEmpty && (qty == null || qty <= 0)) {
      setState(() => _error = 'Enter the quantity as a number, or leave it empty.');
      return;
    }
    if (qty == null && _message.text.trim().length < 5) {
      setState(() => _error = 'Say how much you need, or describe the work.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(orderServiceProvider).requestQuote(
            listingId: widget.listing.id,
            quantity: qty,
            unit: widget.listing.unit,
            message: _message.text,
            deliveryRegion: _region.text,
          );
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not send the request. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: _sent ? _done(context) : _form(),
      ),
    );
  }

  Widget _done(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          const Icon(LucideIcons.circleCheck, color: AppTheme.success, size: 48),
          const SizedBox(height: 12),
          const Text('Quote requested', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 6),
          const Text('The seller will answer with a price. You will find it under Profile > My quotes.',
              textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Done'))),
        ],
      );

  Widget _form() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Request a quote', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text(widget.listing.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 16),
          TextField(
            key: const Key('quote-quantity'),
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: orderField('Quantity', suffix: widget.listing.unit),
          ),
          const SizedBox(height: 12),
          TextField(controller: _region, decoration: orderField('Where is it needed? (optional)')),
          const SizedBox(height: 12),
          TextField(
            key: const Key('quote-message'),
            controller: _message,
            minLines: 3,
            maxLines: 5,
            decoration: orderField('Details for the seller'),
          ),
          if (_error != null) ...[const SizedBox(height: 8), InlineError(_error!)],
          const SizedBox(height: 12),
          ElevatedButton(
            key: const Key('quote-send'),
            onPressed: _busy ? null : _send,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Send request'),
          ),
        ],
      );
}
