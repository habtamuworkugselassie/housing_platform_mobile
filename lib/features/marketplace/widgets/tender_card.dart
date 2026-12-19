import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';

/// Colours of a tender's status label.
(Color, Color) tenderStatusColors(String status) {
  switch (status) {
    case 'OPEN':
      return (const Color(0xFFD1FAE5), const Color(0xFF047857));
    case 'AWARDED':
      return (AppTheme.goldLight, AppTheme.goldText);
    case 'UNDER_EVALUATION':
      return (AppTheme.violet100, AppTheme.primaryColorDark);
    default:
      return (const Color(0xFFF3F4F6), AppTheme.textSecondary);
  }
}

class TenderCard extends StatelessWidget {
  final Tender tender;
  final VoidCallback onTap;
  const TenderCard({super.key, required this.tender, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tenderStatusColors(tender.status);
    final deadline = tender.deadlineLabel();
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
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(tender.reference, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                  const Spacer(),
                  if (tender.visibility == 'INVITED') ...[
                    const TagChip('Invited', background: Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
                    const SizedBox(width: 6),
                  ],
                  TagChip(tender.statusLabel, background: bg, foreground: fg),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tender.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, height: 1.25),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Flexible(
                    child: Text(tender.developer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                  ),
                  if (tender.developer.verified) ...[
                    const SizedBox(width: 4),
                    const Icon(LucideIcons.badgeCheck, size: 14, color: AppTheme.verifiedBadgeBlue),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [tr(tender.categoryName), tender.region ?? tender.siteLocation ?? ''].where((e) => e.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(LucideIcons.wallet, size: 14, color: AppTheme.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(tender.budgetLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textPrimary, fontWeight: FontWeight.w600)),
                  ),
                  if (deadline != null) ...[
                    const Icon(LucideIcons.clock, size: 14, color: AppTheme.textSecondary),
                    const SizedBox(width: 4),
                    Text(deadline, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
