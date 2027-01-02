import 'dart:io';

import 'package:dio/dio.dart' show FormData;

import '../models/construction_model.dart';
import '../models/order_model.dart';
import '../network/api_client.dart';
import '../network/upload_part.dart';
import 'seller_service.dart' show UploadFile;

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) {
  final rows = data is Map && data['content'] is List ? data['content'] : data;
  return rows is List ? rows.map((e) => parse(_json(e))).toList() : <T>[];
}

/// A page of rows and whether there are more after it.
typedef RowsPage<T> = ({List<T> rows, int totalPages});

int _pages(dynamic data) => data is Map && data['totalPages'] is num ? (data['totalPages'] as num).toInt() : 1;

/// A path with its query, for the PUTs whose arguments the server reads from the query.
String _withQuery(String path, Map<String, String> query) => Uri(path: path, queryParameters: query).toString();

/// Construction and supply: the endpoints the website's construction and supplier views call.
class ConstructionService {
  final ApiClient _api;
  ConstructionService(this._api);

  // ---------------------------------------------------------------- projects

  Future<RowsPage<ConstructionProject>> projects({int page = 0, int size = 20, String? status}) async {
    final data = (await _api.get('/construction-projects', queryParameters: {
      'page': page,
      'size': size,
      if (status != null) 'status': status,
    }))
        .data;
    return (rows: _list(data, ConstructionProject.fromJson), totalPages: _pages(data));
  }

  Future<ConstructionProject> project(String id) async => ConstructionProject.fromJson(_json((await _api.get('/construction-projects/$id')).data));

  Future<ConstructionProject> createProject(ProjectRequest body) async =>
      ConstructionProject.fromJson(_json((await _api.post('/construction-projects', data: body.toJson())).data));

  Future<void> setProjectStatus(String id, String status) async =>
      _api.put(_withQuery('/construction-projects/$id/status', {'status': status}));

  Future<void> addPhase(String projectId, PhaseRequest body) async => _api.post('/construction-projects/$projectId/phases', data: body.toJson());

  Future<void> updatePhase(String projectId, String phaseId, PhaseRequest body) async =>
      _api.put('/construction-projects/$projectId/phases/$phaseId', data: body.toJson());

  Future<void> setPhaseCompletion(String projectId, String phaseId, int percent) async =>
      _api.put(_withQuery('/construction-projects/$projectId/phases/$phaseId/completion', {'completionPercentage': '$percent'}));

  /// Marketplace orders placed for the project (read-only here).
  Future<List<ProductOrder>> projectOrders(String projectId) async =>
      _list((await _api.get('/market/orders/project/$projectId')).data, ProductOrder.fromJson);

  // ---------------------------------------------------------------- team and tasks

  Future<List<TeamMember>> team(String projectId) async => _list((await _api.get('/construction-projects/$projectId/team')).data, TeamMember.fromJson);

  /// People of the project's company who are not on its team yet.
  Future<List<TeamCandidate>> teamCandidates(String projectId) async =>
      _list((await _api.get('/construction-projects/$projectId/team/candidates')).data, TeamCandidate.fromJson);

  Future<void> addTeamMember(String projectId, {required String userId, required String role}) async =>
      _api.post('/construction-projects/$projectId/team', data: {'userId': userId, 'role': role});

  Future<void> changeTeamMember(String projectId, TeamMember member, {required String role}) async =>
      _api.put('/construction-projects/$projectId/team/${member.id}', data: {'userId': member.userId, 'role': role, 'notes': member.notes});

  /// Takes the person off the team; the server unassigns their unfinished tasks.
  Future<void> removeTeamMember(String projectId, String memberId) async => _api.delete('/construction-projects/$projectId/team/$memberId');

  /// Invites someone from outside the company by the email of their account on the platform.
  Future<void> inviteToTeam(String projectId, {required String email, required String role, String? notes}) async =>
      _api.post('/construction-projects/$projectId/team/invitations', data: {'email': email, 'role': role, 'notes': notes});

  /// The signed-in person's invitations: waiting for an answer, and the projects joined.
  Future<List<ProjectInvitation>> myInvitations() async =>
      _list((await _api.get('/construction-invitations/mine')).data, ProjectInvitation.fromJson);

  Future<void> answerInvitation(String id, {required bool accept}) async =>
      _api.post('/construction-invitations/$id/${accept ? 'accept' : 'decline'}');

  Future<List<ProjectTask>> tasks(String projectId) async => _list((await _api.get('/construction-projects/$projectId/tasks')).data, ProjectTask.fromJson);

  /// Every status, type and role the project's forms offer, from the server's enums.
  Future<WorkChoices> workChoices(String projectId) async => WorkChoices.fromJson(_json((await _api.get('/construction-projects/$projectId/choices')).data));

  /// The signed-in person's own tasks in every project: unfinished first, by due date.
  Future<List<ProjectTask>> myTasks() async => _list((await _api.get('/construction-tasks/mine')).data, ProjectTask.fromJson);

  /// Adds a task ([taskId] null) or saves one. An empty value is sent as null.
  Future<void> saveTask(String projectId, String? taskId, Map<String, dynamic> body) async => taskId == null
      ? _api.post('/construction-projects/$projectId/tasks', data: body)
      : _api.put('/construction-projects/$projectId/tasks/$taskId', data: body);

  Future<void> setTaskStatus(String projectId, String taskId, String status) async =>
      _api.put(_withQuery('/construction-projects/$projectId/tasks/$taskId/status', {'status': status}));

  Future<void> deleteTask(String projectId, String taskId) async => _api.delete('/construction-projects/$projectId/tasks/$taskId');

  // ---------------------------------------------------------------- milestones, issues, documents

  Future<List<ProjectMilestone>> milestones(String projectId) async =>
      _list((await _api.get('/construction-projects/$projectId/milestones')).data, ProjectMilestone.fromJson);

  /// Adds a milestone ([id] null) or saves one.
  Future<void> saveMilestone(String projectId, String? id, Map<String, dynamic> body) async => id == null
      ? _api.post('/construction-projects/$projectId/milestones', data: body)
      : _api.put('/construction-projects/$projectId/milestones/$id', data: body);

  Future<void> deleteMilestone(String projectId, String id) async => _api.delete('/construction-projects/$projectId/milestones/$id');

  Future<List<ProjectIssue>> issues(String projectId) async => _list((await _api.get('/construction-projects/$projectId/issues')).data, ProjectIssue.fromJson);

  /// Reports an issue ([id] null) or saves one.
  Future<void> saveIssue(String projectId, String? id, Map<String, dynamic> body) async => id == null
      ? _api.post('/construction-projects/$projectId/issues', data: body)
      : _api.put('/construction-projects/$projectId/issues/$id', data: body);

  Future<void> deleteIssue(String projectId, String id) async => _api.delete('/construction-projects/$projectId/issues/$id');

  // ---------------------------------------------------------------- site log, change orders, budget

  Future<List<DailyLog>> dailyLogs(String projectId) async => _list((await _api.get('/construction-projects/$projectId/daily-logs')).data, DailyLog.fromJson);

  /// Writes a day's site log ([id] null) or saves one. The server keeps one per day.
  Future<void> saveDailyLog(String projectId, String? id, Map<String, dynamic> body) async => id == null
      ? _api.post('/construction-projects/$projectId/daily-logs', data: body)
      : _api.put('/construction-projects/$projectId/daily-logs/$id', data: body);


  Future<List<ChangeOrder>> changeOrders(String projectId) async =>
      _list((await _api.get('/construction-projects/$projectId/change-orders')).data, ChangeOrder.fromJson);

  /// Proposes a change order ([id] null) or saves one while it is proposed.
  Future<void> saveChangeOrder(String projectId, String? id, Map<String, dynamic> body) async => id == null
      ? _api.post('/construction-projects/$projectId/change-orders', data: body)
      : _api.put('/construction-projects/$projectId/change-orders/$id', data: body);

  /// Approves or rejects; the server refuses the person who asked for it.
  Future<void> decideChangeOrder(String projectId, String id, {required bool approve, String? note}) async =>
      _api.post('/construction-projects/$projectId/change-orders/$id/decision', data: {'approve': approve, 'note': note});

  Future<void> cancelChangeOrder(String projectId, String id) async => _api.post('/construction-projects/$projectId/change-orders/$id/cancel');

  /// The project's bills of quantities, each with the server's cost summary.
  Future<List<BillOfQuantities>> bills(String projectId) async =>
      _list((await _api.get('/bills-of-quantities', queryParameters: {'projectId': projectId})).data, BillOfQuantities.fromJson);

  /// One bill as it is now: read again before approving, so a changed bill is not approved unseen.
  Future<BillOfQuantities> bill(String id) async => BillOfQuantities.fromJson(_json((await _api.get('/bills-of-quantities/$id')).data));

  /// What approving does to each phase's budget, and the amount in no phase.
  Future<BoqApprovalPreview> approvalPreview(String id) async =>
      BoqApprovalPreview.fromJson(_json((await _api.get('/bills-of-quantities/$id/approval-preview')).data));

  /// The project's manager or a company admin who did not prepare it approves it (`canApprove`);
  /// [version] refuses a bill that changed since it was read.
  Future<BillOfQuantities> approveBill(String id, {int? version}) async => BillOfQuantities.fromJson(
      _json((await _api.post('/bills-of-quantities/$id/approve', queryParameters: version == null ? null : {'version': version})).data));

  Future<ProjectBudget> budget(String projectId) async => ProjectBudget.fromJson(_json((await _api.get('/construction-projects/$projectId/budget')).data));

  Future<List<ProjectDocument>> documents(String projectId) async =>
      _list((await _api.get('/construction-projects/$projectId/documents')).data, ProjectDocument.fromJson);

  /// Uploads a document; one with the name of an earlier one becomes its next version.
  Future<void> uploadDocument(String projectId, UploadFile file, {required String name, required String documentType, String? phaseId, String? description}) async {
    final form = FormData();
    form.files.add(MapEntry('file', uploadPart(file.bytes, file.name)));
    form.fields.add(MapEntry('name', name));
    form.fields.add(MapEntry('documentType', documentType));
    if (phaseId != null) form.fields.add(MapEntry('phaseId', phaseId));
    if (description != null && description.isNotEmpty) form.fields.add(MapEntry('description', description));
    await _api.postForm('/construction-projects/$projectId/documents', data: form);
  }

  /// The document's file, read with the signed-in person's token (project documents are private).
  Future<List<int>> documentFile(String projectId, String id) => _api.getBytes('/construction-projects/$projectId/documents/$id/file');

  /// A private document streamed into a new folder of the phone's temporary storage. Whoever opens
  /// it deletes the folder ([File.parent]) when done, so private files do not stay in the cache.
  Future<File> documentToFile(String projectId, String id, String fileName) async {
    final dir = await Directory.systemTemp.createTemp('ebc-doc');
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${dir.path}/${safe.isEmpty ? 'document' : safe}');
    try {
      await _api.downloadTo('/construction-projects/$projectId/documents/$id/file', file.path);
    } catch (_) {
      await dir.delete(recursive: true);
      rethrow;
    }
    return file;
  }

  Future<void> deleteDocument(String projectId, String id) async => _api.delete('/construction-projects/$projectId/documents/$id');

  // ---------------------------------------------------------------- inventory

  /// Every stock line the person can see. The server lists stock per project, so (as the website
  /// does) the projects are read first and then each project's stock; a project whose stock
  /// cannot be read is skipped.
  Future<List<InventoryItem>> inventory() async {
    final projects = (await this.projects(size: 100)).rows;
    final lists = await Future.wait(projects.map((p) async {
      try {
        final data = (await _api.get('/material-inventory/project/${p.id}')).data;
        return _list(data, (j) => InventoryItem.fromJson(j, projectName: p.name));
      } catch (_) {
        return <InventoryItem>[];
      }
    }));
    return [for (final l in lists) ...l];
  }

  /// Changes a stock line's quantity by [change] (negative to take stock out). The server's
  /// `PUT /material-inventory/{id}/adjust?quantityChange=&reason=`.
  Future<InventoryItem> adjustInventory(String id, double change, {String? reason}) async {
    final query = {'quantityChange': '$change', if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim()};
    return InventoryItem.fromJson(_json((await _api.put(_withQuery('/material-inventory/$id/adjust', query))).data));
  }

  // ---------------------------------------------------------------- material orders

  /// The supplier organization the signed-in person runs (`GET /suppliers/my-supplier`).
  Future<({String id, String name})> mySupplier() async {
    final data = _json((await _api.get('/suppliers/my-supplier')).data);
    return (id: data['id'].toString(), name: (data['name'] ?? 'Your company').toString());
  }

  /// The supplier's id; null when there is none or it cannot be read (the list is then not
  /// narrowed, as on the website).
  Future<String?> mySupplierId() async {
    try {
      return (await mySupplier()).id;
    } catch (_) {
      return null;
    }
  }

  Future<RowsPage<MaterialOrder>> materialOrders({int page = 0, int size = 20, String? status, String? projectId, String? supplierId, String? sort}) async {
    final data = (await _api.get('/material-orders', queryParameters: {
      'page': page,
      'size': size,
      if (status != null) 'status': status,
      if (projectId != null) 'projectId': projectId,
      if (supplierId != null) 'supplierId': supplierId,
      if (sort != null) 'sort': sort,
    }))
        .data;
    return (rows: _list(data, MaterialOrder.fromJson), totalPages: _pages(data));
  }

  /// Moves an order on (`PUT /material-orders/{id}/status`). The server decides which side may
  /// set which status.
  Future<MaterialOrder> setMaterialOrderStatus(String id, String status) async =>
      MaterialOrder.fromJson(_json((await _api.put('/material-orders/$id/status?status=$status')).data));

  /// Records the day the goods arrived, which also marks the order delivered.
  Future<MaterialOrder> deliverMaterialOrder(String id, DateTime day) async {
    final date = '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return MaterialOrder.fromJson(_json((await _api.put('/material-orders/$id/delivery?deliveryDate=$date')).data));
  }

  /// The ordering side records how many of an item arrived.
  Future<MaterialOrder> receiveMaterialOrderItem(String orderId, String itemId, double quantity) async =>
      MaterialOrder.fromJson(_json((await _api.put('/material-orders/$orderId/items/$itemId/receive?receivedQuantity=$quantity')).data));
}
