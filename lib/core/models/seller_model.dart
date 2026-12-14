/// What a company account works with: its own organization, its return policy, its order
/// counts, and the listing it sends to `/seller/listings`.
library;

double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int _count(dynamic v) => v is num ? v.toInt() : 0;
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// The organization the signed-in person manages (`GET /organizations/mine`).
class MyOrganization {
  final String id;
  final String name;
  final String? type;
  final String? status; // PENDING | APPROVED | ...
  final String? city;
  final String? description;
  final String? logoUrl;
  final String? verificationLevel;
  final bool isSponsored;
  final String? sponsorshipType;

  const MyOrganization({
    required this.id,
    required this.name,
    this.type,
    this.status,
    this.city,
    this.description,
    this.logoUrl,
    this.verificationLevel,
    this.isSponsored = false,
    this.sponsorshipType,
  });

  factory MyOrganization.fromJson(Map<String, dynamic> j) => MyOrganization(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        type: _str(j['type']),
        status: _str(j['status']),
        city: _str(j['city']),
        description: _str(j['description']),
        logoUrl: _str(j['logoUrl']),
        verificationLevel: _str(j['verificationLevel']),
        isSponsored: j['isSponsored'] == true,
        sponsorshipType: _str(j['sponsorshipType']),
      );

  bool get approved => status == 'APPROVED';
}

/// How many seller orders are at each step, and how many quote requests are open.
class SellerOrderStats {
  final int placed;
  final int accepted;
  final int paid;
  final int dispatched;
  final int openQuotes;
  const SellerOrderStats({this.placed = 0, this.accepted = 0, this.paid = 0, this.dispatched = 0, this.openQuotes = 0});

  factory SellerOrderStats.fromJson(Map<String, dynamic> j) => SellerOrderStats(
        placed: _count(j['placed']),
        accepted: _count(j['accepted']),
        paid: _count(j['paid']),
        dispatched: _count(j['dispatched']),
        openQuotes: _count(j['openQuotes']),
      );
}

/// The seller's return policy, shown on its product pages.
class ReturnPolicy {
  final String type; // NOT_PERMITTED | FINITE_WINDOW
  final int? windowDays;
  final String? fees; // FREE | CUSTOMER_PAYS
  final String? notes;
  const ReturnPolicy({this.type = 'NOT_PERMITTED', this.windowDays, this.fees, this.notes});

  factory ReturnPolicy.fromJson(Map<String, dynamic> j) => ReturnPolicy(
        type: _str(j['type']) ?? 'NOT_PERMITTED',
        windowDays: _num(j['windowDays'])?.toInt(),
        fees: _str(j['fees']),
        notes: _str(j['notes']),
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'windowDays': type == 'FINITE_WINDOW' ? windowDays : null,
        'fees': type == 'FINITE_WINDOW' ? (fees ?? 'CUSTOMER_PAYS') : null,
        'notes': notes,
      };

  /// In the words the website uses.
  String get summary {
    if (type != 'FINITE_WINDOW' || windowDays == null) return 'No returns accepted';
    return fees == 'FREE'
        ? 'Returns accepted within $windowDays days, free for the buyer'
        : 'Returns accepted within $windowDays days, the buyer pays return shipping';
  }
}

/// A seller's answer to a quote request (`POST /seller/quotes/{id}/quote`).
class QuoteCreate {
  final double unitPrice;
  final double quantity;
  final bool vatInclusive;
  final int? leadTimeDays;
  final String? validUntil; // yyyy-MM-dd
  final String? notes;
  const QuoteCreate({
    required this.unitPrice,
    required this.quantity,
    this.vatInclusive = true,
    this.leadTimeDays,
    this.validUntil,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'unitPrice': unitPrice,
        'quantity': quantity,
        'vatInclusive': vatInclusive,
        'leadTimeDays': leadTimeDays,
        'validUntil': validUntil,
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
      };
}

/// The body of `POST /seller/listings` and `PUT /seller/listings/{id}`, as the website's form
/// sends it: prices only for the chosen price model, stock and delivery only for products,
/// scope fields only for services.
class ListingRequest {
  final String categoryId;
  final String title;
  final bool isService;
  final String? descriptionEn;
  final String? descriptionAm;
  final String? brand;
  final String priceModel;
  final double? unitPrice;
  final double? priceFrom;
  final double? priceTo;
  final String? unit;
  final bool vatInclusive;
  final double? stockQty;
  final double? minOrderQty;
  final int? leadTimeDays;
  final double? deliveryFee;
  final int? deliveryDays;
  final List<String> deliveryAreas;
  final String? serviceArea;
  final String? scopeOfWork;
  final String? deliverables;
  final String? professionalLicence;
  final int? yearsExperience;
  final String? portfolioUrl;
  final Map<String, dynamic> attributes;
  final bool publish;

  const ListingRequest({
    required this.categoryId,
    required this.title,
    this.isService = false,
    this.descriptionEn,
    this.descriptionAm,
    this.brand,
    this.priceModel = 'PER_UNIT',
    this.unitPrice,
    this.priceFrom,
    this.priceTo,
    this.unit,
    this.vatInclusive = true,
    this.stockQty,
    this.minOrderQty,
    this.leadTimeDays,
    this.deliveryFee,
    this.deliveryDays,
    this.deliveryAreas = const [],
    this.serviceArea,
    this.scopeOfWork,
    this.deliverables,
    this.professionalLicence,
    this.yearsExperience,
    this.portfolioUrl,
    this.attributes = const {},
    this.publish = false,
  });

  Map<String, dynamic> toJson() {
    final unitPriced = priceModel == 'PER_UNIT' || priceModel == 'FIXED';
    return {
      'categoryId': categoryId,
      'title': title,
      'descriptionEn': descriptionEn ?? '',
      'descriptionAm': descriptionAm ?? '',
      'brand': brand ?? '',
      'priceModel': priceModel,
      'unitPrice': unitPriced ? unitPrice : null,
      'priceFrom': priceModel == 'RANGE' ? priceFrom : null,
      'priceTo': priceModel == 'RANGE' ? priceTo : null,
      'unit': unit ?? '',
      'vatInclusive': vatInclusive,
      'stockQty': isService ? null : stockQty,
      'minOrderQty': isService ? null : minOrderQty,
      'leadTimeDays': leadTimeDays,
      'deliveryFee': isService ? null : deliveryFee,
      'deliveryDays': isService ? null : deliveryDays,
      'deliveryAreas': isService ? const <String>[] : deliveryAreas,
      'serviceArea': isService ? (serviceArea ?? '') : '',
      'scopeOfWork': isService ? (scopeOfWork ?? '') : '',
      'deliverables': isService ? (deliverables ?? '') : '',
      'professionalLicence': isService ? (professionalLicence ?? '') : '',
      'yearsExperience': isService ? yearsExperience : null,
      'portfolioUrl': isService ? (portfolioUrl ?? '') : '',
      'attributes': attributes,
      'publish': publish,
    };
  }
}
