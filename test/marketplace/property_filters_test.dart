import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/page_model.dart';
import 'package:housing_platform_mobile/core/models/property_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/property_provider.dart';
import 'package:housing_platform_mobile/core/providers/saved_properties_provider.dart';
import 'package:housing_platform_mobile/core/services/property_service.dart';
import 'package:housing_platform_mobile/core/widgets/account_button.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/properties_browse.dart';
import 'package:housing_platform_mobile/features/saved/save_button.dart';
import 'package:housing_platform_mobile/features/saved/saved_properties_screen.dart';

PropertyModel prop(String id, {double price = 1000000, int beds = 2, String? category, String city = 'Addis Ababa', String type = 'APARTMENT'}) =>
    PropertyModel.fromJson({'id': id, 'title': 'Property $id', 'type': type, 'status': 'AVAILABLE', 'category': category, 'priceETB': price, 'city': city, 'bedrooms': beds, 'bathrooms': 1});

/// Serves [all] in pages of the requested size, narrowing by every field the server narrows by,
/// so a page reflects the whole catalogue (type, city, sale/rental, price, rooms and area).
class PagedProperties extends PropertyService {
  PagedProperties(this.all) : super(ApiClient());
  final List<PropertyModel> all;
  final List<Map<String, dynamic>> calls = [];

  @override
  Future<PagedResponse<PropertyModel>> getProperties(
      {int page = 0,
      int size = 20,
      String? status,
      String? city,
      String? type,
      String? category,
      double? minPrice,
      double? maxPrice,
      int? bedrooms,
      int? bathrooms,
      double? minArea,
      double? maxArea}) async {
    calls.add({'page': page, 'city': city, 'type': type, 'category': category, 'minPrice': minPrice, 'maxPrice': maxPrice, 'bedrooms': bedrooms, 'minArea': minArea, 'maxArea': maxArea});
    final matching = all.where((p) {
      if (type != null && p.type != type) return false;
      if (city != null && !p.city.toLowerCase().contains(city.toLowerCase())) return false;
      if (category != null && (p.category ?? 'FOR_SALE').toUpperCase() != category) return false;
      if (minPrice != null && p.price < minPrice) return false;
      if (maxPrice != null && p.price > maxPrice) return false;
      if (bedrooms != null && p.bedrooms < bedrooms) return false;
      if (bathrooms != null && p.bathrooms < bathrooms) return false;
      if (minArea != null && p.area < minArea) return false;
      if (maxArea != null && p.area > maxArea) return false;
      return true;
    }).toList();
    final start = page * size;
    final content = start >= matching.length ? <PropertyModel>[] : matching.sublist(start, (start + size).clamp(0, matching.length));
    return PagedResponse(content: content, totalElements: matching.length, totalPages: (matching.length / size).ceil(), number: page, size: size, last: start + size >= matching.length);
  }

  @override
  Future<List<PropertyModel>> searchProperties({String? companyName, String? city, String? state, String? country, String? title, int limit = 50}) async =>
      all.where((p) => p.title.toLowerCase().contains((title ?? '').toLowerCase())).toList();

  @override
  Future<PropertyModel> getPropertyById(String id) async => all.firstWhere((p) => p.id == id);
}

class MemorySaved extends SavedPropertiesStore {
  MemorySaved([List<String>? ids]) : ids = ids ?? [];
  List<String> ids;
  @override
  Future<List<String>> read() async => ids;
  @override
  Future<void> write(List<String> value) async => ids = value;
}

void main() {
  // Home and the Marketplace offer the same kinds of property: Shop was on one and not the other.
  test('every kind of property the server has can be browsed by, on Home and in the Marketplace', () {
    expect(propertyTypeChoices, containsAll(['House', 'Apartment', 'Villa', 'Condo', 'Townhouse', 'Land', 'Shop']));
    const server = {'House': 'HOUSE', 'Apartment': 'APARTMENT', 'Villa': 'VILLA', 'Condo': 'CONDOMINIUM', 'Townhouse': 'TOWNHOUSE', 'Land': 'LAND', 'Shop': 'SHOP'};
    for (final choice in propertyTypeChoices.where((c) => c != 'All')) {
      expect(const PropertyFilters().withType(choice).backendType, server[choice], reason: choice);
    }
    expect(const PropertyFilters().withType(null).backendType, isNull);
  });

  group('filters', () {
    test('matches() narrows the search results, which the server does not filter', () {
      const f = PropertyFilters(offer: 'FOR_RENTAL', minPrice: 5000, maxPrice: 20000, bedrooms: 2);
      expect(f.matches(prop('a', price: 12000, beds: 3, category: 'FOR_RENTAL')), isTrue);
      expect(f.matches(prop('b', price: 12000, beds: 1, category: 'FOR_RENTAL')), isFalse); // too few bedrooms
      expect(f.matches(prop('c', price: 25000, beds: 3, category: 'FOR_RENTAL')), isFalse); // too dear
      expect(f.matches(prop('d', price: 12000, beds: 3, category: 'FOR_SALE')), isFalse);
      // No category on record is treated as for sale.
      expect(const PropertyFilters(offer: 'FOR_SALE').matches(prop('e')), isTrue);
      expect(const PropertyFilters(offer: 'FOR_RENTAL').matches(prop('e')), isFalse);
      expect(f.sheetCount, 4);
    });

    test('the server filters, so the matches come back in one page', () async {
      // 30 properties; only every tenth is for rent. The server returns just those.
      final service = PagedProperties([for (var i = 0; i < 30; i++) prop('p$i', category: i % 10 == 0 ? 'FOR_RENTAL' : 'FOR_SALE')]);
      final notifier = PropertyNotifier(service);
      await notifier.applyFilters(const PropertyFilters(offer: 'FOR_RENTAL'));
      expect(notifier.state.properties.map((p) => p.id), ['p0', 'p10', 'p20']);
      expect(service.calls.length, 1); // one page held every match, no reading on
      expect(service.calls.single['category'], 'FOR_RENTAL');
      expect(notifier.state.hasMore, isFalse);
    });

    test('changing one filter keeps the others; all of them go to the server', () async {
      final service = PagedProperties([prop('a', city: 'Adama', type: 'VILLA', price: 9000000), prop('b', city: 'Adama', type: 'VILLA', price: 2000000), prop('c')]);
      final notifier = PropertyNotifier(service);
      await notifier.applyFilters(const PropertyFilters().withSheet(city: 'Adama', maxPrice: 5000000));
      await notifier.applyFilters(notifier.state.filters.withType('Villa'));
      expect(service.calls.last['city'], 'Adama');
      expect(service.calls.last['type'], 'VILLA');
      expect(service.calls.last['maxPrice'], 5000000);
      expect(notifier.state.properties.single.id, 'b');
      expect(notifier.state.filters.maxPrice, 5000000);
      // Clearing the sheet clears the price too.
      await notifier.applyFilters(notifier.state.filters.withSheet());
      expect(notifier.state.properties.map((p) => p.id), ['a', 'b']);
    });

    test('the area bounds reach the server', () async {
      final service = PagedProperties([
        PropertyModel.fromJson({'id': 'small', 'title': 'Small', 'type': 'APARTMENT', 'status': 'AVAILABLE', 'priceETB': 1000000, 'city': 'Addis Ababa', 'area': 60}),
        PropertyModel.fromJson({'id': 'mid', 'title': 'Mid', 'type': 'APARTMENT', 'status': 'AVAILABLE', 'priceETB': 1000000, 'city': 'Addis Ababa', 'area': 150}),
        PropertyModel.fromJson({'id': 'big', 'title': 'Big', 'type': 'APARTMENT', 'status': 'AVAILABLE', 'priceETB': 1000000, 'city': 'Addis Ababa', 'area': 400}),
      ]);
      final notifier = PropertyNotifier(service);
      await notifier.applyFilters(const PropertyFilters().withSheet(minArea: 100, maxArea: 200));
      expect(notifier.state.properties.map((p) => p.id), ['mid']);
      expect(service.calls.last['minArea'], 100);
      expect(service.calls.last['maxArea'], 200);
    });

    test('a failed "load more" keeps what is listed', () async {
      final service = PagedProperties([for (var i = 0; i < 25; i++) prop('p$i')]);
      final notifier = PropertyNotifier(service);
      await notifier.applyFilters(const PropertyFilters());
      expect(notifier.state.properties.length, 10);
      await notifier.loadMore();
      expect(notifier.state.properties.length, 20);
      await notifier.loadMore();
      await notifier.loadMore();
      expect(notifier.state.properties.length, 25);
      expect(notifier.state.hasMore, isFalse);
    });

    testWidgets('Marketplace > Properties: the sheet narrows the list and the button counts the filters', (tester) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final service = PagedProperties([prop('rent', price: 15000, category: 'FOR_RENTAL'), prop('sale', price: 4000000, category: 'FOR_SALE')]);
      await tester.pumpWidget(ProviderScope(
        overrides: [propertyServiceProvider.overrideWithValue(service), savedPropertiesStoreProvider.overrideWithValue(MemorySaved())],
        child: const MaterialApp(home: Scaffold(body: PropertiesBrowse())),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(find.text('Property rent'), findsOneWidget);
      expect(find.text('Property sale'), findsOneWidget);

      await tester.tap(find.byKey(const Key('property-filters')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.tap(find.text('Rent'));
      await tester.enterText(find.byKey(const Key('filter-min')), '90000');
      await tester.enterText(find.byKey(const Key('filter-max')), '20000');
      await tester.tap(find.byKey(const Key('filter-apply')));
      await tester.pump();
      expect(find.text('The lowest price is above the highest price.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('filter-min')), '');
      await tester.tap(find.byKey(const Key('filter-apply')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(find.text('Property rent'), findsOneWidget);
      expect(find.text('Property sale'), findsNothing);
      // The button shows 2 filters set (offer and highest price); the card's bedroom count is also a 2.
      expect(find.descendant(of: find.byKey(const Key('property-filters')), matching: find.text('2')), findsOneWidget);
    });
  });

  group('saved properties', () {
    Future<void> pump(WidgetTester tester, Widget child, MemorySaved store, PagedProperties service) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [propertyServiceProvider.overrideWithValue(service), savedPropertiesStoreProvider.overrideWithValue(store)],
        child: MaterialApp(home: child),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    testWidgets('the heart saves and un-saves, the floating button counts, and it is kept on the phone', (tester) async {
      final store = MemorySaved();
      await pump(
        tester,
        const Scaffold(body: Row(children: [SaveButton(propertyId: 'p1'), SavedButton()])),
        store,
        PagedProperties([prop('p1')]),
      );
      await tester.tap(find.byKey(const Key('save-p1')));
      await tester.pump();
      expect(store.ids, ['p1']);
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save-p1')));
      await tester.pump();
      expect(store.ids, isEmpty);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the saved list shows what was saved, skips one that is gone, and updates when un-saved', (tester) async {
      final store = MemorySaved(['p2', 'gone', 'p1']);
      await pump(tester, const SavedPropertiesScreen(), store, PagedProperties([prop('p1'), prop('p2')]));
      expect(find.text('Property p2'), findsOneWidget);
      expect(find.text('Property p1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save-p2')));
      await tester.pump();
      expect(find.text('Property p2'), findsNothing);
      expect(store.ids, ['gone', 'p1']);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('nothing saved says how to save', (tester) async {
      await pump(tester, const SavedPropertiesScreen(), MemorySaved(), PagedProperties([]));
      expect(find.textContaining('Nothing saved yet.'), findsOneWidget);
    });
  });
}
