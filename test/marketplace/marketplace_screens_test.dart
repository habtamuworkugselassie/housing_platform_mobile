import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/core/widgets/enquiry_sheet.dart';
import 'package:housing_platform_mobile/features/directory/screens/directory_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listing_detail_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listings_browse.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/organization_list_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/tender_detail_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/tenders_browse.dart';

import 'market_fakes.dart';

Future<void> pump(WidgetTester tester, Widget child, FakeMarketService market, {FakeOrganizationService? orgs, bool scaffold = true}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      marketServiceProvider.overrideWithValue(market),
      organizationServiceProvider.overrideWithValue(orgs ?? FakeOrganizationService()),
      sponsorshipServiceProvider.overrideWithValue(FakeSponsorshipService()),
    ],
    child: MaterialApp(home: scaffold ? Scaffold(body: child) : child),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('products and services', () {
    testWidgets('lists products with price and seller, and only categories in use', (tester) async {
      final market = FakeMarketService();
      await pump(tester, const ListingsBrowse(kind: 'PRODUCT'), market);
      expect(market.listingCalls.single['kind'], 'PRODUCT');
      expect(find.text('OPC cement 42.5N'), findsOneWidget);
      expect(find.text('ETB 1,200 / bag'), findsOneWidget);
      expect(find.text('Price on request'), findsOneWidget);
      expect(find.text('Abay Cement PLC'), findsNWidgets(2));
      expect(find.text('Steel'), findsOneWidget);
      expect(find.text('Glass'), findsNothing); // nothing published in it
      expect(find.text('Finishing works'), findsNothing); // a service category
    });

    testWidgets('category, verified-only and search are sent to the API', (tester) async {
      final market = FakeMarketService()..products = [aListing('a', 'A'), aListing('b', 'B', verified: false)];
      await pump(tester, const ListingsBrowse(kind: 'PRODUCT'), market);
      await tester.tap(find.text('Steel'));
      await tester.pumpAndSettle();
      expect(market.listingCalls.last['category'], 'materials-steel');

      await tester.tap(find.byKey(const Key('verified-only')));
      await tester.pumpAndSettle();
      expect(market.listingCalls.last['verified'], isTrue);
      expect(find.text('B'), findsNothing);

      await tester.enterText(find.byType(TextField), 'rebar');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(market.listingCalls.last['q'], 'rebar');
      expect(market.listingCalls.last['page'], 0);
    });

    testWidgets('a failed load says so and can be retried', (tester) async {
      final market = FakeMarketService()..fail = true;
      await pump(tester, const ListingsBrowse(kind: 'SERVICE'), market);
      expect(find.textContaining('Could not load services'), findsOneWidget);
      market.fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Floor tiling'), findsOneWidget);
    });

    testWidgets('an empty result says so', (tester) async {
      final market = FakeMarketService()..services = [];
      await pump(tester, const ListingsBrowse(kind: 'SERVICE'), market);
      expect(find.text('No services match this yet.'), findsOneWidget);
    });

    testWidgets('opening a product shows its page with the enquiry button', (tester) async {
      final market = FakeMarketService();
      await pump(tester, const ListingsBrowse(kind: 'PRODUCT'), market);
      await tester.tap(find.text('OPC cement 42.5N'));
      await tester.pumpAndSettle();
      expect(find.byType(ListingDetailScreen), findsOneWidget);
      expect(find.byKey(const Key('listing-price')), findsOneWidget);
      expect(find.byKey(const Key('seller-card')), findsOneWidget);
      expect(find.text('Enquire'), findsOneWidget);
    });
  });

  group('enquiry form', () {
    testWidgets('validates, sends for the listing, and confirms', (tester) async {
      final market = FakeMarketService();
      await pump(tester, const SingleChildScrollView(child: EnquiryForm(subject: 'OPC cement', listingId: 'id-1')), market);
      await tester.tap(find.byKey(const Key('enquiry-send')));
      await tester.pump();
      expect(find.text('Enter your name.'), findsOneWidget);
      expect(find.text('Enter a valid email.'), findsOneWidget);
      expect(market.enquiries, isEmpty);

      await tester.enterText(find.byKey(const Key('enquiry-name')), 'Abebe Kebede');
      await tester.enterText(find.byKey(const Key('enquiry-email')), 'abebe@example.com');
      await tester.enterText(find.byKey(const Key('enquiry-message')), 'Do you deliver to Adama?');
      await tester.tap(find.byKey(const Key('enquiry-send')));
      await tester.pumpAndSettle();
      expect(market.enquiries.single['listingId'], 'id-1');
      expect(market.enquiries.single['propertyId'], isNull);
      expect(find.text('Enquiry sent'), findsOneWidget);
    });

    testWidgets('a failure is shown in the form and what was typed is kept', (tester) async {
      final market = FakeMarketService()..enquiryFailure = const ApiException('Too many enquiries. Try again later.');
      await pump(tester, const SingleChildScrollView(child: EnquiryForm(subject: 'A company', organizationId: 'o1')), market);
      await tester.enterText(find.byKey(const Key('enquiry-name')), 'Abebe Kebede');
      await tester.enterText(find.byKey(const Key('enquiry-email')), 'abebe@example.com');
      await tester.enterText(find.byKey(const Key('enquiry-message')), 'Please call me.');
      await tester.tap(find.byKey(const Key('enquiry-send')));
      await tester.pumpAndSettle();
      expect(find.text('Too many enquiries. Try again later.'), findsOneWidget);
      expect(find.text('Please call me.'), findsOneWidget);
      expect(find.text('Enquiry sent'), findsNothing);
    });
  });

  group('tenders', () {
    testWidgets('lists tenders and filters by status', (tester) async {
      final market = FakeMarketService();
      await pump(tester, const TendersBrowse(), market);
      expect(find.text('Finishing works, Block A'), findsOneWidget);
      expect(find.text('Lift supply'), findsOneWidget);
      await tester.tap(find.text('Open').first);
      await tester.pumpAndSettle();
      expect(market.tenderCalls.last['status'], 'OPEN');
      expect(find.text('Lift supply'), findsNothing);
      expect(find.text('Finishing works, Block A'), findsOneWidget);
    });

    testWidgets('a tender page shows the tender and keeps the website as a secondary link', (tester) async {
      final market = FakeMarketService();
      await pump(tester, const TenderDetailScreen(reference: 'TND-1'), market, scaffold: false);
      expect(find.text('Finishing works, Block A'), findsOneWidget);
      expect(find.text('Open on the website'), findsOneWidget);
      expect(find.text('Bid on the website'), findsNothing);
      expect(find.text('Undisclosed'), findsOneWidget);
      expect(find.text('Bids received'), findsNothing); // sealed until the opening
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('directory', () {
    testWidgets('shows the eight company types and at most eight sponsors', (tester) async {
      final orgs = FakeOrganizationService();
      await pump(tester, const DirectoryScreen(), FakeMarketService(), orgs: orgs, scaffold: false);
      expect(find.text('Sponsors'), findsOneWidget);
      expect(find.text('Banks'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Media companies'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Media companies'), findsOneWidget);
      // Products are not offered here: that is the Marketplace.
      expect(find.text('Products'), findsNothing);

      await tester.scrollUntilVisible(find.text('Banks'), -200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Banks'));
      await tester.pumpAndSettle();
      expect(orgs.askedTypes, ['BANK']);
      expect(find.text('Awash Bank'), findsOneWidget);
    });

    testWidgets('a company list can be searched by name or city', (tester) async {
      await pump(tester, const OrganizationListScreen(organizationType: 'BANK', title: 'Banks'), FakeMarketService(), scaffold: false);
      expect(find.text('Dashen Bank'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'bahir');
      await tester.pump();
      expect(find.text('Dashen Bank'), findsOneWidget);
      expect(find.text('Awash Bank'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text('No company matches your search'), findsOneWidget);
    });
  });
}
