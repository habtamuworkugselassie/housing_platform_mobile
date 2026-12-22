/// Marketplace models: products, services and tenders, as the public `/market/*` API returns them.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';
import '../i18n/i18n.dart';
import '../utils/financing_math.dart';
import 'bid_model.dart';

double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _int(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _date(dynamic v) => serverTime(v);
List<String> _strings(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : const [];
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};

String _trimZeros(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// "1,200" when whole, "1,200.50" otherwise.
String marketMoney(double value) {
  final s = FinancingMath.formatMoney(value);
  return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
}

class MarketCategory {
  final String id;
  final String slug;
  final String name;
  final String kind; // PRODUCT | SERVICE
  final bool tenderable;
  final int publishedCount;
  final List<MarketCategory> children;

  /// The unit prices are compared in ("bag", "m²"); the seller form's default unit.
  final String? baseUnit;

  /// The specifications a listing in this category has, as the seller form asks for them.
  final List<CategoryAttribute> attributes;

  const MarketCategory({
    required this.id,
    required this.slug,
    required this.name,
    required this.kind,
    this.tenderable = false,
    this.publishedCount = 0,
    this.children = const [],
    this.baseUnit,
    this.attributes = const [],
  });

  factory MarketCategory.fromJson(Map<String, dynamic> json) => MarketCategory(
        id: json['id']?.toString() ?? '',
        slug: json['slug']?.toString() ?? '',
        name: _both(json['nameEn'], json['nameAm']) ?? json['slug']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'PRODUCT',
        tenderable: json['tenderable'] == true,
        publishedCount: _int(json['publishedCount']) ?? 0,
        children: (json['children'] as List? ?? const []).map((e) => MarketCategory.fromJson(_map(e))).toList(),
        baseUnit: _str(json['baseUnit']),
        attributes: (json['attributes'] as List? ?? const []).map((e) => CategoryAttribute.fromJson(_map(e))).toList(),
      );
}

/// One specification of a category: a number, a text, one of a few options, or yes / no.
class CategoryAttribute {
  final String key;
  final String label;
  final String type; // NUMBER | TEXT | ENUM | BOOLEAN
  final String? unit;
  final List<String> options;
  final bool required;

  const CategoryAttribute({
    required this.key,
    required this.label,
    this.type = 'TEXT',
    this.unit,
    this.options = const [],
    this.required = false,
  });

  factory CategoryAttribute.fromJson(Map<String, dynamic> json) => CategoryAttribute(
        key: json['key']?.toString() ?? '',
        label: _str(json['labelEn']) ?? json['key']?.toString() ?? '',
        type: _str(json['type']) ?? 'TEXT',
        unit: _str(json['unit']),
        options: _strings(json['options']),
        required: json['required'] == true,
      );
}

/// A listing photo with the id the seller removes it by.
class ListingImage {
  final String id;
  final String url;
  const ListingImage({required this.id, required this.url});
}

/// The company behind a listing or a tender.
class SellerSummary {
  final String id;
  final String name;
  final String? type;
  final String? city;
  final String? logoUrl;
  final bool verified;
  final bool sample;
  final double? averageRating;
  final int reviewCount;

  const SellerSummary({
    required this.id,
    required this.name,
    this.type,
    this.city,
    this.logoUrl,
    this.verified = false,
    this.sample = false,
    this.averageRating,
    this.reviewCount = 0,
  });

  factory SellerSummary.fromJson(Map<String, dynamic> json) => SellerSummary(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        type: _str(json['type']),
        city: _str(json['city']),
        logoUrl: _str(json['logoUrl']),
        verified: json['verified'] == true,
        sample: json['sample'] == true,
        averageRating: _num(json['averageRating']),
        reviewCount: _int(json['reviewCount']) ?? 0,
      );
}

class MarketDocument {
  final String url;
  final String name;
  const MarketDocument({required this.url, required this.name});

  factory MarketDocument.fromJson(Map<String, dynamic> json) => MarketDocument(
        url: json['url']?.toString() ?? '',
        name: _str(json['caption']) ?? _str(json['fileName']) ?? 'Document',
      );
}

/// A product or a service on offer.
class MarketListing {
  final String id;
  final String slug;
  final String kind; // PRODUCT | SERVICE
  final String? categoryId;
  final String categoryName;
  final String title;
  final String? description;
  final String priceModel; // FIXED | PER_UNIT | RANGE | ON_REQUEST
  final double? unitPrice;
  final double? priceFrom;
  final double? priceTo;
  final String currency;
  final String? unit;
  final bool vatInclusive;
  final double? minOrderQty;
  final double? stockQty;
  final int? leadTimeDays;
  final double? deliveryFee;
  final int? deliveryDays;
  final List<String> deliveryAreas;
  final String? serviceArea;
  final String? brand;
  final bool featured;
  final bool sample;
  final double? ratingAvg;
  final int ratingCount;
  final Map<String, dynamic> attributes;
  final List<String> imageUrls;
  final List<MarketDocument> documents;
  final String? scopeOfWork;
  final String? deliverables;
  final String? professionalLicence;
  final int? yearsExperience;
  final SellerSummary seller;

  // What the seller's own console reads (`/seller/listings`); empty on public pages.
  final String? status; // DRAFT | PENDING_REVIEW | PUBLISHED | PAUSED | ARCHIVED
  final int viewCount;
  final int enquiryCount;
  final String? descriptionAm;
  final String? portfolioUrl;
  final List<ListingImage> images;

  const MarketListing({
    required this.id,
    required this.slug,
    required this.kind,
    required this.categoryName,
    required this.title,
    required this.seller,
    this.categoryId,
    this.description,
    this.priceModel = 'ON_REQUEST',
    this.unitPrice,
    this.priceFrom,
    this.priceTo,
    this.currency = 'ETB',
    this.unit,
    this.vatInclusive = true,
    this.minOrderQty,
    this.stockQty,
    this.leadTimeDays,
    this.deliveryFee,
    this.deliveryDays,
    this.deliveryAreas = const [],
    this.serviceArea,
    this.brand,
    this.featured = false,
    this.sample = false,
    this.ratingAvg,
    this.ratingCount = 0,
    this.attributes = const {},
    this.imageUrls = const [],
    this.documents = const [],
    this.scopeOfWork,
    this.deliverables,
    this.professionalLicence,
    this.yearsExperience,
    this.status,
    this.viewCount = 0,
    this.enquiryCount = 0,
    this.descriptionAm,
    this.portfolioUrl,
    this.images = const [],
  });

  factory MarketListing.fromJson(Map<String, dynamic> json) {
    final images = (json['images'] as List? ?? const []).map(_map).toList()
      ..sort((a, b) {
        final ap = a['isPrimary'] == true ? 0 : 1, bp = b['isPrimary'] == true ? 0 : 1;
        if (ap != bp) return ap.compareTo(bp);
        return (_int(a['displayOrder']) ?? 0).compareTo(_int(b['displayOrder']) ?? 0);
      });
    return MarketListing(
      id: json['id']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'PRODUCT',
      categoryId: _str(json['categoryId']),
      categoryName: _both(json['categoryNameEn'], json['categoryNameAm']) ?? '',
      title: json['title']?.toString() ?? '',
      description: _both(json['descriptionEn'], json['descriptionAm']),
      priceModel: json['priceModel']?.toString() ?? 'ON_REQUEST',
      unitPrice: _num(json['unitPrice']),
      priceFrom: _num(json['priceFrom']),
      priceTo: _num(json['priceTo']),
      currency: _str(json['currency']) ?? 'ETB',
      unit: _str(json['unit']) ?? _str(json['baseUnit']),
      vatInclusive: json['vatInclusive'] != false,
      minOrderQty: _num(json['minOrderQty']),
      stockQty: _num(json['stockQty']),
      leadTimeDays: _int(json['leadTimeDays']),
      deliveryFee: _num(json['deliveryFee']),
      deliveryDays: _int(json['deliveryDays']),
      deliveryAreas: _strings(json['deliveryAreas']),
      serviceArea: _str(json['serviceArea']),
      brand: _str(json['brand']),
      featured: json['featured'] == true,
      sample: json['sample'] == true,
      ratingAvg: _num(json['ratingAvg']),
      ratingCount: _int(json['ratingCount']) ?? 0,
      attributes: _map(json['attributes']),
      imageUrls: images.map((i) => i['imageUrl']?.toString() ?? '').where((u) => u.isNotEmpty).toList(),
      documents: (json['documents'] as List? ?? const []).map((e) => MarketDocument.fromJson(_map(e))).toList(),
      scopeOfWork: _str(json['scopeOfWork']),
      deliverables: _str(json['deliverables']),
      professionalLicence: _str(json['professionalLicence']),
      yearsExperience: _int(json['yearsExperience']),
      seller: SellerSummary.fromJson(_map(json['seller'])),
      status: _str(json['status']),
      viewCount: _int(json['viewCount']) ?? 0,
      enquiryCount: _int(json['enquiryCount']) ?? 0,
      descriptionAm: _str(json['descriptionAm']),
      portfolioUrl: _str(json['portfolioUrl']),
      images: [
        for (final i in images)
          if ((i['imageUrl']?.toString() ?? '').isNotEmpty) ListingImage(id: i['id']?.toString() ?? '', url: i['imageUrl'].toString()),
      ],
    );
  }

  bool get isProduct => kind == 'PRODUCT';
  String? get primaryImage => imageUrls.isEmpty ? null : imageUrls.first;

  /// Null stock means the seller does not track it.
  bool? get inStock => !isProduct || stockQty == null ? null : stockQty! > 0;

  /// The price as the web shows it: "ETB 1,200 / bag", "from ETB 5,000", "Price on request".
  String get priceLabel {
    String fmt(double v) => '$currency ${marketMoney(v.roundToDouble())}';
    switch (priceModel) {
      case 'FIXED':
        if (unitPrice != null) return fmt(unitPrice!);
        break;
      case 'PER_UNIT':
        if (unitPrice != null) return '${fmt(unitPrice!)}${unit == null ? '' : ' / $unit'}';
        break;
      case 'RANGE':
        if (priceFrom != null) return 'from ${fmt(priceFrom!)}';
        break;
    }
    return 'Price on request';
  }

  /// The top of a price range, shown beside [priceLabel] on the listing's own page.
  String? get priceUpToLabel => priceModel == 'RANGE' && priceFrom != null && priceTo != null
      ? 'up to $currency ${marketMoney(priceTo!.roundToDouble())}'
      : null;

  bool get hasPrice => priceLabel != 'Price on request';

  /// Attribute keys as readable labels: "bagWeightKg" becomes "Bag weight kg".
  Map<String, String> get readableAttributes => {
        for (final e in attributes.entries)
          if (e.value != null && e.value.toString().isNotEmpty) _label(e.key): _value(e.value),
      };

  static String _label(String key) {
    final spaced = key.replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]!.toLowerCase()}').replaceAll('_', ' ');
    return spaced.isEmpty ? key : spaced[0].toUpperCase() + spaced.substring(1);
  }

  static String _value(dynamic v) {
    if (v is bool) return v ? 'Yes' : 'No';
    if (v is num) return _trimZeros(v.toDouble());
    return v.toString();
  }
}

class TenderQuestion {
  final String question;
  final String? answer;

  /// Asked by the reader's own company.
  final bool mine;
  final DateTime? askedAt;
  const TenderQuestion({required this.question, this.answer, this.mine = false, this.askedAt});

  factory TenderQuestion.fromJson(Map<String, dynamic> json) => TenderQuestion(
        question: json['question']?.toString() ?? '',
        answer: _str(json['answer']),
        mine: json['mine'] == true,
        askedAt: _date(json['askedAt']),
      );
}

class Tender {
  final String id;
  final String reference;
  final SellerSummary developer;
  final String categoryName;
  final String title;
  final String? scope;
  final String? siteLocation;
  final String? region;
  final double? budgetMin;
  final double? budgetMax;
  final String currency;
  final bool budgetVisible;
  final List<String> eligibleOrgTypes;
  final String minVerification; // NONE | HALF | FULL
  final List<String> requiredDocuments;
  final String visibility; // PUBLIC | INVITED
  final String evaluationMethod; // LOWEST_PRICE | WEIGHTED
  final String status;
  final DateTime? publishedAt;
  final DateTime? questionsDeadline;
  final DateTime? submissionDeadline;
  final DateTime? openingAt;
  final DateTime? expectedAwardAt;
  final DateTime? openedAt;
  final String? awardedTo;
  final bool acceptingBids;
  final int bidCount;
  final List<MarketDocument> documents;
  final List<TenderQuestion> questions;

  /// Whether the reader may bid; null in lists, which do not say.
  final BidEligibility? eligibility;

  /// The bid of the reader's company, when it has one.
  final Bid? myBid;

  const Tender({
    required this.id,
    required this.reference,
    required this.developer,
    required this.categoryName,
    required this.title,
    this.scope,
    this.siteLocation,
    this.region,
    this.budgetMin,
    this.budgetMax,
    this.currency = 'ETB',
    this.budgetVisible = false,
    this.eligibleOrgTypes = const [],
    this.minVerification = 'NONE',
    this.requiredDocuments = const [],
    this.visibility = 'PUBLIC',
    this.evaluationMethod = 'LOWEST_PRICE',
    this.status = 'OPEN',
    this.publishedAt,
    this.questionsDeadline,
    this.submissionDeadline,
    this.openingAt,
    this.expectedAwardAt,
    this.openedAt,
    this.awardedTo,
    this.acceptingBids = false,
    this.bidCount = 0,
    this.documents = const [],
    this.questions = const [],
    this.eligibility,
    this.myBid,
  });

  factory Tender.fromJson(Map<String, dynamic> json) => Tender(
        id: json['id']?.toString() ?? '',
        reference: json['reference']?.toString() ?? '',
        developer: SellerSummary.fromJson(_map(json['developer'])),
        categoryName: _both(json['categoryNameEn'], json['categoryNameAm']) ?? '',
        title: json['title']?.toString() ?? '',
        scope: _both(json['scopeEn'], json['scopeAm']),
        siteLocation: _str(json['siteLocation']),
        region: _str(json['region']),
        budgetMin: _num(json['budgetMin']),
        budgetMax: _num(json['budgetMax']),
        currency: _str(json['currency']) ?? 'ETB',
        budgetVisible: json['budgetVisible'] == true,
        eligibleOrgTypes: _strings(json['eligibleOrgTypes']),
        minVerification: _str(json['minVerification']) ?? 'NONE',
        requiredDocuments: _strings(json['requiredDocuments']),
        visibility: _str(json['visibility']) ?? 'PUBLIC',
        evaluationMethod: _str(json['evaluationMethod']) ?? 'LOWEST_PRICE',
        status: _str(json['status']) ?? 'OPEN',
        publishedAt: _date(json['publishedAt']),
        questionsDeadline: _date(json['questionsDeadline']),
        submissionDeadline: _date(json['submissionDeadline']),
        openingAt: _date(json['openingAt']),
        expectedAwardAt: _date(json['expectedAwardAt']),
        openedAt: _date(json['openedAt']),
        awardedTo: _str(json['awardedTo']),
        acceptingBids: json['acceptingBids'] == true,
        bidCount: _int(json['bidCount']) ?? 0,
        documents: (json['documents'] as List? ?? const []).map((e) => MarketDocument.fromJson(_map(e))).toList(),
        questions: (json['questions'] as List? ?? const []).map((e) => TenderQuestion.fromJson(_map(e))).toList(),
        eligibility: json['eligibility'] is Map ? BidEligibility.fromJson(_map(json['eligibility'])) : null,
        myBid: json['myBid'] is Map ? Bid.fromJson(_map(json['myBid'])) : null,
      );

  String get statusLabel {
    switch (status) {
      case 'OPEN':
        return 'Open';
      case 'CLOSED':
        return 'Closed';
      case 'UNDER_EVALUATION':
        return 'Under evaluation';
      case 'AWARDED':
        return 'Awarded';
      case 'CANCELLED':
        return 'Cancelled';
      default:
        return status;
    }
  }

  /// "Budget undisclosed" unless the developer chose to show it.
  String get budgetLabel {
    if (!budgetVisible || (budgetMin == null && budgetMax == null)) return 'Budget undisclosed';
    if (budgetMin != null && budgetMax != null) return '$currency ${marketMoney(budgetMin!)} to ${marketMoney(budgetMax!)}';
    if (budgetMax != null) return 'up to $currency ${marketMoney(budgetMax!)}';
    return 'from $currency ${marketMoney(budgetMin!)}';
  }

  /// "Closes in 3 days", "Closes in 5 hours", "Deadline passed" for an open tender past its date,
  /// "Closed" once it is no longer open; null when there is no deadline.
  String? deadlineLabel([DateTime? now]) {
    final deadline = submissionDeadline;
    if (deadline == null) return null;
    if (status != 'OPEN') return 'Closed';
    final left = deadline.difference(now ?? DateTime.now());
    if (left.isNegative) return 'Deadline passed';
    if (left.inDays >= 1) return 'Closes in ${left.inDays} day${left.inDays == 1 ? '' : 's'}';
    if (left.inHours >= 1) return 'Closes in ${left.inHours} hour${left.inHours == 1 ? '' : 's'}';
    return 'Closes in under an hour';
  }
}

class MarketSummary {
  final int products;
  final int services;
  final int openTenders;
  const MarketSummary({this.products = 0, this.services = 0, this.openTenders = 0});
}

/// The label the web uses for an organization type.
String organizationTypeLabel(String? type) {
  switch (type) {
    case 'REAL_ESTATE_COMPANY':
      return 'Real-estate developer';
    case 'DEVELOPER':
      return 'Developer';
    case 'BANK':
      return 'Bank';
    case 'INSURANCE':
      return 'Insurance';
    case 'CONTRACTOR':
      return 'Contractor';
    case 'CONSULTANT_ARCHITECT':
      return 'Consultant & architect';
    case 'SUPPLIER':
      return 'Construction material supplier';
    case 'FINISHING_CONTRACTOR':
      return 'Finishing work';
    case 'MEDIA_COMPANY':
      return 'Media company';
    default:
      return (type ?? '').replaceAll('_', ' ').toLowerCase();
  }
}

/// The English value, after remembering the Amharic the server sent beside it, so the app's
/// `Text` shows it in Amharic to an Amharic reader.
String? _both(dynamic english, dynamic amharic) {
  final en = _str(english);
  learnAmharic(en, _str(amharic));
  return en;
}
