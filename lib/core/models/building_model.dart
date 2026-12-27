/// A building (a block of units) and a bank's financing offer, as the public API returns them.
library;

import '../network/api_config.dart';
import '../utils/format_address.dart';
import 'property_model.dart' show PropertyMediaModel;

double? _num(dynamic v) => v is num ? v.toDouble() : null;
int? _int(dynamic v) => v is num ? v.toInt() : null;
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

class BuildingModel {
  final String id;
  final String name;
  final String? description;
  final String? address;
  final String? city;
  final String? country;

  /// Region and postal code, kept so editing a building does not blank them.
  final String? state;
  final String? zipCode;
  final double? latitude;
  final double? longitude;
  final int? totalFloors;
  final int? totalUnits;
  final int? availableUnits;
  final int? occupiedUnits;
  final String? realEstateCompanyId;
  final String? realEstateCompanyName;
  final bool realEstateCompanyVerified;
  final String? buildingType;
  final String? status;
  final String? category; // FOR_SALE, FOR_RENTAL
  final String? amenities;
  final String? facilities;
  final int? yearBuilt;
  final int? constructionPercentage;
  final bool fullyFurnished;

  /// Photos and videos of the building itself, the main one first.
  final List<PropertyMediaModel> images;

  /// True when the building has a 360° tour (a link or uploaded scenes).
  final bool hasVirtualTour;

  const BuildingModel({
    required this.id,
    required this.name,
    this.description,
    this.address,
    this.city,
    this.country,
    this.state,
    this.zipCode,
    this.latitude,
    this.longitude,
    this.totalFloors,
    this.totalUnits,
    this.availableUnits,
    this.occupiedUnits,
    this.realEstateCompanyId,
    this.realEstateCompanyName,
    this.realEstateCompanyVerified = false,
    this.buildingType,
    this.status,
    this.category,
    this.amenities,
    this.facilities,
    this.yearBuilt,
    this.constructionPercentage,
    this.fullyFurnished = false,
    this.images = const [],
    this.hasVirtualTour = false,
  });

  factory BuildingModel.fromJson(Map<String, dynamic> json) => BuildingModel(
        id: json['id']?.toString() ?? '',
        name: _str(json['name']) ?? 'Building',
        description: _str(json['description']),
        address: _str(json['address']),
        city: _str(json['city']),
        country: _str(json['country']),
        state: _str(json['state']),
        zipCode: _str(json['zipCode']),
        latitude: _num(json['latitude']),
        longitude: _num(json['longitude']),
        totalFloors: _int(json['totalFloors']),
        totalUnits: _int(json['totalUnits']),
        availableUnits: _int(json['availableUnits']),
        occupiedUnits: _int(json['occupiedUnits']),
        realEstateCompanyId: _str(json['realEstateCompanyId']),
        realEstateCompanyName: _str(json['realEstateCompanyName']),
        realEstateCompanyVerified:
            json['realEstateCompanyVerified'] == true || json['realEstateCompanyVerificationLevel'] == 'FULL',
        buildingType: _str(json['buildingType']),
        status: _str(json['status']),
        category: _str(json['category']),
        amenities: _str(json['amenities']),
        facilities: _str(json['facilities']),
        yearBuilt: _int(json['yearBuilt']),
        constructionPercentage: _int(json['constructionPercentage']),
        fullyFurnished: json['isFullyFurnished'] == true,
        hasVirtualTour: json['hasVirtualTour'] == true,
        images: [
          for (final m in (json['images'] as List? ?? const []))
            if (m is Map<String, dynamic>) PropertyMediaModel.fromJson(m)
        ].where((m) => (m.url ?? '').isNotEmpty).toList(),
      );

  /// The building's full-screen 360° tour page on the website (opened in the in-app browser).
  String get tourUrl => '${ApiConfig.baseOrigin}/marketplace/buildings/$id/tour';

  /// The building's photos (not its videos), as full addresses.
  List<String> get photoUrls => [
        for (final m in images)
          if (!isVideoMedia(m.url)) mediaAddress(m.url!)
      ];

  String get location => formatAddress([address, city, country]);
}

/// A bank's loan offered on a property or a building.
class FinancingOffer {
  final String id;
  final String productName;
  final String? description;
  final double? interestRate;
  final double? loanToValue;
  final int? maxTenureMonths;
  final String? specialTerms;

  const FinancingOffer({
    required this.id,
    required this.productName,
    this.description,
    this.interestRate,
    this.loanToValue,
    this.maxTenureMonths,
    this.specialTerms,
  });

  /// The special rate and ratio a bank set for this property win over the product's standard ones.
  factory FinancingOffer.fromJson(Map<String, dynamic> json) => FinancingOffer(
        id: json['id']?.toString() ?? '',
        productName: _str(json['creditProductName']) ?? 'Financing',
        description: _str(json['creditProductDescription']),
        interestRate: _num(json['specialInterestRate']) ?? _num(json['interestRate']),
        loanToValue: _num(json['specialLTVRatio']) ?? _num(json['maxLoanToValueRatio']),
        maxTenureMonths: _int(json['maxTenureMonths']),
        specialTerms: _str(json['specialTerms']),
      );

  static String _trim(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  /// "12% interest · up to 70% of the price · up to 20 years".
  String get summary => [
        if (interestRate != null) '${_trim(interestRate!)}% interest',
        if (loanToValue != null) 'up to ${_trim(loanToValue!)}% of the price',
        if (maxTenureMonths != null)
          maxTenureMonths! % 12 == 0 ? 'up to ${maxTenureMonths! ~/ 12} years' : 'up to $maxTenureMonths months',
      ].join(' · ');
}

/// "For sale" / "For rent"; null when the API gave no category.
String? categoryLabel(String? category) {
  switch ((category ?? '').toUpperCase()) {
    case 'FOR_SALE':
      return 'For sale';
    case 'FOR_RENTAL':
      return 'For rent';
    default:
      return null;
  }
}

/// "UNDER_CONSTRUCTION" becomes "Under construction".
String enumLabel(String? value) {
  final s = (value ?? '').replaceAll('_', ' ').toLowerCase();
  return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
}

/// True for a video file (by its extension).
bool isVideoMedia(String? url) => RegExp(r'\.(mp4|webm|mov|m4v)(\?|$)', caseSensitive: false).hasMatch(url ?? '');

/// An uploaded file's full address: the API keeps it as a path on the site.
String mediaAddress(String url) => url.startsWith('http') ? url : '${ApiConfig.baseOrigin}$url';
