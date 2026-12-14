import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../widgets/tender_card.dart';
import 'tender_detail_screen.dart';

/// The public tender board: search and status, paged as you scroll.
class TendersBrowse extends ConsumerStatefulWidget {
  const TendersBrowse({super.key});

  @override
  ConsumerState<TendersBrowse> createState() => _TendersBrowseState();
}

class _TendersBrowseState extends ConsumerState<TendersBrowse> {
  static const _statuses = <String?, String>{
    null: 'All',
    'OPEN': 'Open',
    'UNDER_EVALUATION': 'Under evaluation',
    'AWARDED': 'Awarded',
  };

  final _search = TextEditingController();
  final List<Tender> _items = [];
  String? _status;
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _request = 0;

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
      final page = await ref.read(marketServiceProvider).tenders(query: _search.text, status: _status, page: more ? _page + 1 : 0);
      if (!mounted || request != _request) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.content);
        _page = more ? _page + 1 : 0;
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (!more) _error = 'Could not load tenders. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                child: BrowseSearchField(controller: _search, hint: 'Search tenders...', onSubmitted: (_) => _load()),
              ),
            ),
            SliverToBoxAdapter(
              child: PillChoices<String?>(
                values: _statuses.keys.toList(),
                selected: _status,
                label: (s) => _statuses[s]!,
                onSelected: (s) {
                  setState(() => _status = s);
                  _load();
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (_loading)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              SliverFillRemaining(hasScrollBody: false, child: LoadErrorView(message: _error, onRetry: _load))
            else if (_items.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(icon: LucideIcons.gavel, message: 'No tenders match this yet.'),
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
                    final tender = _items[i];
                    return TenderCard(
                      tender: tender,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => TenderDetailScreen(reference: tender.reference, initial: tender)),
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
