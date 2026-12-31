import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/construction_model.dart';
import 'package:housing_platform_mobile/core/models/order_model.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/construction_provider.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';
import 'package:housing_platform_mobile/core/services/construction_service.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/features/workspace/workspace_providers.dart';

import 'seller_fakes.dart';

ConstructionProject sampleProject({String id = 'pr1', String status = 'PLANNING', List<Map<String, dynamic>>? phases}) => ConstructionProject.fromJson({
      'id': id,
      'name': 'Bole Heights',
      'description': 'Twelve-floor apartments',
      'status': status,
      'type': 'NEW_CONSTRUCTION',
      'currency': 'ETB',
      'budget': 50000000,
      'locationCity': 'Addis Ababa',
      'locationCountry': 'Ethiopia',
      'startDate': '2026-01-10',
      'totalPhases': 2,
      'completedPhases': 1,
      'overallCompletionPercentage': 55,
      'phases': phases ??
          [
            {'id': 'ph2', 'name': 'Framing', 'type': 'FRAMING', 'sequence': 2, 'status': 'IN_PROGRESS', 'completionPercentage': 10},
            {'id': 'ph1', 'name': 'Foundation', 'type': 'FOUNDATION', 'sequence': 1, 'status': 'COMPLETED', 'completionPercentage': 100},
          ],
    });

InventoryItem stock({String id = 'i1', double qty = 40, double min = 50}) => InventoryItem.fromJson({
      'id': id,
      'materialName': 'Cement 42.5N',
      'projectId': 'pr1',
      'warehouseLocation': 'Site store',
      'quantity': qty,
      'minimumStockLevel': min,
      'unitCost': 1000,
      'unit': 'bag',
    }, projectName: 'Bole Heights');

MaterialOrder materialOrder({String id = 'm1', String status = 'PENDING', double total = 23000, double received = 0}) => MaterialOrder.fromJson({
      'id': id,
      'supplierId': 'sup-1',
      'orderNumber': 'MO-$id',
      'projectName': 'Bole Heights',
      'supplierName': 'Abay Cement PLC',
      'status': status,
      'orderDate': '2026-12-01',
      'totalAmount': total,
      'currency': 'ETB',
      'items': [
        {'id': 'it1', 'materialName': 'Cement 42.5N', 'unit': 'bag', 'quantity': 20, 'unitPrice': 1000, 'totalPrice': 20000, 'receivedQuantity': received}
      ],
    });

class FakeConstructionService extends ConstructionService {
  FakeConstructionService() : super(ApiClient());

  Object? failure;
  List<ConstructionProject> projectRows = [sampleProject()];
  List<InventoryItem> stockRows = [stock(), stock(id: 'i2', qty: 500, min: 50)];
  List<MaterialOrder> orderRows = [materialOrder(), materialOrder(id: 'm2', status: 'DELIVERED', total: 5000), materialOrder(id: 'm3', status: 'PROCESSING')];
  List<ProductOrder> projectOrderRows = [sellerOrder()];
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<RowsPage<ConstructionProject>> projects({int page = 0, int size = 20, String? status}) async {
    calls.add('projects:$page:${status ?? ''}');
    return (rows: [for (final p in projectRows) if (status == null || p.status == status) p], totalPages: 1);
  }

  @override
  Future<ConstructionProject> project(String id) async => projectRows.firstWhere((p) => p.id == id);

  @override
  Future<ConstructionProject> createProject(ProjectRequest body) async {
    _guard();
    calls.add('createProject');
    bodies.add(body.toJson());
    return ConstructionProject(id: 'new', name: body.name);
  }

  @override
  Future<void> setProjectStatus(String id, String status) async {
    _guard();
    calls.add('status:$id:$status');
  }

  @override
  Future<void> addPhase(String projectId, PhaseRequest body) async {
    _guard();
    calls.add('addPhase:$projectId');
    bodies.add(body.toJson());
  }

  @override
  Future<void> updatePhase(String projectId, String phaseId, PhaseRequest body) async {
    _guard();
    calls.add('updatePhase:$phaseId');
    bodies.add(body.toJson());
  }

  @override
  Future<void> setPhaseCompletion(String projectId, String phaseId, int percent) async {
    _guard();
    calls.add('completion:$phaseId:$percent');
  }

  @override
  Future<List<ProductOrder>> projectOrders(String projectId) async => projectOrderRows;

  @override
  Future<List<InventoryItem>> inventory() async => [...stockRows];

  @override
  Future<InventoryItem> adjustInventory(String id, double change, {String? reason}) async {
    _guard();
    calls.add('adjust:$id:$change:$reason');
    final r = stockRows.firstWhere((s) => s.id == id);
    return stock(id: id, qty: r.quantity + change, min: r.minimumStockLevel);
  }

  @override
  Future<({String id, String name})> mySupplier() async => (id: 'sup-1', name: 'Abay Cement PLC');

  @override
  Future<RowsPage<MaterialOrder>> materialOrders({int page = 0, int size = 20, String? status, String? projectId, String? supplierId, String? sort}) async {
    calls.add('orders:${status ?? ''}:${projectId ?? ''}:${supplierId ?? ''}:$size');
    if (listFailure != null) throw listFailure!;
    return (rows: [for (final o in orderRows) if (status == null || o.status == status) o], totalPages: 1);
  }

  /// Set to make reading the material orders fail.
  Object? listFailure;

  /// What the server answers to the next order action; an exception to refuse it.
  Object? orderActionFails;

  @override
  Future<MaterialOrder> setMaterialOrderStatus(String id, String status) async {
    calls.add('orderStatus:$id:$status');
    if (orderActionFails != null) throw orderActionFails!;
    return materialOrder(id: id, status: status);
  }

  @override
  Future<MaterialOrder> deliverMaterialOrder(String id, DateTime day) async {
    calls.add('orderDelivered:$id');
    return materialOrder(id: id, status: 'DELIVERED');
  }

  @override
  Future<MaterialOrder> receiveMaterialOrderItem(String orderId, String itemId, double quantity) async {
    calls.add('orderReceive:$orderId:$itemId:$quantity');
    return materialOrder(id: orderId, status: 'DELIVERED', received: quantity);
  }
}

/// An API client that answers from memory and records each request, to check the paths and
/// queries the service builds. It never reaches the network.
class RecordingApiClient extends ApiClient {
  final List<String> requests = [];
  dynamic answer = <String, dynamic>{'id': 'i1', 'materialName': 'Cement', 'quantity': 45};

  Response _ok(String path) => Response(requestOptions: RequestOptions(path: path), data: answer, statusCode: 200);

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters, bool absentOk = false}) async {
    requests.add('GET $path ${queryParameters ?? {}}');
    return _ok(path);
  }

  @override
  Future<Response> put(String path, {dynamic data}) async {
    requests.add('PUT $path');
    return _ok(path);
  }

  @override
  Future<Response> post(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    requests.add('POST $path $data');
    return _ok(path);
  }
}

Future<void> pumpConstruction(WidgetTester tester, Widget screen, FakeConstructionService construction,
    {List<String> roles = const ['REALTOR'],
    MyOrganization? organization = const MyOrganization(id: 'org-9', name: 'Sunrise Homes', type: 'REAL_ESTATE_COMPANY', status: 'APPROVED'),
    JoinRequest? pendingJoin}) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...sellerOverrides(FakeSellerService(), roles: roles, organization: organization),
      constructionServiceProvider.overrideWithValue(construction),
      myJoinRequestProvider.overrideWith((ref) async => pendingJoin),
    ],
    child: MaterialApp(home: _SignedInFirst(screen)),
  ));
  await settle(tester);
}

/// Shows [child] once the person and their company are known, as they are by the time anyone
/// opens the workspace in the app.
class _SignedInFirst extends ConsumerWidget {
  const _SignedInFirst(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(workspaceAccessProvider) != null && !ref.watch(myOrganizationProvider).isLoading;
    return ready ? child : const SizedBox();
  }
}
