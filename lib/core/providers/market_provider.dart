import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/market_model.dart';
import '../services/market_service.dart';
import '../services/order_service.dart';
import 'auth_provider.dart';

final marketServiceProvider = Provider<MarketService>((ref) => MarketService(ref.read(apiClientProvider)));

/// The category tree, read once per session and language; it changes rarely.
final marketCategoriesProvider = FutureProvider<List<MarketCategory>>((ref) {
  // Read again when the language changes: the server sends this content in that language.
  ref.watch(languageProvider);
  return ref.read(marketServiceProvider).categories();
});

final marketSummaryProvider = FutureProvider<MarketSummary>((ref) {
  // Read again when the language changes: the server sends this content in that language.
  ref.watch(languageProvider);
  return ref.read(marketServiceProvider).summary();
});

/// Which section the Marketplace tab shows: 0 properties, 1 products, 2 services, 3 tenders.
final marketSectionProvider = StateProvider<int>((ref) => 0);

final orderServiceProvider = Provider<OrderService>((ref) => OrderService(ref.read(apiClientProvider)));
