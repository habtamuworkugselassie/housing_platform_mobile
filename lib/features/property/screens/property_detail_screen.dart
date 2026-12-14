import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/building_model.dart';
import '../../../core/models/property_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/property_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/enquiry_sheet.dart';
import '../../../core/widgets/property_image.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../marketplace/screens/organization_detail_screen.dart';
import '../../purchase/screens/purchase_order_screen.dart';
import 'building_detail_screen.dart';

/// A property, as a visitor sees it: pictures, price, facts, where it is, the banks' financing
/// offers, the company behind it and reviews. The visitor's actions are an enquiry, a call and a
/// purchase order.
class PropertyDetailScreen extends ConsumerStatefulWidget {
  /// The list's copy, shown at once; the full record replaces it when it arrives.
  final PropertyModel property;

  const PropertyDetailScreen({Key? key, required this.property}) : super(key: key);

  @override
  ConsumerState<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends ConsumerState<PropertyDetailScreen> {
  late PropertyModel property = widget.property;
  List<FinancingOffer> _offers = const [];
  int _image = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Both are extras: a failure leaves the list's copy on screen and the offers section out.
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
  }

  String get _webUrl => '${ApiConfig.baseOrigin}/properties/${property.id}';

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
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _gallery(),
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
          tooltip: tooltip,
          icon: Icon(icon, color: AppTheme.textPrimary, size: 20),
          onPressed: onPressed,
        ),
      ),
    );
  }

  Widget _gallery() {
    final urls = property.imageUrls;
    return SizedBox(
      height: 320,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (urls.length <= 1)
            PropertyImage(imageUrl: property.imageUrl, propertyType: property.type, height: 320, width: double.infinity)
          else
            PageView.builder(
              key: const Key('property-gallery'),
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _image = i),
              itemBuilder: (_, i) =>
                  PropertyImage(imageUrl: urls[i], propertyType: property.type, height: 320, width: double.infinity),
            ),
          Positioned(
            left: 16,
            bottom: 16,
            child: Wrap(spacing: 6, children: [
              TagChip(enumLabel(property.type), background: AppTheme.primaryColor, foreground: Colors.white),
              if (categoryLabel(property.category) != null) TagChip(categoryLabel(property.category)!),
              if (property.status.toUpperCase() != 'AVAILABLE')
                TagChip(enumLabel(property.status), background: const Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
            ]),
          ),
          if (urls.length > 1)
            Positioned(
              right: 16,
              bottom: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(999)),
                child: Text('${_image + 1} / ${urls.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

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
      if (property.address.isNotEmpty) 'Address': property.address,
    };
    return [
      Text(property.title,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, height: 1.2)),
      const SizedBox(height: 6),
      Text(property.priceLabel,
          key: const Key('property-price'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
      if (property.priceETB > 0 && property.priceUSD > 0)
        Text('USD ${property.priceUSD.toStringAsFixed(0)}', style: const TextStyle(color: AppTheme.textSecondary)),
      if (property.location.isNotEmpty) ...[
        const SizedBox(height: 8),
        Row(children: [
          const Icon(LucideIcons.mapPin, size: 16, color: AppTheme.textSecondary),
          const SizedBox(width: 6),
          Expanded(child: Text(property.location, style: const TextStyle(color: AppTheme.textSecondary))),
        ]),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          _spec(LucideIcons.bed, '${property.bedrooms} beds'),
          const SizedBox(width: 8),
          _spec(LucideIcons.bath, '${property.bathrooms} baths'),
          const SizedBox(width: 8),
          _spec(LucideIcons.maximize, '${property.area.toStringAsFixed(property.area % 1 == 0 ? 0 : 1)} m²'),
        ],
      ),
      if (property.buildingId != null && property.buildingId!.isNotEmpty) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('property-building'),
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => BuildingDetailScreen(buildingId: property.buildingId!))),
          icon: const Icon(LucideIcons.building2, size: 16),
          label: Text('Part of ${property.buildingName ?? 'a building'}'),
        ),
      ],
      if (property.description.trim().isNotEmpty) ...[
        const SectionTitle('Description'),
        Text(property.description, style: const TextStyle(color: AppTheme.textPrimary, height: 1.5)),
      ],
      const SectionTitle('Details'),
      FactRows(details),
      if (_offers.isNotEmpty) ...[
        const SectionTitle('Financing offers'),
        FinancingOffersList(_offers),
      ],
      if (property.latitude != null && property.longitude != null) ...[
        const SectionTitle('Location'),
        LocationMap(latitude: property.latitude!, longitude: property.longitude!),
      ],
      const SectionTitle('Listed by'),
      _companyCard(context),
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
    ];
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
                tooltip: 'Call',
                icon: const Icon(LucideIcons.phoneCall, color: AppTheme.success, size: 20),
                onPressed: () => callNumber(property.agent.phone),
              )
            : const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('property-enquire'),
                onPressed: () => showEnquirySheet(context, subject: property.title, propertyId: property.id),
                icon: const Icon(LucideIcons.messageCircle, size: 16),
                label: const Text('Enquire'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                key: const Key('place-purchase-order'),
                onPressed: property.canPlacePurchaseOrder
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => PurchaseOrderScreen(property: property)),
                        )
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: AppTheme.primaryColorDark,
                ),
                child: FittedBox(child: Text(property.canPlacePurchaseOrder ? 'Place purchase order' : 'Not available')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
