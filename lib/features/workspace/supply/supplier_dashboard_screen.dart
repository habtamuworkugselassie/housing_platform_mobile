import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/construction_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../construction/inventory_screen.dart';
import '../construction/material_orders_screen.dart';
import '../widgets/workspace_widgets.dart';

/// The supplier's home (read-only): order figures, the latest material orders and a look at
/// stock, with the way to the full lists.
class SupplierDashboardScreen extends ConsumerStatefulWidget {
  const SupplierDashboardScreen({super.key});

  @override
  ConsumerState<SupplierDashboardScreen> createState() => _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends ConsumerState<SupplierDashboardScreen> {
  String? _name;
  List<MaterialOrder>? _recent;
  List<MaterialOrder> _all = const [];
  List<InventoryItem>? _stock;
  String? _loadError;
  String? _supplierId;
  String? _stockError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _stockError = null;
    });
    final service = ref.read(constructionServiceProvider);
    try {
      final supplier = await service.mySupplier();
      _supplierId = supplier.id;
      final results = await Future.wait([
        service.materialOrders(supplierId: supplier.id, size: 10, sort: 'orderDate,desc'),
        service.materialOrders(supplierId: supplier.id, size: 1000),
      ]);
      if (mounted) {
        setState(() {
          _name = supplier.name;
          _recent = results[0].rows;
          _all = results[1].rows;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your orders.'));
    }
    try {
      final stock = await service.inventory();
      if (mounted) setState(() => _stock = stock);
    } catch (e) {
      if (mounted) setState(() => _stockError = failureText(e, 'Could not load the inventory.'));
    }
  }

  /// Orders and stock change on the screens opened from here, so the figures are read again on the way back.
  Future<void> _go(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final recent = _recent;
    final pending = _all.where((o) => o.status == 'PENDING').length;
    final processing = _all.where((o) => o.status == 'PROCESSING').length;
    final revenue = _all.where((o) => o.status == 'DELIVERED').fold<double>(0, (s, o) => s + o.totalAmount);
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Supplier dashboard'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: recent == null && _loadError != null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : recent == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      if (_name != null)
                        Text(_name!, key: const Key('supplier-name'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                      const SizedBox(height: 12),
                      // The figures stay when they cannot be read again; the reader is told they may be out of date.
                      if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                      TileGrid(children: [
                        KpiTile(
                            key: const Key('kpi-total-orders'),
                            label: 'Total orders',
                            value: '${_all.length}',
                            icon: LucideIcons.package,
                            onTap: () => _go(const MaterialOrdersScreen())),
                        KpiTile(
                            key: const Key('kpi-pending-orders'),
                            label: 'Pending orders',
                            value: '$pending',
                            icon: LucideIcons.hourglass,
                            warn: pending > 0,
                            onTap: () => _go(const MaterialOrdersScreen())),
                        KpiTile(
                            key: const Key('kpi-processing-orders'),
                            label: 'Being processed',
                            value: '$processing',
                            icon: LucideIcons.loader,
                            onTap: () => _go(const MaterialOrdersScreen())),
                        KpiTile(key: const Key('kpi-revenue'), label: 'Revenue from delivered orders', value: orderMoney(revenue, 'ETB'), icon: LucideIcons.banknote),
                      ]),
                      const SectionTitle('Recent orders'),
                      if (recent.isEmpty)
                        const Text('No orders yet.', style: TextStyle(color: AppTheme.textSecondary))
                      else
                        for (final o in recent) MaterialOrderRow(o, mySupplierId: _supplierId, onChanged: _load),
                      AttentionRow(
                          key: const Key('supplier-go-orders'), icon: LucideIcons.truck, label: 'All material orders', onTap: () => _go(const MaterialOrdersScreen())),
                      const SectionTitle('Inventory'),
                      if (_stockError != null)
                        LoadErrorView(message: _stockError, onRetry: _load)
                      else if (_stock == null)
                        const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                      else if (_stock!.isEmpty)
                        const Text('No inventory yet.', style: TextStyle(color: AppTheme.textSecondary))
                      else
                        for (final i in _stock!.take(6))
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: workspaceCard(highlighted: i.lowStock),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(i.materialName, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                                  Text(
                                    [
                                      'On hand ${marketMoneyQty(i.quantity)}${i.unit == null ? '' : ' ${i.unit}'}',
                                      if (i.unitCost != null) '${orderMoney(i.unitCost!, 'ETB')} each',
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                  ),
                                ]),
                              ),
                              if (i.lowStock) const TagChip('Low stock', background: Color(0xFFFEF3C7), foreground: AppTheme.goldText),
                            ]),
                          ),
                      AttentionRow(
                          key: const Key('supplier-go-inventory'),
                          icon: LucideIcons.boxes,
                          label: 'Manage inventory',
                          onTap: () => _go(const MaterialInventoryScreen())),
                    ],
                  ),
                ),
    );
  }
}
