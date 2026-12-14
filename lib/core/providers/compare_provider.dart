import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/compare_model.dart';
import '../models/market_model.dart';
import '../services/compare_service.dart';
import 'auth_provider.dart';

final compareServiceProvider = Provider<CompareService>((ref) => CompareService(ref.read(apiClientProvider)));

/// The listings picked for comparison, and why the last pick was refused, if it was.
class CompareTrayState {
  final List<MarketListing> items;
  final String? notice;
  const CompareTrayState({this.items = const [], this.notice});

  List<String> get ids => [for (final l in items) l.id];
  bool has(String id) => items.any((l) => l.id == id);
  bool get canCompare => items.length >= 2;
}

/// Up to four listings of one category, kept while the app is open.
class CompareTrayNotifier extends StateNotifier<CompareTrayState> {
  CompareTrayNotifier() : super(const CompareTrayState());

  static const fullNotice = 'You can compare up to four listings. Remove one to add another.';
  static const otherCategoryNotice = 'Compare listings from the same category. Clear the tray to start a new comparison.';

  static String _category(MarketListing l) => l.categoryId ?? l.categoryName;

  /// Adds the listing, or removes it when it is already picked. A pick from another category,
  /// or a fifth one, is refused and the reason is put in [CompareTrayState.notice].
  void toggle(MarketListing listing) {
    final items = state.items;
    if (state.has(listing.id)) {
      state = CompareTrayState(items: items.where((l) => l.id != listing.id).toList());
    } else if (items.isNotEmpty && _category(items.first) != _category(listing)) {
      state = CompareTrayState(items: items, notice: otherCategoryNotice);
    } else if (items.length >= compareLimit) {
      state = CompareTrayState(items: items, notice: fullNotice);
    } else {
      state = CompareTrayState(items: [...items, listing]);
    }
  }

  void remove(String id) => state = CompareTrayState(items: state.items.where((l) => l.id != id).toList());

  void clear() => state = const CompareTrayState();
}

final compareTrayProvider = StateNotifierProvider<CompareTrayNotifier, CompareTrayState>((ref) => CompareTrayNotifier());
