import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../widgets/order_widgets.dart';
import 'product_order_detail_screen.dart';

/// The signed-in buyer's product orders, newest first.
class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  List<ProductOrder>? _orders;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final orders = await ref.read(orderServiceProvider).mine();
      orders.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      if (mounted) setState(() => _orders = orders);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your orders.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My orders'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _error != null
          ? LoadErrorView(message: _error, onRetry: _load)
          : orders == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: orders.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 120),
                          EmptyView(icon: LucideIcons.package, message: 'You have not ordered anything yet.\nProducts are under Marketplace.'),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: orders.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final o = orders[i];
                            return Material(
                              color: AppTheme.surfaceColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                                side: const BorderSide(color: AppTheme.borderColor),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                onTap: () async {
                                  await Navigator.push(context,
                                      MaterialPageRoute(builder: (_) => ProductOrderDetailScreen(orderId: o.id, initial: o)));
                                  if (mounted) _load();
                                },
                                title: Text(o.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${o.orderNumber} · ${o.seller.name}\n${orderMoney(o.total, o.currency)}'),
                                isThreeLine: true,
                                trailing: OrderStatusChip(o.status),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
