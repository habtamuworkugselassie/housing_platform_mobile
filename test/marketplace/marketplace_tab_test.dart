import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/page_model.dart';
import 'package:housing_platform_mobile/core/models/property_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/core/providers/property_provider.dart';
import 'package:housing_platform_mobile/core/services/property_service.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listings_browse.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/marketplace_tab_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/properties_browse.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/tenders_browse.dart';

import 'market_fakes.dart';

class _NoProperties extends PropertyService {
  _NoProperties() : super(ApiClient());
  int calls = 0;

  @override
  Future<PagedResponse<PropertyModel>> getProperties({
    int page = 0,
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
    double? maxArea,
  }) async {
    calls++;
    return pageOf<PropertyModel>(const []);
  }
}

void main() {
  testWidgets('the Marketplace tab holds properties, products, services and tenders, and no companies', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final market = FakeMarketService();
    final properties = _NoProperties();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        marketServiceProvider.overrideWithValue(market),
        propertyServiceProvider.overrideWithValue(properties),
        organizationServiceProvider.overrideWithValue(FakeOrganizationService()),
      ],
      child: const MaterialApp(home: MarketplaceTabScreen()),
    ));
    await tester.pumpAndSettle();

    // Opens on Properties; the other sections are not loaded until they are opened.
    expect(find.byType(PropertiesBrowse), findsOneWidget);
    expect(properties.calls, 1);
    expect(market.listingCalls, isEmpty);
    expect(market.tenderCalls, isEmpty);
    expect(find.text('Products (16)'), findsOneWidget);
    expect(find.text('Services (9)'), findsOneWidget);
    // Company types belong to the Directory tab.
    expect(find.text('Banks'), findsNothing);

    await tester.tap(find.text('Products (16)'));
    await tester.pumpAndSettle();
    expect(market.listingCalls.single['kind'], 'PRODUCT');
    expect(find.text('OPC cement 42.5N'), findsOneWidget);

    await tester.tap(find.text('Services (9)'));
    await tester.pumpAndSettle();
    expect(market.listingCalls.last['kind'], 'SERVICE');
    expect(find.text('Floor tiling'), findsOneWidget);

    await tester.drag(find.byKey(const Key('market-sections')), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tenders (3)'));
    await tester.pumpAndSettle();
    expect(find.byType(TendersBrowse), findsOneWidget);
    expect(find.text('Finishing works, Block A'), findsOneWidget);

    // Going back does not load products again: the section was kept.
    expect(find.byType(ListingsBrowse, skipOffstage: false), findsNWidgets(2));
    expect(market.listingCalls.length, 2);
  });
}
