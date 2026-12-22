import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/order_model.dart';
import '../../../core/providers/construction_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/screens/product_order_detail_screen.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';

/// Marketplace orders placed for one project (read-only). A row opens the buyer's order page.
class ProjectOrdersScreen extends ConsumerStatefulWidget {
  final String projectId;
  final String? projectName;
  const ProjectOrdersScreen({super.key, required this.projectId, this.projectName});

  @override
  ConsumerState<ProjectOrdersScreen> createState() => _ProjectOrdersScreenState();
}

class _ProjectOrdersScreenState extends ConsumerState<ProjectOrdersScreen> {
  List<ProductOrder>? _rows;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(constructionServiceProvider).projectOrders(widget.projectId);
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the orders.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(widget.projectName == null ? 'Project orders' : 'Orders · ${widget.projectName}'),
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
                      ? ListView(children: const [SizedBox(height: 120), EmptyView(icon: LucideIcons.package, message: 'No orders for this project yet.')])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            // The rows stay when they cannot be read again; the reader is told they may be out of date.
                            if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                            for (final o in rows)
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: workspaceCard(),
                                child: Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                    key: Key('project-order-${o.id}'),
                                    title: Text(o.orderNumber, style: const TextStyle(fontWeight: FontWeight.w800)),
                                    subtitle: Text('${o.seller.name} · ${orderMoney(o.total, o.currency)}'),
                                    trailing: OrderStatusChip(o.status),
                                    // The order can be cancelled, paid or confirmed there: read the list again.
                                    onTap: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (_) => ProductOrderDetailScreen(orderId: o.id, initial: o)),
                                      );
                                      if (mounted) _load();
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
    );
  }
}
