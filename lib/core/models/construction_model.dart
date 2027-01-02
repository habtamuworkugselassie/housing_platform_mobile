
/// Construction projects, their phases, material inventory and material orders, with the field
/// names the server sends (`ConstructionProjectResponse`, `MaterialInventoryResponse`, ...).
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';

String? _s(dynamic v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

double? _d(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _i(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
DateTime? _t(dynamic v) => serverTime(v);
Map<String, dynamic> _m(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);

const projectStatuses = ['PLANNING', 'IN_PROGRESS', 'ON_HOLD', 'COMPLETED', 'CANCELLED'];
const projectTypes = ['NEW_CONSTRUCTION', 'RENOVATION', 'EXPANSION', 'REPAIR', 'MAINTENANCE'];
const phaseTypes = [
  'SITE_PREPARATION',
  'EXCAVATION',
  'FOUNDATION',
  'FRAMING',
  'ROOFING',
  'ELECTRICAL',
  'PLUMBING',
  'HVAC',
  'INSULATION',
  'DRYWALL',
  'PAINTING',
  'FLOORING',
  'FINISHING',
  'LANDSCAPING',
  'INSPECTION',
  'OTHER',
];
const materialOrderStatuses = ['DRAFT', 'PENDING', 'CONFIRMED', 'PROCESSING', 'SHIPPED', 'DELIVERED', 'CANCELLED', 'RETURNED'];

/// "IN_PROGRESS" to "In progress", "HVAC" stays "HVAC".
String enumLabel(String? v) {
  if (v == null) return '—';
  if (v == 'HVAC') return 'HVAC';
  final words = v.toLowerCase().split('_');
  final s = words.join(' ');
  return s.isEmpty ? v : '${s[0].toUpperCase()}${s.substring(1)}';
}

class ConstructionPhase {
  final String id;
  final String name;
  final String? description;
  final String status; // NOT_STARTED IN_PROGRESS COMPLETED ON_HOLD CANCELLED
  final String type;
  final int sequence;
  final int completionPercentage;
  final double? budget;
  final double? actualCost;
  final String? startDate;
  final String? plannedEndDate;
  final String? notes;

  /// The server's answer: not done and past its planned end.
  final bool overdue;

  /// The server's answer: it has tasks, so its % follows them and a typed one is overwritten.
  final bool progressFromTasks;

  const ConstructionPhase({
    required this.id,
    required this.name,
    this.description,
    this.status = 'NOT_STARTED',
    required this.type,
    required this.sequence,
    this.completionPercentage = 0,
    this.budget,
    this.actualCost,
    this.startDate,
    this.plannedEndDate,
    this.notes,
    this.overdue = false,
    this.progressFromTasks = false,
  });

  factory ConstructionPhase.fromJson(Map<String, dynamic> j) => ConstructionPhase(
        id: j['id'].toString(),
        name: _s(j['name']) ?? 'Phase',
        description: _s(j['description']),
        status: _s(j['status']) ?? 'NOT_STARTED',
        type: _s(j['type']) ?? 'OTHER',
        sequence: _i(j['sequence']) ?? 0,
        completionPercentage: _i(j['completionPercentage']) ?? 0,
        budget: _d(j['budget']),
        actualCost: _d(j['actualCost']),
        startDate: _s(j['startDate']),
        plannedEndDate: _s(j['plannedEndDate']),
        notes: _s(j['notes']),
        overdue: j['overdue'] == true,
        progressFromTasks: j['progressFromTasks'] == true,
      );
}

class ConstructionProject {
  final String id;
  final String name;
  final String? description;
  final String status;
  final String? type;
  final String currency;
  final double? budget;
  final double? totalCost;
  final String? startDate;
  final String? plannedEndDate;
  final String? locationAddress;
  final String? locationCity;
  final String? locationCountry;
  final int? totalPhases;
  final int? completedPhases;
  final int? overallCompletionPercentage;
  final List<ConstructionPhase> phases;

  /// The viewer's role when they take part from outside the company; null for its own people.
  final String? viewerOutsideRole;

  /// The server's answer: the project's own people, who may change it.
  final bool viewerCanChange;

  /// The server's answer: may see the money (budget, bills, change orders).
  final bool viewerCanSeeMoney;

  const ConstructionProject({
    required this.id,
    required this.name,
    this.description,
    this.status = 'PLANNING',
    this.type,
    this.currency = 'ETB',
    this.budget,
    this.totalCost,
    this.startDate,
    this.plannedEndDate,
    this.locationAddress,
    this.locationCity,
    this.locationCountry,
    this.totalPhases,
    this.completedPhases,
    this.overallCompletionPercentage,
    this.phases = const [],
    this.viewerOutsideRole,
    this.viewerCanChange = true,
    this.viewerCanSeeMoney = true,
  });

  /// A subcontractor or consultant reports issues and uploads documents; the client changes nothing.
  bool get outsiderMayAdd => viewerOutsideRole != null && viewerOutsideRole != 'CLIENT';

  String get place => [locationCity, locationCountry].whereType<String>().join(', ');

  factory ConstructionProject.fromJson(Map<String, dynamic> j) {
    final phases = j['phases'] is List ? [for (final p in j['phases'] as List) ConstructionPhase.fromJson(_m(p))] : <ConstructionPhase>[];
    phases.sort((a, b) => a.sequence.compareTo(b.sequence));
    return ConstructionProject(
      id: j['id'].toString(),
      name: _s(j['name']) ?? 'Project',
      description: _s(j['description']),
      status: _s(j['status']) ?? 'PLANNING',
      type: _s(j['type']),
      currency: _s(j['currency']) ?? 'ETB',
      budget: _d(j['budget']),
      totalCost: _d(j['totalCost']),
      startDate: _s(j['startDate']),
      plannedEndDate: _s(j['plannedEndDate']),
      locationAddress: _s(j['locationAddress']),
      locationCity: _s(j['locationCity']),
      locationCountry: _s(j['locationCountry']),
      totalPhases: _i(j['totalPhases']),
      completedPhases: _i(j['completedPhases']),
      overallCompletionPercentage: _i(j['overallCompletionPercentage']),
      phases: phases,
      viewerOutsideRole: _s(j['viewerOutsideRole']),
      // An older server sends neither: its people are all the company's own.
      viewerCanChange: j['viewerCanChange'] != false,
      viewerCanSeeMoney: j['viewerCanSeeMoney'] != false,
    );
  }
}

/// The body of `POST /construction-projects`: the website's fields, plus the company id the
/// server's request requires (the server uses the signed-in person's company either way).
class ProjectRequest {
  final String name;
  final String description;
  final String type;
  final String currency;
  final double? budget;
  final String? startDate;
  final String? plannedEndDate;
  final String locationAddress;
  final String locationCity;
  final String locationCountry;
  final String? companyId;

  const ProjectRequest({
    required this.name,
    this.description = '',
    required this.type,
    this.currency = 'ETB',
    this.budget,
    this.startDate,
    this.plannedEndDate,
    this.locationAddress = '',
    this.locationCity = '',
    this.locationCountry = '',
    this.companyId,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'type': type,
        'currency': currency,
        'budget': budget,
        'startDate': startDate,
        'plannedEndDate': plannedEndDate,
        'locationAddress': locationAddress,
        'locationCity': locationCity,
        'locationCountry': locationCountry,
        if (companyId != null) 'realEstateCompanyId': companyId,
      };
}

/// The body of `POST/PUT .../phases`.
class PhaseRequest {
  final String projectId;
  final String name;
  final String description;
  final String type;
  final int sequence;
  final double? budget;
  final String? plannedEndDate;
  final String notes;

  const PhaseRequest({
    required this.projectId,
    required this.name,
    this.description = '',
    required this.type,
    required this.sequence,
    this.budget,
    this.plannedEndDate,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'projectId': projectId,
        'name': name,
        'description': description,
        'type': type,
        'sequence': sequence,
        'budget': budget,
        'plannedEndDate': plannedEndDate,
        'notes': notes,
      };
}

/// One stock line: a material held for a project.
class InventoryItem {
  final String id;
  final String materialName;
  final String? projectId;
  final String? projectName;
  final String? warehouseLocation;
  final double quantity;
  final double minimumStockLevel;
  final double? unitCost;
  final String? unit;
  final String? status;
  final String? notes;

  const InventoryItem({
    required this.id,
    required this.materialName,
    this.projectId,
    this.projectName,
    this.warehouseLocation,
    required this.quantity,
    this.minimumStockLevel = 0,
    this.unitCost,
    this.unit,
    this.status,
    this.notes,
  });

  /// At or below its minimum stock level, as the website highlights it.
  bool get lowStock => quantity <= minimumStockLevel;

  String get location => [projectName, warehouseLocation].whereType<String>().join(' · ');

  factory InventoryItem.fromJson(Map<String, dynamic> j, {String? projectName}) => InventoryItem(
        id: j['id'].toString(),
        materialName: _s(j['materialName']) ?? 'Material',
        projectId: _s(j['projectId']),
        projectName: _s(j['projectName']) ?? projectName,
        warehouseLocation: _s(j['warehouseLocation']),
        quantity: _d(j['quantity']) ?? 0,
        minimumStockLevel: _d(j['minimumStockLevel']) ?? 0,
        unitCost: _d(j['unitCost']),
        unit: _s(j['unit']),
        status: _s(j['status']),
        notes: _s(j['notes']),
      );
}

class MaterialOrderItem {
  final String? id;
  final String? materialName;
  final String? description;
  final String? unit;
  final double quantity;
  final double? unitPrice;
  final double? totalPrice;
  final double? receivedQuantity;

  const MaterialOrderItem({this.id, this.materialName, this.description, this.unit, required this.quantity, this.unitPrice, this.totalPrice, this.receivedQuantity});

  String get title => materialName ?? description ?? 'Item';

  factory MaterialOrderItem.fromJson(Map<String, dynamic> j) => MaterialOrderItem(
        id: j['id']?.toString(),
        materialName: _s(j['materialName']),
        description: _s(j['description']),
        unit: _s(j['unit']),
        quantity: _d(j['quantity']) ?? 0,
        unitPrice: _d(j['unitPrice']),
        totalPrice: _d(j['totalPrice']),
        receivedQuantity: _d(j['receivedQuantity']),
      );
}

class MaterialOrder {
  final String id;
  final String orderNumber;
  final String? projectName;
  final String? supplierId;
  final String? supplierName;
  final String status;
  final DateTime? orderDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? actualDeliveryDate;
  final double? subtotal;
  final double? taxAmount;
  final double? shippingCost;
  final double totalAmount;
  final String currency;
  final String? notes;
  final String? deliveryAddress;
  final List<MaterialOrderItem> items;

  const MaterialOrder({
    required this.id,
    required this.orderNumber,
    this.projectName,
    this.supplierId,
    this.supplierName,
    required this.status,
    this.orderDate,
    this.expectedDeliveryDate,
    this.actualDeliveryDate,
    this.subtotal,
    this.taxAmount,
    this.shippingCost,
    this.totalAmount = 0,
    this.currency = 'ETB',
    this.notes,
    this.deliveryAddress,
    this.items = const [],
  });

  factory MaterialOrder.fromJson(Map<String, dynamic> j) => MaterialOrder(
        id: j['id'].toString(),
        orderNumber: _s(j['orderNumber']) ?? '—',
        projectName: _s(j['projectName']),
        supplierId: j['supplierId']?.toString(),
        supplierName: _s(j['supplierName']),
        status: _s(j['status']) ?? 'PENDING',
        orderDate: _t(j['orderDate']),
        expectedDeliveryDate: _t(j['expectedDeliveryDate']),
        actualDeliveryDate: _t(j['actualDeliveryDate']),
        subtotal: _d(j['subtotal']),
        taxAmount: _d(j['taxAmount']),
        shippingCost: _d(j['shippingCost']),
        totalAmount: _d(j['totalAmount']) ?? 0,
        currency: _s(j['currency']) ?? 'ETB',
        notes: _s(j['notes']),
        deliveryAddress: [_s(j['deliveryAddress']), _s(j['deliveryCity']), _s(j['deliveryCountry'])].whereType<String>().join(', ').let((s) => s.isEmpty ? null : s),
        items: j['items'] is List ? [for (final i in j['items'] as List) MaterialOrderItem.fromJson(_m(i))] : const [],
      );
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// A person on a project's team (`ProjectTeamMemberResponse`): someone of the project's company.
class TeamMember {
  final String id;
  final String userId;
  final String name;
  final String? email;
  final String role;
  final String? assignedDate;
  final String? notes;

  /// ACTIVE, or INVITED while someone from outside has not answered.
  final String status;

  /// From outside the project's company.
  final bool outside;
  final String? organizationName;

  const TeamMember({
    required this.id,
    required this.userId,
    required this.name,
    this.email,
    required this.role,
    this.assignedDate,
    this.notes,
    this.status = 'ACTIVE',
    this.outside = false,
    this.organizationName,
  });

  bool get invited => status == 'INVITED';

  factory TeamMember.fromJson(Map<String, dynamic> j) => TeamMember(
        id: j['id'].toString(),
        userId: j['userId'].toString(),
        name: _s(j['name']) ?? _s(j['email']) ?? '—',
        email: _s(j['email']),
        role: _s(j['role']) ?? 'TEAM_MEMBER',
        assignedDate: _s(j['assignedDate']),
        notes: _s(j['notes']),
        status: _s(j['status']) ?? 'ACTIVE',
        outside: j['outside'] == true,
        organizationName: _s(j['organizationName']),
      );
}

/// A project the signed-in person was invited to from outside its company
/// (`GET /construction-invitations/mine`): INVITED while it waits, ACTIVE once accepted.
class ProjectInvitation {
  final String id;
  final String projectId;
  final String projectName;
  final String? companyName;
  final String role;
  final String status;
  final String? invitedByName;
  final String? invitedOn;
  const ProjectInvitation({
    required this.id,
    required this.projectId,
    required this.projectName,
    this.companyName,
    required this.role,
    required this.status,
    this.invitedByName,
    this.invitedOn,
  });

  bool get waiting => status == 'INVITED';

  factory ProjectInvitation.fromJson(Map<String, dynamic> j) => ProjectInvitation(
        id: j['id'].toString(),
        projectId: j['projectId'].toString(),
        projectName: _s(j['projectName']) ?? 'Project',
        companyName: _s(j['companyName']),
        role: _s(j['role']) ?? '',
        status: _s(j['status']) ?? 'INVITED',
        invitedByName: _s(j['invitedByName']),
        invitedOn: _s(j['invitedOn']),
      );
}

/// Someone of the project's company who can be added to its team.
class TeamCandidate {
  final String userId;
  final String name;
  final String? email;
  const TeamCandidate({required this.userId, required this.name, this.email});

  factory TeamCandidate.fromJson(Map<String, dynamic> j) =>
      TeamCandidate(userId: j['userId'].toString(), name: _s(j['name']) ?? _s(j['email']) ?? '—', email: _s(j['email']));
}

/// A task of one of a project's phases (`ProjectTaskResponse`).
class ProjectTask {
  final String id;
  final String? projectId;
  final String? projectName;
  final String phaseId;
  final String? phaseName;
  final String name;
  final String? description;
  final String status;
  final String priority;
  final String? assignedTo;
  final String? assigneeName;
  final String? startDate;
  final String? dueDate;
  final int completionPercentage;
  final double? estimatedHours;
  final double? actualHours;
  final String? notes;

  /// The main task this one is part of (one level: a sub-task has no sub-tasks).
  final String? parentTaskId;
  final String? parentTaskName;

  /// Decided by the server: past its due date and neither completed nor cancelled.
  final bool overdue;

  /// The server's answer: not completed or cancelled. No list of statuses in the app.
  final bool open;

  /// The server's answer: not started yet, so "Start" is offered.
  final bool canStart;

  const ProjectTask({
    required this.id,
    this.projectId,
    this.projectName,
    required this.phaseId,
    this.phaseName,
    required this.name,
    this.description,
    this.status = 'TODO',
    this.priority = 'MEDIUM',
    this.assignedTo,
    this.assigneeName,
    this.startDate,
    this.dueDate,
    this.completionPercentage = 0,
    this.estimatedHours,
    this.actualHours,
    this.notes,
    this.parentTaskId,
    this.parentTaskName,
    this.overdue = false,
    this.open = true,
    this.canStart = false,
  });

  factory ProjectTask.fromJson(Map<String, dynamic> j) => ProjectTask(
        id: j['id'].toString(),
        projectId: _s(j['projectId']),
        projectName: _s(j['projectName']),
        phaseId: j['phaseId'].toString(),
        phaseName: _s(j['phaseName']),
        name: _s(j['name']) ?? 'Task',
        description: _s(j['description']),
        status: _s(j['status']) ?? 'TODO',
        priority: _s(j['priority']) ?? 'MEDIUM',
        assignedTo: _s(j['assignedTo']),
        assigneeName: _s(j['assigneeName']),
        startDate: _s(j['startDate']),
        dueDate: _s(j['dueDate']),
        completionPercentage: _i(j['completionPercentage']) ?? 0,
        estimatedHours: _d(j['estimatedHours']),
        actualHours: _d(j['actualHours']),
        notes: _s(j['notes']),
        parentTaskId: _s(j['parentTaskId']),
        parentTaskName: _s(j['parentTaskName']),
        overdue: j['overdue'] == true,
        open: j['open'] == true,
        canStart: j['canStart'] == true,
      );
}

/// The values the fields of a project's tasks, team, milestones, issues and documents take, from
/// the server's enums (`GET /construction-projects/{id}/choices`).
class WorkChoices {
  final List<String> taskStatuses;
  final List<String> priorities;
  final List<String> teamRoles;
  final List<String> milestoneStatuses;
  final List<String> issueTypes;
  final List<String> issueSeverities;
  final List<String> issueStatuses;
  final List<String> documentTypes;
  final List<String> weatherConditions;
  final List<String> changeOrderStatuses;
  final List<String> changeOrderReasons;
  final List<String> issuePriorities;

  /// The roles a person from outside the company is invited with.
  final List<String> outsideTeamRoles;

  /// The value each list starts at in a new record (taskStatus, priority, teamRole, taskStartedStatus...).
  final Map<String, String> defaults;
  const WorkChoices({
    this.taskStatuses = const [],
    this.priorities = const [],
    this.teamRoles = const [],
    this.milestoneStatuses = const [],
    this.issueTypes = const [],
    this.issueSeverities = const [],
    this.issueStatuses = const [],
    this.documentTypes = const [],
    this.weatherConditions = const [],
    this.changeOrderStatuses = const [],
    this.changeOrderReasons = const [],
    this.issuePriorities = const [],
    this.outsideTeamRoles = const [],
    this.defaults = const {},
  });

  factory WorkChoices.fromJson(Map<String, dynamic> j) {
    List<String> l(String k) => j[k] is List ? (j[k] as List).map((e) => e.toString()).toList() : const [];
    return WorkChoices(
      taskStatuses: l('taskStatuses'),
      priorities: l('priorities'),
      teamRoles: l('teamRoles'),
      milestoneStatuses: l('milestoneStatuses'),
      issueTypes: l('issueTypes'),
      issueSeverities: l('issueSeverities'),
      issueStatuses: l('issueStatuses'),
      documentTypes: l('documentTypes'),
      weatherConditions: l('weatherConditions'),
      changeOrderStatuses: l('changeOrderStatuses'),
      changeOrderReasons: l('changeOrderReasons'),
      issuePriorities: l('issuePriorities'),
      outsideTeamRoles: l('outsideTeamRoles'),
      defaults: j['defaults'] is Map ? {for (final e in (j['defaults'] as Map).entries) e.key.toString(): e.value.toString()} : const {},
    );
  }
}

/// A key date of a project (`ProjectMilestoneResponse`).
class ProjectMilestone {
  final String id;
  final String name;
  final String? description;
  final String targetDate;
  final String? actualDate;
  final String status;
  final String? phaseId;
  final String? phaseName;
  final bool critical;
  final int completionPercentage;
  final String? notes;

  /// Decided by the server: its date has passed and it is neither achieved nor cancelled.
  final bool overdue;

  const ProjectMilestone({
    required this.id,
    required this.name,
    this.description,
    required this.targetDate,
    this.actualDate,
    this.status = 'PENDING',
    this.phaseId,
    this.phaseName,
    this.critical = false,
    this.completionPercentage = 0,
    this.notes,
    this.overdue = false,
  });

  factory ProjectMilestone.fromJson(Map<String, dynamic> j) => ProjectMilestone(
        id: j['id'].toString(),
        name: _s(j['name']) ?? 'Milestone',
        description: _s(j['description']),
        targetDate: _s(j['targetDate']) ?? '',
        actualDate: _s(j['actualDate']),
        status: _s(j['status']) ?? 'PENDING',
        phaseId: _s(j['phaseId']),
        phaseName: _s(j['phaseName']),
        critical: j['critical'] == true,
        completionPercentage: _i(j['completionPercentage']) ?? 0,
        notes: _s(j['notes']),
        overdue: j['overdue'] == true,
      );
}

/// An issue, risk, blocker or change request of a project (`ProjectIssueResponse`).
class ProjectIssue {
  final String id;
  final String title;
  final String description;
  final String type;
  final String severity;
  final String status;
  final String priority;
  final String? phaseId;
  final String? phaseName;
  final String? reporterName;
  final String? assignedTo;
  final String? assigneeName;
  final String? dueDate;
  final String? resolvedDate;
  final String? resolution;
  final String? impact;
  final String? mitigationPlan;

  /// Decided by the server: past its due date and still open.
  final bool overdue;

  /// The server's answer: not resolved, closed or cancelled.
  final bool open;

  const ProjectIssue({
    required this.id,
    required this.title,
    required this.description,
    this.type = 'ISSUE',
    this.severity = 'MEDIUM',
    this.status = 'OPEN',
    this.priority = 'MEDIUM',
    this.phaseId,
    this.phaseName,
    this.reporterName,
    this.assignedTo,
    this.assigneeName,
    this.dueDate,
    this.resolvedDate,
    this.resolution,
    this.impact,
    this.mitigationPlan,
    this.overdue = false,
    this.open = true,
  });

  factory ProjectIssue.fromJson(Map<String, dynamic> j) => ProjectIssue(
        id: j['id'].toString(),
        title: _s(j['title']) ?? 'Issue',
        description: _s(j['description']) ?? '',
        type: _s(j['type']) ?? 'ISSUE',
        severity: _s(j['severity']) ?? 'MEDIUM',
        status: _s(j['status']) ?? 'OPEN',
        priority: _s(j['priority']) ?? 'MEDIUM',
        phaseId: _s(j['phaseId']),
        phaseName: _s(j['phaseName']),
        reporterName: _s(j['reporterName']),
        assignedTo: _s(j['assignedTo']),
        assigneeName: _s(j['assigneeName']),
        dueDate: _s(j['dueDate']),
        resolvedDate: _s(j['resolvedDate']),
        resolution: _s(j['resolution']),
        impact: _s(j['impact']),
        mitigationPlan: _s(j['mitigationPlan']),
        overdue: j['overdue'] == true,
        open: j['open'] == true,
      );
}

/// A project document, one version of it (`ProjectDocumentResponse`). Its file is private: read
/// it with `ConstructionService.documentFile`.
class ProjectDocument {
  final String id;
  final String name;
  final String? description;
  final String documentType;
  final String fileName;
  final String? contentType;
  final int? fileSize;
  final int versionNumber;
  final bool latest;
  final String? phaseName;
  final String? uploaderName;
  final DateTime? uploadedAt;

  const ProjectDocument({
    required this.id,
    required this.name,
    this.description,
    this.documentType = 'OTHER',
    required this.fileName,
    this.contentType,
    this.fileSize,
    this.versionNumber = 1,
    this.latest = true,
    this.phaseName,
    this.uploaderName,
    this.uploadedAt,
  });

  factory ProjectDocument.fromJson(Map<String, dynamic> j) => ProjectDocument(
        id: j['id'].toString(),
        name: _s(j['name']) ?? 'Document',
        description: _s(j['description']),
        documentType: _s(j['documentType']) ?? 'OTHER',
        fileName: _s(j['fileName']) ?? 'document',
        contentType: _s(j['contentType']),
        fileSize: _i(j['fileSize']),
        versionNumber: _i(j['versionNumber']) ?? 1,
        latest: j['latest'] != false,
        phaseName: _s(j['phaseName']),
        uploaderName: _s(j['uploaderName']),
        uploadedAt: _t(j['uploadedAt']),
      );
}

/// One day of a project's site log (`DailyLogResponse`).
class DailyLog {
  final String id;
  final String logDate;
  final String? weather;
  final int? workersOnSite;
  final String workDone;
  final String? delays;
  final String? incidents;
  final String? visitors;
  final String? notes;
  final String? authorName;

  /// The server's answer: the reader wrote it (or is an admin). Nobody deletes an entry.
  final bool canEdit;

  const DailyLog({
    required this.id,
    required this.logDate,
    this.weather,
    this.workersOnSite,
    required this.workDone,
    this.delays,
    this.incidents,
    this.visitors,
    this.notes,
    this.authorName,
    this.canEdit = false,
  });

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
        id: j['id'].toString(),
        logDate: _s(j['logDate']) ?? '',
        weather: _s(j['weather']),
        workersOnSite: _i(j['workersOnSite']),
        workDone: _s(j['workDone']) ?? '',
        delays: _s(j['delays']),
        incidents: _s(j['incidents']),
        visitors: _s(j['visitors']),
        notes: _s(j['notes']),
        authorName: _s(j['authorName']),
        canEdit: j['canEdit'] == true,
      );
}

/// A change to a project's scope and what it adds to the cost and time (`ChangeOrderResponse`).
class ChangeOrder {
  final String id;
  final int number;
  final String title;
  final String description;
  final String? reason;
  final double costImpact;
  final int timeImpactDays;
  final String status; // PROPOSED APPROVED REJECTED CANCELLED
  final String? phaseId;
  final String? phaseName;
  final String? requesterName;
  final String? deciderName;
  final DateTime? decidedAt;
  final String? decisionNote;

  /// The server says whether the signed-in person may approve or reject it.
  final bool canDecide;

  /// The server says whether they may change or withdraw it: they asked for it (or are an admin).
  final bool canEdit;

  const ChangeOrder({
    required this.id,
    required this.number,
    required this.title,
    required this.description,
    this.reason,
    this.costImpact = 0,
    this.timeImpactDays = 0,
    this.status = 'PROPOSED',
    this.phaseId,
    this.phaseName,
    this.requesterName,
    this.deciderName,
    this.decidedAt,
    this.decisionNote,
    this.canDecide = false,
    this.canEdit = false,
  });

  factory ChangeOrder.fromJson(Map<String, dynamic> j) => ChangeOrder(
        id: j['id'].toString(),
        number: _i(j['number']) ?? 0,
        title: _s(j['title']) ?? '—',
        description: _s(j['description']) ?? '',
        reason: _s(j['reason']),
        costImpact: _d(j['costImpact']) ?? 0,
        timeImpactDays: _i(j['timeImpactDays']) ?? 0,
        status: _s(j['status']) ?? 'PROPOSED',
        phaseId: _s(j['phaseId']),
        phaseName: _s(j['phaseName']),
        requesterName: _s(j['requesterName']),
        deciderName: _s(j['deciderName']),
        decidedAt: _t(j['decidedAt']),
        decisionNote: _s(j['decisionNote']),
        canDecide: j['canDecide'] == true,
        canEdit: j['canEdit'] == true,
      );
}

/// Planned against spent for a project, revised by its approved change orders (`ProjectBudgetSummary`).
/// The money figures are null when the project has no budget.
class ProjectBudget {
  final String currency;
  final double? originalBudget;
  final double approvedChanges;
  final double pendingChanges;
  final double? revisedBudget;
  final double spent;
  final double committed;
  final double? remaining;
  final bool overBudget;
  final String? plannedEndDate;
  final int approvedDays;
  final String? revisedEndDate;
  final List<PhaseBudget> phases;

  const ProjectBudget({
    this.currency = 'ETB',
    this.originalBudget,
    this.approvedChanges = 0,
    this.pendingChanges = 0,
    this.revisedBudget,
    this.spent = 0,
    this.committed = 0,
    this.remaining,
    this.overBudget = false,
    this.plannedEndDate,
    this.approvedDays = 0,
    this.revisedEndDate,
    this.phases = const [],
  });

  factory ProjectBudget.fromJson(Map<String, dynamic> j) => ProjectBudget(
        currency: _s(j['currency']) ?? 'ETB',
        originalBudget: _d(j['originalBudget']),
        approvedChanges: _d(j['approvedChanges']) ?? 0,
        pendingChanges: _d(j['pendingChanges']) ?? 0,
        revisedBudget: _d(j['revisedBudget']),
        spent: _d(j['spent']) ?? 0,
        committed: _d(j['committed']) ?? 0,
        remaining: _d(j['remaining']),
        overBudget: j['overBudget'] == true,
        plannedEndDate: _s(j['plannedEndDate']),
        approvedDays: _i(j['approvedDays']) ?? 0,
        revisedEndDate: _s(j['revisedEndDate']),
        phases: j['phases'] is List ? [for (final p in j['phases'] as List) PhaseBudget.fromJson(_m(p))] : const [],
      );
}

class PhaseBudget {
  final String phaseId;
  final String name;
  final double? budget;
  final double approvedChanges;
  final double? revisedBudget;
  final double actualCost;
  final double? variance;
  final bool overBudget;

  const PhaseBudget({
    required this.phaseId,
    required this.name,
    this.budget,
    this.approvedChanges = 0,
    this.revisedBudget,
    this.actualCost = 0,
    this.variance,
    this.overBudget = false,
  });

  factory PhaseBudget.fromJson(Map<String, dynamic> j) => PhaseBudget(
        phaseId: j['phaseId'].toString(),
        name: _s(j['name']) ?? 'Phase',
        budget: _d(j['budget']),
        approvedChanges: _d(j['approvedChanges']) ?? 0,
        revisedBudget: _d(j['revisedBudget']),
        actualCost: _d(j['actualCost']) ?? 0,
        variance: _d(j['variance']),
        overBudget: j['overBudget'] == true,
      );
}

/// One part of what a unit of a bill line costs: so much of a material, labour, equipment or
/// subcontract at its rate.
class BoqRateComponent {
  final String kind;
  final String description;
  final double quantityPerUnit;
  final String? unit;
  final double rate;
  const BoqRateComponent({required this.kind, required this.description, required this.quantityPerUnit, this.unit, required this.rate});

  factory BoqRateComponent.fromJson(Map<String, dynamic> j) => BoqRateComponent(
        kind: _s(j['kind']) ?? '',
        description: _s(j['description']) ?? '',
        quantityPerUnit: _d(j['quantityPerUnit']) ?? 0,
        unit: _s(j['unit']),
        rate: _d(j['rate']) ?? 0,
      );
}

/// A line of a bill of quantities.
class BoqLine {
  final String id;
  final String? itemNumber;
  final String? section;
  final String itemName;
  final String unit;
  final double quantity;
  final double unitPrice;
  final double totalPrice;
  final String kind;
  final String? phaseName;
  final List<BoqRateComponent> components;
  const BoqLine({
    required this.id,
    this.itemNumber,
    this.section,
    required this.itemName,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.kind = 'MEASURED',
    this.phaseName,
    this.components = const [],
  });

  factory BoqLine.fromJson(Map<String, dynamic> j) => BoqLine(
        id: _s(j['id']) ?? '',
        itemNumber: _s(j['itemNumber']),
        section: _s(j['section']),
        itemName: _s(j['itemName']) ?? '',
        unit: _s(j['unit']) ?? '',
        quantity: _d(j['quantity']) ?? 0,
        unitPrice: _d(j['unitPrice']) ?? 0,
        totalPrice: _d(j['totalPrice']) ?? 0,
        kind: _s(j['kind']) ?? 'MEASURED',
        phaseName: _s(j['phaseName']),
        components: j['components'] is List ? [for (final c in j['components'] as List) BoqRateComponent.fromJson(_m(c))] : const [],
      );
}

/// A share of a bill's cost: by section, by phase (`label` is the phase's name) or by part of cost.
class BoqCostPart {
  final String? key;
  final String? label;
  final double amount;
  const BoqCostPart({this.key, this.label, this.amount = 0});

  factory BoqCostPart.fromJson(Map<String, dynamic> j) => BoqCostPart(key: _s(j['key']), label: _s(j['label']), amount: _d(j['amount']) ?? 0);
}

/// The server's figures for a bill: the app adds nothing up.
class BoqSummary {
  final double measured;
  final double provisionalSums;
  final double primeCost;
  final double daywork;
  final double lines;
  final double overhead;
  final double profit;
  final double contingency;
  final double total;
  final List<BoqCostPart> bySection;
  final List<BoqCostPart> byPhase;
  final List<BoqCostPart> byCost;
  const BoqSummary({
    this.measured = 0,
    this.provisionalSums = 0,
    this.primeCost = 0,
    this.daywork = 0,
    this.lines = 0,
    this.overhead = 0,
    this.profit = 0,
    this.contingency = 0,
    this.total = 0,
    this.bySection = const [],
    this.byPhase = const [],
    this.byCost = const [],
  });

  factory BoqSummary.fromJson(Map<String, dynamic> j) {
    List<BoqCostPart> parts(String k) => j[k] is List ? [for (final p in j[k] as List) BoqCostPart.fromJson(_m(p))] : const [];
    return BoqSummary(
      measured: _d(j['measured']) ?? 0,
      provisionalSums: _d(j['provisionalSums']) ?? 0,
      primeCost: _d(j['primeCost']) ?? 0,
      daywork: _d(j['daywork']) ?? 0,
      lines: _d(j['lines']) ?? 0,
      overhead: _d(j['overhead']) ?? 0,
      profit: _d(j['profit']) ?? 0,
      contingency: _d(j['contingency']) ?? 0,
      total: _d(j['total']) ?? 0,
      bySection: parts('bySection'),
      byPhase: parts('byPhase'),
      byCost: parts('byCost'),
    );
  }
}

/// A project's bill of quantities, as the server sends it with its summary.
class BillOfQuantities {
  final String id;
  final String name;
  final String? description;
  final String status;
  final int? version;
  final String? markupMethod;
  final String? preparedByName;
  final String? approvedByName;
  final double? overheadPercent;
  final double? profitPercent;
  final double? contingencyPercent;
  /// When it was approved, on the phone's clock.
  final DateTime? approvedAt;
  final bool canApprove;

  /// The plan, drawing or model (a version of it) the bill was measured from.
  final String? designDocumentId;
  final String? designDocumentName;
  final int? designDocumentVersion;

  /// False once a newer version of the design was uploaded after the bill was made from it.
  final bool designDocumentLatest;
  final BoqSummary summary;
  final List<BoqLine> items;
  const BillOfQuantities({
    required this.id,
    required this.name,
    this.description,
    this.status = 'DRAFT',
    this.version,
    this.markupMethod,
    this.preparedByName,
    this.approvedByName,
    this.overheadPercent,
    this.profitPercent,
    this.contingencyPercent,
    this.approvedAt,
    this.canApprove = false,
    this.designDocumentId,
    this.designDocumentName,
    this.designDocumentVersion,
    this.designDocumentLatest = true,
    this.summary = const BoqSummary(),
    this.items = const [],
  });

  factory BillOfQuantities.fromJson(Map<String, dynamic> j) => BillOfQuantities(
        id: _s(j['id']) ?? '',
        name: _s(j['name']) ?? '',
        description: _s(j['description']),
        status: _s(j['status']) ?? 'DRAFT',
        version: _i(j['version']),
        markupMethod: _s(j['markupMethod']),
        preparedByName: _s(j['preparedByName']),
        approvedByName: _s(j['approvedByName']),
        overheadPercent: _d(j['overheadPercent']),
        profitPercent: _d(j['profitPercent']),
        contingencyPercent: _d(j['contingencyPercent']),
        approvedAt: _t(j['approvedAt']),
        canApprove: j['canApprove'] == true,
        designDocumentId: _s(j['designDocumentId']),
        designDocumentName: _s(j['designDocumentName']),
        designDocumentVersion: _i(j['designDocumentVersion']),
        designDocumentLatest: j['designDocumentLatest'] != false,
        summary: j['summary'] is Map ? BoqSummary.fromJson(_m(j['summary'])) : const BoqSummary(),
        items: j['items'] is List ? [for (final i in j['items'] as List) BoqLine.fromJson(_m(i))] : const [],
      );
}

/// What approving a bill does, shown before the person agrees (`approval-preview`).
class BoqApprovalPreview {
  final List<({String phaseId, String phaseName, double? currentBudget, double? newBudget})> phases;
  final String? replacesName;

  /// The amount of lines that name no phase: in no budget.
  final double unallocated;
  const BoqApprovalPreview({this.phases = const [], this.replacesName, this.unallocated = 0});

  factory BoqApprovalPreview.fromJson(Map<String, dynamic> j) => BoqApprovalPreview(
        phases: j['phases'] is List
            ? [
                for (final p in j['phases'] as List)
                  (
                    phaseId: _s(_m(p)['phaseId']) ?? '',
                    phaseName: _s(_m(p)['phaseName']) ?? '',
                    currentBudget: _d(_m(p)['currentBudget']),
                    newBudget: _d(_m(p)['newBudget']),
                  ),
              ]
            : const [],
        replacesName: _s(j['replacesName']),
        unallocated: _d(j['unallocated']) ?? 0,
      );
}
