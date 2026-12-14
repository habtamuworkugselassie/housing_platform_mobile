import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/page_model.dart';
import '../../../core/models/property_workspace_model.dart';
import '../../../core/models/purchase_model.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../../purchase/widgets/purchase_form_steps.dart' show money;
import '../../purchase/widgets/purchase_status_badge.dart';
import '../widgets/workspace_widgets.dart';
import 'received_purchase_order_detail_screen.dart';

const _pageSize = 50;

/// Purchase orders buyers placed on the company's properties, filtered as on the website
/// (needs review, in progress, awaiting payment, completed, closed, all), a page at a time.
/// An order opens on its own page with the seller's actions.
class ReceivedPurchaseOrdersScreen extends ConsumerStatefulWidget {
  const ReceivedPurchaseOrdersScreen({super.key});

  @override
  ConsumerState<ReceivedPurchaseOrdersScreen> createState() => _ReceivedPurchaseOrdersScreenState();
}

class _ReceivedPurchaseOrdersScreenState extends ConsumerState<ReceivedPurchaseOrdersScreen> {
  ReceivedOrderFilter _filter = ReceivedOrderFilter.all;
  PagedResponse<ReceivedPurchaseOrder>? _page;
  int _pageIndex = 0;
  int _pendingCount = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadPending();
  }

  Future<void> _load([int page = 0]) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await ref.read(sellerPurchaseServiceProvider).received(status: _filter.apiStatus, page: page, size: _pageSize);
      if (mounted) {
        setState(() {
          _page = p;
          _pageIndex = page;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load your purchase orders.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The "waiting for your review" figure; left at nought when it cannot be read, as on the website.
  Future<void> _loadPending() async {
    try {
      final n = await ref.read(sellerPurchaseServiceProvider).pendingReviewCount();
      if (mounted) setState(() => _pendingCount = n);
    } catch (_) {
      if (mounted) setState(() => _pendingCount = 0);
    }
  }

  Future<void> _refresh() async {
    await Future.wait([_load(_pageIndex), _loadPending()]);
  }

  Future<void> _open(ReceivedPurchaseOrder o) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ReceivedPurchaseOrderDetailScreen(orderId: o.id, initial: o)));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Purchase orders received'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Orders buyers placed on your listings. Accept to reserve the property, reject with a reason, and confirm payment to close the sale.',
                style: TextStyle(color: AppTheme.textSecondary, height: 1.35),
              ),
            ),
            if (_pendingCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TagChip('$_pendingCount waiting for your review',
                      key: const Key('po-pending-count'), background: const Color(0xFFFEF3C7), foreground: AppTheme.goldText),
                ),
              ),
            const SizedBox(height: 12),
            PillChoices<ReceivedOrderFilter>(
              values: ReceivedOrderFilter.values,
              selected: _filter,
              label: (f) => f.label,
              onSelected: (f) {
                setState(() => _filter = f);
                _load();
              },
            ),
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _list()),
          ],
        ),
      ),
    );
  }

  Widget _list() {
    if (_loading && _page == null) return const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()));
    if (_error != null && _page == null) return LoadErrorView(message: _error, onRetry: _load);
    final page = _page!;
    final rows = page.content.where((o) => _filter.matches(o.status)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyView(icon: LucideIcons.receipt, message: 'No purchase orders here yet.'),
          )
        else
          for (final o in rows) _row(o),
        if (page.totalPages > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(child: Text('Page ${page.number + 1} of ${page.totalPages}', style: const TextStyle(color: AppTheme.textSecondary))),
              SizedBox(
                width: 110,
                child: SecondaryAction(
                  key: const Key('po-prev'),
                  label: 'Previous',
                  onPressed: _loading || page.number == 0 ? null : () => _load(page.number - 1),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: SecondaryAction(
                  key: const Key('po-next'),
                  label: 'Next',
                  onPressed: _loading || page.last ? null : () => _load(page.number + 1),
                ),
              ),
            ]),
          ),
      ],
    );
  }

  Widget _row(ReceivedPurchaseOrder r) {
    final o = r.order;
    String line(List<String?> parts) => parts.whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    TextStyle label = const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.textSecondary);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(highlighted: o.status == 'PENDING_SELLER_REVIEW'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('po-${o.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () => _open(r),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text(o.orderNumber, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary))),
                  PurchaseStatusBadge(o.status),
                ]),
                const SizedBox(height: 4),
                Text(o.propertyTitle ?? 'Property', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.textPrimary)),
                Text(line([money(o.listedPrice, o.currency), o.propertyCity, r.unitNumber, PurchaseOrderLabels.purchaseType(o.purchaseType)]),
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                const SizedBox(height: 8),
                Text('BUYER', style: label),
                Text(line([r.buyerName ?? '—', o.contactPhone, o.contactEmail]), style: const TextStyle(color: AppTheme.textPrimary)),
                if (o.financing != null) ...[
                  const SizedBox(height: 6),
                  Text('FINANCING', style: label),
                  Text(line([
                    money(o.financing!.financedAmount, o.currency),
                    o.financing!.bankName,
                    PurchaseOrderLabels.financingStatus(o.financing!.financingStatus),
                  ])),
                ],
                if (o.deposit != null) ...[
                  const SizedBox(height: 6),
                  Text('RESERVATION DEPOSIT', style: label),
                  Text(line([money(o.deposit!.amount, o.deposit!.currency), PurchaseOrderLabels.depositStatus(o.deposit!.status)])),
                ],
                if (o.buyerMessage != null && o.buyerMessage!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('MESSAGE FROM THE BUYER', style: label),
                  Text(o.buyerMessage!, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.textSecondary)),
                ],
                const SizedBox(height: 8),
                Text(
                  line([
                    if (o.createdAt != null) 'Placed ${shortDay(o.createdAt!)}',
                    if (o.status == 'PENDING_SELLER_REVIEW' && o.expiresAt != null) 'Respond by ${shortDay(o.expiresAt!)}',
                  ]),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
