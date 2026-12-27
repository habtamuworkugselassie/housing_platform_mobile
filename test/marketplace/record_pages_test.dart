import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/building_model.dart';
import 'package:housing_platform_mobile/core/models/organization_model.dart';
import 'package:housing_platform_mobile/core/models/property_model.dart';
import 'package:housing_platform_mobile/core/models/property_tour_model.dart';
import 'package:housing_platform_mobile/core/network/api_config.dart';
import 'package:housing_platform_mobile/core/models/review_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/core/providers/property_provider.dart';
import 'package:housing_platform_mobile/core/providers/purchase_provider.dart';
import 'package:housing_platform_mobile/core/services/purchase_service.dart';
import 'package:housing_platform_mobile/core/widgets/action_buttons.dart';
import 'package:housing_platform_mobile/features/purchase/screens/purchase_order_screen.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/organization_service.dart';
import 'package:housing_platform_mobile/core/services/property_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/core/widgets/record_sections.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/organization_detail_screen.dart';
import 'package:housing_platform_mobile/features/property/screens/building_detail_screen.dart';
import 'package:housing_platform_mobile/features/property/screens/property_detail_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/widgets/property_card.dart';

import 'market_fakes.dart';

PropertyModel property(Map<String, dynamic> extra) => PropertyModel.fromJson({
      'id': 'p1',
      'title': 'Three-bedroom apartment',
      'description': 'Bright corner unit.',
      'type': 'APARTMENT',
      'status': 'AVAILABLE',
      'category': 'FOR_SALE',
      'priceETB': 4500000,
      'city': 'Addis Ababa',
      'country': 'Ethiopia',
      'bedrooms': 3,
      'bathrooms': 2,
      'area': 130,
      'realEstateCompanyId': 'org-1',
      'realEstateCompanyName': 'Sunrise Homes',
      'realEstateCompanyVerified': true,
      ...extra,
    });

class _Properties extends PropertyService {
  _Properties() : super(ApiClient());
  PropertyModel? fresh;
  List<FinancingOffer> offers = const [];
  List<BuildingModel> buildings = const [];
  List<PropertyModel> units = const [];
  List<ReviewModel> reviews = [];
  Object? reviewFailure;
  final List<String> submitted = [];
  PropertyTour tour = PropertyTour.empty;
  List<PropertyModel>? more;

  @override
  Future<PropertyModel> getPropertyById(String id) async => fresh ?? (throw Exception('offline'));
  @override
  Future<List<FinancingOffer>> getFinancingOffers(String propertyId) async => offers;
  @override
  Future<List<PropertyModel>> getPropertiesByOrganization(String organizationId) async => more ?? [property({})];
  @override
  Future<PropertyTour> getTour(String propertyId) async => tour;
  @override
  Future<List<BuildingModel>> getBuildingsByOrganization(String organizationId) async => buildings;
  @override
  Future<BuildingModel> getBuilding(String id) async => buildings.firstWhere((b) => b.id == id);
  @override
  Future<List<PropertyModel>> getBuildingUnits(String buildingId) async => units;
  @override
  Future<List<FinancingOffer>> getBuildingFinancingOffers(String buildingId) async => offers;
  @override
  Future<List<ReviewModel>> getReviews(String propertyId) async => [...reviews];
  @override
  Future<void> submitReview(String propertyId, int rating, String comment, {String? userId}) async {
    if (reviewFailure != null) throw reviewFailure!;
    submitted.add('$rating:$comment');
  }
}

class _Orgs extends OrganizationService {
  _Orgs() : super(ApiClient());
  bool reviewsNeedSignIn = true;

  @override
  Future<OrganizationModel> getOrganizationById(String id) async => OrganizationModel.fromJson({
        'id': id,
        'name': 'Sunrise Homes',
        'type': 'REAL_ESTATE_COMPANY',
        'city': 'Addis Ababa',
        'description': 'Developer of apartments.',
        'verified': true,
        'registrationNumber': 'MT/AA/1/0001',
        'phoneNumbers': [
          {'countryCode': '+251', 'number': '911223344'}
        ],
      });

  @override
  Future<List<ReviewModel>> getReviews(String organizationId) async =>
      reviewsNeedSignIn ? throw const ApiException('Authentication required.', statusCode: 401) : [];
}

/// The order form opened from a property page: it reads nothing here.
class _NoPurchases implements PurchaseService {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw const ApiException('offline');
}

class _SignedIn implements AuthService {
  @override
  Future<bool> isAuthenticated() async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Pictures never finish loading in a test, so their spinner would keep pumpAndSettle waiting.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> pump(WidgetTester tester, Widget screen, _Properties properties,
    {FakeMarketService? market, _Orgs? orgs, bool signedIn = false, List<Override> more = const []}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      propertyServiceProvider.overrideWithValue(properties),
      marketServiceProvider.overrideWithValue(market ?? FakeMarketService()),
      organizationServiceProvider.overrideWithValue(orgs ?? _Orgs()),
      if (signedIn)
        authProvider.overrideWith((ref) => AuthNotifier(_SignedIn(), _Me())),
      ...more,
    ],
    child: MaterialApp(home: screen),
  ));
  await settle(tester);
}

void main() {
  test('a property without a company phone has no number to call', () {
    expect(property({}).hasPhone, isFalse);
    expect(property({'realEstateCompanyPhone': '+251 911223344'}).hasPhone, isTrue);
  });

  test('pictures come primary first; a financing offer prefers the special terms', () {
    final p = property({
      'images': [
        {'id': 'b', 'imageUrl': '/b.jpg', 'displayOrder': 1, 'isPrimary': false},
        {'id': 'a', 'imageUrl': '/a.jpg', 'displayOrder': 2, 'isPrimary': true},
      ]
    });
    expect(p.imageUrls.map((u) => u.split('/images/').last), ['a/file', 'b/file']);
    final offer = FinancingOffer.fromJson({
      'id': 'o',
      'creditProductName': 'Home loan',
      'interestRate': 14,
      'specialInterestRate': 11.5,
      'maxLoanToValueRatio': 70,
      'maxTenureMonths': 240,
    });
    expect(offer.summary, '11.5% interest · up to 70% of the price · up to 20 years');
  });

  group('property page', () {
    testWidgets('shows the fresh record, financing offers, and the visitor actions', (tester) async {
      final service = _Properties()
        ..fresh = property({'constructionStatus': 'UNDER_CONSTRUCTION', 'constructionPercentage': 60, 'floorNumber': 4, 'totalFloors': 12})
        ..offers = [const FinancingOffer(id: 'o', productName: 'Home loan', interestRate: 12)];
      await pump(tester, PropertyDetailScreen(property: property({})), service);
      expect(find.text('ETB 4,500,000'), findsOneWidget);
      expect(find.text('Under construction'), findsOneWidget);
      expect(find.text('4 of 12'), findsOneWidget);
      expect(find.text('Home loan'), findsOneWidget);
      expect(find.byKey(const Key('property-enquire')), findsOneWidget);
      expect(find.byKey(const Key('place-purchase-order')), findsOneWidget);
      // No phone on record: no call button, and never an invented number.
      expect(find.byKey(const Key('property-call')), findsNothing);
      // A visitor reads reviews but is not offered the form.
      expect(find.text('No reviews yet.'), findsOneWidget);
      expect(find.byKey(const Key('write-review')), findsNothing);
    });

    testWidgets('keeps the list copy when the refresh fails, and opens the enquiry form', (tester) async {
      final market = FakeMarketService();
      await pump(tester, PropertyDetailScreen(property: property({'realEstateCompanyPhone': '+251 911223344'})), _Properties(),
          market: market);
      expect(find.text('Three-bedroom apartment'), findsOneWidget);
      expect(find.text('Financing offers'), findsNothing);
      expect(find.byKey(const Key('property-call')), findsOneWidget);
      await tester.tap(find.byKey(const Key('property-enquire')));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('enquiry-name')), 'Abebe Kebede');
      await tester.enterText(find.byKey(const Key('enquiry-email')), 'abebe@example.com');
      await tester.enterText(find.byKey(const Key('enquiry-message')), 'Is it still available?');
      await tester.tap(find.byKey(const Key('enquiry-send')));
      await settle(tester);
      expect(market.enquiries.single['propertyId'], 'p1');
      expect(market.enquiries.single['listingId'], isNull);
    });

    testWidgets('the property is read again on the way back from the order form', (tester) async {
      final service = _Properties()..fresh = property({});
      await pump(tester, PropertyDetailScreen(property: property({})), service,
          more: [purchaseServiceProvider.overrideWithValue(_NoPurchases())]);
      expect(find.text('Purchase order'), findsOneWidget);
      await tester.tap(find.byKey(const Key('place-purchase-order')));
      await settle(tester);
      expect(find.byType(PurchaseOrderScreen), findsOneWidget);
      // An order was placed and the property is now reserved.
      service.fresh = property({'status': 'RESERVED'});
      Navigator.of(tester.element(find.byType(PurchaseOrderScreen))).pop();
      await settle(tester);
      expect(find.text('Not available'), findsOneWidget);
      expect(tester.widget<SecondaryAction>(find.byKey(const Key('place-purchase-order'))).onPressed, isNull);
    });

    testWidgets('a signed-in person writes a review; a failure stays in the form', (tester) async {
      final service = _Properties()..reviewFailure = const ApiException('You already reviewed this property.');
      await pump(tester, PropertyDetailScreen(property: property({})), service, signedIn: true);
      await tester.tap(find.byKey(const Key('write-review')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('review-send')));
      await tester.pump();
      expect(find.text('Write a few words about your experience.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('review-comment')), 'Great location');
      await tester.tap(find.byKey(const Key('review-star-4')));
      await tester.tap(find.byKey(const Key('review-send')));
      await settle(tester);
      expect(find.text('You already reviewed this property.'), findsOneWidget);
      expect(find.text('Great location'), findsOneWidget);

      service.reviewFailure = null;
      await tester.tap(find.byKey(const Key('review-send')));
      await settle(tester);
      expect(service.submitted, ['4:Great location']);
      expect(find.byKey(const Key('review-comment')), findsNothing);
    });
  });

  group('360° virtual tour', () {
    test('the property says whether it has a tour, and where the tour page is', () {
      expect(property({}).hasVirtualTour, isFalse);
      expect(property({'hasVirtualTour': false}).hasVirtualTour, isFalse);
      expect(property({'hasVirtualTour': true}).hasVirtualTour, isTrue);
      expect(property({}).tourUrl, '${ApiConfig.baseOrigin}/marketplace/properties/p1/tour');
    });

    test('the tour parses its scenes in order and its link', () {
      final tour = PropertyTour.fromJson({
        'externalUrl': 'https://kuula.co/share/abc',
        'scenes': [
          {'id': 'b', 'title': 'Kitchen', 'imageUrl': '/api/v1/uploads/properties/p1/b.jpg', 'sortOrder': 1, 'initialYaw': 90},
          {'id': 'a', 'title': 'Living room', 'imageUrl': '/api/v1/uploads/properties/p1/a.jpg', 'sortOrder': 0, 'initialYaw': null},
        ],
      });
      expect(tour.externalUrl, 'https://kuula.co/share/abc');
      expect(tour.scenes.map((s) => s.title), ['Living room', 'Kitchen']);
      expect(tour.scenes.first.fullImageUrl, '${ApiConfig.baseOrigin}/api/v1/uploads/properties/p1/a.jpg');
      expect(tour.scenes.last.initialYaw, 90);
      expect(tour.scenes.first.initialYaw, isNull);
      final blank = PropertyTour.fromJson({'externalUrl': '  ', 'scenes': []});
      expect(blank.externalUrl, isNull);
      expect(blank.isEmpty, isTrue);
    });

    testWidgets('no tour: no tour card, button or badge', (tester) async {
      await pump(tester, PropertyDetailScreen(property: property({}), openUrl: (_) async => fail('nothing to open')), _Properties());
      expect(find.byKey(const Key('property-tour')), findsNothing);
      expect(find.byKey(const Key('property-hero-tour')), findsNothing);
      expect(find.byKey(const Key('property-fact-tour')), findsNothing);
      expect(find.byKey(const Key('property-hero-details')), findsOneWidget);
    });

    testWidgets('a tour shows its card with the rooms and opens the tour page in the app', (tester) async {
      final opened = <Uri>[];
      final service = _Properties()
        ..tour = PropertyTour.fromJson({
          'scenes': [
            {'id': 'a', 'title': 'Living room', 'imageUrl': '/api/v1/uploads/properties/p1/a.jpg', 'sortOrder': 0},
            {'id': 'b', 'title': 'Kitchen', 'imageUrl': '/api/v1/uploads/properties/p1/b.jpg', 'sortOrder': 1},
          ]
        });
      await pump(
          tester,
          PropertyDetailScreen(
              property: property({'hasVirtualTour': true}),
              openUrl: (u) async {
                opened.add(u);
                return true;
              }),
          service);
      expect(find.byKey(const Key('property-tour')), findsOneWidget);
      expect(find.byKey(const Key('property-fact-tour')), findsOneWidget);
      expect(find.text('Living room'), findsOneWidget);
      expect(find.text('Kitchen'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('property-tour-start')));
      await tester.tap(find.byKey(const Key('property-tour-start')));
      await settle(tester);
      expect(opened.single.toString(), '${ApiConfig.baseOrigin}/marketplace/properties/p1/tour');

      await tester.ensureVisible(find.byKey(const Key('property-hero-tour')));
      await tester.tap(find.byKey(const Key('property-hero-tour')));
      await settle(tester);
      expect(opened, hasLength(2));
      expect(find.byKey(const Key('property-tour-error')), findsNothing);
    });

    testWidgets('a tour that cannot be opened says so in its card', (tester) async {
      await pump(tester, PropertyDetailScreen(property: property({'hasVirtualTour': true}), openUrl: (_) async => false), _Properties());
      await tester.ensureVisible(find.byKey(const Key('property-tour-start')));
      await tester.tap(find.byKey(const Key('property-tour-start')));
      await settle(tester);
      expect(find.byKey(const Key('property-tour-error')), findsOneWidget);
    });

    testWidgets('cards of properties with a tour carry the 360° badge', (tester) async {
      final service = _Properties()
        ..more = [
          property({'id': 'p2', 'title': 'Villa in CMC', 'hasVirtualTour': true}),
          property({'id': 'p3', 'title': 'Studio in Bole'}),
        ];
      await pump(tester, PropertyDetailScreen(property: property({})), service);
      expect(find.byKey(const Key('property-more-p2')), findsOneWidget);
      expect(find.byKey(const Key('property-more-p3')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('property-more-p2')), matching: find.byType(TourBadge)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('property-more-p3')), matching: find.byType(TourBadge)), findsNothing);
    });
  });

  group('company page', () {
    testWidgets('shows what the company offers, a phone to tap and the enquiry button', (tester) async {
      final properties = _Properties()..buildings = [const BuildingModel(id: 'b1', name: 'Ayat Block C', totalUnits: 36, availableUnits: 12)];
      final market = FakeMarketService();
      await pump(tester, const OrganizationDetailScreen(organizationId: 'org-1'), properties, market: market);
      expect(find.text('Real-estate developer'), findsOneWidget);
      expect(find.text('MT/AA/1/0001'), findsOneWidget);
      expect(find.text('+251 911223344'), findsOneWidget);
      expect(find.text('Buildings (1)'), findsOneWidget);
      expect(find.text('Ayat Block C'), findsOneWidget);
      expect(find.text('Properties (1)'), findsOneWidget);
      expect(find.text('Products (2)'), findsOneWidget);
      expect(find.text('Services (1)'), findsOneWidget);
      expect(find.text('Open tenders (1)'), findsOneWidget);
      expect(market.tenderCalls.single['status'], 'OPEN');
      expect(find.byKey(const Key('org-enquire')), findsOneWidget);
      // Company reviews are answered only to a signed-in person; a visitor is told so.
      expect(find.text('Sign in to read and write reviews of this company.'), findsOneWidget);

      await tester.tap(find.text('Ayat Block C'));
      await settle(tester);
      expect(find.byType(BuildingDetailScreen), findsOneWidget);
    });

    testWidgets('a company with dozens of properties builds only the cards near the screen', (tester) async {
      // Merit Properties has 38, each with large photos: built all at once, the phone closed the app.
      final properties = _Properties()..more = [for (var i = 0; i < 38; i++) property({'id': 'p$i', 'title': 'Shop $i'})];
      await pump(tester, const OrganizationDetailScreen(organizationId: 'org-1'), properties, market: FakeMarketService());

      expect(tester.widgetList(find.byType(PropertyCard)).length, lessThan(20));

      // The rest come as the page is scrolled, down to the last one and the reviews after it.
      await tester.scrollUntilVisible(find.text('Shop 37'), 600, scrollable: find.descendant(of: find.byKey(const Key('org-page')), matching: find.byType(Scrollable)).first);
      expect(find.text('Shop 37'), findsOneWidget);
      expect(tester.widgetList(find.byType(PropertyCard)).length, lessThan(20));
    });

    testWidgets('a company with nothing listed shows no empty catalogue sections', (tester) async {
      final market = FakeMarketService()
        ..products = []
        ..services = []
        ..allTenders = [];
      await pump(tester, const OrganizationDetailScreen(organizationId: 'org-1'), _Properties(), market: market,
          orgs: _Orgs()..reviewsNeedSignIn = false);
      expect(find.textContaining('Products ('), findsNothing);
      expect(find.textContaining('Open tenders ('), findsNothing);
      expect(find.text('No reviews yet.'), findsOneWidget);
    });
  });

  testWidgets('a building shows its numbers and its units', (tester) async {
    final properties = _Properties()
      ..buildings = [
        const BuildingModel(id: 'b1', name: 'Ayat Block C', totalUnits: 36, availableUnits: 12, occupiedUnits: 24, totalFloors: 8)
      ]
      ..units = [property({'id': 'u1', 'title': 'Unit 4B'})];
    await pump(tester, const BuildingDetailScreen(buildingId: 'b1'), properties);
    expect(find.text('Ayat Block C'), findsOneWidget);
    expect(find.text('36'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Units (1)'), findsOneWidget);
    expect(find.text('Unit 4B'), findsOneWidget);
    expect(find.byType(ReviewsSection), findsNothing);
  });

  testWidgets('a building with a 360° tour opens its tour page, and photos show at the top', (tester) async {
    final properties = _Properties()
      ..buildings = [
        BuildingModel.fromJson({
          'id': 'b1',
          'name': 'Merit Piassa Shops',
          'hasVirtualTour': true,
          'images': [
            {'id': 'm1', 'imageUrl': '/api/v1/uploads/buildings/b1/front.webp', 'isPrimary': true}
          ],
        })
      ]
      ..units = [];
    Uri? opened;
    await pump(
        tester,
        BuildingDetailScreen(
            buildingId: 'b1',
            openUrl: (u) async {
              opened = u;
              return true;
            }),
        properties);
    expect(find.byKey(const Key('building-photos')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('building-tour-start')), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('building-tour-start')));
    await tester.pumpAndSettle();
    expect(opened?.path, '/marketplace/buildings/b1/tour');
  });

  testWidgets('a photo opens full screen on top, and the close button closes it', (tester) async {
    final properties = _Properties()
      ..buildings = [
        BuildingModel.fromJson({
          'id': 'b1',
          'name': 'Merit Piassa Shops',
          'images': [
            {'id': 'm1', 'imageUrl': '/api/v1/uploads/buildings/b1/front.webp', 'isPrimary': true},
            {'id': 'm2', 'imageUrl': '/api/v1/uploads/buildings/b1/lobby.webp'}
          ],
        })
      ]
      ..units = [];
    await pump(tester, const BuildingDetailScreen(buildingId: 'b1'), properties);
    await tester.tap(find.byKey(const Key('building-photo-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-viewer')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('photo-viewer')), matching: find.text('1 / 2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('photo-viewer-next')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('photo-viewer')), matching: find.text('2 / 2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('photo-viewer-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-viewer')), findsNothing);
  });
}
