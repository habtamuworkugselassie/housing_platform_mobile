/// What a property company works with in its workspace: the purchase orders buyers placed on
/// its listings (seen from the seller's side), the conversations with buyers, and the requests
/// that create or change a property or a building.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';
import 'purchase_model.dart';

Map<String, dynamic> _map(dynamic v) => v is Map<String, dynamic> ? v : (v is Map ? Map<String, dynamic>.from(v) : const {});
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _dt(dynamic v) => serverTime(v);

// ---------------------------------------------------------------- purchase orders received

/// A purchase order on one of the company's listings. The order itself is the buyer's
/// [PurchaseOrder] model; this adds what only the seller is shown (the buyer's name, the unit,
/// who cancelled).
class ReceivedPurchaseOrder {
  final PurchaseOrder order;
  final String? buyerName;
  final String? unitNumber;

  /// BUYER, SELLER, ADMIN or SYSTEM, for a cancelled order.
  final String? cancelledBy;

  const ReceivedPurchaseOrder({required this.order, this.buyerName, this.unitNumber, this.cancelledBy});

  factory ReceivedPurchaseOrder.fromJson(Map<String, dynamic> j) => ReceivedPurchaseOrder(
        order: PurchaseOrder.fromJson(j),
        buyerName: _str(_map(j['buyer'])['fullName']),
        unitNumber: _str(_map(j['property'])['unitNumber']),
        cancelledBy: _str(j['cancelledBy']),
      );

  String get id => order.id;
  String get status => order.status;

  /// Blocks "complete the sale" while the buyer still has agreements to sign.
  bool get blockedBySignatures => order.pendingSignatures > 0;

  /// Blocks it while a reservation deposit is owed and not paid or waived.
  bool get blockedByDeposit => order.deposit != null && !order.deposit!.isSettled;

  /// An accepted order still open: the seller may withdraw, refunding the buyer in full.
  bool get canWithdraw => withdrawableStatuses.contains(status);

  static const withdrawableStatuses = {
    'AWAITING_FINANCING',
    'FINANCING_APPROVED',
    'FINANCING_PARTIALLY_APPROVED',
    'FINANCING_REJECTED',
    'AWAITING_PAYMENT',
  };
}

/// The filter tabs of the website's "Purchase orders received". The API takes one status, so a
/// tab with several filters the page it gets.
enum ReceivedOrderFilter {
  review('Needs review', {'PENDING_SELLER_REVIEW'}, 'PENDING_SELLER_REVIEW'),
  inProgress('In progress', {'AWAITING_FINANCING', 'FINANCING_APPROVED', 'FINANCING_PARTIALLY_APPROVED', 'FINANCING_REJECTED'}, null),
  awaitingPayment('Awaiting payment', {'AWAITING_PAYMENT'}, 'AWAITING_PAYMENT'),
  completed('Completed', {'COMPLETED'}, 'COMPLETED'),
  closed('Closed', {'CANCELLED', 'REJECTED', 'EXPIRED'}, null),
  all('All', null, null);

  final String label;
  final Set<String>? statuses;

  /// The status sent to the server; null asks for every status.
  final String? apiStatus;
  const ReceivedOrderFilter(this.label, this.statuses, this.apiStatus);

  bool matches(String status) => statuses == null || statuses!.contains(status);
}

/// What a seller is told about each status (the website's seller wording).
String sellerStatusHelp(String status) => const {
      'PENDING_SELLER_REVIEW':
          'This order is waiting for you. Accept it to reserve the property for this buyer, or decline it with a reason.',
      'AWAITING_FINANCING': "You accepted this order. The bank is reviewing the buyer's loan application.",
      'FINANCING_APPROVED': "The bank approved the buyer's financing. Arrange payment with the buyer.",
      'FINANCING_PARTIALLY_APPROVED': 'The bank approved a smaller loan than the buyer asked for. The buyer is deciding how to proceed.',
      'FINANCING_REJECTED': "The bank declined the buyer's loan. The buyer can re-apply for less, continue without a loan, or cancel.",
      'AWAITING_PAYMENT': "Waiting for the buyer's payment. Confirm it here to complete the sale.",
      'COMPLETED': 'The sale is complete and the property is marked as sold.',
      'CANCELLED': 'This order was cancelled.',
      'REJECTED': 'You declined this order.',
      'EXPIRED': 'This order expired because it was not answered in time.',
    }[status] ??
    '';

/// Who cancelled an order, as a sentence.
String cancelledByLabel(String party) => const {
      'BUYER': 'The buyer cancelled this order.',
      'SELLER': 'You withdrew from this sale.',
      'ADMIN': 'The platform team cancelled this order.',
      'SYSTEM': 'This order was closed automatically.',
    }[party] ??
    'This order was cancelled.';

// ---------------------------------------------------------------- buyer conversations

class PropertyConversation {
  final String id;
  final String? propertyId;
  final String propertyTitle;
  final String buyerName;
  final String? agentName;
  final DateTime? updatedAt;

  const PropertyConversation({
    required this.id,
    this.propertyId,
    required this.propertyTitle,
    required this.buyerName,
    this.agentName,
    this.updatedAt,
  });

  factory PropertyConversation.fromJson(Map<String, dynamic> j) => PropertyConversation(
        id: j['id'].toString(),
        propertyId: _str(j['propertyId']),
        propertyTitle: _str(j['propertyTitle']) ?? 'Property',
        buyerName: _str(j['buyerName']) ?? 'Buyer',
        agentName: _str(j['agentName']),
        updatedAt: _dt(j['updatedAt']) ?? _dt(j['createdAt']),
      );
}

class ConversationMessage {
  final String id;
  final String? senderUserId;
  final String senderName;
  final String message;
  final DateTime? createdAt;

  const ConversationMessage({required this.id, this.senderUserId, required this.senderName, required this.message, this.createdAt});

  factory ConversationMessage.fromJson(Map<String, dynamic> j) => ConversationMessage(
        id: j['id'].toString(),
        senderUserId: _str(j['senderUserId']),
        senderName: _str(j['senderName']) ?? '',
        message: j['message']?.toString() ?? '',
        createdAt: _dt(j['createdAt']),
      );
}

// ---------------------------------------------------------------- property and building forms

/// The choices the website's property forms offer.
const propertyTypeLabels = {
  'APARTMENT': 'Apartment',
  'HOUSE': 'House',
  'VILLA': 'Villa',
  'CONDOMINIUM': 'Condominium',
  'TOWNHOUSE': 'Townhouse',
  'LAND': 'Land',
  'SHOP': 'Shop',
  'COMMERCIAL': 'Commercial',
};
const propertyCategoryLabels = {'FOR_SALE': 'For sale', 'FOR_RENTAL': 'For rent'};
const constructionStatusLabels = {
  'READY_TO_MOVE': 'Ready to move',
  'UNDER_CONSTRUCTION': 'Under construction',
  'PLANNED': 'Planned',
  'COMPLETED': 'Completed',
};
const propertyStatusLabels = {'AVAILABLE': 'Available', 'RESERVED': 'Reserved', 'SOLD': 'Sold'};

const buildingTypeLabels = {
  'APARTMENT_COMPLEX': 'Apartment complex',
  'CONDOMINIUM': 'Condominium',
  'RESIDENTIAL_COMPLEX': 'Residential complex',
  'MIXED_USE': 'Mixed use',
  'COMMERCIAL_RESIDENTIAL': 'Commercial and residential',
};
const buildingStatusLabels = {
  'PLANNED': 'Planned',
  'UNDER_CONSTRUCTION': 'Under construction',
  'COMPLETED': 'Completed',
  'RENOVATION': 'Renovation',
};

/// The body of `POST /properties` and `PUT /properties/{id}`, with the fields the website's
/// forms send. Create sends the location and building fields too; edit sends what the
/// website's edit form has.
class PropertyRequest {
  final String title;
  final String? description;
  final String type;
  final String? category;
  final String? constructionStatus;
  final int? constructionPercentage;
  final bool isFullyFurnished;
  final double? priceETB;
  final double? priceUSD;
  final double? area;
  final int? bedrooms;
  final int? bathrooms;
  final int? floorNumber;
  final int? totalFloors;
  final String address;
  final String city;
  final String? state;
  final String country;
  final String? zipCode;
  final double? latitude;
  final double? longitude;
  final String? realEstateCompanyId;
  final String? buildingId;
  final String? unitNumber;

  const PropertyRequest({
    required this.title,
    this.description,
    required this.type,
    this.category,
    this.constructionStatus,
    this.constructionPercentage,
    this.isFullyFurnished = false,
    this.priceETB,
    this.priceUSD,
    this.area,
    this.bedrooms,
    this.bathrooms,
    this.floorNumber,
    this.totalFloors,
    required this.address,
    required this.city,
    this.state,
    required this.country,
    this.zipCode,
    this.latitude,
    this.longitude,
    this.realEstateCompanyId,
    this.buildingId,
    this.unitNumber,
  });

  /// The new property's body (the website's submit form).
  Map<String, dynamic> toCreateJson() => {
        ..._common(),
        'state': state,
        'zipCode': zipCode,
        'latitude': latitude,
        'longitude': longitude,
        'buildingId': buildingId,
        'unitNumber': unitNumber,
      };

  /// The edit body (the website's edit form: no location pin, building or unit).
  Map<String, dynamic> toUpdateJson() => _common();

  Map<String, dynamic> _common() => {
        'title': title,
        'description': description,
        'type': type,
        'category': category,
        'constructionStatus': constructionStatus,
        'constructionPercentage': constructionPercentage,
        'isFullyFurnished': isFullyFurnished,
        'priceETB': priceETB,
        'priceUSD': priceUSD,
        'area': area,
        'bedrooms': bedrooms,
        'bathrooms': bathrooms,
        'floorNumber': floorNumber,
        'totalFloors': totalFloors,
        'address': address,
        'city': city,
        'country': country,
        'realEstateCompanyId': realEstateCompanyId,
      };
}

/// The body of the company building endpoints (the website's building form).
class BuildingRequest {
  final String name;
  final String? description;
  final String address;
  final String city;
  final String? state;
  final String country;
  final String? zipCode;
  final double? latitude;
  final double? longitude;
  final int totalFloors;
  final int totalUnits;
  final String buildingType;
  final String category;
  final String status;
  final int? constructionPercentage;
  final bool isFullyFurnished;
  final int? yearBuilt;
  final String? amenities;
  final String? facilities;

  const BuildingRequest({
    required this.name,
    this.description,
    required this.address,
    required this.city,
    this.state,
    required this.country,
    this.zipCode,
    this.latitude,
    this.longitude,
    required this.totalFloors,
    required this.totalUnits,
    required this.buildingType,
    required this.category,
    required this.status,
    this.constructionPercentage,
    this.isFullyFurnished = false,
    this.yearBuilt,
    this.amenities,
    this.facilities,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description ?? '',
        'address': address,
        'city': city,
        'state': state ?? '',
        'country': country,
        'zipCode': zipCode ?? '',
        'latitude': latitude,
        'longitude': longitude,
        'totalFloors': totalFloors,
        'totalUnits': totalUnits,
        'buildingType': buildingType,
        'category': category,
        'status': status,
        'constructionPercentage': constructionPercentage,
        'isFullyFurnished': isFullyFurnished,
        'yearBuilt': yearBuilt,
        'amenities': amenities ?? '',
        'facilities': facilities ?? '',
      };
}
