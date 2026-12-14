/// Expo records: a confirmed exhibitor and a visitor's badge.
library;

import '../network/api_config.dart';

String? _s(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

class ExhibitorCard {
  final String organizationId;
  final String name;
  final bool sample;
  final String? logoUrl;
  final String? organizationType;
  final String? city;
  final String? packageType;
  final List<String> boothCodes;

  const ExhibitorCard({
    required this.organizationId,
    required this.name,
    this.sample = false,
    this.logoUrl,
    this.organizationType,
    this.city,
    this.packageType,
    this.boothCodes = const [],
  });

  factory ExhibitorCard.fromJson(Map<String, dynamic> j) => ExhibitorCard(
        organizationId: j['organizationId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        sample: j['sample'] == true,
        logoUrl: _s(j['logoUrl']),
        organizationType: _s(j['organizationType']),
        city: _s(j['city']),
        packageType: _s(j['packageType']),
        boothCodes: j['boothCodes'] is List ? (j['boothCodes'] as List).map((e) => e.toString()).toList() : const [],
      );

  /// "Platinum", "Gold"; null when the exhibitor has no package tier.
  String? get tierLabel {
    final t = packageType;
    return t == null ? null : t[0].toUpperCase() + t.substring(1).toLowerCase();
  }

  /// "Booth C101" or "Booths C101, C102".
  String? get boothLabel => boothCodes.isEmpty ? null : '${boothCodes.length == 1 ? 'Booth' : 'Booths'} ${boothCodes.join(', ')}';
}

/// Who is visiting, in the words of the web's registration form.
const visitorTypes = <String, String>{
  'HOMEBUYER': 'Home buyer',
  'INVESTOR': 'Investor',
  'DIASPORA': 'Diaspora',
  'DEVELOPER': 'Developer',
  'CONTRACTOR': 'Contractor',
  'SUPPLIER': 'Supplier',
  'BANK_FINANCE': 'Bank or finance',
  'ARCHITECT_CONSULTANT': 'Architect or consultant',
  'GOVERNMENT': 'Government',
  'MEDIA': 'Media',
  'STUDENT': 'Student',
  'OTHER': 'Other',
};

class VisitorBadge {
  final String code;
  final String fullName;
  final String? organization;
  final String visitorType;
  final String status; // REGISTERED CHECKED_IN CANCELLED
  final bool alreadyRegistered;

  const VisitorBadge({
    required this.code,
    required this.fullName,
    this.organization,
    this.visitorType = 'OTHER',
    this.status = 'REGISTERED',
    this.alreadyRegistered = false,
  });

  factory VisitorBadge.fromJson(Map<String, dynamic> j) => VisitorBadge(
        code: j['code']?.toString() ?? '',
        fullName: j['fullName']?.toString() ?? '',
        organization: _s(j['organization']),
        visitorType: _s(j['visitorType']) ?? 'OTHER',
        status: _s(j['status']) ?? 'REGISTERED',
        alreadyRegistered: j['alreadyRegistered'] == true,
      );

  /// The QR picture the door scans.
  String get qrUrl => '${ApiConfig.baseUrl}/visitors/${Uri.encodeComponent(code)}/qr?size=440';
  String get typeLabel => visitorTypes[visitorType] ?? 'Visitor';
  bool get cancelled => status == 'CANCELLED';
  bool get checkedIn => status == 'CHECKED_IN';
}
