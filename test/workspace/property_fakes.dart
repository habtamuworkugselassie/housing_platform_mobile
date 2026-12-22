import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/building_model.dart';
import 'package:housing_platform_mobile/core/models/page_model.dart';
import 'package:housing_platform_mobile/core/models/property_model.dart';
import 'package:housing_platform_mobile/core/models/property_tour_model.dart';
import 'package:housing_platform_mobile/core/models/property_workspace_model.dart';
import 'package:housing_platform_mobile/core/models/purchase_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/property_workspace_provider.dart';
import 'package:housing_platform_mobile/core/providers/purchase_provider.dart';
import 'package:housing_platform_mobile/core/services/property_workspace_service.dart';
import 'package:housing_platform_mobile/core/services/purchase_service.dart';
import 'package:housing_platform_mobile/core/services/seller_purchase_service.dart';
import 'package:housing_platform_mobile/core/services/seller_service.dart' show UploadFile;
import 'package:housing_platform_mobile/core/models/seller_model.dart';

import 'seller_fakes.dart';

/// A purchase order as `/purchase-orders/received` returns it, in JSON so the parsing is exercised.
ReceivedPurchaseOrder receivedOrder({
  String id = 'po1',
  String status = 'PENDING_SELLER_REVIEW',
  int pendingSignatures = 0,
  Map<String, dynamic>? deposit,
  Map<String, dynamic> extra = const {},
}) =>
    ReceivedPurchaseOrder.fromJson({
      'id': id,
      'orderNumber': 'PPO-2026-$id',
      'status': status,
      'purchaseType': 'CASH',
      'property': {'id': 'p1', 'title': 'Bole 3-bedroom apartment', 'city': 'Addis Ababa', 'unitNumber': 'A-101', 'realEstateCompanyName': 'Sunrise Homes'},
      'buyer': {'id': 'b1', 'fullName': 'Sara Bekele', 'contactPhone': '+251911000000', 'contactEmail': 'sara@example.com'},
      'pricing': {'listedPrice': 4500000, 'currency': 'ETB'},
      'buyerMessage': 'Can I visit on Saturday?',
      'createdAt': '2026-12-10T09:00:00',
      'expiresAt': '2026-12-17T09:00:00',
      'pendingSignatures': pendingSignatures,
      'agreements': [
        {
          'id': 'ag1',
          'templateId': 't1',
          'title': 'Promise to purchase',
          'templateVersion': 2,
          'status': pendingSignatures > 0 ? 'PENDING_BUYER_SIGNATURE' : 'FULLY_SIGNED',
          'providerName': 'Sunrise Homes',
          'contentHash': 'abc123',
        }
      ],
      'deposit': deposit,
      'statusHistory': [
        {'toStatus': 'PENDING_SELLER_REVIEW', 'changedAt': '2026-12-10T09:00:00'}
      ],
      ...extra,
    });

PurchaseBalance sellerBalance({double remaining = 0, List<Map<String, dynamic>> payments = const []}) => PurchaseBalance.fromJson({
      'currency': 'ETB',
      'listedPrice': 4500000,
      'depositCredit': 100000,
      'loanAmount': 0,
      'balanceDue': 4400000,
      'paid': 4400000 - remaining,
      'inProgress': 0,
      'remaining': remaining,
      'fullyPaid': remaining == 0,
      'payments': payments,
    });

class FakeSellerPurchaseService extends SellerPurchaseService {
  FakeSellerPurchaseService() : super(ApiClient());

  Object? failure;
  List<ReceivedPurchaseOrder> rows = [receivedOrder()];
  int totalPages = 1;
  PurchaseBalance balanceResult = sellerBalance();
  ReceivedPurchaseOrder? nextOrder;
  final List<String> calls = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<PagedResponse<ReceivedPurchaseOrder>> received({String? status, int page = 0, int size = 50}) async {
    calls.add('received:$status:$page');
    final content = status == null ? rows : rows.where((r) => r.status == status).toList();
    return PagedResponse(
        content: content, totalElements: content.length, totalPages: totalPages, number: page, size: size, last: page >= totalPages - 1);
  }

  @override
  Future<ReceivedPurchaseOrder> order(String id) async => rows.firstWhere((r) => r.id == id);

  Future<ReceivedPurchaseOrder> _act(String call, String status) async {
    _guard();
    calls.add(call);
    return nextOrder ?? receivedOrder(status: status);
  }

  @override
  Future<ReceivedPurchaseOrder> accept(String id, {String? notes}) => _act('accept:$id:$notes', 'AWAITING_PAYMENT');
  @override
  Future<ReceivedPurchaseOrder> reject(String id, {required String reason}) => _act('reject:$id:$reason', 'REJECTED');
  @override
  Future<ReceivedPurchaseOrder> complete(String id, {String? paymentReference}) => _act('complete:$id:$paymentReference', 'COMPLETED');
  @override
  Future<ReceivedPurchaseOrder> withdraw(String id, {required String reason}) => _act('withdraw:$id:$reason', 'CANCELLED');

  @override
  Future<PurchaseBalance> balance(String orderId) async => balanceResult;

  @override
  Future<PurchaseBalance> reviewTransfer(String orderId, String paymentId, {required bool approve, String? note}) async {
    _guard();
    calls.add('review:$paymentId:$approve:$note');
    return balanceResult = sellerBalance(remaining: balanceResult.remaining);
  }

  @override
  Future<PurchaseBalance> recordPayment(String orderId,
      {required double amount, required String reference, String? paidOn, String? note, String purpose = 'BALANCE'}) async {
    _guard();
    calls.add('record:$amount:$reference:$purpose');
    return balanceResult = sellerBalance();
  }
}

/// Answers the documents and agreement reads of the order page.
class FakePurchaseReads extends PurchaseService {
  FakePurchaseReads() : super(ApiClient());

  @override
  Future<List<PropertyDocumentItem>> orderDocuments(String orderId) async => const [];

  @override
  Future<PurchaseAgreement> getAgreement(String orderId, String agreementId) async => PurchaseAgreement.fromJson({
        'id': agreementId,
        'templateId': 't1',
        'title': 'Promise to purchase',
        'templateVersion': 2,
        'status': 'FULLY_SIGNED',
        'providerName': 'Sunrise Homes',
        'contentHash': 'abc123',
        'content': '# Promise to purchase\n\nThe buyer promises to buy.',
      });
}

PropertyModel ownProperty({String id = 'p1', String status = 'AVAILABLE', String title = 'Bole 3-bedroom apartment', String city = 'Addis Ababa', List<Map<String, dynamic>> images = const []}) =>
    PropertyModel.fromJson({
      'id': id,
      'title': title,
      'description': 'Bright and close to the airport.',
      'type': 'APARTMENT',
      'status': status,
      'category': 'FOR_SALE',
      'constructionStatus': 'COMPLETED',
      'priceETB': 4500000,
      'address': 'Bole Road',
      'city': city,
      'country': 'Ethiopia',
      'bedrooms': 3,
      'bathrooms': 2,
      'area': 120,
      'realEstateCompanyId': 'org-9',
      'realEstateCompanyName': 'Sunrise Homes',
      'images': images,
    });

BuildingModel ownBuilding({String id = 'bd1', String name = 'Sunrise Tower', int totalUnits = 48, int availableUnits = 10}) => BuildingModel.fromJson({
      'id': id,
      'name': name,
      'address': 'Kazanchis',
      'city': 'Addis Ababa',
      'state': 'Addis Ababa',
      'country': 'Ethiopia',
      'zipCode': '1000',
      'totalFloors': 12,
      'totalUnits': totalUnits,
      'availableUnits': availableUnits,
      'buildingType': 'APARTMENT_COMPLEX',
      'category': 'FOR_SALE',
      'status': 'UNDER_CONSTRUCTION',
    });

class FakePropertyWorkspaceService extends PropertyWorkspaceService {
  FakePropertyWorkspaceService() : super(ApiClient());

  Object? failure;
  String? company = 'org-9';
  List<PropertyModel> properties = [
    ownProperty(),
    ownProperty(id: 'p2', status: 'SOLD', title: 'CMC villa', city: 'Addis Ababa'),
    ownProperty(id: 'p3', status: 'RESERVED', title: 'Hawassa lake house', city: 'Hawassa'),
  ];
  List<BuildingModel> buildingRows = [ownBuilding()];
  List<PropertyConversation> conversationRows = [
    PropertyConversation.fromJson({'id': 'c1', 'propertyTitle': 'Bole 3-bedroom apartment', 'buyerName': 'Sara Bekele', 'updatedAt': '2026-12-12T10:00:00'}),
  ];
  List<ConversationMessage> messageRows = [
    ConversationMessage.fromJson({'id': 'm1', 'senderUserId': 'buyer-1', 'senderName': 'Sara Bekele', 'message': 'Is it still available?', 'createdAt': '2026-12-12T10:00:00'}),
  ];
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<String?> companyId() async => company;
  @override
  Future<List<PropertyModel>> myProperties() async => [...properties];

  @override
  Future<PropertyModel> createProperty(PropertyRequest body) async {
    _guard();
    calls.add('create');
    bodies.add(body.toCreateJson());
    return ownProperty(id: 'new1', title: body.title);
  }

  @override
  Future<PropertyModel> updateProperty(String id, PropertyRequest body) async {
    _guard();
    calls.add('update:$id');
    bodies.add(body.toUpdateJson());
    return ownProperty(id: id, title: body.title);
  }

  @override
  Future<PropertyModel> addImages(String id, List<UploadFile> files) async {
    _guard();
    calls.add('images:$id:${files.map((f) => f.name).join(',')}');
    return ownProperty(id: id, images: [
      {'id': 'img1', 'type': 'IMAGE', 'url': '/api/v1/uploads/properties/$id/a.jpg', 'isPrimary': true}
    ]);
  }

  @override
  Future<PropertyModel> removeImage(String id, String imageId) async {
    _guard();
    calls.add('removeImage:$id:$imageId');
    return ownProperty(id: id);
  }

  /// The tour as the server holds it, rebuilt after each change the way the server answers.
  List<Map<String, dynamic>> tourScenes = [];
  String? tourLink;
  Object? tourFailure;

  PropertyTour _tourNow(String id) {
    final rows = [...tourScenes]..sort((a, b) => (a['sortOrder'] as int).compareTo(b['sortOrder'] as int));
    return PropertyTour.fromJson({'externalUrl': tourLink, 'scenes': rows});
  }

  void _tourGuard() {
    if (tourFailure != null) throw tourFailure!;
  }

  @override
  Future<PropertyTour> tour(String id, {String kind = 'properties'}) async => _tourNow(id);

  @override
  Future<PropertyTour> addTourScene(String id, UploadFile file, String title, {String kind = 'properties'}) async {
    _tourGuard();
    calls.add('addScene:$id:${file.name}:$title${kind == 'properties' ? '' : ':$kind'}');
    final n = tourScenes.length + 1;
    tourScenes.add({'id': 's$n', 'title': title, 'imageUrl': '/api/v1/uploads/properties/$id/s$n.jpg', 'sortOrder': tourScenes.length});
    return _tourNow(id);
  }

  @override
  Future<PropertyTour> updateTourScene(String id, String sceneId, {String? title, int? sortOrder, String kind = 'properties'}) async {
    _tourGuard();
    calls.add('updateScene:$sceneId:${title ?? ''}:${sortOrder ?? ''}');
    final row = tourScenes.firstWhere((s) => s['id'] == sceneId);
    if (title != null) row['title'] = title;
    if (sortOrder != null) row['sortOrder'] = sortOrder;
    return _tourNow(id);
  }

  @override
  Future<PropertyTour> deleteTourScene(String id, String sceneId, {String kind = 'properties'}) async {
    _tourGuard();
    calls.add('deleteScene:$sceneId');
    tourScenes.removeWhere((s) => s['id'] == sceneId);
    return _tourNow(id);
  }

  @override
  Future<PropertyTour> setTourLink(String id, String? url, {String kind = 'properties'}) async {
    _tourGuard();
    calls.add('tourLink:${url ?? ''}');
    tourLink = url == null || url.trim().isEmpty ? null : url.trim();
    return _tourNow(id);
  }

  @override
  Future<List<BuildingModel>> buildings(String companyId) async => [...buildingRows];

  @override
  Future<BuildingModel> createBuilding(String companyId, BuildingRequest body) async {
    _guard();
    calls.add('createBuilding:$companyId');
    bodies.add(body.toJson());
    final b = ownBuilding(id: 'bd2', name: body.name);
    buildingRows = [...buildingRows, b];
    return b;
  }

  @override
  Future<BuildingModel> updateBuilding(String id, String companyId, BuildingRequest body) async {
    _guard();
    calls.add('updateBuilding:$id:$companyId');
    bodies.add(body.toJson());
    return ownBuilding(id: id, name: body.name);
  }

  /// Photos of each building, by building id.
  final Map<String, List<Map<String, dynamic>>> buildingPhotos = {};

  BuildingModel _withPhotos(String id) {
    final b = buildingRows.firstWhere((x) => x.id == id, orElse: () => ownBuilding(id: id));
    final photos = buildingPhotos[id] ?? const [];
    return BuildingModel.fromJson({'id': b.id, 'name': b.name, 'images': photos});
  }

  @override
  Future<BuildingModel> addBuildingImages(String id, List<UploadFile> files) async {
    _guard();
    calls.add('buildingImages:$id:${files.map((f) => f.name).join(',')}');
    final list = buildingPhotos.putIfAbsent(id, () => []);
    for (final f in files) {
      list.add({'id': 'bimg${list.length + 1}', 'imageUrl': '/api/v1/uploads/buildings/$id/${f.name}', 'isPrimary': list.isEmpty});
    }
    return _withPhotos(id);
  }

  @override
  Future<BuildingModel> removeBuildingImage(String id, String imageId) async {
    _guard();
    calls.add('removeBuildingImage:$id:$imageId');
    buildingPhotos[id]?.removeWhere((m) => m['id'] == imageId);
    return _withPhotos(id);
  }

  @override
  Future<void> deleteProperty(String id) async {
    _guard();
    calls.add('deleteProperty:$id');
    properties = properties.where((p) => p.id != id).toList();
  }

  @override
  Future<void> deleteBuilding(String id, String companyId) async {
    _guard();
    calls.add('deleteBuilding:$id:$companyId');
    buildingRows = buildingRows.where((b) => b.id != id).toList();
  }

  @override
  Future<List<PropertyConversation>> conversations() async => [...conversationRows];
  @override
  Future<List<ConversationMessage>> messages(String conversationId) async => [...messageRows];

  @override
  Future<ConversationMessage> send(String conversationId, String message) async {
    _guard();
    calls.add('send:$conversationId:$message');
    return ConversationMessage.fromJson({'id': 'm${messageRows.length + 1}', 'senderUserId': 'u1', 'senderName': 'Abebe Kebede', 'message': message});
  }
}

const sunrise = MyOrganization(id: 'org-9', name: 'Sunrise Homes', type: 'REAL_ESTATE_COMPANY', status: 'APPROVED');

Future<void> pumpProperty(
  WidgetTester tester,
  Widget screen, {
  FakeSellerPurchaseService? purchases,
  FakePropertyWorkspaceService? workspace,
  List<String> roles = const ['REALTOR'],
}) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...sellerOverrides(FakeSellerService(), roles: roles, organization: sunrise),
      sellerPurchaseServiceProvider.overrideWithValue(purchases ?? FakeSellerPurchaseService()),
      propertyWorkspaceServiceProvider.overrideWithValue(workspace ?? FakePropertyWorkspaceService()),
      purchaseServiceProvider.overrideWithValue(FakePurchaseReads()),
    ],
    child: MaterialApp(home: screen),
  ));
  await settle(tester);
}
