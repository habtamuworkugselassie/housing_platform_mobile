import '../models/construction_model.dart';
import '../models/order_model.dart';
import '../network/api_client.dart';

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

  Future<List<ProjectTask>> tasks(String projectId) async => _list((await _api.get('/construction-projects/$projectId/tasks')).data, ProjectTask.fromJson);

  Future<TaskChoices> taskChoices(String projectId) async => TaskChoices.fromJson(_json((await _api.get('/construction-projects/$projectId/tasks/choices')).data));

  /// Adds a task ([taskId] null) or saves one. An empty value is sent as null.
  Future<void> saveTask(String projectId, String? taskId, Map<String, dynamic> body) async => taskId == null
      ? _api.post('/construction-projects/$projectId/tasks', data: body)
      : _api.put('/construction-projects/$projectId/tasks/$taskId', data: body);

  Future<void> setTaskStatus(String projectId, String taskId, String status) async =>
      _api.put(_withQuery('/construction-projects/$projectId/tasks/$taskId/status', {'status': status}));

  Future<void> deleteTask(String projectId, String taskId) async => _api.delete('/construction-projects/$projectId/tasks/$taskId');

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
