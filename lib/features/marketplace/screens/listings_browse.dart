import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../widgets/compare_tray.dart';
import '../widgets/market_listing_card.dart';
import 'listing_detail_screen.dart';

/// Products or services on offer: search, category, sort and "verified only", paged as you scroll.
/// A listing can be ticked for comparison; the tray at the bottom opens the comparison.
class ListingsBrowse extends ConsumerStatefulWidget {
  /// PRODUCT or SERVICE.
  final String kind;
  const ListingsBrowse({super.key, required this.kind});

  @override
  ConsumerState<ListingsBrowse> createState() => _ListingsBrowseState();
}

class _ListingsBrowseState extends ConsumerState<ListingsBrowse> {
  static const _sorts = {
    'relevance': 'Most relevant',
    'newest': 'Newest',
    'priceAsc': 'Price: low to high',
    'priceDesc': 'Price: high to low',
    'rating': 'Best rated',
  };

  final _search = TextEditingController();
  final List<MarketListing> _items = [];
  String? _category; // slug; null = all
  String _sort = 'relevance';
  bool _verifiedOnly = false;
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _request = 0;

  bool get _isProduct => widget.kind == 'PRODUCT';
  String get _noun => _isProduct ? 'products' : 'services';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more && (!_hasMore || _loadingMore || _loading)) return;
    final request = ++_request;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      final page = await ref.read(marketServiceProvider).listings(
            kind: widget.kind,
            category: _category,
            query: _search.text,
            verifiedOnly: _verifiedOnly,
            sort: _sort,
            page: more ? _page + 1 : 0,
          );
      if (!mounted || request != _request) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.content);
        _page = more ? _page + 1 : 0;
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        // A failed "load more" keeps what is already on screen.
        if (!more) _error = 'Could not load $_noun. Check your connection and try again.';
      });
    }
  }

  /// Sub-categories of this kind that have something published; all of them when none report a count.
  List<MarketCategory> _categories(List<MarketCategory> tree) {
    final subs = [for (final g in tree) if (g.kind == widget.kind) ...g.children];
    final used = subs.where((c) => c.publishedCount > 0).toList();
    return used.isEmpty ? subs : used;
  }

  Future<void> _pickSort() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final e in _sorts.entries)
              ListTile(
                title: Text(e.value),
                trailing: e.key == _sort ? const Icon(LucideIcons.check, color: AppTheme.primaryColor) : null,
                onTap: () => Navigator.pop(context, e.key),
              ),
          ],
        ),
      ),
    );
    if (picked != null && picked != _sort) {
      setState(() => _sort = picked);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories(ref.watch(marketCategoriesProvider).valueOrNull ?? const []);
    return Column(
      children: [
        Expanded(child: _list(categories)),
        const CompareTray(),
      ],
    );
  }

  Widget _list(List<MarketCategory> categories) {
    return RefreshIndicator(
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.pixels >= n.metrics.maxScrollExtent - 300) _load(more: true);
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: BrowseSearchField(controller: _search, hint: _isProduct ? 'Search products...' : 'Search services...', onSubmitted: (_) => _load()),
              ),
            ),
            if (categories.isNotEmpty)
              SliverToBoxAdapter(
                child: PillChoices<String?>(
                  values: [null, ...categories.map((c) => c.slug)],
                  selected: _category,
                  label: (slug) => slug == null ? 'All' : categories.firstWhere((c) => c.slug == slug).name,
                  onSelected: (slug) {
                    setState(() => _category = slug);
                    _load();
                  },
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    FilterChip(
                      key: const Key('verified-only'),
                      label: const Text('Verified only'),
                      selected: _verifiedOnly,
                      onSelected: (v) {
                        setState(() => _verifiedOnly = v);
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const Key('sort-button'),
                          onPressed: _pickSort,
                          icon: const Icon(LucideIcons.arrowUpDown, size: 16),
                          label: Text(_sorts[_sort]!, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              SliverFillRemaining(hasScrollBody: false, child: LoadErrorView(message: _error, onRetry: _load))
            else if (_items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: _isProduct ? LucideIcons.package : LucideIcons.wrench,
                  message: 'No $_noun match this yet.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.separated(
                  itemCount: _items.length + (_loadingMore ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    if (i == _items.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final listing = _items[i];
                    return MarketListingCard(
                      listing: listing,
                      compare: true,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ListingDetailScreen(slug: listing.slug, initial: listing)),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
