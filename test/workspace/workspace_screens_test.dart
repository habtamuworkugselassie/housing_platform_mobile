import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/core/widgets/account_button.dart';
import 'package:housing_platform_mobile/features/workspace/screens/seller_listing_form_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/seller_listings_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/seller_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/seller_orders_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/seller_quotes_screen.dart';
import 'package:housing_platform_mobile/features/workspace/screens/workspace_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';

import 'seller_fakes.dart';

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

void main() {
  group('account menu', () {
    Future<void> openMenu(WidgetTester tester, {required List<String> roles, required bool company}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: sellerOverrides(FakeSellerService(), roles: roles, organization: company ? abay : null),
        child: const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topRight, child: AccountButton()))),
      ));
      await settle(tester);
      await tester.tap(find.byKey(const Key('account-button')));
      await settle(tester);
    }

    testWidgets('a seller gets "Company workspace", which opens the workspace', (tester) async {
      await openMenu(tester, roles: ['SUPPLIER'], company: true);
      expect(find.text('Company workspace'), findsOneWidget);
      await tester.tap(find.byKey(const Key('menu-workspace')));
      await settle(tester);
      expect(find.byType(WorkspaceScreen), findsOneWidget);
    });

    testWidgets('a buyer with a company gets it too', (tester) async {
      await openMenu(tester, roles: ['BUYER'], company: true);
      expect(find.byKey(const Key('menu-workspace')), findsOneWidget);
    });

    testWidgets('a buyer without a company, or an admin, does not', (tester) async {
      await openMenu(tester, roles: ['BUYER'], company: false);
      expect(find.byKey(const Key('menu-workspace')), findsNothing);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets('an admin does not', (tester) async {
      await openMenu(tester, roles: ['ADMIN', 'SUPPLIER'], company: true);
      expect(find.byKey(const Key('menu-workspace')), findsNothing);
    });
  });

  group('workspace home', () {
    testWidgets('a supplier sees its company, the Sell figures, what needs attention and the Sell tiles', (tester) async {
      final seller = FakeSellerService()..quoteRows = [sellerQuote(), sellerQuote(id: 'q2', status: 'QUOTED')];
      await pumpSeller(tester, const WorkspaceScreen(), seller, roles: ['SUPPLIER', 'BUYER']);
      expect(find.text('Abay Cement PLC'), findsOneWidget);
      expect(find.text('Under review'), findsOneWidget);
      expect(find.text('Gold sponsor'), findsOneWidget);
      expect(find.text('Construction material supplier'), findsOneWidget);
      expect(find.byKey(const Key('kpi-listings')), findsOneWidget);
      expect(find.byKey(const Key('kpi-quotes')), findsOneWidget);
      expect(find.byKey(const Key('kpi-orders')), findsOneWidget);
      // 1 placed + 2 paid orders to act on, 4 on the way.
      expect(find.descendant(of: find.byKey(const Key('kpi-orders')), matching: find.text('3')), findsOneWidget);
      expect(find.text('4 on the way'), findsOneWidget);
      expect(find.text('1 quote requests waiting for a reply'), findsOneWidget);
      expect(find.text('1 new orders to accept'), findsOneWidget);
      expect(find.text('2 paid orders to dispatch'), findsOneWidget);
      expect(find.text('Add a company logo'), findsOneWidget);
      expect(find.text('Sell'), findsOneWidget);
      for (final id in ['listings', 'quotes', 'orders', 'myOrders', 'myQuotes', 'purchases']) {
        expect(find.byKey(Key('ws-$id')), findsOneWidget, reason: id);
      }

      await tapKey(tester, 'ws-quotes');
      expect(find.byType(SellerQuotesScreen), findsOneWidget);
    });

    testWidgets('a contractor sells services: "Services", no orders tile', (tester) async {
      await pumpSeller(tester, const WorkspaceScreen(), FakeSellerService(),
          organization: const MyOrganization(id: 'o', name: 'Selam Builders', type: 'CONTRACTOR', status: 'APPROVED'));
      expect(find.text('Services'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.byKey(const Key('ws-orders')), findsNothing);
      expect(find.byKey(const Key('kpi-orders')), findsNothing);
      expect(find.byKey(const Key('ws-listings')), findsOneWidget);
    });

    testWidgets('a seller with no listings is asked to add the first; no company shows the register note', (tester) async {
      final seller = FakeSellerService()..listingRows = [];
      await pumpSeller(tester, const WorkspaceScreen(), seller, organization: null);
      expect(find.byKey(const Key('workspace-no-company')), findsOneWidget);
      expect(find.byKey(const Key('attention-first-listing')), findsOneWidget);
    });
  });

  group('seller quotes', () {
    testWidgets('sends a quote with what was typed, and the request becomes quoted', (tester) async {
      final seller = FakeSellerService();
      await pumpSeller(tester, const SellerQuotesScreen(), seller);
      expect(find.text('Waiting for your quote'), findsOneWidget);
      await tapKey(tester, 'quote-q1');
      expect(find.text('Sara Bekele · Sunrise Homes'), findsOneWidget);
      // Prefilled from the listing's price and the requested quantity.
      expect(find.text('Total: ETB 200,000'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('quote-unit-price')), '950');
      await tester.enterText(find.byKey(const Key('quote-lead-time')), '5');
      await settle(tester);
      expect(find.text('Total: ETB 190,000'), findsOneWidget);
      await tapKey(tester, 'quote-send');
      expect(seller.calls, ['quote:q1']);
      expect(seller.bodies.single, containsPair('unitPrice', 950.0));
      expect(seller.bodies.single, containsPair('quantity', 200.0));
      expect(seller.bodies.single, containsPair('leadTimeDays', 5));
      expect(find.text('Quote sent. The buyer has been told.'), findsOneWidget);
      expect(find.text('Send a new quote'), findsOneWidget);
    });

    testWidgets('a failure stays on the form and keeps what was typed', (tester) async {
      final seller = FakeSellerService()..failure = const ValidationException('Unit price must be positive');
      await pumpSeller(tester, const SellerQuotesScreen(), seller);
      await tapKey(tester, 'quote-q1');
      await tester.enterText(find.byKey(const Key('quote-unit-price')), '875');
      await tapKey(tester, 'quote-send');
      expect(find.text('Unit price must be positive'), findsOneWidget);
      expect(find.text('875'), findsOneWidget);
    });

    testWidgets('declining asks for the reason in a sheet', (tester) async {
      final seller = FakeSellerService();
      await pumpSeller(tester, const SellerQuotesScreen(), seller);
      await tapKey(tester, 'quote-q1');
      await tapKey(tester, 'quote-decline');
      await tester.enterText(find.byKey(const Key('action-sheet-text')), 'Out of stock until March');
      await tapKey(tester, 'action-sheet-submit');
      expect(seller.calls, ['decline:q1:Out of stock until March']);
      expect(find.text('Request declined.'), findsOneWidget);
      expect(find.byKey(const Key('quote-send')), findsNothing);
    });
  });

  group('seller orders', () {
    testWidgets('the counts filter the list', (tester) async {
      final seller = FakeSellerService()
        ..orderRows = [sellerOrder(), sellerOrder(id: 'o2', status: 'PAID', actions: const ['dispatch'])];
      await pumpSeller(tester, const SellerOrdersScreen(), seller);
      expect(find.byKey(const Key('order-o1')), findsOneWidget);
      expect(find.byKey(const Key('order-o2')), findsOneWidget);
      await tapKey(tester, 'stat-PAID');
      expect(find.byKey(const Key('order-o1')), findsNothing);
      expect(find.byKey(const Key('order-o2')), findsOneWidget);
    });

    testWidgets('shows only what the server allows; accept sends the note from its sheet', (tester) async {
      final seller = FakeSellerService();
      await pumpSeller(tester, const SellerOrderDetailScreen(orderId: 'o1'), seller);
      expect(find.byKey(const Key('order-accept')), findsOneWidget);
      expect(find.byKey(const Key('order-reject')), findsOneWidget);
      expect(find.byKey(const Key('order-dispatch')), findsNothing);
      expect(find.byKey(const Key('order-confirm-payment')), findsNothing);
      await tapKey(tester, 'order-accept');
      await tester.enterText(find.byKey(const Key('action-sheet-text')), 'Delivery on Monday');
      await tapKey(tester, 'action-sheet-submit');
      expect(seller.calls, ['accept:o1:Delivery on Monday']);
      expect(find.text('Order accepted.'), findsOneWidget);
      expect(find.byKey(const Key('order-accept')), findsNothing);
    });

    testWidgets('withdrawing from a paid sale needs a reason; a failure stays in the sheet', (tester) async {
      final seller = FakeSellerService()
        ..orderRows = [sellerOrder(status: 'PAID', actions: const ['sellerCancel', 'dispatch'])];
      await pumpSeller(tester, const SellerOrderDetailScreen(orderId: 'o1'), seller);
      await tapKey(tester, 'order-seller-cancel');
      await tapKey(tester, 'action-sheet-submit');
      expect(find.text('Please fill this in.'), findsOneWidget);
      expect(seller.calls, isEmpty);

      seller.failure = const ServerException('The refund could not be started');
      await tester.enterText(find.byKey(const Key('action-sheet-text')), 'Factory fire');
      await tapKey(tester, 'action-sheet-submit');
      expect(find.text('The refund could not be started'), findsOneWidget);
      expect(find.text('Factory fire'), findsOneWidget);

      seller.failure = null;
      await tapKey(tester, 'action-sheet-submit');
      expect(seller.calls, ['reject:o1:Factory fire']);
      expect(find.byKey(const Key('action-sheet-text')), findsNothing);
    });

    testWidgets('a requested return can be approved or declined; disputes ask what went wrong', (tester) async {
      final seller = FakeSellerService()
        ..orderRows = [
          sellerOrder(
              status: 'DELIVERED',
              actions: const ['decideReturn', 'openDispute'],
              extra: {'returnStatus': 'REQUESTED', 'returnReason': 'Bags were torn'}),
        ];
      await pumpSeller(tester, const SellerOrderDetailScreen(orderId: 'o1'), seller);
      expect(find.text('Bags were torn'), findsWidgets);
      await tapKey(tester, 'order-return-decline');
      await tester.enterText(find.byKey(const Key('action-sheet-text')), 'Torn on site, not in transit');
      await tapKey(tester, 'action-sheet-submit');
      expect(seller.calls.single, 'declineReturn:o1:Torn on site, not in transit');
    });
  });

  group('seller listings', () {
    testWidgets('shows counts and the return policy; publish and archive', (tester) async {
      final seller = FakeSellerService()..listingRows = [sellerListing(), sellerListing(id: 'l2', status: 'PUBLISHED', title: 'Rebar')];
      await pumpSeller(tester, const SellerListingsScreen(), seller);
      expect(find.text('No returns accepted'), findsOneWidget);
      expect(find.text('Views'), findsOneWidget);
      expect(find.text('24'), findsOneWidget); // 12 + 12 views
      expect(find.byKey(const Key('listing-pause-l2')), findsOneWidget);

      await tapKey(tester, 'listing-publish-l1');
      expect(seller.calls, ['publish:l1']);
      expect(find.text('Sent for review. It goes live once an admin approves it.'), findsOneWidget);

      await tapKey(tester, 'listing-archive-l2');
      await tapKey(tester, 'action-sheet-submit');
      expect(seller.calls.last, 'archive:l2');
      expect(find.byKey(const Key('listing-l2')), findsNothing);
    });

    testWidgets('a failed publish is shown on the page', (tester) async {
      final seller = FakeSellerService()..failure = const ValidationException('A price is required');
      await pumpSeller(tester, const SellerListingsScreen(), seller);
      await tapKey(tester, 'listing-publish-l1');
      expect(find.text('A price is required'), findsOneWidget);
    });

    testWidgets('the return policy is edited in a sheet', (tester) async {
      final seller = FakeSellerService();
      await pumpSeller(tester, const SellerListingsScreen(), seller);
      await tapKey(tester, 'return-policy-edit');
      await tapKey(tester, 'returns-FINITE_WINDOW');
      await tapKey(tester, 'returns-save');
      expect(find.text('Enter 1 to 90 days.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('returns-days')), '14');
      await tapKey(tester, 'returns-save');
      expect(seller.bodies.single, {'type': 'FINITE_WINDOW', 'windowDays': 14, 'fees': 'CUSTOMER_PAYS', 'notes': null});
      expect(find.text('Returns accepted within 14 days, the buyer pays return shipping'), findsOneWidget);
    });

    testWidgets('waiting for approval to join the company: the listings show, nothing can be changed', (tester) async {
      final seller = FakeSellerService()..listingRows = [sellerListing(), sellerListing(id: 'l2', status: 'PUBLISHED', title: 'Rebar')];
      tester.view.physicalSize = const Size(1080, 6400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...sellerOverrides(seller),
          myJoinRequestProvider.overrideWith((ref) async => const JoinRequest(id: 'j1', organizationId: 'o1', status: 'PENDING')),
        ],
        child: const MaterialApp(home: SellerListingsScreen()),
      ));
      await settle(tester);
      expect(find.byKey(const Key('listing-l1')), findsOneWidget);
      expect(find.text('Rebar'), findsOneWidget);
      expect(find.text('No returns accepted'), findsOneWidget);
      for (final key in ['listing-new', 'listing-publish-l1', 'listing-pause-l2', 'listing-archive-l1', 'listing-archive-l2', 'return-policy-edit']) {
        expect(find.byKey(Key(key)), findsNothing, reason: key);
      }
      expect(find.text('Edit'), findsNothing);
    });
  });

  group('listing form', () {
    testWidgets('a new product: category, required specifications, price; saved as a draft', (tester) async {
      final seller = FakeSellerService();
      await pumpSeller(tester, const SellerListingFormScreen(), seller);
      expect(find.byKey(const Key('listing-images-after-save')), findsOneWidget);

      await tapKey(tester, 'listing-save-draft');
      expect(find.text('Choose a category and give the listing a title.'), findsOneWidget);
      expect(seller.calls, isEmpty);

      await tapKey(tester, 'listing-group');
      await tester.tap(find.text('Construction materials').last);
      await settle(tester);
      await tapKey(tester, 'listing-category-g1');
      await tester.tap(find.text('Cement').last);
      await settle(tester);
      expect(find.text('Product listing · compared per bag'), findsOneWidget);
      expect(find.byKey(const Key('listing-attr-grade')), findsOneWidget);
      expect(find.byKey(const Key('listing-stock')), findsOneWidget);
      expect(find.byKey(const Key('listing-scope')), findsNothing);

      await tester.enterText(find.byKey(const Key('listing-title')), 'OPC cement 42.5N');
      await tester.enterText(find.byKey(const Key('listing-unitPrice')), '1150');
      await tester.enterText(find.byKey(const Key('listing-stock')), '300');
      await tester.enterText(find.byKey(const Key('listing-attr-bagWeightKg')), '50');
      await tapKey(tester, 'listing-save-draft');
      expect(find.text('Required.'), findsOneWidget); // grade
      expect(seller.calls, isEmpty);

      await tapKey(tester, 'listing-attr-grade');
      await tester.tap(find.text('42.5N').last);
      await settle(tester);
      await tapKey(tester, 'listing-save-draft');
      expect(seller.calls, ['create']);
      final body = seller.bodies.single;
      expect(body['categoryId'], 'c1');
      expect(body['title'], 'OPC cement 42.5N');
      expect(body['unitPrice'], 1150.0);
      expect(body['stockQty'], 300.0);
      expect(body['unit'], 'bag'); // the category's base unit when none is typed
      expect(body['attributes'], {'grade': '42.5N', 'bagWeightKg': '50'});
      expect(body['scopeOfWork'], '');
      expect(body['publish'], false);
      expect(find.text('Saved as draft.'), findsOneWidget);
      // Saved once: pictures can now be added.
      expect(find.byKey(const Key('listing-add-images')), findsOneWidget);
    });

    testWidgets('a service asks for scope, not stock; save and publish', (tester) async {
      final seller = FakeSellerService();
      await pumpSeller(tester, const SellerListingFormScreen(), seller);
      await tapKey(tester, 'listing-group');
      await tester.tap(find.text('Construction services').last);
      await settle(tester);
      await tapKey(tester, 'listing-category-g2');
      await tester.tap(find.text('Architectural design').last);
      await settle(tester);
      expect(find.byKey(const Key('listing-stock')), findsNothing);
      expect(find.byKey(const Key('listing-scope')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('listing-title')), 'Villa design');
      await tapKey(tester, 'listing-price-model');
      await tester.tap(find.text('On request').last);
      await settle(tester);
      await tester.enterText(find.byKey(const Key('listing-scope')), 'Concept to permit drawings');
      await tapKey(tester, 'listing-save-publish');
      final body = seller.bodies.single;
      expect(body['priceModel'], 'ON_REQUEST');
      expect(body['unitPrice'], isNull);
      expect(body['stockQty'], isNull);
      expect(body['scopeOfWork'], 'Concept to permit drawings');
      expect(body['publish'], true);
      expect(find.text('Sent for review. It goes live once an admin approves it.'), findsOneWidget);
    });

    testWidgets('editing: the listing is filled in, pictures are added and removed, a failure keeps the form', (tester) async {
      final seller = FakeSellerService();
      final picked = [XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'site.jpg', path: 'site.jpg')];
      await pumpSeller(tester, SellerListingFormScreen(listingId: 'l1', pickImages: () async => picked), seller);
      expect(find.text('OPC cement 42.5N'), findsOneWidget);
      expect(find.text('1000'), findsOneWidget);

      await tapKey(tester, 'listing-add-images');
      expect(seller.calls, ['images:l1:site.jpg']);
      await tapKey(tester, 'listing-image-remove-img1');
      expect(seller.calls.last, 'removeImage:l1:img1');

      seller.failure = const ValidationException('Title is too long');
      await tester.enterText(find.byKey(const Key('listing-title')), 'A much longer title');
      await tapKey(tester, 'listing-save-draft');
      expect(find.text('Title is too long'), findsOneWidget);
      expect(find.text('A much longer title'), findsOneWidget);
    });
  });
}
