import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/models/order_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/order_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listing_detail_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/my_quotes_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/product_order_create_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/product_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/orders/widgets/quote_request_sheet.dart';
import 'package:housing_platform_mobile/features/purchase/widgets/purchase_account_step.dart';
import 'package:image_picker/image_picker.dart';

import '../marketplace/market_fakes.dart';

const cement = MarketListing(
  id: 'l1',
  slug: 'cement',
  kind: 'PRODUCT',
  categoryName: 'Cement',
  title: 'OPC cement 42.5N',
  priceModel: 'PER_UNIT',
  unitPrice: 1000,
  unit: 'bag',
  vatInclusive: false,
  minOrderQty: 10,
  stockQty: 500,
  seller: seller,
);

ProductOrder order({String status = 'PLACED', List<String> actions = const ['cancel'], String method = 'ON_DELIVERY', bool bank = false}) =>
    ProductOrder.fromJson({
      'id': 'o1',
      'orderNumber': 'ORD-2026-0001',
      'seller': {'id': 'org-1', 'name': 'Abay Cement PLC'},
      'status': status,
      'paymentMethod': method,
      'paymentStatus': 'NONE',
      'subtotal': 20000,
      'vatAmount': 3000,
      'total': 23000,
      'deliveryAddress': 'Bole, Addis Ababa',
      'transferReference': 'ORD-2026-0001',
      'bankAccount': bank ? {'bankName': 'Awash Bank', 'accountNumber': '0132000'} : null,
      'items': [
        {'title': 'OPC cement 42.5N', 'unit': 'bag', 'quantity': 20, 'unitPrice': 1000, 'lineTotal': 20000}
      ],
      'history': [
        {'status': 'PLACED', 'at': '2026-12-14T10:00:00'}
      ],
      'actions': actions,
      'createdAt': '2026-12-14T10:00:00',
    });

class FakeOrders extends OrderService {
  FakeOrders() : super(ApiClient());
  Object? failure;
  ProductOrder current = order();
  List<QuoteRequest> quotes = [];
  final List<Map<String, dynamic>> placed = [];
  final List<Map<String, dynamic>> quoteRequests = [];
  final List<String> calls = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<ProductOrder> place({
    required String listingId,
    required double quantity,
    required String paymentMethod,
    String? deliveryAddress,
    String? deliveryRegion,
    String? contactPhone,
    String? contactEmail,
    String? notes,
  }) async {
    _guard();
    placed.add({'listingId': listingId, 'quantity': quantity, 'paymentMethod': paymentMethod, 'address': deliveryAddress, 'phone': contactPhone});
    return current;
  }

  @override
  Future<ProductOrder> one(String id) async => current;
  @override
  Future<ProductOrder> cancel(String id, {String? reason}) async {
    _guard();
    calls.add('cancel');
    return current = order(status: 'CANCELLED', actions: const []);
  }

  @override
  Future<ProductOrder> uploadSlip(String id, List<int> bytes, String fileName, {String? reference}) async {
    _guard();
    calls.add('slip:$fileName:$reference:${bytes.length}');
    return current;
  }

  @override
  Future<ProductOrder> confirmDelivery(String id) async {
    calls.add('delivered');
    return current = order(status: 'DELIVERED', actions: const []);
  }

  @override
  Future<QuoteRequest> requestQuote({required String listingId, double? quantity, String? unit, String? message, String? deliveryRegion}) async {
    _guard();
    quoteRequests.add({'listingId': listingId, 'quantity': quantity, 'message': message});
    return QuoteRequest(id: 'q1', listingTitle: 'x', seller: seller);
  }

  @override
  Future<List<QuoteRequest>> myQuotes() async => [...quotes];
  @override
  Future<QuoteRequest> cancelQuote(String id) async {
    calls.add('cancelQuote:$id');
    return QuoteRequest(id: id, listingTitle: 'Rebar 12mm', seller: seller, status: 'CANCELLED');
  }

  @override
  Future<ProductOrder> acceptQuote(String requestId, String quoteId,
      {required String paymentMethod, String? deliveryAddress, String? deliveryRegion, String? contactPhone}) async {
    _guard();
    calls.add('accept:$requestId:$quoteId:$paymentMethod');
    return current;
  }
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

Future<void> pump(WidgetTester tester, Widget screen, FakeOrders orders, {FakeMarketService? market, bool signedIn = true}) async {
  tester.view.physicalSize = const Size(1080, 5200);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      orderServiceProvider.overrideWithValue(orders),
      marketServiceProvider.overrideWithValue(market ?? FakeMarketService()),
      if (signedIn) authProvider.overrideWith((ref) => AuthNotifier(_SignedIn(), _Me())),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('only a fixed-price product in stock can be ordered outright', () {
    expect(canOrderNow(cement), isTrue);
    expect(canOrderNow(aListing('a', 'A')), isFalse); // price on request
    expect(canOrderNow(aListing('s', 'S', kind: 'SERVICE', price: 500)), isFalse);
    const soldOut = MarketListing(id: 'x', slug: 'x', kind: 'PRODUCT', categoryName: '', title: 'x', priceModel: 'FIXED', unitPrice: 5, stockQty: 0, seller: seller);
    expect(canOrderNow(soldOut), isFalse);
    // VAT is added to the estimate only when the listed price leaves it out.
    expect(orderEstimate(cement, 20), 23000);
  });

  group('product page', () {
    testWidgets('a product with a fixed price offers Order now; others offer a quote', (tester) async {
      final market = FakeMarketService()..products = [cement, aListing('rebar-b', 'Rebar 12mm')];
      await pump(tester, const ListingDetailScreen(slug: 'cement'), FakeOrders(), market: market);
      expect(find.byKey(const Key('order-now-button')), findsOneWidget);
      expect(find.text('Request a quote instead'), findsOneWidget);
      expect(find.byKey(const Key('enquire-button')), findsOneWidget);

      await pump(tester, const ListingDetailScreen(key: ValueKey('second'), slug: 'rebar-b'), FakeOrders(), market: market);
      expect(find.byKey(const Key('order-now-button')), findsNothing);
      expect(find.text('Request a quote'), findsOneWidget);
    });

    testWidgets('a visitor who taps Order now is offered an account first', (tester) async {
      final market = FakeMarketService()..products = [cement];
      await pump(tester, const ListingDetailScreen(slug: 'cement'), FakeOrders(), market: market, signedIn: false);
      await tester.tap(find.byKey(const Key('order-now-button')));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseAccountStep), findsOneWidget);
      expect(find.byType(ProductOrderCreateScreen), findsNothing);
    });
  });

  group('order form', () {
    testWidgets('validates, shows the estimate, places the order and opens it', (tester) async {
      final orders = FakeOrders();
      await pump(tester, const ProductOrderCreateScreen(listing: cement), orders);
      // Starts at the minimum order: 10 bags, VAT added.
      expect(tester.widget<Text>(find.byKey(const Key('order-estimate'))).data, 'ETB 11,500');
      await tester.enterText(find.byKey(const Key('order-quantity')), '5');
      await tester.tap(find.byKey(const Key('order-submit')));
      await tester.pump();
      expect(find.text('The minimum order is 10 bag.'), findsOneWidget);
      expect(find.text('Enter where to deliver.'), findsOneWidget);
      expect(orders.placed, isEmpty);

      await tester.enterText(find.byKey(const Key('order-quantity')), '20');
      await tester.enterText(find.byKey(const Key('order-address')), 'Bole, Addis Ababa');
      await tester.enterText(find.byKey(const Key('order-phone')), '+251911223344');
      await tester.tap(find.byKey(const Key('pay-BANK_TRANSFER')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('order-estimate'))).data, 'ETB 23,000');
      await tester.tap(find.byKey(const Key('order-submit')));
      await tester.pumpAndSettle();
      expect(orders.placed.single, {'listingId': 'l1', 'quantity': 20.0, 'paymentMethod': 'BANK_TRANSFER', 'address': 'Bole, Addis Ababa', 'phone': '+251911223344'});
      expect(find.byType(ProductOrderDetailScreen), findsOneWidget);
      expect(find.byKey(const Key('order-placed')), findsOneWidget);
    });

    testWidgets('a refusal from the server is shown in the form and nothing is lost', (tester) async {
      final orders = FakeOrders()..failure = const ApiException('This account cannot place orders.');
      await pump(tester, const ProductOrderCreateScreen(listing: cement), orders);
      await tester.enterText(find.byKey(const Key('order-address')), 'Bole, Addis Ababa');
      await tester.enterText(find.byKey(const Key('order-phone')), '+251911223344');
      await tester.tap(find.byKey(const Key('order-submit')));
      await tester.pumpAndSettle();
      expect(find.text('This account cannot place orders.'), findsOneWidget);
      expect(find.text('Bole, Addis Ababa'), findsOneWidget);
      expect(find.byType(ProductOrderCreateScreen), findsOneWidget);
    });
  });

  group('order page', () {
    testWidgets('offers only what the server allows', (tester) async {
      final orders = FakeOrders()..current = order(status: 'DISPATCHED', actions: const ['confirmDelivery']);
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      expect(find.text('ETB 23,000'), findsOneWidget);
      expect(find.byKey(const Key('order-pay')), findsNothing);
      expect(find.byKey(const Key('order-slip')), findsNothing);
      expect(find.byKey(const Key('order-cancel')), findsNothing);
      await tester.tap(find.byKey(const Key('order-delivered')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-yes')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['delivered']);
      expect(find.text('Delivered'), findsWidgets);
    });

    testWidgets('bank transfer: shows the account and sends the receipt', (tester) async {
      final orders = FakeOrders()..current = order(status: 'ACCEPTED', actions: const ['uploadSlip', 'cancel'], method: 'BANK_TRANSFER', bank: true);
      await pump(
        tester,
        ProductOrderDetailScreen(orderId: 'o1', pickReceipt: () async => XFile.fromData(Uint8List(12), name: 'slip.jpg')),
        orders,
      );
      expect(find.text('Awash Bank'), findsOneWidget);
      expect(find.text('0132000'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('order-slip')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      // The test file has no name; the app then sends it as receipt.jpg.
      expect(orders.calls, ['slip:receipt.jpg:ORD-2026-0001:12']);
    });

    testWidgets('cancel asks first; a failure is shown on the page', (tester) async {
      final orders = FakeOrders()..failure = const ApiException('The order is already on the way.');
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      await tester.tap(find.byKey(const Key('order-cancel')));
      await tester.pumpAndSettle();
      expect(orders.calls, isEmpty);
      await tester.tap(find.byKey(const Key('confirm-yes')));
      await tester.pumpAndSettle();
      expect(find.text('The order is already on the way.'), findsOneWidget);

      orders.failure = null;
      await tester.tap(find.byKey(const Key('order-cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-yes')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['cancel']);
      expect(find.byKey(const Key('order-cancel')), findsNothing);
    });
  });

  group('quotes', () {
    testWidgets('a request needs a quantity or a description, then is sent', (tester) async {
      final orders = FakeOrders();
      await pump(tester, Scaffold(body: SingleChildScrollView(child: QuoteRequestForm(listing: aListing('rebar-b', 'Rebar 12mm')))), orders);
      await tester.tap(find.byKey(const Key('quote-send')));
      await tester.pump();
      expect(find.text('Say how much you need, or describe the work.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('quote-quantity')), '250');
      await tester.tap(find.byKey(const Key('quote-send')));
      await tester.pumpAndSettle();
      expect(orders.quoteRequests.single['quantity'], 250.0);
      expect(find.text('Quote requested'), findsOneWidget);
    });

    testWidgets('accepting a quote places the order; an expired quote cannot be accepted', (tester) async {
      final orders = FakeOrders()
        ..quotes = [
          QuoteRequest(id: 'r1', listingTitle: 'Rebar 12mm', seller: seller, status: 'QUOTED', quantity: 250, quotes: const [
            Quote(id: 'q-old', unitPrice: 100, quantity: 250, total: 25000, expired: true),
            Quote(id: 'q-new', unitPrice: 90, quantity: 250, total: 22500),
          ]),
          QuoteRequest(id: 'r2', listingTitle: 'Floor tiling', seller: seller),
        ];
      await pump(tester, const MyQuotesScreen(), orders);
      expect(find.text('ETB 22,500'), findsOneWidget);
      expect(find.byKey(const Key('accept-q-old')), findsNothing);
      await tester.tap(find.byKey(const Key('accept-q-new')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('accept-submit')));
      await tester.pump();
      expect(find.text('Enter the delivery address and a phone number.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('accept-address')), 'CMC, Addis Ababa');
      await tester.enterText(find.byKey(const Key('accept-phone')), '+251911223344');
      await tester.tap(find.byKey(const Key('accept-submit')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['accept:r1:q-new:ON_DELIVERY']);
      expect(find.byType(ProductOrderDetailScreen), findsOneWidget);
    });

    testWidgets('a request still waiting can be cancelled', (tester) async {
      final orders = FakeOrders()..quotes = [QuoteRequest(id: 'r2', listingTitle: 'Rebar 12mm', seller: seller)];
      await pump(tester, const MyQuotesScreen(), orders);
      await tester.tap(find.byKey(const Key('cancel-r2')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['cancelQuote:r2']);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.byKey(const Key('cancel-r2')), findsNothing);
    });
  });
}
