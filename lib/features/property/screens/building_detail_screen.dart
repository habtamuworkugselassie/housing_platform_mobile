import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';
import 'package:housing_platform_mobile/core/services/report_service.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/building_model.dart';
import '../../../core/models/property_model.dart';
import '../../../core/providers/property_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/photo_viewer.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../marketplace/screens/organization_detail_screen.dart';
import '../../marketplace/widgets/property_card.dart';
import 'property_detail_screen.dart' show PropertyDetailScreen, openTourInApp;
import '../../../core/widgets/sized_image.dart';

/// A building: its facts, the banks' financing offers, where it is, and its units. A unit opens
/// as a property; the enquiry and the purchase order are made there.
class BuildingDetailScreen extends ConsumerStatefulWidget {
  final String buildingId;
  final BuildingModel? initial;

  /// Opens a link (tests replace the in-app browser).
  final Future<bool> Function(Uri url)? openUrl;
  const BuildingDetailScreen({super.key, required this.buildingId, this.initial, this.openUrl});

  @override
  ConsumerState<BuildingDetailScreen> createState() => _BuildingDetailScreenState();
}

class _BuildingDetailScreenState extends ConsumerState<BuildingDetailScreen> {
  late BuildingModel? _building = widget.initial;
  List<PropertyModel> _units = const [];
  List<FinancingOffer> _offers = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final service = ref.read(propertyServiceProvider);
    try {
      final building = await service.getBuilding(widget.buildingId);
      if (mounted) setState(() => _building = building);
    } catch (_) {
      if (mounted && _building == null) setState(() => _error = 'Could not load this building.');
      if (_building == null) return;
    }
    try {
      final units = await service.getBuildingUnits(widget.buildingId);
      if (mounted) setState(() => _units = units);
    } catch (_) {}
    try {
      final offers = await service.getBuildingFinancingOffers(widget.buildingId);
      if (mounted) setState(() => _offers = offers);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final b = _building;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [if (b != null) ReportAction(target: ReportTarget.building, targetId: b.id, title: b.name)],
      ),
      body: b == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : _body(context, b),
    );
  }

  String? _tourError;

  Future<void> _openTour(BuildingModel b) async {
    setState(() => _tourError = null);
    var opened = false;
    try {
      opened = await (widget.openUrl ?? openTourInApp)(Uri.parse(b.tourUrl));
    } catch (_) {}
    if (!opened && mounted) setState(() => _tourError = 'Could not open the 360° tour. Please try again.');
  }

  /// "Start 360° tour": opens the building's tour page in the in-app browser, as for a property.
  Widget _tourCard(BuildingModel b, List<String> photos) {
    return BrandPanel(
      key: const Key('building-tour'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowPill('360° virtual tour', onDark: true),
          const SizedBox(height: 12),
          const Text('Walk through it from your phone',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
          const SizedBox(height: 6),
          Text('Look around the building before you visit.', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), height: 1.4)),
          const SizedBox(height: 14),
          PrimaryAction(key: const Key('building-tour-start'), label: 'Start 360° tour', icon: LucideIcons.rotate3d, onPressed: () => _openTour(b)),
          if (_tourError != null) ...[
            const SizedBox(height: 10),
            Text(_tourError!, key: const Key('building-tour-error'), style: const TextStyle(color: AppTheme.goldBright, fontSize: 13)),
          ],
        ],
      ),
    );
  }

  Widget _body(BuildContext context, BuildingModel b) {
    final facts = <String, String>{
      if (categoryLabel(b.category) != null) 'Offer': categoryLabel(b.category)!,
      if (b.buildingType != null) 'Type': enumLabel(b.buildingType),
      if (b.totalFloors != null) 'Floors': '${b.totalFloors}',
      if (b.yearBuilt != null) 'Year built': '${b.yearBuilt}',
      if (b.constructionPercentage != null) 'Construction progress': '${b.constructionPercentage}%',
      'Furnished': b.fullyFurnished ? 'Yes' : 'No',
      if (b.amenities != null) 'Amenities': b.amenities!,
      if (b.facilities != null) 'Facilities': b.facilities!,
    };
    final photos = b.photoUrls;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (photos.isNotEmpty) ...[_BuildingPhotos(photos: photos), const SizedBox(height: 14)],
        Wrap(spacing: 6, children: [
          const TagChip('Building'),
          if (b.status != null) TagChip(enumLabel(b.status), background: const Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
        ]),
        const SizedBox(height: 10),
        Text(b.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, height: 1.2)),
        if (b.location.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(LucideIcons.mapPin, size: 16, color: AppTheme.textSecondary),
            const SizedBox(width: 6),
            Expanded(child: Text(b.location, style: const TextStyle(color: AppTheme.textSecondary))),
          ]),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            _stat('${b.totalUnits ?? _units.length}', 'Units'),
            const SizedBox(width: 8),
            _stat('${b.availableUnits ?? 0}', 'Available'),
            const SizedBox(width: 8),
            _stat('${b.occupiedUnits ?? 0}', 'Occupied'),
          ],
        ),
        if (b.hasVirtualTour) ...[
          const SizedBox(height: 16),
          _tourCard(b, photos),
        ],
        if (b.description != null) ...[
          const SectionTitle('About'),
          Text(b.description!, style: const TextStyle(color: AppTheme.textPrimary, height: 1.5)),
        ],
        const SectionTitle('Details'),
        FactRows(facts),
        if (b.realEstateCompanyName != null) ...[
          const SectionTitle('Developer'),
          Material(
            color: AppTheme.surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              side: const BorderSide(color: AppTheme.borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              onTap: b.realEstateCompanyId == null
                  ? null
                  : () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: b.realEstateCompanyId!))),
              leading: CompanyLogo(name: b.realEstateCompanyName!, size: 44),
              title: Row(children: [
                Flexible(
                    child: Text(b.realEstateCompanyName!,
                        style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                if (b.realEstateCompanyVerified) ...[
                  const SizedBox(width: 4),
                  const Icon(LucideIcons.badgeCheck, size: 16, color: AppTheme.verifiedBadgeBlue),
                ],
              ]),
              trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
            ),
          ),
        ],
        if (_offers.isNotEmpty) ...[
          const SectionTitle('Financing offers'),
          FinancingOffersList(_offers),
        ],
        if (b.latitude != null && b.longitude != null) ...[
          const SectionTitle('Location'),
          LocationMap(latitude: b.latitude!, longitude: b.longitude!),
        ],
        SectionTitle('Units (${_units.length})'),
        if (_units.isEmpty)
          const Text('No units are listed for this building yet.', style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final unit in _units)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PropertyCard(
                property: unit,
                isHorizontal: false,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailScreen(property: unit))),
              ),
            ),
      ],
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// A building in a company's list.
class BuildingCard extends StatelessWidget {
  final BuildingModel building;
  final VoidCallback onTap;
  const BuildingCard({super.key, required this.building, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: building.photoUrls.isEmpty
            ? Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: AppTheme.violet50, shape: BoxShape.circle),
                child: const Icon(LucideIcons.building2, color: AppTheme.primaryColorDark, size: 20),
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: netImage(building.photoUrls.first,
                    width: 56,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                        width: 56, height: 44, child: Icon(LucideIcons.building2, color: AppTheme.primaryColorDark, size: 20))),
              ),
        title: Text(building.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        subtitle: Text(
          [
            if (building.totalUnits != null) '${building.totalUnits} units',
            if (building.availableUnits != null) '${building.availableUnits} available',
            if (building.city != null) building.city!,
          ].join(' · '),
        ),
        trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
      ),
    );
  }
}

/// The building's photos, swiped through, with "2 / 4" in the corner.
class _BuildingPhotos extends StatefulWidget {
  final List<String> photos;
  const _BuildingPhotos({required this.photos});

  @override
  State<_BuildingPhotos> createState() => _BuildingPhotosState();
}

class _BuildingPhotosState extends State<_BuildingPhotos> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      key: const Key('building-photos'),
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: Stack(children: [
          PageView.builder(
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => GestureDetector(
              key: Key('building-photo-$i'),
              onTap: () => showPhotoViewer(context, widget.photos, start: i),
              child: Container(
                color: AppTheme.violet50,
                child: netImage(widget.photos[i],
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(child: Icon(LucideIcons.image, color: AppTheme.textMuted))),
              ),
            ),
          ),
          if (widget.photos.length > 1)
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                child: Text('${_page + 1} / ${widget.photos.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      ),
    );
  }
}
