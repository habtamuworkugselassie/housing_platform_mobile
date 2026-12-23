import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import 'compare_tray.dart';
import '../../../core/widgets/sized_image.dart';

/// A product or service in a list: picture, price, title, the facts a buyer compares, and the seller.
class MarketListingCard extends StatelessWidget {
  final MarketListing listing;
  final VoidCallback onTap;

  /// Offers the "Compare" tick, on the browse lists.
  final bool compare;
  const MarketListingCard({super.key, required this.listing, required this.onTap, this.compare = false});

  @override
  Widget build(BuildContext context) {
    final image = mediaUrl(listing.primaryImage);
    final inStock = listing.inStock;
    return Material(
      color: AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: image == null
                      ? const ListingImagePlaceholder()
                      : netImage(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ListingImagePlaceholder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      TagChip(listing.isProduct ? 'Product' : 'Service'),
                      if (listing.featured)
                        const TagChip('Featured', background: AppTheme.goldLight, foreground: AppTheme.goldText),
                      if (listing.sample) const TagChip('Sample', background: Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      listing.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppTheme.textPrimary, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listing.priceLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: listing.hasPrice ? AppTheme.primaryColorDark : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (listing.categoryName.isNotEmpty) tr(listing.categoryName),
                        if (listing.brand != null) listing.brand!,
                        if (inStock != null) tr(inStock ? 'In stock' : 'Out of stock'),
                        if (listing.leadTimeDays != null) '${listing.leadTimeDays} day lead time',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            listing.seller.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                          ),
                        ),
                        if (listing.seller.verified) ...[
                          const SizedBox(width: 4),
                          const Icon(LucideIcons.badgeCheck, size: 14, color: AppTheme.verifiedBadgeBlue),
                        ],
                        if (listing.ratingCount > 0 && listing.ratingAvg != null) ...[
                          const SizedBox(width: 8),
                          const Icon(LucideIcons.star, size: 12, color: AppTheme.gold),
                          const SizedBox(width: 2),
                          Text('${listing.ratingAvg!.toStringAsFixed(1)} (${listing.ratingCount})',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                        ],
                      ],
                    ),
                    if (compare) CompareToggle(listing: listing),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ListingImagePlaceholder extends StatelessWidget {
  const ListingImagePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.violet50,
      alignment: Alignment.center,
      child: const Icon(LucideIcons.package, color: AppTheme.primaryColorLight, size: 28),
    );
  }
}
