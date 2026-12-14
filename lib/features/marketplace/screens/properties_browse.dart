import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/models/property_model.dart';
import '../../../core/providers/property_provider.dart';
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

    return CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: BrowseSearchField(
                  controller: _searchController,
                  hint: 'Search properties...',
                  onSubmitted: (q) => ref.read(explorePropertyProvider.notifier).loadInitial(searchTerm: q),
                ),
              ),
            ),
            if (propertyState.error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('${propertyState.error}', style: const TextStyle(color: AppTheme.error)),
                ),
              ),
            if (propertyState.isLoading && propertyState.properties.isEmpty)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (propertyState.properties.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(icon: LucideIcons.house, message: 'No properties found'),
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
