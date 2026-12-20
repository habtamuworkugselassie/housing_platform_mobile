import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/data/directory_categories.dart';
import '../../../core/models/sponsored_organization_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../marketplace/screens/organization_detail_screen.dart';
import '../../marketplace/screens/organization_list_screen.dart';

/// Sponsored companies shown at the top of the Directory, the first eight as on the web.
final directorySponsorsProvider = FutureProvider<List<SponsoredOrganizationModel>>((ref) async {
  // Read again when the language changes: the server sends this content in that language.
  ref.watch(languageProvider);
  final all = await ref.read(sponsorshipServiceProvider).getSponsoredOrganizations();
  return all.take(8).toList();
});

/// The Directory tab: who is on the platform, by company type. What they offer is the
/// Marketplace tab.
class DirectoryScreen extends ConsumerWidget {
  const DirectoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sponsors = ref.watch(directorySponsorsProvider).valueOrNull ?? const <SponsoredOrganizationModel>[];
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(directorySponsorsProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              const SectionHeader(
                eyebrow: 'Directory',
                title: 'Companies',
                subtitle: 'Approved organizations across the whole construction value chain.',
              ),
              if (sponsors.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text('Sponsors', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 132,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sponsors.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _SponsorCard(sponsor: sponsors[i]),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Text('Browse by type', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              const SizedBox(height: 10),
              for (final category in directoryCategories)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: AppTheme.surfaceColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      side: const BorderSide(color: AppTheme.borderColor),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OrganizationListScreen(organizationType: category.type, title: category.label),
                        ),
                      ),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(color: AppTheme.violet50, shape: BoxShape.circle),
                        child: Icon(category.icon, color: AppTheme.primaryColorDark, size: 20),
                      ),
                      title: Text(category.label,
                          style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2, color: AppTheme.textPrimary)),
                      trailing: const Icon(LucideIcons.chevronRight, color: AppTheme.textSecondary, size: 20),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SponsorCard extends StatelessWidget {
  final SponsoredOrganizationModel sponsor;
  const _SponsorCard({required this.sponsor});

  @override
  Widget build(BuildContext context) {
    final tier = sponsor.sponsorshipType.toUpperCase();
    return SizedBox(
      width: 150,
      child: Material(
        color: AppTheme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          side: const BorderSide(color: AppTheme.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: sponsor.id)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CompanyLogo(name: sponsor.name, logoUrl: sponsor.logoUrl, size: 40),
                const SizedBox(height: 8),
                Text(sponsor.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppTheme.textPrimary, height: 1.2)),
                const Spacer(),
                if (tier.isNotEmpty)
                  TagChip(tier[0] + tier.substring(1).toLowerCase(), background: AppTheme.goldLight, foreground: AppTheme.goldText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
