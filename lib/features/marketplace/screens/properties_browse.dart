import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/models/property_model.dart';
import '../../../core/providers/property_provider.dart';
import '../widgets/filter_bottom_sheet.dart';
import '../widgets/property_card.dart';
import '../../property/screens/property_detail_screen.dart';
import '../../../core/widgets/browse_widgets.dart';

/// Every available property: the Properties section of the Marketplace tab.
class PropertiesBrowse extends ConsumerStatefulWidget {
  const PropertiesBrowse({Key? key}) : super(key: key);

  @override
  ConsumerState<PropertiesBrowse> createState() => _PropertiesBrowseState();
}

class _PropertiesBrowseState extends ConsumerState<PropertiesBrowse> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Use explorePropertyProvider for independent state
    Future.microtask(() => ref.read(explorePropertyProvider.notifier).loadInitial());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      ref.read(explorePropertyProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final propertyState = ref.watch(explorePropertyProvider);
    final notifier = ref.read(explorePropertyProvider.notifier);
    final filters = propertyState.filters;

    return CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: BrowseSearchField(
                        controller: _searchController,
                        hint: 'Search properties...',
                        onSubmitted: (q) => notifier.applyFilters(filters.withSearch(q.trim().isEmpty ? null : q.trim())),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _FilterButton(
                      count: filters.sheetCount,
                      onTap: () async {
                        final chosen = await showPropertyFilters(context, filters);
                        if (chosen != null) notifier.applyFilters(chosen);
                      },
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PillChoices<String>(
                  key: const Key('property-types'),
                  values: const ['All', 'House', 'Apartment', 'Villa', 'Condo', 'Land', 'Shop'],
                  selected: filters.type ?? 'All',
                  label: (t) => t,
                  onSelected: (t) => notifier.applyFilters(filters.withType(t == 'All' ? null : t)),
                ),
              ),
            ),
            if (propertyState.isLoading && propertyState.properties.isEmpty)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            // Nothing could be loaded: say so once, with a way to try again (not "no properties",
            // which would be untrue).
            else if (propertyState.error != null && propertyState.properties.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: LoadErrorView(key: const Key('properties-error'), onRetry: () => notifier.applyFilters(filters)),
              )
            else if (propertyState.properties.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: LucideIcons.house,
                  message: filters.sheetCount > 0 || filters.type != null || filters.hasSearch
                      ? 'No property matches these filters.'
                      : 'No properties found',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index == propertyState.properties.length) {
                        if (propertyState.isFetchingMore) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        return const SizedBox.shrink();
                      }
                      final property = propertyState.properties[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: PropertyCard(
                          property: property,
                          isHorizontal: false,
                          onTap: () => _navigateToDetail(context, property),
                        ),
                      );
                    },
                    childCount: propertyState.properties.length + (propertyState.isFetchingMore ? 1 : 0),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
    );
  }

  void _navigateToDetail(BuildContext context, PropertyModel property) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PropertyDetailScreen(property: property),
      ),
    );
  }
}

/// The filter button beside the search field, with the number of filters set.
class _FilterButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _FilterButton({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    return Semantics(
      button: true,
      label: active ? 'Filters, $count set' : 'Filters',
      child: Material(
        color: active ? AppTheme.primaryColor : AppTheme.surfaceColor,
        shape: CircleBorder(side: BorderSide(color: active ? AppTheme.primaryColor : AppTheme.borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('property-filters'),
          onTap: onTap,
          child: SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(LucideIcons.slidersHorizontal, size: 20, color: active ? Colors.white : AppTheme.textPrimary),
                if (active)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AppTheme.goldBright, shape: BoxShape.circle),
                      child: Text('$count', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.brandDeep)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
