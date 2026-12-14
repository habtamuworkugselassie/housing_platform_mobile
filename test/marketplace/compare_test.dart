import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/compare_model.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/compare_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/compare_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listing_detail_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listings_browse.dart';
import 'package:housing_platform_mobile/features/marketplace/widgets/price_history_chart.dart';

import 'market_fakes.dart';

MarketListing item(String id, {String category = 'c1', double? price, int? lead, Map<String, dynamic> attributes = const {}}) => MarketListing(
      id: id,
      slug: id,
      kind: 'PRODUCT',
      categoryId: category,
      categoryName: category == 'c1' ? 'Cement' : 'Steel',
      title: 'Listing $id',
      priceModel: price == null ? 'ON_REQUEST' : 'PER_UNIT',
      unitPrice: price,
      unit: 'bag',
      leadTimeDays: lead,
      attributes: attributes,
      seller: seller,
    );

final a = item('a', price: 1200, lead: 5, attributes: {'bagWeightKg': 50, 'grade': '42.5N', 'internal': 'x'});
final b = item('b', price: 1000, lead: 2, attributes: {'bagWeightKg': 40, 'sulphateResistant': true});
final c = item('c');
final d = item('d', price: 900);
final e = item('e', price: 950);
final steel = item('s', category: 'c2', price: 80);

CompareResult comparison() => CompareResult(
      categoryName: 'Cement',
      attributes: const [
        CompareAttribute(key: 'bagWeightKg', label: 'Bag weight', type: 'NUMBER', unit: 'kg'),
        CompareAttribute(key: 'grade', label: 'Grade'),
        CompareAttribute(key: 'sulphateResistant', label: 'Sulphate resistant', type: 'BOOLEAN'),
        CompareAttribute(key: 'internal', label: 'Internal code', comparable: false),
      ],
      listings: [a, b, c],
      normalisedPrice: const {'a': 1380, 'b': 1000},
      best: const {'price': 'b', 'leadTime': 'b', 'bagWeightKg': 'a'},
    );

Future<ProviderContainer> pump(WidgetTester tester, Widget child, {FakeMarketService? market, FakeCompareService? compare, bool scaffold = true}) async {
  tester.view.physicalSize = const Size(1080, 5200);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: [
    marketServiceProvider.overrideWithValue(market ?? FakeMarketService()),
    compareServiceProvider.overrideWithValue(compare ?? FakeCompareService()),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(home: scaffold ? Scaffold(body: child) : child),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  group('models', () {
    test('the comparison is read as the API sends it', () {
      final r = CompareResult.fromJson({
        'category': {
          'nameEn': 'Electrical',
          'kind': 'PRODUCT',
          'attributes': [
            {'key': 'rating', 'labelEn': 'Rating', 'type': 'TEXT', 'unit': null, 'comparable': true},
            {'key': 'lengthM', 'labelEn': 'Length', 'type': 'NUMBER', 'unit': 'm', 'comparable': true},
            {'key': 'notes', 'labelEn': 'Notes', 'type': 'TEXT', 'comparable': false},
          ],
        },
        'listings': [
          {'id': 'x', 'slug': 'x', 'title': 'Cable', 'categoryId': 'cat', 'currency': 'ETB', 'attributes': {'lengthM': 100.0}, 'seller': {'id': 'o', 'name': 'S'}},
          {'id': 'y', 'slug': 'y', 'title': 'Cable 2', 'categoryId': 'cat', 'seller': {'id': 'o', 'name': 'S'}},
        ],
        'normalisedPrice': {'x': 1379.5, 'y': null},
        'best': {'price': 'x', 'lengthM': 'x'},
      });
      expect(r.categoryName, 'Electrical');
      expect(r.comparable.map((a) => a.key), ['rating', 'lengthM']);
      expect(r.listings.first.categoryId, 'cat');
      expect(r.priceOf(r.listings[0]), 'ETB 1,380');
      expect(r.priceOf(r.listings[1]), 'Price on request');
      expect(r.isBest('price', r.listings[0]), isTrue);
      expect(r.isBest('price', r.listings[1]), isFalse);
      expect(r.comparable[1].valueOf(r.listings[0]), '100 m');
      expect(r.comparable[1].valueOf(r.listings[1]), '—');
    });

    test('price history: records without a price are dropped and the rest sorted oldest first', () {
      final series = priceSeries([
        {'recordedAt': '2026-11-01T09:00:00', 'unitPrice': 1200, 'currency': 'ETB'},
        {'recordedAt': '2026-09-01T09:00:00', 'unitPrice': null, 'priceFrom': 1000, 'currency': 'ETB'},
        {'recordedAt': '2026-10-01T09:00:00', 'unitPrice': null, 'priceFrom': null},
      ]);
      expect(series.map((p) => p.value), [1000, 1200]);
      expect(priceSeries(null), isEmpty);
    });

    test('the tray takes up to four listings of one category', () {
      final tray = CompareTrayNotifier();
      tray.toggle(a);
      tray.toggle(steel);
      expect(tray.state.ids, ['a']);
      expect(tray.state.notice, CompareTrayNotifier.otherCategoryNotice);
      for (final l in [b, c, d]) {
        tray.toggle(l);
      }
      expect(tray.state.ids, ['a', 'b', 'c', 'd']);
      expect(tray.state.notice, isNull);
      tray.toggle(e);
      expect(tray.state.ids.length, 4);
      expect(tray.state.notice, CompareTrayNotifier.fullNotice);
      tray.toggle(a); // picked: taken out
      expect(tray.state.ids, ['b', 'c', 'd']);
      expect(tray.state.notice, isNull);
      tray.clear();
      tray.toggle(steel);
      expect(tray.state.ids, ['s']);
    });

    test('the chart spreads the points across the width, lowest at the bottom', () {
      const painter = PriceHistoryPainter(values: [1000, 1500, 1250]);
      final at = painter.offsets(const Size(324, 124));
      expect(at.map((o) => o.dx), [12, 162, 312]);
      expect(at.map((o) => o.dy), [112, 12, 62]);
      // A price that never moved is a level line.
      expect(const PriceHistoryPainter(values: [5, 5]).offsets(const Size(100, 100)).map((o) => o.dy), [50, 50]);
    });
  });

  group('browse', () {
    testWidgets('ticking cards fills the tray; Compare opens the comparison of the picks', (tester) async {
      final market = FakeMarketService()..products = [a, b, steel];
      final compare = FakeCompareService()..result = comparison();
      await pump(tester, const ListingsBrowse(kind: 'PRODUCT'), market: market, compare: compare);
      expect(find.byKey(const Key('compare-tray')), findsNothing);

      await tester.tap(find.byKey(const Key('compare-a')));
      await tester.pumpAndSettle();
      expect(find.text('1 of 4 selected. Pick one more.'), findsOneWidget);
      // One listing is not a comparison.
      await tester.tap(find.byKey(const Key('compare-go')));
      await tester.pumpAndSettle();
      expect(find.byType(CompareScreen), findsNothing);

      await tester.tap(find.byKey(const Key('compare-s')));
      await tester.pumpAndSettle();
      expect(find.text(CompareTrayNotifier.otherCategoryNotice), findsOneWidget);
      expect(find.text('1 of 4 selected. Pick one more.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('compare-b')));
      await tester.pumpAndSettle();
      expect(find.text('2 of 4 selected'), findsOneWidget);
      expect(find.byKey(const Key('compare-notice')), findsNothing);
      await tester.tap(find.byKey(const Key('compare-go')));
      await tester.pumpAndSettle();
      expect(compare.compared, [
        ['a', 'b']
      ]);
      expect(find.byType(CompareScreen), findsOneWidget);
    });

    testWidgets('Clear empties the tray and a second tap unticks a card', (tester) async {
      final market = FakeMarketService()..products = [a, b];
      final container = await pump(tester, const ListingsBrowse(kind: 'PRODUCT'), market: market);
      await tester.tap(find.byKey(const Key('compare-a')));
      await tester.tap(find.byKey(const Key('compare-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('compare-b')));
      await tester.pumpAndSettle();
      expect(container.read(compareTrayProvider).ids, ['a']);
      await tester.tap(find.byKey(const Key('compare-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare-tray')), findsNothing);
      expect(container.read(compareTrayProvider).ids, isEmpty);
    });
  });

  group('compare screen', () {
    testWidgets('shows the listings side by side with the best values marked', (tester) async {
      final compare = FakeCompareService()..result = comparison();
      await pump(tester, const CompareScreen(ids: ['a', 'b', 'c']), compare: compare, scaffold: false);
      for (final title in ['Listing a', 'Listing b', 'Listing c']) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('ETB 1,380'), findsOneWidget); // VAT added by the server
      expect(find.text('ETB 1,000'), findsOneWidget);
      expect(find.text('Price on request'), findsOneWidget);
      expect(find.text('Best value'), findsOneWidget);
      expect(find.text('2 days'), findsOneWidget);
      expect(find.text('50 kg'), findsOneWidget);
      expect(find.text('42.5N'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
      expect(find.text('Stock'), findsOneWidget);
      expect(find.text('Internal code'), findsNothing); // not a comparable specification

      // The best cell of a row is the tinted one.
      Color? tint(String text) => tester.widget<Container>(find.ancestor(of: find.text(text), matching: find.byType(Container)).first).color;
      expect(tint('2 days'), isNotNull);
      expect(tint('5 days'), isNull);
      expect(tint('50 kg'), isNotNull);
      expect(tint('40 kg'), isNull);
    });

    testWidgets('removing a listing compares the rest and takes it out of the tray', (tester) async {
      final compare = FakeCompareService()..result = comparison();
      final container = await pump(tester, const CompareScreen(ids: ['a', 'b', 'c']), compare: compare, scaffold: false);
      for (final l in [a, b, c]) {
        container.read(compareTrayProvider.notifier).toggle(l);
      }
      // The third column is off the side of a phone; the table scrolls sideways.
      await tester.ensureVisible(find.byKey(const Key('compare-remove-c')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('compare-remove-c')));
      await tester.pumpAndSettle();
      expect(compare.compared.last, ['a', 'b']);
      expect(find.text('Listing c'), findsNothing);
      expect(container.read(compareTrayProvider).ids, ['a', 'b']);

      await tester.tap(find.byKey(const Key('compare-remove-b')));
      await tester.pumpAndSettle();
      expect(find.text('Pick at least two listings to compare.'), findsOneWidget);
      expect(compare.compared.length, 2);
    });

    testWidgets('a refusal from the server is shown with a retry', (tester) async {
      final compare = FakeCompareService()
        ..result = comparison()
        ..failure = const ApiException('Listings must be in the same category to compare');
      await pump(tester, const CompareScreen(ids: ['a', 's']), compare: compare, scaffold: false);
      expect(find.text('Listings must be in the same category to compare'), findsOneWidget);
      compare.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare-table')), findsOneWidget);
    });
  });

  group('listing page', () {
    testWidgets('adds the listing to the comparison and takes it out again', (tester) async {
      final market = FakeMarketService()..products = [a, b];
      final container = await pump(tester, const ListingDetailScreen(slug: 'a'), market: market, scaffold: false);
      expect(find.text('Add to compare'), findsOneWidget);
      await tester.tap(find.byKey(const Key('compare-toggle')));
      await tester.pumpAndSettle();
      expect(container.read(compareTrayProvider).ids, ['a']);
      expect(find.text('Remove from compare'), findsOneWidget);
      expect(find.byKey(const Key('compare-tray')), findsOneWidget);
      await tester.tap(find.byKey(const Key('compare-toggle')));
      await tester.pumpAndSettle();
      expect(container.read(compareTrayProvider).ids, isEmpty);
      expect(find.byKey(const Key('compare-tray')), findsNothing);
    });

    testWidgets('draws the price history with first, latest, lowest and highest', (tester) async {
      final market = FakeMarketService()..products = [a];
      final compare = FakeCompareService()
        ..prices = priceSeries([
          {'recordedAt': '2026-12-01T09:00:00', 'unitPrice': 1200},
          {'recordedAt': '2026-09-03T09:00:00', 'unitPrice': 1000},
          {'recordedAt': '2026-10-01T09:00:00', 'unitPrice': 900},
          {'recordedAt': '2026-11-01T09:00:00', 'unitPrice': 1450},
        ]);
      await pump(tester, const ListingDetailScreen(slug: 'a'), market: market, compare: compare, scaffold: false);
      expect(compare.priceCalls, ['a']); // asked once, though the page loads the listing too
      expect(find.text('Price history'), findsOneWidget);
      expect(find.byKey(const Key('price-history-chart')), findsOneWidget);
      expect(find.text('First (3 Sep 2026)'), findsOneWidget);
      expect(find.text('ETB 1,000'), findsOneWidget);
      expect(find.text('Latest (1 Dec 2026)'), findsOneWidget);
      expect(find.text('Lowest'), findsOneWidget);
      expect(find.text('ETB 900'), findsOneWidget);
      expect(find.text('Highest'), findsOneWidget);
      expect(find.text('ETB 1,450'), findsOneWidget);
    });

    testWidgets('no chart for fewer than two prices, or when the history cannot be read', (tester) async {
      final market = FakeMarketService()..products = [a];
      final compare = FakeCompareService()
        ..prices = priceSeries([
          {'recordedAt': '2026-12-01T09:00:00', 'unitPrice': 1200},
        ]);
      await pump(tester, const ListingDetailScreen(slug: 'a'), market: market, compare: compare, scaffold: false);
      expect(find.text('Price history'), findsNothing);
      expect(find.byKey(const Key('price-history-chart')), findsNothing);

      compare.failure = Exception('offline');
      await pump(tester, const ListingDetailScreen(key: ValueKey('second'), slug: 'a'), market: market, compare: compare, scaffold: false);
      expect(find.text('Price history'), findsNothing);
      expect(find.text('Listing a'), findsOneWidget);
    });
  });
}
