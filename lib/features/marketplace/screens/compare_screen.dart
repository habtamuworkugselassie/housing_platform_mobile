import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/compare_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/compare_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../widgets/market_listing_card.dart';
import 'listing_detail_screen.dart';
import '../../../core/widgets/sized_image.dart';

/// Two to four listings of one category side by side: price per unit, lead time, stock,
/// delivery, the seller's rating and the category's specifications. The best value in a row,
/// as the server works it out, is highlighted.
class CompareScreen extends ConsumerStatefulWidget {
  final List<String> ids;
  const CompareScreen({super.key, required this.ids});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  static const _labelWidth = 104.0;
  static const _columnWidth = 152.0;
  static const _bestBackground = Color(0xFFD1FAE5);
  static const _bestText = Color(0xFF047857);

  late List<String> _ids = [...widget.ids];
  CompareResult? _result;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_ids.length < 2) {
      setState(() {
        _loading = false;
        _result = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(compareServiceProvider).compare(_ids);
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not load the comparison. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Takes a listing out of the comparison and out of the tray.
  void _remove(String id) {
    ref.read(compareTrayProvider.notifier).remove(id);
    setState(() => _ids = _ids.where((x) => x != id).toList());
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Compare listings'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (result != null)
            IconButton(
              tooltip: trn('Share'),
              icon: const Icon(LucideIcons.share2, size: 20),
              onPressed: () => Share.share('Compare listings\n${ApiConfig.baseOrigin}/marketplace/compare?ids=${_ids.join(',')}'),
            ),
        ],
      ),
      body: _ids.length < 2
          ? const EmptyView(icon: LucideIcons.gitCompare, message: 'Pick at least two listings to compare.')
          : _loading && result == null
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? LoadErrorView(message: _error, onRetry: _load)
                  : result == null
                      ? const SizedBox.shrink()
                      : _table(context, result),
    );
  }

  Widget _table(BuildContext context, CompareResult r) {
    final listings = r.listings;
    Widget row(String label, Widget Function(MarketListing) cell, {String? bestKey}) => _row(
          label,
          [for (final l in listings) (cell(l), bestKey != null && r.isBest(bestKey, l))],
        );
    Widget text(String value, {bool best = false}) =>
        Text(value, style: TextStyle(fontSize: 13, color: AppTheme.textPrimary, fontWeight: best ? FontWeight.w700 : FontWeight.w500));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Text(
          [if (r.categoryName.isNotEmpty) tr(r.categoryName), tr('Price per unit, delivery, lead time and specifications, side by side.')].join(' · '),
          style: const TextStyle(color: AppTheme.textSecondary, height: 1.35),
        ),
        const SizedBox(height: 12),
        Container(
          key: const Key('compare-table'),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            border: Border.all(color: AppTheme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row('', [for (final l in listings) (_header(context, l), false)], first: true),
                row(
                  'Price per unit',
                  (l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.priceOf(l), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                    if (r.normalisedPrice[l.id] != null)
                      Text(l.unit == null ? 'VAT included' : 'per ${l.unit}, VAT included', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    if (r.isBest('price', l))
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(LucideIcons.circleCheck, size: 13, color: _bestText),
                          SizedBox(width: 4),
                          Flexible(child: Text('Best value', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _bestText))),
                        ]),
                      ),
                  ]),
                  bestKey: 'price',
                ),
                row('Lead time', (l) => text(l.leadTimeDays == null ? '—' : '${l.leadTimeDays} days', best: r.isBest('leadTime', l)), bestKey: 'leadTime'),
                if (r.isProduct) row('Stock', (l) => text(l.stockQty == null ? '—' : marketMoney(l.stockQty!.roundToDouble()))),
                row('Delivery areas', (l) => text(l.deliveryAreas.isNotEmpty ? l.deliveryAreas.join(', ') : (l.serviceArea ?? '—'))),
                row(
                  'Seller rating',
                  (l) => text(
                    (l.seller.averageRating ?? 0) > 0 ? '★ ${l.seller.averageRating!.toStringAsFixed(1)} (${l.seller.reviewCount})' : '—',
                    best: r.isBest('rating', l),
                  ),
                  bestKey: 'rating',
                ),
                for (final a in r.comparable) row(a.label, (l) => text(a.valueOf(l), best: r.isBest(a.key, l)), bestKey: a.key),
                _row('', [
                  for (final l in listings)
                    (
                      SecondaryAction(
                        key: Key('compare-view-${l.id}'),
                        label: 'View',
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(slug: l.slug, initial: l))),
                      ),
                      false,
                    ),
                ]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One line of the table: the label, then a cell per listing. A best cell is tinted green.
  Widget _row(String label, List<(Widget, bool)> cells, {bool first = false}) {
    return Container(
      decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: AppTheme.borderColor))),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _labelWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
              ),
            ),
            for (final (child, best) in cells)
              Container(
                width: _columnWidth,
                color: best ? _bestBackground : null,
                padding: const EdgeInsets.all(12),
                child: child,
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, MarketListing l) {
    final image = mediaUrl(l.primaryImage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: image == null
                    ? const ListingImagePlaceholder()
                    : netImage(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ListingImagePlaceholder()),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: Material(
                color: Colors.white.withValues(alpha: 0.92),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key('compare-remove-${l.id}'),
                  onTap: () => _remove(l.id),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(LucideIcons.x, size: 16, color: AppTheme.textPrimary, semanticLabel: 'Remove'),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(l.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary, height: 1.25)),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(child: Text(l.seller.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary))),
            if (l.seller.verified) ...[
              const SizedBox(width: 4),
              const Icon(LucideIcons.badgeCheck, size: 13, color: AppTheme.verifiedBadgeBlue),
            ],
          ],
        ),
      ],
    );
  }
}
