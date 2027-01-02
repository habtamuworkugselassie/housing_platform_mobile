import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/construction_model.dart';
import 'package:housing_platform_mobile/core/models/order_model.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/construction_provider.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';
import 'package:housing_platform_mobile/core/services/construction_service.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/core/services/seller_service.dart' show UploadFile;
import 'package:housing_platform_mobile/features/workspace/workspace_providers.dart';

import 'seller_fakes.dart';

ConstructionProject sampleProject({String id = 'pr1', String status = 'PLANNING', List<Map<String, dynamic>>? phases, Map<String, dynamic> viewer = const {}}) =>
    ConstructionProject.fromJson({
      ...viewer,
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

  /// How often a project was read: the project page reads it again after its tasks change.
  int projectReads = 0;

  @override
  Future<ConstructionProject> project(String id) async {
    projectReads++;
    return projectRows.firstWhere((p) => p.id == id);
  }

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

  List<ProjectTask> taskRows = [
    ProjectTask.fromJson({'id': 't1', 'phaseId': 'ph2', 'phaseName': 'Framing', 'name': 'Raise the columns', 'status': 'TODO', 'priority': 'HIGH', 'assignedTo': 'u1', 'assigneeName': 'Abebe Kebede', 'dueDate': '2026-12-20', 'overdue': true, 'open': true, 'canStart': true}),
    ProjectTask.fromJson({'id': 't2', 'phaseId': 'ph1', 'phaseName': 'Foundation', 'name': 'Pour the slab', 'status': 'COMPLETED', 'priority': 'MEDIUM', 'completionPercentage': 100, 'open': false}),
  ];
  List<TeamMember> teamRows = [TeamMember.fromJson({'id': 'm1', 'userId': 'u1', 'name': 'Abebe Kebede', 'email': 'abebe@example.com', 'role': 'FOREMAN'})];
  List<TeamCandidate> candidateRows = [TeamCandidate.fromJson({'userId': 'u2', 'name': 'Sara Bekele', 'email': 'sara@example.com'})];

  @override
  Future<List<ProjectTask>> tasks(String projectId) async => [...taskRows];

  @override
  Future<List<TeamMember>> team(String projectId) async => [...teamRows];

  @override
  Future<List<TeamCandidate>> teamCandidates(String projectId) async => [...candidateRows];

  @override
  Future<WorkChoices> workChoices(String projectId) async => const WorkChoices(
        taskStatuses: ['TODO', 'IN_PROGRESS', 'COMPLETED', 'BLOCKED'],
        priorities: ['LOW', 'MEDIUM', 'HIGH'],
        teamRoles: ['FOREMAN', 'TEAM_MEMBER'],
        milestoneStatuses: ['PENDING', 'ACHIEVED'],
        issueTypes: ['ISSUE', 'RISK'],
        issueSeverities: ['LOW', 'MEDIUM', 'HIGH'],
        issueStatuses: ['OPEN', 'RESOLVED'],
        documentTypes: ['PLAN', 'DRAWING', 'MODEL', 'PERMIT', 'PHOTO', 'OTHER'],
        weatherConditions: ['SUNNY', 'RAINY'],
        changeOrderStatuses: ['PROPOSED', 'APPROVED', 'REJECTED', 'CANCELLED'],
        changeOrderReasons: ['CLIENT_REQUEST', 'DESIGN_CHANGE'],
        issuePriorities: ['LOW', 'MEDIUM', 'URGENT'],
        outsideTeamRoles: ['SUBCONTRACTOR', 'CONSULTANT', 'CLIENT'],
        defaults: {
          'taskStatus': 'TODO',
          'priority': 'MEDIUM',
          'teamRole': 'TEAM_MEMBER',
          'taskStartedStatus': 'IN_PROGRESS',
          'taskDoneStatus': 'COMPLETED',
          'issueType': 'ISSUE',
          'issueSeverity': 'MEDIUM',
          'issuePriority': 'MEDIUM',
          'documentType': 'OTHER',
          'photoDocumentType': 'PHOTO',
        },
      );

  @override
  Future<void> saveTask(String projectId, String? taskId, Map<String, dynamic> body) async {
    _guard();
    calls.add('saveTask:$projectId:${taskId ?? 'new'}');
    bodies.add(body);
  }

  @override
  Future<void> setTaskStatus(String projectId, String taskId, String status) async {
    _guard();
    calls.add('taskStatus:$taskId:$status');
  }

  @override
  Future<void> deleteTask(String projectId, String taskId) async {
    _guard();
    calls.add('deleteTask:$taskId');
  }

  List<ProjectTask> myTaskRows = [
    ProjectTask.fromJson({'id': 'mt1', 'projectId': 'pr1', 'projectName': 'Bole Heights', 'phaseId': 'ph2', 'phaseName': 'Framing', 'name': 'Raise the columns', 'status': 'TODO', 'dueDate': '2026-12-20', 'overdue': true, 'open': true, 'canStart': true}),
    ProjectTask.fromJson({'id': 'mt2', 'projectId': 'pr1', 'projectName': 'Bole Heights', 'phaseId': 'ph1', 'name': 'Pour the slab', 'status': 'COMPLETED', 'completionPercentage': 100, 'open': false}),
  ];
  List<ProjectMilestone> milestoneRows = [
    ProjectMilestone.fromJson({'id': 'ms1', 'name': 'Foundation done', 'targetDate': '2026-12-01', 'status': 'PENDING', 'critical': true, 'overdue': true}),
  ];
  List<ProjectIssue> issueRows = [
    ProjectIssue.fromJson({'id': 'is1', 'title': 'Cement late', 'description': 'The supplier moved the date', 'type': 'RISK', 'severity': 'HIGH', 'status': 'OPEN', 'assignedTo': 'u1', 'assigneeName': 'Abebe Kebede', 'overdue': true, 'open': true}),
    ProjectIssue.fromJson({'id': 'is2', 'title': 'Crack in wall', 'description': 'Fixed', 'status': 'RESOLVED'}),
  ];
  List<ProjectDocument> documentRows = [
    ProjectDocument.fromJson({'id': 'd2', 'name': 'Building permit', 'documentType': 'PERMIT', 'fileName': 'permit-v2.jpg', 'contentType': 'image/jpeg', 'versionNumber': 2, 'latest': true}),
    ProjectDocument.fromJson({'id': 'd1', 'name': 'Building permit', 'documentType': 'PERMIT', 'fileName': 'permit.jpg', 'contentType': 'image/jpeg', 'versionNumber': 1, 'latest': false}),
  ];
  final List<Map<String, dynamic>> uploads = [];

  @override
  Future<List<ProjectTask>> myTasks() async => [...myTaskRows];

  List<DailyLog> logRows = [
    DailyLog.fromJson({'id': 'l1', 'logDate': '2026-12-30', 'weather': 'RAINY', 'workersOnSite': 18, 'workDone': 'Poured the slab', 'incidents': 'A worker slipped', 'authorName': 'Abebe Kebede', 'canEdit': true}),
  ];
  List<ChangeOrder> changeOrderRows = [
    ChangeOrder.fromJson({'id': 'co2', 'number': 2, 'title': 'Cheaper tiles', 'description': 'Local tiles', 'costImpact': -20000, 'status': 'PROPOSED', 'canDecide': false, 'canEdit': true}),
    ChangeOrder.fromJson({'id': 'co1', 'number': 1, 'title': 'Extra floor', 'description': 'Parking', 'costImpact': 250000, 'timeImpactDays': 30, 'status': 'PROPOSED', 'canDecide': true, 'canEdit': false, 'requesterName': 'Sara Bekele'}),
  ];
  ProjectBudget budgetRow = ProjectBudget.fromJson({
    'currency': 'ETB',
    'originalBudget': 1000000,
    'approvedChanges': 250000,
    'pendingChanges': -20000,
    'revisedBudget': 1250000,
    'spent': 1300000,
    'committed': 23000,
    'remaining': -50000,
    'overBudget': true,
    'plannedEndDate': '2027-06-30',
    'approvedDays': 30,
    'revisedEndDate': '2027-07-30',
    'phases': [
      {'phaseId': 'ph1', 'name': 'Foundation', 'budget': 400000, 'approvedChanges': 250000, 'revisedBudget': 650000, 'actualCost': 700000, 'variance': -50000, 'overBudget': true},
      {'phaseId': 'ph2', 'name': 'Framing', 'budget': 300000, 'revisedBudget': 300000, 'actualCost': 100000, 'variance': 200000},
    ],
  });

  @override
  Future<List<DailyLog>> dailyLogs(String projectId) async => [...logRows];

  @override
  Future<void> saveDailyLog(String projectId, String? id, Map<String, dynamic> body) async {
    _guard();
    calls.add('saveDailyLog:${id ?? 'new'}');
    bodies.add(body);
  }


  @override
  Future<List<ChangeOrder>> changeOrders(String projectId) async => [...changeOrderRows];

  @override
  Future<void> saveChangeOrder(String projectId, String? id, Map<String, dynamic> body) async {
    _guard();
    calls.add('saveChangeOrder:${id ?? 'new'}');
    bodies.add(body);
  }

  @override
  Future<void> decideChangeOrder(String projectId, String id, {required bool approve, String? note}) async {
    _guard();
    calls.add('decideChangeOrder:$id:$approve:${note ?? ''}');
  }

  @override
  Future<void> cancelChangeOrder(String projectId, String id) async {
    _guard();
    calls.add('cancelChangeOrder:$id');
  }

  @override
  Future<ProjectBudget> budget(String projectId) async => budgetRow;

  List<BillOfQuantities> billRows = [
    BillOfQuantities.fromJson({
      'id': 'b1',
      'name': 'Block C',
      'status': 'DRAFT',
      'canApprove': true,
      'overheadPercent': 10,
      'version': 4,
      'preparedByName': 'Sara Bekele',
      'designDocumentId': 'd1',
      'designDocumentName': 'Ground floor plan',
      'designDocumentVersion': 1,
      'designDocumentLatest': false,
      'summary': {
        'measured': 75000, 'provisionalSums': 0, 'primeCost': 0, 'daywork': 0, 'lines': 75000,
        'overhead': 7500, 'profit': 0, 'contingency': 0, 'total': 82500,
        'bySection': [{'key': 'Substructure', 'label': 'Substructure', 'amount': 75000}],
        'byPhase': [{'key': 'ph1', 'label': 'Foundation', 'amount': 75000}],
        'byCost': [{'key': 'MATERIAL', 'amount': 70000}, {'key': 'LABOUR', 'amount': 5000}],
      },
      'items': [
        {
          'id': 'i1', 'itemNumber': '1.01', 'section': 'Substructure', 'itemName': 'Footing concrete', 'unit': 'm3',
          'quantity': 10, 'unitPrice': 7500, 'totalPrice': 75000, 'kind': 'MEASURED', 'phaseName': 'Foundation',
          'components': [
            {'kind': 'MATERIAL', 'description': 'Cement', 'quantityPerUnit': 7, 'unit': 'bag', 'rate': 1000},
            {'kind': 'LABOUR', 'description': 'Mason', 'quantityPerUnit': 2.5, 'unit': 'h', 'rate': 200},
          ],
        },
      ],
    }),
  ];

  @override
  Future<List<BillOfQuantities>> bills(String projectId) async => billRows;

  @override
  Future<BillOfQuantities> bill(String id) async => billRows.firstWhere((b) => b.id == id);

  @override
  Future<BoqApprovalPreview> approvalPreview(String id) async => BoqApprovalPreview.fromJson({
        'phases': [
          {'phaseId': 'ph1', 'phaseName': 'Foundation', 'currentBudget': 5, 'newBudget': 82500},
        ],
        'unallocated': 0,
      });

  /// Set to make the server refuse the approval.
  String? approveRefusal;

  @override
  Future<BillOfQuantities> approveBill(String id, {int? version}) async {
    _guard();
    calls.add('approveBill:$id:$version');
    if (approveRefusal != null) throw ValidationException(approveRefusal!);
    return billRows.first;
  }

  @override
  Future<List<ProjectMilestone>> milestones(String projectId) async => [...milestoneRows];

  @override
  Future<void> saveMilestone(String projectId, String? id, Map<String, dynamic> body) async {
    _guard();
    calls.add('saveMilestone:${id ?? 'new'}');
    bodies.add(body);
  }

  @override
  Future<void> deleteMilestone(String projectId, String id) async {
    _guard();
    calls.add('deleteMilestone:$id');
  }

  @override
  Future<List<ProjectIssue>> issues(String projectId) async => [...issueRows];

  @override
  Future<void> saveIssue(String projectId, String? id, Map<String, dynamic> body) async {
    _guard();
    calls.add('saveIssue:${id ?? 'new'}');
    bodies.add(body);
  }

  @override
  Future<void> deleteIssue(String projectId, String id) async {
    _guard();
    calls.add('deleteIssue:$id');
  }

  @override
  Future<List<ProjectDocument>> documents(String projectId) async => [...documentRows];

  @override
  Future<void> uploadDocument(String projectId, UploadFile file, {required String name, required String documentType, String? phaseId, String? description}) async {
    _guard();
    calls.add('uploadDocument');
    uploads.add({'file': file.name, 'name': name, 'documentType': documentType, 'phaseId': phaseId});
  }

  @override
  Future<List<int>> documentFile(String projectId, String id) async {
    calls.add('documentFile:$id');
    throw const ValidationException('The file is not there');
  }

  @override
  Future<File> documentToFile(String projectId, String id, String fileName) async {
    calls.add('documentFile:$id');
    throw const ValidationException('The file is not there');
  }

  @override
  Future<void> deleteDocument(String projectId, String id) async {
    _guard();
    calls.add('deleteDocument:$id');
  }

  List<ProjectInvitation> invitationRows = [
    ProjectInvitation.fromJson({'id': 'iv1', 'projectId': 'pr1', 'projectName': 'Bole Heights', 'companyName': 'Builder PLC', 'role': 'SUBCONTRACTOR', 'status': 'INVITED'}),
  ];

  @override
  Future<void> inviteToTeam(String projectId, {required String email, required String role, String? notes}) async {
    _guard();
    calls.add('invite:$email:$role');
  }

  @override
  Future<List<ProjectInvitation>> myInvitations() async => [...invitationRows];

  @override
  Future<void> answerInvitation(String id, {required bool accept}) async {
    _guard();
    calls.add('answerInvitation:$id:$accept');
  }

  @override
  Future<void> addTeamMember(String projectId, {required String userId, required String role}) async {
    _guard();
    calls.add('addMember:$userId:$role');
  }

  @override
  Future<void> changeTeamMember(String projectId, TeamMember member, {required String role}) async {
    _guard();
    calls.add('changeMember:${member.id}:$role');
  }

  @override
  Future<void> removeTeamMember(String projectId, String memberId) async {
    _guard();
    calls.add('removeMember:$memberId');
  }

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
      ...sellerOverrides(FakeSellerService(), roles: roles, organization: organization, pendingJoin: pendingJoin),
      constructionServiceProvider.overrideWithValue(construction),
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
