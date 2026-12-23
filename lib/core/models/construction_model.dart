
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
  final String? plannedEndDate;
  final String? notes;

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
    this.plannedEndDate,
    this.notes,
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
        plannedEndDate: _s(j['plannedEndDate']),
        notes: _s(j['notes']),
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
  });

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
