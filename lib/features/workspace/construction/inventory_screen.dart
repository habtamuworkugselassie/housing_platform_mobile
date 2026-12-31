import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';

/// Material stock across the company's projects. Lines at or below their minimum are
/// highlighted; a line's quantity is adjusted in a sheet. Adding a new stock line is not offered
/// here yet.
class MaterialInventoryScreen extends ConsumerStatefulWidget {
  const MaterialInventoryScreen({super.key});

  @override
  ConsumerState<MaterialInventoryScreen> createState() => _MaterialInventoryScreenState();
}

class _MaterialInventoryScreenState extends ConsumerState<MaterialInventoryScreen> {
  List<InventoryItem>? _rows;
  String? _loadError;
  String? _notice;
  bool _lowOnly = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(constructionServiceProvider).inventory();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the inventory.'));
    }
  }

  Future<void> _adjust(InventoryItem item) async {
    final updated = await showModalBottomSheet<InventoryItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => AdjustStockSheet(
        item: item,
        submit: (change, reason) => ref.read(constructionServiceProvider).adjustInventory(item.id, change, reason: reason),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _rows = [
          for (final r in _rows!)
            r.id == item.id
                ? InventoryItem(
                    id: updated.id,
                    materialName: updated.materialName,
                    projectId: updated.projectId ?? r.projectId,
                    projectName: updated.projectName ?? r.projectName,
                    warehouseLocation: updated.warehouseLocation,
                    quantity: updated.quantity,
                    minimumStockLevel: updated.minimumStockLevel,
                    unitCost: updated.unitCost,
                    unit: updated.unit,
                    status: updated.status,
                    notes: updated.notes,
                  )
                : r,
        ];
        _notice = '${item.materialName} is now ${marketMoneyQty(updated.quantity)}${updated.unit == null ? '' : ' ${updated.unit}'}.';
      });
    }
  }

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final q = _search.text.trim().toLowerCase();
    final low = rows?.where((r) => r.lowStock).length ?? 0;
    final shown = [
      for (final r in rows ?? const <InventoryItem>[])
        if ((q.isEmpty || r.materialName.toLowerCase().contains(q)) && (!_lowOnly || r.lowStock)) r
    ];
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Inventory'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null && rows == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      BrowseSearchField(controller: _search, hint: 'Search materials'),
                      const SizedBox(height: 10),
                      if (low > 0)
                        AttentionRow(
                          key: const Key('inventory-low'),
                          icon: LucideIcons.triangleAlert,
                          warn: true,
                          label: _lowOnly ? 'Showing $low low-stock materials. Show all' : '$low materials at or below their minimum stock',
                          onTap: () => setState(() => _lowOnly = !_lowOnly),
                        ),
                      if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
                      if (shown.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 80),
                          child: EmptyView(icon: LucideIcons.boxes, message: 'No inventory found.'),
                        )
                      else
                        for (final r in shown) _row(r),
                    ],
                  ),
                ),
    );
  }

  Widget _row(InventoryItem r) {
    final unit = r.unit == null ? '' : ' ${r.unit}';
    return Container(
      key: Key('inventory-${r.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(highlighted: r.lowStock),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(r.materialName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            if (r.lowStock) const TagChip('Low stock', background: Color(0xFFFEF3C7), foreground: AppTheme.goldText),
          ]),
          if (r.location.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(r.location, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ],
          const SizedBox(height: 8),
          Text(
            [
              'On hand ${marketMoneyQty(r.quantity)}$unit',
              'Minimum ${marketMoneyQty(r.minimumStockLevel)}$unit',
              if (r.unitCost != null) '${orderMoney(r.unitCost!, 'ETB')} each',
            ].join(' · '),
            style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
          ),
          if (!_readOnly) ...[
            const SizedBox(height: 10),
            SecondaryAction(key: Key('inventory-adjust-${r.id}'), label: 'Adjust stock', icon: LucideIcons.arrowUpDown, onPressed: () => _adjust(r)),
          ],
        ],
      ),
    );
  }
}

enum _Adjust { add, remove, set }

/// Adds stock, takes stock out, or sets the count, with a reason. The server takes the change,
/// so "set to" sends the difference from what is on hand.
class AdjustStockSheet extends StatefulWidget {
  final InventoryItem item;
  final Future<InventoryItem> Function(double change, String reason) submit;
  const AdjustStockSheet({super.key, required this.item, required this.submit});

  @override
  State<AdjustStockSheet> createState() => _AdjustStockSheetState();
}

class _AdjustStockSheetState extends State<AdjustStockSheet> {
  _Adjust _kind = _Adjust.add;
  final _qty = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _qtyError;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = parseAmount(_qty.text);
    final have = widget.item.quantity;
    String? err;
    if (n == null || n < 0 || (_kind != _Adjust.set && n == 0)) {
      err = 'Enter a quantity above 0.';
    } else if (_kind == _Adjust.remove && n > have) {
      err = 'Only ${marketMoneyQty(have)} on hand.';
    }
    setState(() => _qtyError = err);
    if (err != null) return;
    final change = switch (_kind) { _Adjust.add => n!, _Adjust.remove => -n!, _Adjust.set => n! - have };
    if (change == 0) {
      setState(() => _qtyError = 'That is already the quantity on hand.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.submit(change, _reason.text.trim());
      if (mounted) Navigator.pop(context, updated);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not adjust the stock.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Adjust ${item.materialName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text('On hand: ${marketMoneyQty(item.quantity)}${item.unit == null ? '' : ' ${item.unit}'}',
              style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 12),
          PillChoices<_Adjust>(
            padding: EdgeInsets.zero,
            values: _Adjust.values,
            selected: _kind,
            label: (k) => switch (k) { _Adjust.add => 'Add', _Adjust.remove => 'Take out', _Adjust.set => 'Set to' },
            onSelected: (k) => setState(() => _kind = k),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('adjust-quantity'),
            controller: _qty,
            enabled: !_busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: orderField('Quantity *', error: _qtyError, suffix: item.unit),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('adjust-reason'),
            controller: _reason,
            enabled: !_busy,
            minLines: 1,
            maxLines: 3,
            decoration: orderField('Reason (optional)'),
          ),
          if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
          const SizedBox(height: 14),
          PrimaryAction(key: const Key('adjust-submit'), label: 'Save', loading: _busy, onPressed: _go),
        ]),
      ),
    );
  }
}
