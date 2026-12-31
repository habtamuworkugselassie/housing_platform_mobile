import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/services/construction_service.dart' show RowsPage;
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import '../workspace_providers.dart';
import 'construction_widgets.dart';

/// Material orders, filtered by status and (for a developer) by project. A supplier sees the
/// orders sent to it. An order is opened and moved on here; placing a new one stays on the
/// website for now.
class MaterialOrdersScreen extends ConsumerStatefulWidget {
  const MaterialOrdersScreen({super.key});

  @override
  ConsumerState<MaterialOrdersScreen> createState() => _MaterialOrdersScreenState();
}

class _MaterialOrdersScreenState extends ConsumerState<MaterialOrdersScreen> {
  List<MaterialOrder>? _rows;
  List<ConstructionProject> _projects = const [];
  String? _loadError;
  String? _moreError;
  String _status = '';
  String? _projectId;
  String? _supplierId;
  bool _supplierChecked = false;
  int _page = 0;
  int _totalPages = 1;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
    if (ref.read(workspaceAccessProvider)?.realtor ?? false) _loadProjects();
  }

  Future<void> _loadProjects() async {
    try {
      final page = await ref.read(constructionServiceProvider).projects(size: 100);
      if (mounted) setState(() => _projects = page.rows);
    } catch (_) {
      // The project filter is left out; the list still works.
    }
  }

  Future<RowsPage<MaterialOrder>> _fetch(int page) async {
    final service = ref.read(constructionServiceProvider);
    if (!_supplierChecked && (ref.read(workspaceAccessProvider)?.supplier ?? false)) {
      _supplierId = await service.mySupplierId();
      _supplierChecked = true;
    }
    return service.materialOrders(
      page: page,
      status: _status.isEmpty ? null : _status,
      projectId: _projectId,
      supplierId: _supplierId,
    );
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _moreError = null;
    });
    final key = '$_status/$_projectId';
    try {
      final page = await _fetch(0);
      if (mounted && key == '$_status/$_projectId') {
        setState(() {
          _rows = page.rows;
          _page = 0;
          _totalPages = page.totalPages;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the material orders.'));
    }
  }

  Future<void> _more() async {
    setState(() {
      _loadingMore = true;
      _moreError = null;
    });
    try {
      final page = await _fetch(_page + 1);
      if (mounted) {
        setState(() {
          _rows = [...?_rows, ...page.rows];
          _page++;
          _totalPages = page.totalPages;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _moreError = failureText(e, 'Could not load more orders.'));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _refilter(VoidCallback change) {
    setState(() {
      change();
      _rows = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Material orders'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: Column(children: [
        const SizedBox(height: 8),
        PillChoices<String>(
          key: const Key('material-order-filter'),
          values: const ['', ...materialOrderStatuses],
          selected: _status,
          label: (s) => s.isEmpty ? 'All' : enumLabel(s),
          onSelected: (s) => _refilter(() => _status = s),
        ),
        if (_projects.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: DropdownButtonFormField<String?>(
              key: const Key('material-order-project'),
              initialValue: _projectId,
              isExpanded: true,
              decoration: orderField('Project'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('All projects')),
                for (final p in _projects) DropdownMenuItem<String?>(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => _refilter(() => _projectId = v),
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: _loadError != null && rows == null
              ? LoadErrorView(message: _loadError, onRetry: _load)
              : rows == null
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        children: [
                          // The rows stay when they cannot be read again; the reader is told they may be out of date.
                          if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                          if (rows.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 80),
                              child: EmptyView(icon: LucideIcons.truck, message: 'No material orders found.'),
                            )
                          else
                            for (final o in rows) MaterialOrderRow(o, mySupplierId: _supplierId, onChanged: _load),
                          if (_moreError != null) InlineError(_moreError!),
                          if (rows.isNotEmpty && _page + 1 < _totalPages)
                            SecondaryAction(key: const Key('material-orders-more'), label: _loadingMore ? 'Loading…' : 'Show more', onPressed: _loadingMore ? null : _more),
                        ],
                      ),
                    ),
        ),
      ]),
    );
  }
}

/// A material order in a list; opens its page.
class MaterialOrderRow extends StatelessWidget {
  final MaterialOrder order;

  /// The supplier this account works for, when it is one: which side of the order it is on.
  final String? mySupplierId;

  /// Called when the order was changed on its page, so the list can be read again.
  final VoidCallback? onChanged;
  const MaterialOrderRow(this.order, {super.key, this.mySupplierId, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('material-order-${o.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MaterialOrderDetailScreen(order: o, mySupplierId: mySupplierId, onChanged: onChanged))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(o.orderNumber, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
                const SizedBox(width: 8),
                ConstructionStatusChip(o.status),
              ]),
              const SizedBox(height: 4),
              Text(
                [
                  o.supplierName ?? 'Supplier not set',
                  o.projectName ?? 'General order',
                  if (o.orderDate != null) shortDay(o.orderDate!),
                ].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(orderMoney(o.totalAmount, o.currency), style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A material order: its details and items, and the next step for whoever is looking. The
/// supplier moves it on (confirm, prepare, send); the ordering side sends a draft, records what
/// arrived, or returns it; either side marks goods on their way as delivered. The server decides
/// who may do what; a refusal is shown on the page.
class MaterialOrderDetailScreen extends ConsumerStatefulWidget {
  final MaterialOrder order;
  final String? mySupplierId;
  final VoidCallback? onChanged;
  const MaterialOrderDetailScreen({super.key, required this.order, this.mySupplierId, this.onChanged});

  @override
  ConsumerState<MaterialOrderDetailScreen> createState() => _MaterialOrderDetailScreenState();
}

/// One step a side may take: the status it sets, its label, and whether it asks first.
typedef _Step = ({String status, String label, String? confirm, bool danger});

class _MaterialOrderDetailScreenState extends ConsumerState<MaterialOrderDetailScreen> {
  late MaterialOrder order = widget.order;
  bool _busy = false;
  String? _error;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  bool get _supplierSide => widget.mySupplierId != null && order.supplierId == widget.mySupplierId;

  List<_Step> get _steps {
    final s = order.status;
    if (_readOnly) return const [];
    return [
      if (_supplierSide && s == 'PENDING') (status: 'CONFIRMED', label: 'Confirm the order', confirm: null, danger: false),
      if (_supplierSide && s == 'CONFIRMED') (status: 'PROCESSING', label: 'Start preparing it', confirm: null, danger: false),
      if (_supplierSide && s == 'PROCESSING') (status: 'SHIPPED', label: 'Mark as sent', confirm: null, danger: false),
      if (!_supplierSide && s == 'DRAFT') (status: 'PENDING', label: 'Send to the supplier', confirm: null, danger: false),
      if (!_supplierSide && s == 'DELIVERED') (status: 'RETURNED', label: 'Return the order', confirm: 'Return this order to the supplier?', danger: true),
      if (const ['DRAFT', 'PENDING', 'CONFIRMED'].contains(s)) (status: 'CANCELLED', label: 'Cancel the order', confirm: 'Cancel this order?', danger: true),
    ];
  }

  bool get _canReceive => !_readOnly && !_supplierSide && const ['SHIPPED', 'DELIVERED'].contains(order.status);

  Future<void> _run(Future<MaterialOrder> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await call();
      if (!mounted) return;
      setState(() => order = updated);
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'The order could not be updated.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String question) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Not now')),
          TextButton(key: const Key('confirm-yes'), onPressed: () => Navigator.pop(dialog, true), child: const Text('Yes')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _take(_Step step) async {
    if (step.confirm != null && !await _confirm(step.confirm!)) return;
    await _run(() => ref.read(constructionServiceProvider).setMaterialOrderStatus(order.id, step.status));
  }

  Future<void> _deliver() async {
    final now = DateTime.now();
    final day = await showDatePicker(context: context, initialDate: now, firstDate: DateTime(now.year - 1), lastDate: now, helpText: 'Delivered on');
    if (day == null) return;
    await _run(() => ref.read(constructionServiceProvider).deliverMaterialOrder(order.id, day));
  }

  Future<void> _receive(MaterialOrderItem item) async {
    final field = TextEditingController(text: marketMoneyQty(item.receivedQuantity ?? item.quantity));
    final typed = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(item.title),
        content: TextField(
          key: const Key('receive-qty'),
          controller: field,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: orderField('Quantity received'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          TextButton(key: const Key('receive-save'), onPressed: () => Navigator.pop(dialog, field.text), child: const Text('Record')),
        ],
      ),
    );
    if (typed == null) return;
    final qty = double.tryParse(typed.replaceAll(',', '').trim());
    if (qty == null || qty < 0 || qty > item.quantity) {
      setState(() => _error = 'Enter how many arrived: no more than were ordered.');
      return;
    }
    await _run(() => ref.read(constructionServiceProvider).receiveMaterialOrderItem(order.id, item.id!, qty));
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Material order'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(o.orderNumber, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            const SizedBox(width: 8),
            ConstructionStatusChip(o.status),
          ]),
          const SizedBox(height: 12),
          FactRows({
            'Supplier': o.supplierName ?? '—',
            'Project': o.projectName ?? 'General order',
            'Ordered': o.orderDate == null ? '—' : shortDay(o.orderDate!),
            'Expected delivery': o.expectedDeliveryDate == null ? '—' : shortDay(o.expectedDeliveryDate!),
            if (o.actualDeliveryDate != null) 'Delivered': shortDay(o.actualDeliveryDate!),
            if (o.deliveryAddress != null) 'Deliver to': o.deliveryAddress!,
          }),
          SectionTitle('Items (${o.items.length})'),
          for (final i in o.items)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: workspaceCard(),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                    Text(
                      [
                        '${marketMoneyQty(i.quantity)}${i.unit == null ? '' : ' ${i.unit}'}',
                        if (i.unitPrice != null) '× ${orderMoney(i.unitPrice!, o.currency)}',
                        if (i.receivedQuantity != null && i.receivedQuantity! > 0) '${marketMoneyQty(i.receivedQuantity!)} received',
                      ].join(' '),
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ]),
                ),
                if (i.totalPrice != null) Text(orderMoney(i.totalPrice!, o.currency), style: const TextStyle(fontWeight: FontWeight.w700)),
                if (_canReceive && i.id != null)
                  IconButton(
                    key: Key('receive-${i.id}'),
                    tooltip: 'Record what arrived',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.packageCheck, size: 20, color: AppTheme.primaryColor),
                    onPressed: _busy ? null : () => _receive(i),
                  ),
              ]),
            ),
          const SizedBox(height: 8),
          FactRows({
            if (o.subtotal != null) 'Subtotal': orderMoney(o.subtotal!, o.currency),
            if (o.taxAmount != null) 'Tax': orderMoney(o.taxAmount!, o.currency),
            if (o.shippingCost != null) 'Shipping': orderMoney(o.shippingCost!, o.currency),
            'Total': orderMoney(o.totalAmount, o.currency),
          }),
          if (o.notes != null) ...[
            const SectionTitle('Notes'),
            Text(o.notes!, style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
          ],
          if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
          if (!_readOnly && o.status == 'SHIPPED') ...[
            const SizedBox(height: 16),
            PrimaryAction(key: const Key('order-delivered'), label: 'Mark as delivered', icon: LucideIcons.packageCheck, loading: _busy, onPressed: _busy ? null : _deliver),
          ],
          for (final step in _steps) ...[
            const SizedBox(height: 10),
            step.danger
                ? SecondaryAction(key: Key('order-step-${step.status}'), label: step.label, danger: true, onPressed: _busy ? null : () => _take(step))
                : PrimaryAction(key: Key('order-step-${step.status}'), label: step.label, loading: _busy, onPressed: _busy ? null : () => _take(step)),
          ],
        ],
      ),
    );
  }
}
