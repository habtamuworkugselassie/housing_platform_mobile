import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/models/market_model.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import 'listings_browse.dart';
import 'properties_browse.dart';
import 'tenders_browse.dart';

/// The Marketplace tab: what is on offer. Properties, products, services and tenders, as on the
/// web's Marketplace menu. Who is on the platform is the Directory tab.
class MarketplaceTabScreen extends ConsumerStatefulWidget {
  const MarketplaceTabScreen({super.key});

  @override
  ConsumerState<MarketplaceTabScreen> createState() => _MarketplaceTabScreenState();
}

class _MarketplaceTabScreenState extends ConsumerState<MarketplaceTabScreen> {
  static const _titles = ['Properties', 'Products', 'Services', 'Tenders'];
  static const _subtitles = [
    'Homes, apartments and land from developers and agents.',
    'Construction materials and equipment from verified suppliers.',
    'Contractors, finishing, design and other services.',
    'Open work that developers are asking companies to bid for.',
  ];

  /// A section is built the first time it is opened, then kept so its scroll and filters stay.
  final Set<int> _opened = {};

  String _label(int i, MarketSummary? s) {
    final count = switch (i) { 1 => s?.products, 2 => s?.services, 3 => s?.openTenders, _ => null };
    return count == null || count == 0 ? _titles[i] : '${tr(_titles[i])} ($count)';
  }

  @override
  Widget build(BuildContext context) {
    final section = ref.watch(marketSectionProvider).clamp(0, 3);
    final summary = ref.watch(marketSummaryProvider).valueOrNull;
    _opened.add(section);
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: SectionHeader(eyebrow: 'Marketplace', title: _titles[section], subtitle: _subtitles[section]),
            ),
            PillChoices<int>(
              key: const Key('market-sections'),
              values: const [0, 1, 2, 3],
              selected: section,
              label: (i) => _label(i, summary),
              onSelected: (i) => ref.read(marketSectionProvider.notifier).state = i,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: IndexedStack(
                index: section,
                children: [
                  _opened.contains(0) ? const PropertiesBrowse() : const SizedBox.shrink(),
                  _opened.contains(1) ? const ListingsBrowse(kind: 'PRODUCT') : const SizedBox.shrink(),
                  _opened.contains(2) ? const ListingsBrowse(kind: 'SERVICE') : const SizedBox.shrink(),
                  _opened.contains(3) ? const TendersBrowse() : const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
