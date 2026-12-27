import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';
import 'package:housing_platform_mobile/core/services/report_service.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/action_buttons.dart';
import '../../../core/models/building_model.dart';
import '../../../core/models/property_model.dart';
import '../../../core/models/property_tour_model.dart';
import '../../../core/models/property_workspace_model.dart' show propertyTypeLabels;
import '../../../core/network/api_config.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/property_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/photo_viewer.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/enquiry_sheet.dart';
import '../../../core/widgets/property_image.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../marketplace/screens/organization_detail_screen.dart';
import '../../marketplace/widgets/property_card.dart';
import '../widgets/mortgage_estimator.dart';
import '../../purchase/screens/purchase_order_screen.dart';
import '../../saved/save_button.dart';
import 'building_detail_screen.dart';
import '../../../core/widgets/sized_image.dart';

/// Opens the 360° tour page in the phone's in-app browser.
Future<bool> openTourInApp(Uri url) => launchUrl(url, mode: LaunchMode.inAppBrowserView);

/// A property, as a visitor sees it, laid out like the website's property page: a photo hero with
/// the company, title and place; the key facts; an overview with the specifications; the
/// gallery; the 360° virtual tour when there is one; amenities; location; the banks' financing
/// offers; the company behind it; reviews; and more from the same company. The visitor's actions
/// (an enquiry, a call, a purchase order) stay at the bottom of the screen.
class PropertyDetailScreen extends ConsumerStatefulWidget {
  /// The list's copy, shown at once; the full record replaces it when it arrives.
  final PropertyModel property;

  /// Opens a web address (the 360° tour); replaced in tests.
  final Future<bool> Function(Uri url)? openUrl;

  const PropertyDetailScreen({Key? key, required this.property, this.openUrl}) : super(key: key);

  @override
  ConsumerState<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends ConsumerState<PropertyDetailScreen> {
  late PropertyModel property = widget.property;
  List<FinancingOffer> _offers = const [];
  PropertyTour _tour = PropertyTour.empty;
  BuildingModel? _building;
  List<PropertyModel> _more = const [];
  int _image = 0;
  String? _tourError;
  final _page = PageController();
  final _scroll = ScrollController();
  final _overviewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _page.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// All extras: a failure leaves the list's copy on screen and that section out.
  Future<void> _refresh() async {
    final service = ref.read(propertyServiceProvider);
    try {
      final fresh = await service.getPropertyById(property.id);
      if (mounted) setState(() => property = fresh);
    } catch (_) {}
    try {
      final offers = await service.getFinancingOffers(property.id);
      if (mounted) setState(() => _offers = offers);
    } catch (_) {}
    if (property.hasVirtualTour) {
      try {
        final tour = await service.getTour(property.id);
        if (mounted) setState(() => _tour = tour);
      } catch (_) {}
    }
    final buildingId = property.buildingId;
    if (buildingId != null && buildingId.isNotEmpty) {
      try {
        final building = await service.getBuilding(buildingId);
        if (mounted) setState(() => _building = building);
      } catch (_) {}
    }
    final companyId = property.realEstateCompanyId;
    if (companyId != null && companyId.isNotEmpty) {
      try {
        final more = await service.getPropertiesByOrganization(companyId);
        if (mounted) setState(() => _more = more.where((p) => p.id != property.id).take(3).toList());
      } catch (_) {}
    }
  }

  String get _webUrl => '${ApiConfig.baseOrigin}/marketplace/properties/${property.id}';

  Future<void> _openTour() async {
    setState(() => _tourError = null);
    var opened = false;
    try {
      opened = await (widget.openUrl ?? openTourInApp)(Uri.parse(property.tourUrl));
    } catch (_) {}
    if (!opened && mounted) setState(() => _tourError = _tourFailed);
  }

  static String get _tourFailed => 'Could not open the 360° tour. Please try again.';

  void _seeDetails() {
    final target = _overviewKey.currentContext;
    if (target != null) Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: _roundButton(LucideIcons.arrowLeft, 'Back', () => Navigator.pop(context)),
        actions: [
          _roundButton(LucideIcons.share2, 'Share', () => Share.share('${property.title}\n$_webUrl')),
          _roundButton(
            LucideIcons.flag,
            'Report',
            () => showReportSheet(context, target: ReportTarget.property, targetId: property.id, title: property.title),
          ),
          Padding(padding: const EdgeInsets.all(8), child: SaveButton(propertyId: property.id, onPhoto: true)),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: EdgeInsets.zero,
        children: [
          _hero(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _content(context)),
          ),
        ],
      ),
      bottomNavigationBar: _bottomBar(context),
    );
  }

  Widget _roundButton(IconData icon, String tooltip, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: IconButton(
          tooltip: trn(tooltip),
          icon: Icon(icon, color: AppTheme.textPrimary, size: 20),
          onPressed: onPressed,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- hero

  /// The big photo (swipe for more) with the company and area, the title, where it is, and the
  /// two calls to action.
  Widget _hero() {
    final urls = property.imageUrls;
    final eyebrow = [property.agent.organization, property.city].where((s) => s.trim().isNotEmpty).join(' · ');
    return SizedBox(
      height: 460,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (urls.length <= 1)
            PropertyImage(imageUrl: property.imageUrl, propertyType: property.type, height: 460, width: double.infinity)
          else
            PageView.builder(
              key: const Key('property-gallery'),
              controller: _page,
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _image = i),
              itemBuilder: (_, i) => GestureDetector(
                key: Key('property-photo-$i'),
                onTap: () => showPhotoViewer(context, urls, start: i, title: property.title),
                child: PropertyImage(imageUrl: urls[i], propertyType: property.type, height: 460, width: double.infinity),
              ),
            ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.35, 1],
                  colors: [Colors.transparent, Color(0xE61E1035)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: eyebrow.isEmpty ? const SizedBox.shrink() : EyebrowPill(eyebrow, solid: true, onDark: true),
                    ),
                  ),
                  if (urls.length > 1) ...[
                    const SizedBox(width: 8),
                    Container(
                      key: const Key('property-photo-count'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(999)),
                      child: Text('${_image + 1} / ${urls.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ),
                  ],
                ]),
                const SizedBox(height: 12),
                Text(property.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15)),
                if (property.location.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    const Icon(LucideIcons.mapPin, size: 15, color: AppTheme.goldBright),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(property.location,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14)),
                    ),
                  ]),
                ],
                if (property.updatedAt != null) ...[
                  const SizedBox(height: 4),
                  Text('${tr('Updated')} ${_shortDate(property.updatedAt!)}',
                      key: const Key('property-updated'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  TagChip(enumLabel(property.type), background: AppTheme.primaryColor, foreground: Colors.white),
                  if (categoryLabel(property.category) != null) TagChip(categoryLabel(property.category)!),
                  if (property.status.toUpperCase() != 'AVAILABLE')
                    TagChip(enumLabel(property.status), background: const Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
                  if (property.realEstateCompanySample)
                    const TagChip('Sample', background: Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: SecondaryAction(
                      key: const Key('property-hero-details'),
                      label: 'See details',
                      icon: LucideIcons.arrowDown,
                      onPressed: _seeDetails,
                    ),
                  ),
                  if (property.hasVirtualTour) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryAction(
                        key: const Key('property-hero-tour'),
                        label: '360° tour',
                        icon: LucideIcons.rotate3d,
                        onPressed: _openTour,
                      ),
                    ),
                  ],
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- body

  List<Widget> _content(BuildContext context) {
    final details = <String, String>{
      if (categoryLabel(property.category) != null) 'Offer': categoryLabel(property.category)!,
      'Type': enumLabel(property.type),
      if (property.constructionStatus != null) 'Construction': enumLabel(property.constructionStatus),
      if (property.constructionPercentage != null) 'Progress': '${property.constructionPercentage}%',
      if (property.floorNumber != null)
        'Floor': property.totalFloors == null ? '${property.floorNumber}' : '${property.floorNumber} of ${property.totalFloors}',
      if (property.unitNumber != null && property.unitNumber!.isNotEmpty) 'Unit': property.unitNumber!,
      'Furnished': property.fullyFurnished ? 'Yes' : 'No',
    };
    final amenities = _amenities();
    return [
      _keyFacts(),
      Container(key: _overviewKey, child: const SectionTitle('Overview')),
      if (property.description.trim().isNotEmpty) ...[
        Text(property.description, style: const TextStyle(color: AppTheme.textPrimary, height: 1.55)),
        const SizedBox(height: 14),
      ],
      Row(
        children: [
          if (property.hasRooms) ...[
            _spec(LucideIcons.bed, '${property.bedrooms} beds'),
            const SizedBox(width: 8),
            _spec(LucideIcons.bath, '${property.bathrooms} baths'),
            const SizedBox(width: 8),
          ] else if (property.floorLabel != null) ...[
            _spec(LucideIcons.layers, property.floorLabel!),
            const SizedBox(width: 8),
          ],
          _spec(LucideIcons.maximize, '${_area()} m²'),
        ],
      ),
      if (property.buildingId != null && property.buildingId!.isNotEmpty) ...[
        const SizedBox(height: 12),
        SecondaryAction(
          key: const Key('property-building'),
          label: 'Part of ${property.buildingName ?? 'a building'}',
          icon: LucideIcons.building2,
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => BuildingDetailScreen(buildingId: property.buildingId!))),
        ),
      ],
      const SectionTitle('Details'),
      FactRows(details),
      if (property.imageUrls.length > 1) ...[
        const SectionTitle('Gallery'),
        _gallery(),
      ],
      if (property.hasVirtualTour) ...[
        const SizedBox(height: 24),
        _tourCard(),
      ],
      if (amenities.isNotEmpty) ...[
        const SectionTitle('Amenities'),
        _amenityTiles(amenities),
      ],
      if (_offers.isNotEmpty) ...[
        const SectionTitle('Financing offers'),
        FinancingOffersList(_offers),
        // A monthly estimate from the real offers — a sale only, never a rental.
        if ((property.category ?? '').toUpperCase() != 'FOR_RENTAL')
          MortgageEstimator(price: property.priceETB, offers: _offers),
      ],
      if (property.address.isNotEmpty || (property.latitude != null && property.longitude != null)) ...[
        const SectionTitle('Location'),
        if (property.address.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(LucideIcons.mapPin, size: 18, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(property.address,
                    key: const Key('property-address'),
                    style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, height: 1.4)),
              ),
            ]),
          ),
        if (property.latitude != null && property.longitude != null)
          LocationMap(latitude: property.latitude!, longitude: property.longitude!),
      ],
      const SectionTitle('Listed by'),
      _companyCard(context),
      if (whatsAppLink(property.realEstateCompanyPhone) != null ||
          telegramLink(property.realEstateCompanyTelegramUrl) != null) ...[
        const SizedBox(height: 10),
        ContactChatButtons(
          phone: property.realEstateCompanyPhone,
          telegramUrl: property.realEstateCompanyTelegramUrl,
        ),
      ],
      const SizedBox(height: 16),
      _closingPanel(context),
      const SectionTitle('Reviews'),
      ReviewsSection(
        load: () => ref.read(propertyServiceProvider).getReviews(property.id),
        submit: (rating, comment) => ref.read(propertyServiceProvider).submitReview(
              property.id,
              rating,
              comment,
              userId: ref.read(authProvider).user?.userId,
            ),
      ),
      if (_more.isNotEmpty) ...[
        SectionTitle('More properties from ${property.agent.organization}'),
        for (final p in _more)
          PropertyCard(
            key: Key('property-more-${p.id}'),
            property: p,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailScreen(property: p))),
          ),
      ],
    ];
  }

  String _area() => property.area.toStringAsFixed(property.area % 1 == 0 ? 0 : 1);

  /// Four label and value pairs under the hero: price, bedrooms, size, and the tour (or bathrooms).
  Widget _keyFacts() {
    final hasPrice = property.priceETB > 0 || property.priceUSD > 0;
    return Container(
      key: const Key('property-key-facts'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: AppTheme.cardDecoration,
      child: Column(children: [
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _fact('Price',
                hasPrice ? property.priceLabel : 'Price on request',
                valueKey: const Key('property-price'),
                note: property.priceETB > 0 && property.priceUSD > 0 ? 'USD ${property.priceUSD.toStringAsFixed(0)}' : null),
            const VerticalDivider(width: 1, color: AppTheme.borderColor),
            // A shop or land: the floor instead of bedrooms.
            property.hasRooms ? _fact('Bedrooms', '${property.bedrooms}') : _fact('Floor', property.floorLabel ?? '—'),
          ]),
        ),
        const Divider(height: 1, indent: 14, endIndent: 14, color: AppTheme.borderColor),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _fact('Size', '${_area()} m²'),
            const VerticalDivider(width: 1, color: AppTheme.borderColor),
            property.hasVirtualTour
                ? _fact('Virtual tour', '360°', valueKey: const Key('property-fact-tour'))
                : property.hasRooms
                    ? _fact('Bathrooms', '${property.bathrooms}')
                    : _fact('Type', propertyTypeLabels[property.type.toUpperCase()] ?? property.type),
          ]),
        ),
      ]),
    );
  }

  Widget _fact(String label, String value, {Key? valueKey, String? note}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppTheme.textSecondary)),
          const SizedBox(height: 4),
          Text(value,
              key: valueKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
          if (note != null) Text(note, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
      ),
    );
  }

  Widget _spec(IconData icon, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppTheme.primaryColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  /// Every photo as a thumbnail; a tap shows it in the hero.
  Widget _gallery() {
    final urls = property.imageUrls;
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => GestureDetector(
          key: Key('property-thumb-$i'),
          onTap: () {
            _page.jumpToPage(i);
            setState(() => _image = i);
            _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
          },
          child: Container(
            width: 120,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: i == _image ? AppTheme.goldBright : AppTheme.borderColor, width: i == _image ? 2 : 1),
            ),
            child: PropertyImage(imageUrl: urls[i], propertyType: property.type, height: 92, width: 120),
          ),
        ),
      ),
    );
  }

  /// The 360° virtual tour: a poster with the button that opens the tour in the in-app browser,
  /// and the rooms it holds.
  Widget _tourCard() {
    final poster = _tour.scenes.isNotEmpty ? _tour.scenes.first.fullImageUrl : null;
    return BrandPanel(
      key: const Key('property-tour'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowPill('360° virtual tour', onDark: true),
          const SizedBox(height: 12),
          const Text('Walk through it from your phone',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
          const SizedBox(height: 6),
          Text('Look around every room before you visit.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), height: 1.4)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 170,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                poster != null
                    ? netImage(poster,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            PropertyImage(imageUrl: property.imageUrl, propertyType: property.type, height: 170, width: double.infinity))
                    : PropertyImage(imageUrl: property.imageUrl, propertyType: property.type, height: 170, width: double.infinity),
                Container(color: Colors.black.withValues(alpha: 0.35)),
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.18),
                      border: Border.all(color: AppTheme.goldBright, width: 2),
                    ),
                    child: const Icon(LucideIcons.rotate3d, color: Colors.white, size: 30),
                  ),
                ),
                const Positioned(
                  left: 12,
                  bottom: 10,
                  child: Row(children: [
                    Icon(LucideIcons.move, size: 14, color: Colors.white),
                    SizedBox(width: 6),
                    Text('Drag to look around', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),
                Positioned.fill(
                  child: Material(color: Colors.transparent, child: InkWell(key: const Key('property-tour-poster'), onTap: _openTour)),
                ),
              ]),
            ),
          ),
          if (_tour.scenes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in _tour.scenes.take(8))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                  child: Text(s.title, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          PrimaryAction(key: const Key('property-tour-start'), label: 'Start 360° tour', icon: LucideIcons.rotate3d, onPressed: _openTour),
          if (_tourError != null) ...[
            const SizedBox(height: 10),
            Text(_tourError!, key: const Key('property-tour-error'), style: const TextStyle(color: AppTheme.goldBright, fontSize: 13)),
          ],
        ],
      ),
    );
  }

  /// What the property comes with: the building's amenities and, when it is, "Fully furnished".
  List<String> _amenities() {
    final out = <String>[];
    if (property.fullyFurnished) out.add('Fully furnished');
    final raw = _building?.amenities;
    if (raw != null) {
      for (final part in raw.split(RegExp(r'[,;\n•]'))) {
        final a = part.trim();
        if (a.isNotEmpty && !out.any((o) => o.toLowerCase() == a.toLowerCase())) out.add(a);
      }
    }
    return out;
  }

  static IconData _amenityIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('furnish')) return LucideIcons.sofa;
    if (n.contains('park') || n.contains('garage')) return LucideIcons.car;
    if (n.contains('gym') || n.contains('fitness')) return LucideIcons.dumbbell;
    if (n.contains('secur') || n.contains('guard') || n.contains('cctv')) return LucideIcons.shield;
    if (n.contains('garden') || n.contains('green')) return LucideIcons.trees;
    if (n.contains('wifi') || n.contains('internet')) return LucideIcons.wifi;
    if (n.contains('elevator') || n.contains('lift')) return LucideIcons.arrowUpDown;
    if (n.contains('generator') || n.contains('power')) return LucideIcons.zap;
    if (n.contains('water')) return LucideIcons.droplets;
    if (n.contains('pool')) return LucideIcons.waves;
    if (n.contains('play') || n.contains('child') || n.contains('kid')) return LucideIcons.baby;
    if (n.contains('shop') || n.contains('store') || n.contains('market')) return LucideIcons.store;
    return LucideIcons.circleCheck;
  }

  Widget _amenityTiles(List<String> amenities) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = (constraints.maxWidth - 10) / 2;
      return Wrap(
        key: const Key('property-amenities'),
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final a in amenities)
            Container(
              width: width,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(10)),
                  child: Icon(_amenityIcon(a), size: 16, color: AppTheme.primaryColorDark),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(a,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                ),
              ]),
            ),
        ],
      );
    });
  }

  Widget _companyCard(BuildContext context) {
    final companyId = property.realEstateCompanyId;
    return Material(
      color: AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const Key('property-company'),
        onTap: companyId == null || companyId.isEmpty
            ? null
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: companyId))),
        leading: CompanyLogo(name: property.agent.organization, size: 44),
        title: Row(
          children: [
            Flexible(
              child: Text(property.agent.organization,
                  style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
            ),
            if (property.showVerificationBadge) ...[
              const SizedBox(width: 4),
              const Icon(LucideIcons.badgeCheck, size: 16, color: AppTheme.verifiedBadgeBlue),
            ],
          ],
        ),
        subtitle: property.verificationBadgeLabel == null ? null : Text(property.verificationBadgeLabel!),
        trailing: property.hasPhone
            ? IconButton(
                key: const Key('property-call'),
                tooltip: trn('Call'),
                icon: const Icon(LucideIcons.phoneCall, color: AppTheme.success, size: 20),
                onPressed: () => callNumber(property.agent.phone),
              )
            : const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
      ),
    );
  }

  /// The call to action before the reviews: ask the company, or place a purchase order.
  Widget _closingPanel(BuildContext context) {
    return BrandPanel(
      key: const Key('property-closing'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Interested in this property?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
          const SizedBox(height: 6),
          Text(
            property.canPlacePurchaseOrder
                ? 'Ask the company a question, arrange a visit, or place a purchase order.'
                : 'Ask the company a question or arrange a visit.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), height: 1.4),
          ),
          const SizedBox(height: 14),
          PrimaryAction(
            key: const Key('property-closing-enquire'),
            label: 'Ask a question',
            icon: LucideIcons.messageCircle,
            onPressed: () => showEnquirySheet(context, subject: property.title, propertyId: property.id),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    // Contacting the seller is the main action; placing a purchase order is secondary.
    return BottomActionBar(children: [
      SecondaryAction(
        key: const Key('place-purchase-order'),
        label: property.canPlacePurchaseOrder ? 'Purchase order' : 'Not available',
        icon: property.canPlacePurchaseOrder ? LucideIcons.fileSignature : null,
        onPressed: property.canPlacePurchaseOrder
            // An order placed there can take the property off the market: read it again on the way back.
            ? () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PurchaseOrderScreen(property: property)));
                if (mounted) _refresh();
              }
            : null,
      ),
      PrimaryAction(
        key: const Key('property-enquire'),
        label: 'Contact seller',
        icon: LucideIcons.messageCircle,
        onPressed: () => showEnquirySheet(context, subject: property.title, propertyId: property.id),
      ),
    ]);
  }
}

/// A listing date as "6 Dec 2026", matching how the app shows dates elsewhere. The month codes are
/// English, as on the other screens (tenders, reservations, workspace).
String _shortDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final local = d.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
