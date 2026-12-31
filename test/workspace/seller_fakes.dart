import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/models/order_model.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/models/user_profile_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/my_organization_service.dart';
import 'package:housing_platform_mobile/core/services/seller_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';

/// Seller data as `/seller/*` returns it, in JSON so the models' parsing is exercised too.
MarketListing sellerListing({String id = 'l1', String status = 'DRAFT', String title = 'OPC cement 42.5N', List<Map<String, dynamic>> images = const []}) =>
    MarketListing.fromJson({
      'id': id,
      'slug': 'cement-$id',
      'kind': 'PRODUCT',
      'categoryId': 'c1',
      'categoryNameEn': 'Cement',
      'title': title,
      'priceModel': 'PER_UNIT',
      'unitPrice': 1000,
      'unit': 'bag',
      'currency': 'ETB',
      'vatInclusive': true,
      'stockQty': 500,
      'status': status,
      'viewCount': 12,
      'enquiryCount': 3,
      'attributes': {'grade': '42.5N'},
      'images': images,
      'seller': {'id': 'org-1', 'name': 'Abay Cement PLC'},
    });

QuoteRequest sellerQuote({String id = 'q1', String status = 'OPEN', List<Map<String, dynamic>> quotes = const []}) => QuoteRequest.fromJson({
      'id': id,
      'listing': {'id': 'l1', 'slug': 'cement', 'title': 'OPC cement 42.5N', 'unit': 'bag', 'unitPrice': 1000, 'currency': 'ETB', 'vatInclusive': true},
      'seller': {'id': 'org-1', 'name': 'Abay Cement PLC'},
      'buyer': {'name': 'Sara Bekele', 'email': 'sara@example.com', 'phone': '+251911000000', 'organizationName': 'Sunrise Homes'},
      'quantity': 200,
      'unit': 'bag',
      'message': 'Delivered to Bole please',
      'deliveryRegion': 'Addis Ababa',
      'neededBy': '2027-01-10',
      'status': status,
      'quotes': quotes,
      'createdAt': '2026-12-12T09:00:00',
    });

ProductOrder sellerOrder({String id = 'o1', String status = 'PLACED', List<String> actions = const ['accept', 'reject'], Map<String, dynamic> extra = const {}}) =>
    ProductOrder.fromJson({
      'id': id,
      'orderNumber': 'ORD-2026-00$id',
      'seller': {'id': 'org-1', 'name': 'Abay Cement PLC'},
      'buyer': {'name': 'Sara Bekele', 'email': 'sara@example.com', 'organizationName': 'Sunrise Homes'},
      'status': status,
      'paymentMethod': 'BANK_TRANSFER',
      'paymentStatus': 'NONE',
      'subtotal': 20000,
      'vatAmount': 3000,
      'total': 23000,
      'transferReference': 'ORD-2026-00$id',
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

const cementCategories = [
  MarketCategory(id: 'g1', slug: 'materials', name: 'Construction materials', kind: 'PRODUCT', children: [
    MarketCategory(id: 'c1', slug: 'cement', name: 'Cement', kind: 'PRODUCT', baseUnit: 'bag', attributes: [
      CategoryAttribute(key: 'grade', label: 'Grade', type: 'ENUM', options: ['32.5R', '42.5N'], required: true),
      CategoryAttribute(key: 'bagWeightKg', label: 'Bag weight', type: 'NUMBER', unit: 'kg'),
    ]),
  ]),
  MarketCategory(id: 'g2', slug: 'services', name: 'Construction services', kind: 'SERVICE', children: [
    MarketCategory(id: 's1', slug: 'design', name: 'Architectural design', kind: 'SERVICE'),
  ]),
];

/// Answers from memory and records every call; set [failure] to make the next writes fail.
class FakeSellerService extends SellerService {
  FakeSellerService() : super(ApiClient());

  Object? failure;
  List<MarketListing> listingRows = [sellerListing()];
  List<QuoteRequest> quoteRows = [sellerQuote()];
  List<ProductOrder> orderRows = [sellerOrder()];
  SellerOrderStats orderStats = const SellerOrderStats(placed: 1, paid: 2, dispatched: 4, openQuotes: 1);
  ReturnPolicy policy = const ReturnPolicy();
  ProductOrder? nextOrder;
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<List<MarketListing>> listings() async => [...listingRows];
  @override
  Future<MarketListing> listing(String id) async => listingRows.firstWhere((l) => l.id == id);
  @override
  Future<List<MarketCategory>> categories() async => cementCategories;

  @override
  Future<MarketListing> createListing(ListingRequest body) async {
    _guard();
    calls.add('create');
    bodies.add(body.toJson());
    return sellerListing(id: 'new1', status: body.publish ? 'PENDING_REVIEW' : 'DRAFT', title: body.title);
  }

  @override
  Future<MarketListing> updateListing(String id, ListingRequest body) async {
    _guard();
    calls.add('update:$id');
    bodies.add(body.toJson());
    return sellerListing(id: id, status: body.publish ? 'PUBLISHED' : 'DRAFT', title: body.title);
  }

  @override
  Future<MarketListing> publish(String id) async {
    _guard();
    calls.add('publish:$id');
    return sellerListing(id: id, status: 'PENDING_REVIEW');
  }

  @override
  Future<MarketListing> pause(String id) async {
    _guard();
    calls.add('pause:$id');
    return sellerListing(id: id, status: 'PAUSED');
  }

  @override
  Future<void> archive(String id) async {
    _guard();
    calls.add('archive:$id');
  }

  @override
  Future<MarketListing> addImages(String id, List<UploadFile> files) async {
    _guard();
    calls.add('images:$id:${files.map((f) => f.name).join(',')}');
    return sellerListing(id: id, images: [
      {'id': 'img1', 'imageUrl': '/api/v1/uploads/listings/$id/a.jpg', 'isPrimary': true}
    ]);
  }

  @override
  Future<MarketListing> removeImage(String id, String imageId) async {
    _guard();
    calls.add('removeImage:$id:$imageId');
    return sellerListing(id: id);
  }

  @override
  Future<ReturnPolicy> returnPolicy() async => policy;
  @override
  Future<ReturnPolicy> saveReturnPolicy(ReturnPolicy p) async {
    _guard();
    calls.add('returnPolicy');
    bodies.add(p.toJson());
    return policy = p;
  }

  @override
  Future<List<QuoteRequest>> quotes() async => [...quoteRows];

  @override
  Future<QuoteRequest> sendQuote(String id, QuoteCreate body) async {
    _guard();
    calls.add('quote:$id');
    bodies.add(body.toJson());
    return sellerQuote(id: id, status: 'QUOTED', quotes: [
      {'id': 'x1', 'unitPrice': body.unitPrice, 'quantity': body.quantity, 'total': body.unitPrice * body.quantity, 'status': 'SENT'}
    ]);
  }

  @override
  Future<QuoteRequest> declineQuote(String id, {String? reason}) async {
    _guard();
    calls.add('decline:$id:$reason');
    return sellerQuote(id: id, status: 'DECLINED');
  }

  @override
  Future<List<ProductOrder>> orders({String? status}) async => [...orderRows];
  @override
  Future<SellerOrderStats> stats() async => orderStats;
  @override
  Future<ProductOrder> order(String id) async => orderRows.firstWhere((o) => o.id == id);

  Future<ProductOrder> _act(String call) async {
    _guard();
    calls.add(call);
    return nextOrder ?? sellerOrder(status: 'ACCEPTED', actions: const []);
  }

  @override
  Future<ProductOrder> accept(String id, {String? note}) => _act('accept:$id:$note');
  @override
  Future<ProductOrder> reject(String id, {String? reason}) => _act('reject:$id:$reason');
  @override
  Future<ProductOrder> confirmPayment(String id, {String? reference}) => _act('confirmPayment:$id:$reference');
  @override
  Future<ProductOrder> dispatch(String id, {String? note}) => _act('dispatch:$id:$note');
  @override
  Future<ProductOrder> approveReturn(String id, {String? note}) => _act('approveReturn:$id:$note');
  @override
  Future<ProductOrder> declineReturn(String id, {required String reason}) => _act('declineReturn:$id:$reason');
  @override
  Future<ProductOrder> returnReceived(String id) => _act('returnReceived:$id');
  @override
  Future<ProductOrder> openDispute(String id, {required String reason}) => _act('dispute:$id:$reason');
}

class FakeMyOrganizationService extends MyOrganizationService {
  FakeMyOrganizationService(this.organization) : super(ApiClient());
  final MyOrganization? organization;
  @override
  Future<MyOrganization?> mine() async => organization;
}

const abay = MyOrganization(
  id: 'org-1',
  name: 'Abay Cement PLC',
  type: 'SUPPLIER',
  status: 'PENDING',
  sponsorshipType: 'Gold',
);

class _SignedIn implements AuthService {
  @override
  Future<bool> isAuthenticated() async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  _Me(this.roles);
  final List<String> roles;
  @override
  Future<UserProfile> getMe() async => UserProfile(id: 'u1', email: 'owner@abay.et', firstName: 'Abebe', lastName: 'Kebede', roles: roles);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The overrides that sign a person in with [roles] and give them [organization] (or none).
List<Override> sellerOverrides(FakeSellerService seller,
        {List<String> roles = const ['SUPPLIER'], MyOrganization? organization = abay, JoinRequest? pendingJoin}) =>
    [
      sellerServiceProvider.overrideWithValue(seller),
      myOrganizationServiceProvider.overrideWithValue(FakeMyOrganizationService(organization)),
      authProvider.overrideWith((ref) => AuthNotifier(_SignedIn(), _Me(roles))),
      // Waiting to join a company only when [pendingJoin] is given (a test never asks the live server).
      myJoinRequestProvider.overrideWith((ref) async => pendingJoin),
    ];

Future<void> pumpSeller(WidgetTester tester, Widget screen, FakeSellerService seller,
    {List<String> roles = const ['SUPPLIER'], MyOrganization? organization = abay}) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: sellerOverrides(seller, roles: roles, organization: organization),
    child: MaterialApp(home: screen),
  ));
  await settle(tester);
}

/// Pictures never finish loading in tests, so pump fixed steps instead of settling.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}
