import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/models/seller_model.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'seller_order_detail_screen.dart';
import 'seller_quotes_screen.dart';

/// Orders buyers placed with the company. The counts at the top filter the list; an order opens
/// on its own page with what the server lets the seller do next.
class SellerOrdersScreen extends ConsumerStatefulWidget {
  const SellerOrdersScreen({super.key});

  @override
  ConsumerState<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends ConsumerState<SellerOrdersScreen> {
  List<ProductOrder>? _rows;
  SellerOrderStats? _stats;
  String? _loadError;
  String? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final service = ref.read(sellerServiceProvider);
    try {
      final results = await Future.wait([service.orders(), service.stats()]);
      final rows = results[0] as List<ProductOrder>;
      rows.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      if (mounted) {
        setState(() {
          _rows = rows;
          _stats = results[1] as SellerOrderStats;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the orders.'));
    }
  }

  Future<void> _open(ProductOrder o) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SellerOrderDetailScreen(orderId: o.id, initial: o)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Orders'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null && rows == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(onRefresh: _load, child: _body(rows)),
    );
  }

  Widget _body(List<ProductOrder> rows) {
    final visible = _filter == null ? rows : rows.where((o) => o.status == _filter).toList();
    final s = _stats;
    Widget stat(String status, int value) => KpiTile(
          key: Key('stat-$status'),
          label: orderStatusLabel(status),
          value: '$value',
          selected: _filter == status,
          onTap: () => setState(() => _filter = _filter == status ? null : status),
        );
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 10)],
        if (s != null)
          TileGrid(children: [
            stat('PLACED', s.placed),
            stat('ACCEPTED', s.accepted),
            stat('PAID', s.paid),
            stat('DISPATCHED', s.dispatched),
            KpiTile(
              key: const Key('stat-quotes'),
              label: 'Open quote requests',
              value: '${s.openQuotes}',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SellerQuotesScreen())),
            ),
          ]),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyView(icon: LucideIcons.packageOpen, message: 'No orders in this state.'),
          )
        else
          for (final o in visible) _row(o),
      ],
    );
  }

  Widget _row(ProductOrder o) {
    final first = o.items.isEmpty ? null : o.items.first;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('order-${o.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () => _open(o),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(o.orderNumber, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
                  const SizedBox(width: 8),
                  OrderStatusChip(o.status),
                ]),
                Text(
                  [
                    if (o.createdAt != null) shortDay(o.createdAt!),
                    if (o.buyer != null) o.buyer!.display,
                    if (o.buyer?.organizationName != null) o.buyer!.organizationName!,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                if (first != null) ...[
                  const SizedBox(height: 6),
                  Text('${marketMoneyQty(first.quantity)}${first.unit == null ? '' : ' ${first.unit}'} ${first.title}'
                      '${o.items.length > 1 ? ' +${o.items.length - 1}' : ''}'),
                ],
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Text(orderMoney(o.total, o.currency),
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
                  ),
                  Flexible(
                    child: Text('${paymentMethodLabels[o.paymentMethod] ?? o.paymentMethod} · ${o.paymentStatusLabel}',
                        textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
