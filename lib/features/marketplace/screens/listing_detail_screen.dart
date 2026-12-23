import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';
import 'package:housing_platform_mobile/core/services/report_service.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import '../../../core/widgets/action_buttons.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/compare_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/models/order_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/compare_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/enquiry_sheet.dart';
import '../../orders/screens/product_order_create_screen.dart';
import '../../orders/widgets/order_widgets.dart';
import '../../orders/widgets/quote_request_sheet.dart';
import '../widgets/compare_tray.dart';
import '../widgets/market_listing_card.dart';
import '../widgets/price_history_chart.dart';
import 'organization_detail_screen.dart';
import '../../../core/widgets/sized_image.dart';

/// A product or service: pictures, price, specifications, delivery terms and the seller.
/// The visitor's actions: order a fixed-price product, ask for a quote, or send an enquiry.
/// Ordering and quotes need an account, offered on the spot.
class ListingDetailScreen extends ConsumerStatefulWidget {
  final String slug;

  /// The list's copy, shown at once while the full record loads.
  final MarketListing? initial;
  const ListingDetailScreen({super.key, required this.slug, this.initial});

  @override
  ConsumerState<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  MarketListing? _listing;
  String? _error;
  int _image = 0;

  /// Recorded prices, oldest first; drawn once there are two.
  List<PricePoint> _prices = const [];
  bool _pricesAsked = false;

  @override
  void initState() {
    super.initState();
    _listing = widget.initial;
    if (_listing != null) _loadPrices(_listing!.id);
    _load();
  }

  /// The price history is an extra: when it cannot be read the page simply has no chart.
  Future<void> _loadPrices(String listingId) async {
    if (_pricesAsked || listingId.isEmpty) return;
    _pricesAsked = true;
    try {
      final prices = await ref.read(compareServiceProvider).priceHistory(listingId);
      if (mounted) setState(() => _prices = prices);
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final fresh = await ref.read(marketServiceProvider).listing(widget.slug);
      if (!mounted) return;
      setState(() => _listing = fresh);
      _loadPrices(fresh.id);
    } catch (_) {
      // The list's copy stays on screen when the refresh fails.
      if (mounted && _listing == null) setState(() => _error = 'Could not load this listing.');
    }
  }

  Future<void> _orderNow(MarketListing listing) async {
    if (!await ensureSignedIn(context, ref) || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductOrderCreateScreen(listing: listing)));
    // An order takes from the stock: the listing is read again on the way back.
    if (mounted) _load();
  }

  Future<void> _requestQuote(MarketListing listing) async {
    if (!await ensureSignedIn(context, ref) || !mounted) return;
    await showQuoteRequestSheet(context, listing);
  }

  String get _webUrl => '${ApiConfig.baseOrigin}/marketplace/listings/${widget.slug}';

  @override
  Widget build(BuildContext context) {
    final listing = _listing;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (listing != null)
            IconButton(
              tooltip: trn('Share'),
              icon: const Icon(LucideIcons.share2, size: 20),
              onPressed: () => Share.share('${listing.title}\n$_webUrl'),
            ),
          if (listing != null) ReportAction(target: ReportTarget.listing, targetId: listing.slug, title: listing.title),
        ],
      ),
      body: listing == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : _body(context, listing),
      bottomNavigationBar: listing == null
          ? null
          : Column(mainAxisSize: MainAxisSize.min, children: [
              const CompareTray(),
              BottomActionBar(children: [
              SecondaryAction(
                key: const Key('enquire-button'),
                label: 'Enquire',
                icon: LucideIcons.messageCircle,
                onPressed: () => showEnquirySheet(context, subject: listing.title, listingId: listing.id),
              ),
              canOrderNow(listing)
                  ? PrimaryAction(
                      key: const Key('order-now-button'),
                      label: 'Order now',
                      icon: LucideIcons.shoppingCart,
                      onPressed: () => _orderNow(listing),
                    )
                  : PrimaryAction(
                      key: const Key('quote-button'),
                      label: 'Request a quote',
                      icon: LucideIcons.fileText,
                      onPressed: () => _requestQuote(listing),
                    ),
              ]),
            ]),
    );
  }

  Widget _body(BuildContext context, MarketListing l) {
    final specs = l.readableAttributes;
    final delivery = <String, String>{
      if (l.deliveryAreas.isNotEmpty) 'Delivers to': l.deliveryAreas.join(', '),
      if (l.serviceArea != null) 'Service area': l.serviceArea!,
      if (l.leadTimeDays != null) 'Lead time': '${l.leadTimeDays} days',
      if (l.deliveryDays != null) 'Delivery': '${l.deliveryDays} days in transit',
      if (l.deliveryFee != null) 'Delivery fee': l.deliveryFee == 0 ? 'Free' : '${marketMoney(l.deliveryFee!)} ${l.currency}',
      if (l.minOrderQty != null) 'Minimum order': '${marketMoney(l.minOrderQty!)}${l.unit == null ? '' : ' ${l.unit}'}',
    };
    final service = <String, String>{
      if (l.professionalLicence != null) 'Licence': l.professionalLicence!,
      if (l.yearsExperience != null) 'Experience': '${l.yearsExperience} years',
    };
    final inStock = l.inStock;
    final compared = ref.watch(compareTrayProvider.select((t) => t.has(l.id)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        _gallery(l),
        const SizedBox(height: 16),
        Wrap(spacing: 6, runSpacing: 4, children: [
          TagChip(l.isProduct ? 'Product' : 'Service'),
          if (l.categoryName.isNotEmpty) TagChip(l.categoryName, background: const Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
          if (l.featured) const TagChip('Featured', background: AppTheme.goldLight, foreground: AppTheme.goldText),
          if (l.sample) const TagChip('Sample', background: Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
        ]),
        const SizedBox(height: 10),
        Text(l.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, height: 1.2)),
        if (l.brand != null) ...[
          const SizedBox(height: 4),
          Text(l.brand!, style: const TextStyle(color: AppTheme.textSecondary)),
        ],
        const SizedBox(height: 12),
        Text(
          l.priceLabel,
          key: const Key('listing-price'),
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: l.hasPrice ? AppTheme.primaryColorDark : AppTheme.textSecondary),
        ),
        if (l.priceUpToLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(l.priceUpToLabel!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          ),
        if (l.hasPrice || inStock != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                if (l.hasPrice) l.vatInclusive ? 'VAT included' : 'VAT not included',
                if (inStock != null) inStock ? 'In stock' : 'Out of stock',
              ].join(' · '),
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
          ),
        const SizedBox(height: 16),
        _seller(context, l.seller),
        const SizedBox(height: 12),
        SecondaryAction(
          key: const Key('compare-toggle'),
          label: compared ? 'Remove from compare' : 'Add to compare',
          icon: LucideIcons.gitCompare,
          onPressed: () => ref.read(compareTrayProvider.notifier).toggle(l),
        ),
        if (l.description != null) _section('Description', Text(l.description!, style: _bodyStyle)),
        if (l.scopeOfWork != null) _section('Scope of work', Text(l.scopeOfWork!, style: _bodyStyle)),
        if (l.deliverables != null) _section('Deliverables', Text(l.deliverables!, style: _bodyStyle)),
        if (specs.isNotEmpty) _section('Specifications', _facts(specs)),
        if (service.isNotEmpty) _section('About the provider', _facts(service)),
        if (delivery.isNotEmpty) _section(l.isProduct ? 'Delivery' : 'Coverage', _facts(delivery)),
        if (_prices.length >= 2) _section('Price history', PriceHistoryChart(points: _prices)),
        if (l.documents.isNotEmpty)
          _section(
            'Documents',
            Column(
              children: [
                for (final d in l.documents)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(LucideIcons.fileText, color: AppTheme.primaryColor),
                    title: Text(d.name),
                    trailing: const Icon(LucideIcons.externalLink, size: 16),
                    onTap: () => launchUrl(Uri.parse(mediaUrl(d.url) ?? d.url), mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
          ),
        // A product that can be ordered outright can still be quoted, e.g. for a large quantity.
        if (canOrderNow(l)) ...[
          const SizedBox(height: 16),
          SecondaryAction(
            key: const Key('quote-button'),
            label: 'Request a quote instead',
            icon: LucideIcons.fileText,
            onPressed: () => _requestQuote(l),
          ),
        ],
      ],
    );
  }

  static const _bodyStyle = TextStyle(color: AppTheme.textPrimary, height: 1.5);

  Widget _gallery(MarketListing l) {
    final urls = l.imageUrls.map(mediaUrl).whereType<String>().toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: urls.isEmpty
            ? const ListingImagePlaceholder()
            : Stack(
                children: [
                  PageView.builder(
                    itemCount: urls.length,
                    onPageChanged: (i) => setState(() => _image = i),
                    itemBuilder: (_, i) =>
                        netImage(urls[i], fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ListingImagePlaceholder()),
                  ),
                  if (urls.length > 1)
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(999)),
                        child: Text('${_image + 1} / ${urls.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _seller(BuildContext context, SellerSummary s) {
    return Material(
      color: AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const Key('seller-card'),
        onTap: s.id.isEmpty
            ? null
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: s.id))),
        leading: CompanyLogo(name: s.name, logoUrl: s.logoUrl, size: 44),
        title: Row(
          children: [
            Flexible(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
            if (s.verified) ...[
              const SizedBox(width: 4),
              const Icon(LucideIcons.badgeCheck, size: 16, color: AppTheme.verifiedBadgeBlue),
            ],
          ],
        ),
        subtitle: Text([organizationTypeLabel(s.type), if (s.city != null) s.city!].where((e) => e.isNotEmpty).join(' · ')),
        trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
      ),
    );
  }

  Widget _section(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _facts(Map<String, String> facts) => FactRows(facts);
}

/// Label and value pairs, one per row.
class FactRows extends StatelessWidget {
  final Map<String, String> facts;
  const FactRows(this.facts, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          for (final (i, e) in facts.entries.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : const Border(top: BorderSide(color: AppTheme.borderColor)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: Text(e.key, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13))),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 6,
                    child: Text(e.value,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
