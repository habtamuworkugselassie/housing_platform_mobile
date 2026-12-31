import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/models/seller_model.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'seller_listing_form_screen.dart';
import '../../../core/widgets/sized_image.dart';

/// The company's products and services: counts, the return policy, and each listing with
/// publish, pause and archive. A listing opens in the form.
class SellerListingsScreen extends ConsumerStatefulWidget {
  const SellerListingsScreen({super.key});

  @override
  ConsumerState<SellerListingsScreen> createState() => _SellerListingsScreenState();
}

class _SellerListingsScreenState extends ConsumerState<SellerListingsScreen> {
  List<MarketListing>? _rows;
  String? _loadError;
  String? _error;
  String? _notice;
  String? _busyId;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(sellerServiceProvider).listings();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your listings.'));
    }
  }

  void _replace(MarketListing l) => setState(() => _rows = [for (final r in _rows!) r.id == l.id ? l : r]);

  Future<void> _change(MarketListing l, Future<MarketListing> Function() action, String Function(MarketListing) done, String fallback) async {
    setState(() {
      _busyId = l.id;
      _error = null;
      _notice = null;
    });
    try {
      final updated = await action();
      if (mounted) {
        _replace(updated);
        setState(() => _notice = done(updated));
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, fallback));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _archive(MarketListing l) async {
    final service = ref.read(sellerServiceProvider);
    final archived = await showActionSheet<bool>(
      context,
      title: 'Archive "${l.title}"?',
      help: 'It disappears from the marketplace.',
      submitLabel: 'Archive',
      danger: true,
      fallbackError: 'Could not archive the listing.',
      submit: (_) async {
        await service.archive(l.id);
        return true;
      },
    );
    if (archived == true && mounted) {
      setState(() {
        _rows = _rows!.where((r) => r.id != l.id).toList();
        _notice = 'Archived.';
        _error = null;
      });
    }
  }

  Future<void> _openForm([MarketListing? l]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SellerListingFormScreen(listingId: l?.id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My products and services'),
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

  Widget _body(List<MarketListing> rows) {
    final published = rows.where((r) => r.status == 'PUBLISHED').length;
    final review = rows.where((r) => r.status == 'PENDING_REVIEW').length;
    final views = rows.fold<int>(0, (a, r) => a + r.viewCount);
    final enquiries = rows.fold<int>(0, (a, r) => a + r.enquiryCount);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const Text(
          'Listings appear on the marketplace once published. Sponsored partners publish instantly; everyone else is reviewed by the admin team within a working day.',
          style: TextStyle(color: AppTheme.textSecondary, height: 1.35),
        ),
        const SizedBox(height: 12),
        if (!_readOnly) ...[
          PrimaryAction(key: const Key('listing-new'), label: 'New listing', icon: LucideIcons.plus, onPressed: () => _openForm()),
          const SizedBox(height: 12),
        ],
        const ReturnPolicyCard(),
        if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
        if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 32),
            child: EmptyView(
              icon: LucideIcons.packageOpen,
              message: 'No listings yet.\nAdd your first product or service to appear in the marketplace and in price comparisons.',
            ),
          )
        else ...[
          const SizedBox(height: 14),
          TileGrid(children: [
            KpiTile(label: 'Published', value: '$published'),
            KpiTile(label: 'In review', value: '$review'),
            KpiTile(label: 'Views', value: '$views'),
            KpiTile(label: 'Enquiries', value: '$enquiries'),
          ]),
          for (final l in rows) _row(l),
        ],
      ],
    );
  }

  Widget _row(MarketListing l) {
    final service = ref.read(sellerServiceProvider);
    final busy = _busyId == l.id;
    final status = l.status ?? 'DRAFT';
    final image = mediaUrl(l.primaryImage);
    return Container(
      key: Key('listing-${l.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: Key('listing-open-${l.id}'),
            onTap: () => _openForm(l),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 64,
                  height: 56,
                  color: AppTheme.violet50,
                  child: image == null
                      ? const Icon(LucideIcons.image, color: AppTheme.textMuted)
                      : netImage(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(LucideIcons.image, color: AppTheme.textMuted)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                  Text([l.categoryName, if (l.brand != null) l.brand!].join(' · '),
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(height: 2),
                  Text(l.priceLabel, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            ListingStatusChip(status),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${l.viewCount} views · ${l.enquiryCount} enquiries',
                  textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ),
          ]),
          if (!_readOnly) ...[
            const SizedBox(height: 4),
            Wrap(spacing: 4, children: [
              if (status == 'PUBLISHED' || status == 'PENDING_REVIEW')
                TextButton.icon(
                  key: Key('listing-pause-${l.id}'),
                  onPressed: busy ? null : () => _change(l, () => service.pause(l.id), (_) => 'Paused.', 'Could not pause the listing.'),
                  icon: const Icon(LucideIcons.pause, size: 16),
                  label: const Text('Pause'),
                )
              else if (status != 'ARCHIVED')
                TextButton.icon(
                  key: Key('listing-publish-${l.id}'),
                  onPressed: busy
                      ? null
                      : () => _change(
                            l,
                            () => service.publish(l.id),
                            (u) => u.status == 'PUBLISHED' ? 'Published. Your listing is live.' : 'Sent for review. It goes live once an admin approves it.',
                            'Could not publish the listing.',
                          ),
                  icon: const Icon(LucideIcons.send, size: 16),
                  label: const Text('Publish'),
                ),
              TextButton.icon(
                onPressed: busy ? null : () => _openForm(l),
                icon: const Icon(LucideIcons.pencil, size: 16),
                label: const Text('Edit'),
              ),
              if (status != 'ARCHIVED')
                TextButton.icon(
                key: Key('listing-archive-${l.id}'),
                style: TextButton.styleFrom(foregroundColor: AppTheme.error),
                onPressed: busy ? null : () => _archive(l),
                icon: const Icon(LucideIcons.archive, size: 16),
                label: const Text('Archive'),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// The seller's return policy as a line of text, with an Edit that opens the form in a sheet.
class ReturnPolicyCard extends ConsumerStatefulWidget {
  const ReturnPolicyCard({super.key});

  @override
  ConsumerState<ReturnPolicyCard> createState() => _ReturnPolicyCardState();
}

class _ReturnPolicyCardState extends ConsumerState<ReturnPolicyCard> {
  ReturnPolicy? _policy;
  String? _loadError;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await ref.read(sellerServiceProvider).returnPolicy();
      if (mounted) setState(() => _policy = p);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your return policy.'));
    }
  }

  Future<void> _edit() async {
    final saved = await showModalBottomSheet<ReturnPolicy>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => ReturnPolicyForm(initial: _policy ?? const ReturnPolicy()),
    );
    if (saved != null && mounted) setState(() => _policy = saved);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('return-policy'),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
              child: Text('Return policy', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            ),
            if (_policy != null && !_readOnly)
              TextButton(key: const Key('return-policy-edit'), onPressed: _edit, child: const Text('Edit')),
          ]),
          const Text('Shown on your product pages. Without a choice here, buyers are told returns are not accepted.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          if (_loadError != null)
            InlineError(_loadError!)
          else if (_policy == null)
            const LinearProgressIndicator()
          else ...[
            Text(_policy!.summary, key: const Key('return-policy-summary'), style: const TextStyle(fontWeight: FontWeight.w700)),
            if (_policy!.notes != null) Text(_policy!.notes!, style: const TextStyle(color: AppTheme.textSecondary)),
          ],
        ],
      ),
    );
  }
}

/// Edits the return policy; a failure stays in the sheet with what was chosen.
class ReturnPolicyForm extends ConsumerStatefulWidget {
  final ReturnPolicy initial;
  const ReturnPolicyForm({super.key, required this.initial});

  @override
  ConsumerState<ReturnPolicyForm> createState() => _ReturnPolicyFormState();
}

class _ReturnPolicyFormState extends ConsumerState<ReturnPolicyForm> {
  late String _type = widget.initial.type;
  late String _fees = widget.initial.fees ?? 'CUSTOMER_PAYS';
  late final _days = TextEditingController(text: widget.initial.windowDays?.toString() ?? '');
  late final _notes = TextEditingController(text: widget.initial.notes ?? '');
  bool _busy = false;
  String? _error;
  String? _daysError;

  @override
  void dispose() {
    _days.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final days = parseWhole(_days.text);
    if (_type == 'FINITE_WINDOW' && (days == null || days < 1 || days > 90)) {
      setState(() => _daysError = 'Enter 1 to 90 days.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _daysError = null;
    });
    try {
      final saved = await ref.read(sellerServiceProvider).saveReturnPolicy(ReturnPolicy(
            type: _type,
            windowDays: _type == 'FINITE_WINDOW' ? days : null,
            fees: _type == 'FINITE_WINDOW' ? _fees : null,
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          ));
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the return policy.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Return policy', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 12),
            ChoiceCard(
              key: const Key('returns-NOT_PERMITTED'),
              icon: LucideIcons.ban,
              title: 'No returns',
              subtitle: 'Buyers are told returns are not accepted.',
              selected: _type == 'NOT_PERMITTED',
              onTap: () => setState(() => _type = 'NOT_PERMITTED'),
            ),
            const SizedBox(height: 8),
            ChoiceCard(
              key: const Key('returns-FINITE_WINDOW'),
              icon: LucideIcons.undo2,
              title: 'Accept returns within a set time',
              subtitle: 'Delivered goods can be sent back within the days you choose.',
              selected: _type == 'FINITE_WINDOW',
              onTap: () => setState(() => _type = 'FINITE_WINDOW'),
            ),
            if (_type == 'FINITE_WINDOW') ...[
              const SectionTitle('Return window'),
              TextField(
                key: const Key('returns-days'),
                controller: _days,
                keyboardType: TextInputType.number,
                decoration: orderField('Days to return (1 to 90)', error: _daysError),
              ),
              const SizedBox(height: 12),
              PillChoices<String>(
                values: const ['CUSTOMER_PAYS', 'FREE'],
                selected: _fees,
                label: (v) => v == 'FREE' ? 'Free for the buyer' : 'Buyer pays return shipping',
                onSelected: (v) => setState(() => _fees = v),
                padding: EdgeInsets.zero,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: orderField('Conditions for buyers (optional)'),
            ),
            if (_error != null) ...[const SizedBox(height: 8), InlineError(_error!)],
            const SizedBox(height: 12),
            PrimaryAction(key: const Key('returns-save'), label: 'Save', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
