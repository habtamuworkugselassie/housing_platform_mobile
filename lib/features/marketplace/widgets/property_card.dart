import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import '../../../../core/models/property_model.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/property_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../saved/save_button.dart';

class PropertyCard extends StatelessWidget {
  final PropertyModel property;
  final bool isHorizontal;
  final VoidCallback onTap;

  const PropertyCard({
    Key? key,
    required this.property,
    this.isHorizontal = false,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (isHorizontal) {
      return _buildHorizontalCard(context);
    }
    return _buildVerticalCard(context);
  }

  Widget _buildHorizontalCard(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 280,
        margin: const EdgeInsets.only(right: 16, bottom: 8),
        clipBehavior: Clip.antiAlias,
        decoration: AppTheme.cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Header
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                  child: PropertyImage(
                    imageUrl: property.imageUrl,
                    propertyType: property.type,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: SaveButton(propertyId: property.id, onPhoto: true),
                ),
                if (property.hasVirtualTour)
                  const Positioned(bottom: 12, right: 12, child: TourBadge()),
                if (property.isFeatured)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.goldBright,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'FEATURED',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppTheme.brandDeep,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              fontSize: 10,
                            ),
                      ),
                    ),
                  ),
                if (property.showVerificationBadge && property.verificationBadgeLabel != null)
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.verifiedBadgeBlue,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(80),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.badgeCheck,
                              size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            property.verificationBadgeLabel!,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            // Content Body
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      property.priceLabel,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppTheme.primaryColorDark,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            property.title,
                            style: Theme.of(context).textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (property.showVerificationBadge && property.verificationBadgeLabel != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.verifiedBadgeBlue.withAlpha(
                                  ((0.2) * 255).toInt()),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: AppTheme.verifiedBadgeBlue.withAlpha(
                                      ((0.5) * 255).toInt())),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.badgeCheck,
                                    size: 12, color: AppTheme.verifiedBadgeBlue),
                                const SizedBox(width: 4),
                                Text(
                                  property.verificationBadgeLabel!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: AppTheme.verifiedBadgeBlue,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 11,
                                      ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    if (property.realEstateCompanyName != null &&
                        property.realEstateCompanyName!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          property.realEstateCompanyName!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    Row(
                      children: [
                        const Icon(LucideIcons.mapPin,
                            size: 14, color: AppTheme.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            property.location,
                            style: Theme.of(context).textTheme.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // A shop or land shows its floor, not rooms.
                        if (property.hasRooms) ...[
                          _buildSpec(context, LucideIcons.bed,
                              '${property.bedrooms} Beds'),
                          _buildSpec(context, LucideIcons.bath,
                              '${property.bathrooms} Baths'),
                        ] else if (property.floorLabel != null)
                          _buildSpec(context, LucideIcons.layers, property.floorLabel!),
                        _buildSpec(context, LucideIcons.maximize,
                            '${property.area} m²'),
                      ],
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerticalCard(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        clipBehavior: Clip.antiAlias,
        decoration: AppTheme.cardDecoration,
        child: Row(
          children: [
            // Image Left Side
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.horizontal(left: Radius.circular(AppTheme.radiusCard)),
                  child: PropertyImage(
                    imageUrl: property.imageUrl,
                    propertyType: property.type,
                    height: 120,
                    width: 120,
                    fit: BoxFit.cover,
                  ),
                ),
                if (property.hasVirtualTour) const Positioned(left: 8, bottom: 8, child: TourBadge()),
              ],
            ),
            // Content Right Side
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  property.title,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.2),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (property.showVerificationBadge && property.verificationBadgeLabel != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.verifiedBadgeBlue.withAlpha(
                                        ((0.2) * 255).toInt()),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: AppTheme.verifiedBadgeBlue.withAlpha(
                                            ((0.5) * 255).toInt())),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(LucideIcons.badgeCheck,
                                          size: 12, color: AppTheme.verifiedBadgeBlue),
                                      const SizedBox(width: 4),
                                      Text(
                                        property.verificationBadgeLabel!,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: AppTheme.verifiedBadgeBlue,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SaveButton(propertyId: property.id, size: 18),
                      ],
                    ),
                    if (property.realEstateCompanyName != null &&
                        property.realEstateCompanyName!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        property.realEstateCompanyName!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      property.location,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      property.priceLabel,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppTheme.primaryColorDark,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (property.hasRooms) ...[
                          _buildSpec(
                              context, LucideIcons.bed, '${property.bedrooms}',
                              isSmall: true),
                          const SizedBox(width: 12),
                          _buildSpec(
                              context, LucideIcons.bath, '${property.bathrooms}',
                              isSmall: true),
                          const SizedBox(width: 12),
                        ] else if (property.floorLabel != null) ...[
                          _buildSpec(context, LucideIcons.layers, property.floorLabel!, isSmall: true),
                          const SizedBox(width: 12),
                        ],
                        _buildSpec(context, LucideIcons.maximize,
                            '${property.area} m²',
                            isSmall: true),
                      ],
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpec(BuildContext context, IconData icon, String label,
      {bool isSmall = false}) {
    return Row(
      children: [
        Icon(icon, size: isSmall ? 14 : 16, color: AppTheme.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: isSmall ? 12 : 13,
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}

/// The small "360°" pill on a property's photo when it has a virtual tour.
class TourBadge extends StatelessWidget {
  const TourBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('tour-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.brandDeep.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.goldBright.withValues(alpha: 0.7)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.rotate3d, size: 12, color: AppTheme.goldBright),
          SizedBox(width: 4),
          Text('360°', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
