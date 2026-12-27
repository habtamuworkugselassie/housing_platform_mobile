import '../network/api_config.dart';
import '../utils/format_address.dart';
import '../utils/server_time.dart';

class PropertyMediaModel {
  final String id;
  final String type; // IMAGE, VIDEO
  final String? url;
  final String? caption;
  final int index;
  final bool isPrimary;

  PropertyMediaModel({
    required this.id,
    required this.type,
    this.url,
    this.caption,
    required this.index,
    required this.isPrimary,
  });

  factory PropertyMediaModel.fromJson(Map<String, dynamic> json) {
    return PropertyMediaModel(
      id: json['id']?.toString() ?? '',
      type: json['type'] as String? ?? 'IMAGE',
      url: (json['url'] ?? json['imageUrl']) as String?,
      caption: json['caption'] as String?,
      index: ((json['index'] ?? json['displayOrder']) as num?)?.toInt() ?? 0,
      isPrimary: json['isPrimary'] as bool? ?? false,
    );
  }
}

class AgentModel {
  final String name;
  final String organization;
  final String imageUrl;
  final String phone;

  // Since Backend PropertyResponse exposes realEstateCompanyName and agent details flat, we create a nested model mapped here
  // We'll hydrate this from the flat PropertyResponse fields
  const AgentModel({
    required this.name,
    required this.organization,
    required this.imageUrl,
    required this.phone,
  });
}

class PropertyModel {
  final String id;
  final String title;
  final String description;
  final String type; // RESIDENTIAL, COMMERCIAL, etc
  final String status; // AVAILABLE, SOLD
  final String? category; // FOR_SALE, FOR_RENTAL
  final String? unitNumber;
  final double priceETB;
  final double priceUSD;
  final String address;
  final String city;
  final String state;
  final String country;
  final String zipCode;
  final double? latitude;
  final double? longitude;
  final int bedrooms;
  final int bathrooms;
  final double area;
  final bool isSponsored;
  final String? realEstateCompanyId;
  final String? realEstateCompanyName;
  final String? realEstateCompanyPhone;
  /// The seller's Telegram link (full t.me URL), for a tap-to-chat button.
  final String? realEstateCompanyTelegramUrl;
  final bool realEstateCompanyVerified;
  /// Verification level from backend: NONE, HALF, FULL. HALF = e.g. docs submitted but numbers missing.
  final String? realEstateCompanyVerificationLevel;
  /// True when the owning company is sample/demo data; shown with a "Sample" chip.
  final bool realEstateCompanySample;
  final List<PropertyMediaModel> images;
  final String? constructionStatus;
  final int? constructionPercentage;
  final bool fullyFurnished;
  final int? floorNumber;
  final int? totalFloors;
  final String? buildingId;
  final String? buildingName;

  /// True when the property has a 360° virtual tour: uploaded scenes or an external tour link.
  final bool hasVirtualTour;

  // Custom composite properties
  final AgentModel agent;
  final bool isFeatured;

  /// When the listing was last changed (server UTC, read onto the phone clock). Null if not sent.
  final DateTime? updatedAt;

  PropertyModel({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.status,
    this.category,
    this.unitNumber,
    required this.priceETB,
    required this.priceUSD,
    required this.address,
    required this.city,
    required this.state,
    required this.country,
    required this.zipCode,
    this.latitude,
    this.longitude,
    required this.bedrooms,
    required this.bathrooms,
    required this.area,
    required this.isSponsored,
    this.realEstateCompanyId,
    this.realEstateCompanyName,
    this.realEstateCompanyPhone,
    this.realEstateCompanyTelegramUrl,
    this.realEstateCompanyVerified = false,
    this.realEstateCompanySample = false,
    this.realEstateCompanyVerificationLevel,
    required this.images,
    this.constructionStatus,
    this.constructionPercentage,
    this.fullyFurnished = false,
    this.floorNumber,
    this.totalFloors,
    this.buildingId,
    this.buildingName,
    this.hasVirtualTour = false,
    required this.agent,
    this.isFeatured = false,
    this.updatedAt,
  });

  factory PropertyModel.fromJson(Map<String, dynamic> json) {
    var imagesList = (json['images'] as List<dynamic>?)
            ?.map((e) => PropertyMediaModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    final companyName = json['realEstateCompanyName'] as String? ?? 'Independent Agent';
    // No invented number: a property without a company phone simply has no call button.
    final companyPhone = (json['realEstateCompanyPhone'] as String?)?.trim() ?? '';
    // Mocks missing backend direct agent exposure using company info
    final agent = AgentModel(
        name: companyName, // Mocking agent as company until agent projection expands
        organization: companyName,
        phone: companyPhone,
        imageUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&q=80',
    );

    return PropertyModel(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? 'Untitled Property',
      description: json['description'] as String? ?? '',
      type: json['type'] as String? ?? 'RESIDENTIAL',
      status: json['status'] as String? ?? 'AVAILABLE',

      category: json['category'] as String?,

      unitNumber: json['unitNumber'] as String?,
      priceETB: (json['priceETB'] as num?)?.toDouble() ?? 0.0,
      priceUSD: (json['priceUSD'] as num?)?.toDouble() ?? 0.0,
      address: json['address'] as String? ?? '',
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      country: json['country'] as String? ?? 'Ethiopia',
      zipCode: json['zipCode'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      bedrooms: (json['bedrooms'] as num?)?.toInt() ?? 0,
      bathrooms: (json['bathrooms'] as num?)?.toInt() ?? 0,
      area: (json['area'] as num?)?.toDouble() ?? 0.0,
      isSponsored: json['isSponsored'] as bool? ?? false,
      realEstateCompanyId: json['realEstateCompanyId']?.toString(),
      realEstateCompanyName: companyName,
      realEstateCompanyPhone: companyPhone,
      realEstateCompanyTelegramUrl: json['realEstateCompanyTelegramUrl'] as String?,
      realEstateCompanyVerified: json['realEstateCompanyVerified'] as bool? ?? false,
      realEstateCompanySample: json['realEstateCompanySample'] as bool? ?? false,
      realEstateCompanyVerificationLevel: json['realEstateCompanyVerificationLevel'] as String?,
      images: imagesList,
      constructionStatus: json['constructionStatus'] as String?,
      constructionPercentage: (json['constructionPercentage'] as num?)?.toInt(),
      fullyFurnished: json['isFullyFurnished'] == true,
      floorNumber: (json['floorNumber'] as num?)?.toInt(),
      totalFloors: (json['totalFloors'] as num?)?.toInt(),
      buildingId: json['buildingId']?.toString(),
      buildingName: json['buildingName'] as String?,
      hasVirtualTour: json['hasVirtualTour'] == true,
      agent: agent,
      isFeatured: json['isSponsored'] as bool? ?? false, // using isSponsored for featured highlight
      updatedAt: serverTime(json['updatedAt']),
    );
  }

  // Display price getter
  double get price => priceETB > 0 ? priceETB : priceUSD;

  /// "ETB 4,500,000", "ETB 25,000 / mo" for a rental, or "USD 80,000" when only a dollar price is set.
  /// No published price: the platform stores ETB 1 for "Price on request" (the smallest price the
  /// server accepts), which is not a price anyone should read as one.
  bool get priceOnRequest => priceUSD <= 0 && priceETB <= 1;

  /// A shop (commercial unit) and land have no bedrooms, bathrooms or furnishing.
  bool get hasRooms => !const {'SHOP', 'LAND'}.contains(type.toUpperCase());

  /// "Ground floor" for floor 0, else "Floor 3"; null when the floor is not given.
  String? get floorLabel => floorNumber == null ? null : (floorNumber == 0 ? 'Ground floor' : 'Floor $floorNumber');

  String get priceLabel {
    if (priceOnRequest) return 'Price on request';
    final whole = price.toStringAsFixed(0);
    final digits = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) digits.write(',');
      digits.write(whole[i]);
    }
    final rental = (category ?? '').toUpperCase() == 'FOR_RENTAL';
    return '${priceETB > 0 ? 'ETB' : 'USD'} $digits${rental ? ' / mo' : ''}';
  }

  /// True if we should show a verification badge (FULL or HALF).
  bool get showVerificationBadge =>
      realEstateCompanyVerificationLevel == 'FULL' ||
      realEstateCompanyVerificationLevel == 'HALF' ||
      realEstateCompanyVerified;

  /// Label for badge: Verified (FULL) or Half verified (HALF).
  String? get verificationBadgeLabel {
    final level = realEstateCompanyVerificationLevel;
    if (level == 'FULL' || realEstateCompanyVerified) return 'Verified';
    if (level == 'HALF') return 'Half verified';
    return null;
  }
  
  /// The tour alone, full screen, on the website: what the app opens in its in-app browser.
  String get tourUrl => '${ApiConfig.baseOrigin}/marketplace/properties/$id/tour';

  bool get hasPhone => agent.phone.trim().isNotEmpty;

  /// Every picture, the primary one first. Empty when the property has none.
  List<String> get imageUrls {
    final sorted = [...images]..sort((a, b) {
        final ap = a.isPrimary ? 0 : 1, bp = b.isPrimary ? 0 : 1;
        return ap != bp ? ap.compareTo(bp) : a.index.compareTo(b.index);
      });
    return [for (final i in sorted) '${ApiConfig.baseOrigin}/api/v1/properties/$id/images/${i.id}/file'];
  }

  // Display location
  String get location => formatAddress([city, state, country]);

  // Get primary image (uses same backend origin as API so release builds hit Droplet).
  String get imageUrl {
    if (images.isEmpty) {
      return 'https://images.unsplash.com/photo-1600596542815-ffad4c1539a9?auto=format&fit=crop&q=80';
    }
    final primary = images.firstWhere((img) => img.isPrimary, orElse: () => images.first);
    return '${ApiConfig.baseOrigin}/api/v1/properties/$id/images/${primary.id}/file';
  }
}

extension PropertyPurchaseX on PropertyModel {
  /// A visitor or buyer can place a purchase order on an available listing that is for sale.
  /// Listings without a category (older API responses) are treated as for sale.
  bool get canPlacePurchaseOrder => status.toUpperCase() == 'AVAILABLE' && (category == null || category!.toUpperCase() == 'FOR_SALE');
}
