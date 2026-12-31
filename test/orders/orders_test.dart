import 'dart:typed_data';

import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/models/order_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/order_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/listing_detail_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/my_quotes_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/product_order_create_screen.dart';
import 'package:housing_platform_mobile/features/orders/screens/product_order_detail_screen.dart';
import 'package:housing_platform_mobile/features/orders/widgets/order_aftercare.dart';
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

ProductOrder order({
  String status = 'PLACED',
  List<String> actions = const ['cancel'],
  String method = 'ON_DELIVERY',
  bool bank = false,
  Map<String, dynamic> extra = const {},
}) =>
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
      ...extra,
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
    calls.add(reason == null ? 'cancel' : 'cancel:$reason');
    return current = order(status: 'CANCELLED', actions: const [], extra: {'cancelledBy': 'BUYER'});
  }

  Object? previewFailure;
  CancellationOutcome preview = const CancellationOutcome();

  @override
  Future<CancellationOutcome> cancellationPreview(String id) async {
    if (previewFailure != null) throw previewFailure!;
    return preview;
  }

  @override
  Future<ProductOrder> requestReturn(String id, String reason) async {
    _guard();
    calls.add('return:$reason');
    return current = order(status: 'DELIVERED', actions: const ['openDispute'], extra: {'returnStatus': 'REQUESTED', 'returnReason': reason});
  }

  @override
  Future<ProductOrder> openDispute(String id, String reason) async {
    _guard();
    calls.add('dispute:$reason');
    return current = order(status: 'DELIVERED', actions: const [], extra: {'disputeStatus': 'OPEN', 'disputeReason': reason, 'disputeOpenedBy': 'BUYER'});
  }

  @override
  Future<ProductOrder> setRefundAccount(String id, String account) async {
    _guard();
    calls.add('refundAccount:$account');
    return current = order(
        status: 'CANCELLED',
        actions: const ['setRefundAccount'],
        extra: {'refundStatus': 'PENDING', 'refundAmount': 23000, 'refundAccount': account});
  }

  @override
  Future<ProductOrder> uploadSlip(String id, List<int> bytes, String fileName, {String? reference, String? paidTo}) async {
    _guard();
    calls.add('slip:$fileName:$reference:${bytes.length}:$paidTo');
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
      // The screens ask whether the account is waiting to join a company; it is not.
      myJoinRequestProvider.overrideWith((ref) async => null),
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
      // A transfer goes to the seller unless the buyer says otherwise; this seller gave no account.
      expect(find.byKey(const Key('no-bank-account')), findsOneWidget);
      await tester.tap(find.byKey(const Key('paid-to-PLATFORM')));
      await tester.pump();
      expect(find.text('Awash Bank'), findsOneWidget);
      expect(find.text('0132000'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('order-slip')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      // The test file has no name; the app then sends it as receipt.jpg.
      expect(orders.calls, ['slip:receipt.jpg:ORD-2026-0001:12:PLATFORM']);
    });

    testWidgets('cancel shows what is refunded first; a failure stays in the sheet with the reason typed', (tester) async {
      final orders = FakeOrders()
        ..failure = const ApiException('The order is already on the way.')
        ..preview = CancellationOutcome(
            paid: 23000, refundAmount: 18400, retainedAmount: 4600, refundPercent: 80, basis: 'AFTER_COOLING_OFF', coolingOffEndsAt: DateTime(2026, 12, 10));
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      await tester.tap(find.byKey(const Key('order-cancel')));
      await tester.pumpAndSettle();
      expect(orders.calls, isEmpty);
      expect(find.textContaining('80% of what you paid is refunded'), findsOneWidget);
      expect(find.text('ETB 18,400'), findsOneWidget);
      expect(find.text('Not refunded'), findsOneWidget);
      expect(find.text('ETB 4,600'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('cancel-reason')), 'Ordered twice');
      await tester.tap(find.byKey(const Key('cancel-confirm')));
      await tester.pumpAndSettle();
      // Still in the sheet, with the reason and the server's words.
      expect(find.byType(CancelOrderSheet), findsOneWidget);
      expect(find.text('The order is already on the way.'), findsOneWidget);
      expect(find.text('Ordered twice'), findsOneWidget);

      orders.failure = null;
      await tester.tap(find.byKey(const Key('cancel-confirm')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['cancel:Ordered twice']);
      expect(find.byType(CancelOrderSheet), findsNothing);
      expect(find.byKey(const Key('order-cancel')), findsNothing);
      expect(find.text('Cancelled by the buyer'), findsOneWidget);
    });

    testWidgets('cancel: keeping the order changes nothing; a preview that cannot be read offers no cancel', (tester) async {
      final orders = FakeOrders();
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      await tester.tap(find.byKey(const Key('order-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('You have not paid anything on this order, so there is nothing to refund.'), findsOneWidget);
      expect(find.text('You paid'), findsNothing);
      await tester.tap(find.byKey(const Key('cancel-keep')));
      await tester.pumpAndSettle();
      expect(orders.calls, isEmpty);
      expect(find.byKey(const Key('order-cancel')), findsOneWidget);

      orders.previewFailure = const ApiException('This order can no longer be cancelled.');
      await tester.tap(find.byKey(const Key('order-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('This order can no longer be cancelled.'), findsOneWidget);
      expect(find.byKey(const Key('cancel-confirm')), findsNothing);
      orders.previewFailure = null;
      await tester.tap(find.byKey(const Key('cancel-preview-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cancel-confirm')), findsOneWidget);
    });
  });

  group('returns, refunds and disputes', () {
    testWidgets('nothing is offered unless the server allows it', (tester) async {
      final orders = FakeOrders()..current = order(status: 'ACCEPTED', actions: const ['cancel']);
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      for (final key in ['return-open', 'dispute-open', 'refund-account-open', 'return-card', 'refund-card', 'dispute-card', 'no-returns']) {
        expect(find.byKey(Key(key)), findsNothing, reason: key);
      }
      expect(find.textContaining('website'), findsNothing);
    });

    testWidgets('a return shows the policy, needs a reason, keeps it on failure, then shows where it stands', (tester) async {
      final orders = FakeOrders()
        ..current = order(
            status: 'DELIVERED',
            actions: const ['requestReturn', 'openDispute'],
            extra: {'returnPermitted': true, 'returnWindowDays': 7, 'returnWindowEndsAt': '2026-12-21T10:00:00'});
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      expect(find.text('This seller accepts returns for 7 days after delivery. You can ask until 21 Dec 2026.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('return-open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('return-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Please write something first.'), findsOneWidget);
      expect(orders.calls, isEmpty);

      orders.failure = const ApiException('The return window has closed.');
      await tester.enterText(find.byKey(const Key('return-text')), 'Two bags arrived torn');
      await tester.tap(find.byKey(const Key('return-submit')));
      await tester.pumpAndSettle();
      expect(find.text('The return window has closed.'), findsOneWidget);
      expect(find.text('Two bags arrived torn'), findsOneWidget);
      expect(find.byKey(const Key('return-submit')), findsOneWidget);

      orders.failure = null;
      await tester.tap(find.byKey(const Key('return-submit')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['return:Two bags arrived torn']);
      expect(find.byKey(const Key('return-submit')), findsNothing);
      expect(find.text('Return requested'), findsOneWidget);
      expect(find.text('Two bags arrived torn'), findsOneWidget);
      expect(find.byKey(const Key('return-open')), findsNothing);
    });

    testWidgets('a decided return shows the seller\'s note; a seller with no returns says so', (tester) async {
      final orders = FakeOrders()
        ..current = order(status: 'DELIVERED', actions: const [], extra: {
          'returnStatus': 'DECLINED',
          'returnReason': 'Changed my mind',
          'returnDecisionNote': 'Opened bags cannot be returned.',
        });
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      expect(find.text('Return declined'), findsOneWidget);
      expect(find.text('Opened bags cannot be returned.'), findsOneWidget);

      orders.current = order(status: 'DELIVERED', actions: const ['openDispute'], extra: {'returnPermitted': false});
      await pump(tester, const ProductOrderDetailScreen(key: ValueKey('second'), orderId: 'o1'), orders);
      expect(find.byKey(const Key('no-returns')), findsOneWidget);
      expect(find.byKey(const Key('return-open')), findsNothing);
    });

    testWidgets('a dispute is opened with a reason and then shows its status and the decision', (tester) async {
      final orders = FakeOrders()..current = order(status: 'DELIVERED', actions: const ['openDispute']);
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      await tester.tap(find.byKey(const Key('dispute-open')));
      await tester.pumpAndSettle();
      orders.failure = const ApiException('A dispute is already open.');
      await tester.enterText(find.byKey(const Key('dispute-text')), 'Wrong grade delivered');
      await tester.tap(find.byKey(const Key('dispute-submit')));
      await tester.pumpAndSettle();
      expect(find.text('A dispute is already open.'), findsOneWidget);
      expect(find.text('Wrong grade delivered'), findsOneWidget);
      orders.failure = null;
      await tester.tap(find.byKey(const Key('dispute-submit')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['dispute:Wrong grade delivered']);
      expect(find.text('Under review'), findsOneWidget);
      expect(find.text('Reported by the buyer'), findsOneWidget);
      expect(find.text('The platform team is reviewing this.'), findsOneWidget);
      expect(find.byKey(const Key('dispute-open')), findsNothing);

      orders.current = order(status: 'COMPLETED', actions: const [], extra: {
        'disputeStatus': 'RESOLVED',
        'disputeReason': 'Wrong grade delivered',
        'disputeOpenedBy': 'BUYER',
        'disputeResolution': 'The seller replaces the bags.',
      });
      await pump(tester, const ProductOrderDetailScreen(key: ValueKey('second'), orderId: 'o1'), orders);
      expect(find.text('Resolved'), findsOneWidget);
      expect(find.text('The seller replaces the bags.'), findsOneWidget);
    });

    testWidgets('a refund shows its status, amount and reference; the account is entered in the app', (tester) async {
      final orders = FakeOrders()
        ..current = order(status: 'CANCELLED', actions: const ['setRefundAccount'], extra: {
          'refundStatus': 'PENDING',
          'refundAmount': 18400,
          'retainedAmount': 4600,
        });
      await pump(tester, const ProductOrderDetailScreen(orderId: 'o1'), orders);
      expect(find.text('Refund on its way'), findsOneWidget);
      expect(find.text('ETB 18,400'), findsOneWidget);
      expect(find.text('ETB 4,600'), findsOneWidget);
      await tester.tap(find.byKey(const Key('refund-account-open')));
      await tester.pumpAndSettle();
      orders.failure = const ApiException('Enter a bank and an account number.');
      await tester.enterText(find.byKey(const Key('refund-account-text')), 'CBE 1000123456789');
      await tester.tap(find.byKey(const Key('refund-account-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a bank and an account number.'), findsOneWidget);
      expect(find.text('CBE 1000123456789'), findsOneWidget);
      orders.failure = null;
      await tester.tap(find.byKey(const Key('refund-account-submit')));
      await tester.pumpAndSettle();
      expect(orders.calls, ['refundAccount:CBE 1000123456789']);
      expect(find.byKey(const Key('refund-account-submit')), findsNothing);
      expect(find.text('CBE 1000123456789'), findsOneWidget);
      expect(find.text('Change the refund account'), findsOneWidget);

      orders.current = order(status: 'CANCELLED', actions: const [], extra: {
        'refundStatus': 'REFUNDED',
        'refundAmount': 18400,
        'refundReference': 'RF-778',
        'refundAccount': 'CBE 1000123456789',
      });
      await pump(tester, const ProductOrderDetailScreen(key: ValueKey('second'), orderId: 'o1'), orders);
      expect(find.text('Refunded'), findsOneWidget);
      expect(find.text('RF-778'), findsOneWidget);
      expect(find.byKey(const Key('refund-account-open')), findsNothing);

      // Cancelled after the cooling-off period with nothing coming back.
      orders.current = order(status: 'CANCELLED', actions: const [], extra: {'refundStatus': 'NONE', 'retainedAmount': 23000});
      await pump(tester, const ProductOrderDetailScreen(key: ValueKey('third'), orderId: 'o1'), orders);
      expect(find.text('Not refundable'), findsOneWidget);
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
