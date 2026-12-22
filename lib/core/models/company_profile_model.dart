
/// The company profile screen: the organization the signed-in person manages, in full
/// (`GET /organizations/mine`), its media with their review state, its expo reservations and
/// the sponsorships the team granted it.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';

double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _int(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _date(dynamic v) => serverTime(v);
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) parse) => v is List ? v.map((e) => parse(_map(e))).toList() : <T>[];

/// The organization types the website's profile form offers, in its order.
const companyOrganizationTypes = [
  'SUPPLIER',
  'CONTRACTOR',
  'DEVELOPER',
  'REAL_ESTATE_COMPANY',
  'CONSULTANT_ARCHITECT',
  'FINISHING_CONTRACTOR',
  'BANK',
  'INSURANCE',
  'MEDIA_COMPANY',
];

/// A logo, photo or video the company uploaded; the team reviews each before it shows publicly.
class CompanyMedia {
  final String id;
  final String url;
  final String? caption;
  final String mediaKind; // LOGO | IMAGE | VIDEO
  final String reviewStatus; // PENDING | APPROVED | REJECTED
  final String? reviewNote;
  const CompanyMedia({required this.id, required this.url, this.caption, this.mediaKind = 'IMAGE', this.reviewStatus = 'APPROVED', this.reviewNote});

  factory CompanyMedia.fromJson(Map<String, dynamic> j) => CompanyMedia(
        id: j['id']?.toString() ?? '',
        url: j['url']?.toString() ?? '',
        caption: _str(j['caption']),
        mediaKind: _str(j['mediaKind'])?.toUpperCase() ?? 'IMAGE',
        // Media from before reviews existed has no status and counts as approved, as on the web.
        reviewStatus: _str(j['reviewStatus'])?.toUpperCase() ?? 'APPROVED',
        reviewNote: _str(j['reviewNote']),
      );

  bool get isLogo => mediaKind == 'LOGO';
  bool get isVideo => mediaKind == 'VIDEO';

  String get reviewLabel => const {'PENDING': 'Awaiting review', 'APPROVED': 'Live', 'REJECTED': 'Not approved'}[reviewStatus] ?? reviewStatus;
}

class CompanyPhone {
  final String countryCode;
  final String number;
  const CompanyPhone({this.countryCode = '+251', required this.number});
  factory CompanyPhone.fromJson(Map<String, dynamic> j) => CompanyPhone(countryCode: _str(j['countryCode']) ?? '+251', number: _str(j['number']) ?? '');
  Map<String, dynamic> toJson() => {'countryCode': countryCode, 'number': number};
}

class CompanyProfile {
  final String id;
  final String name;
  final String? type;
  final String? status;
  final String? description;
  final String? email;
  final String? website;
  final String? address;
  final String? city;
  final String? facebookUrl;
  final String? instagramUrl;
  final String? linkedinUrl;
  final String? youtubeUrl;
  final List<CompanyPhone> phoneNumbers;
  final String? logoUrl;
  final String? sponsorshipType;
  final List<CompanyMedia> media;

  const CompanyProfile({
    required this.id,
    required this.name,
    this.type,
    this.status,
    this.description,
    this.email,
    this.website,
    this.address,
    this.city,
    this.facebookUrl,
    this.instagramUrl,
    this.linkedinUrl,
    this.youtubeUrl,
    this.phoneNumbers = const [],
    this.logoUrl,
    this.sponsorshipType,
    this.media = const [],
  });

  factory CompanyProfile.fromJson(Map<String, dynamic> j) => CompanyProfile(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        type: _str(j['type']),
        status: _str(j['status']),
        description: _str(j['description']),
        email: _str(j['email']),
        website: _str(j['website']),
        address: _str(j['address']),
        city: _str(j['city']),
        facebookUrl: _str(j['facebookUrl']),
        instagramUrl: _str(j['instagramUrl']),
        linkedinUrl: _str(j['linkedinUrl']),
        youtubeUrl: _str(j['youtubeUrl']),
        phoneNumbers: _list(j['phoneNumbers'], CompanyPhone.fromJson),
        logoUrl: _str(j['logoUrl']),
        sponsorshipType: _str(j['sponsorshipType']),
        media: _list(j['media'], CompanyMedia.fromJson),
      );

  bool get approved => status == 'APPROVED';
  String? get phone => phoneNumbers.isEmpty || phoneNumbers.first.number.isEmpty ? null : phoneNumbers.first.number;

  List<CompanyMedia> get logos => media.where((m) => m.isLogo).toList();
  List<CompanyMedia> get gallery => media.where((m) => !m.isLogo).toList();

  /// The logo shown in the header: the approved one, else the latest upload, as on the web.
  CompanyMedia? get logo => logos.where((m) => m.reviewStatus == 'APPROVED').firstOrNull ?? logos.firstOrNull;
}

/// The body of `PUT /organizations/{id}`, with what the website's profile form sends.
class CompanyProfileUpdate {
  final String name;
  final String type;
  final String description;
  final String email;
  final String website;
  final String address;
  final String city;
  final String facebookUrl;
  final String instagramUrl;
  final String linkedinUrl;
  final String youtubeUrl;
  final String phone;

  const CompanyProfileUpdate({
    required this.name,
    required this.type,
    this.description = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.city = '',
    this.facebookUrl = '',
    this.instagramUrl = '',
    this.linkedinUrl = '',
    this.youtubeUrl = '',
    this.phone = '',
  });

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'type': type,
        'description': description.trim(),
        'email': email.trim(),
        'website': website.trim(),
        'address': address.trim(),
        'city': city.trim(),
        'facebookUrl': facebookUrl.trim(),
        'instagramUrl': instagramUrl.trim(),
        'linkedinUrl': linkedinUrl.trim(),
        'youtubeUrl': youtubeUrl.trim(),
        'phoneNumbers': phone.trim().isEmpty ? <Map<String, dynamic>>[] : [CompanyPhone(number: phone.trim()).toJson()],
      };
}

/// One of the company's expo reservations (`GET /sponsorship-reservations/mine`).
class ExhibitorReservation {
  final String reference;
  final String packageName;
  final double amount;
  final double amountPaid;
  final String currency;
  final String status;
  final List<String> boothCodes;
  final int boothsIncluded;
  final String email;
  final bool complimentary;

  const ExhibitorReservation({
    required this.reference,
    required this.packageName,
    this.amount = 0,
    this.amountPaid = 0,
    this.currency = 'ETB',
    this.status = 'REQUESTED',
    this.boothCodes = const [],
    this.boothsIncluded = 0,
    this.email = '',
    this.complimentary = false,
  });

  factory ExhibitorReservation.fromJson(Map<String, dynamic> j) => ExhibitorReservation(
        reference: j['reference']?.toString() ?? '',
        packageName: _str(j['packageName']) ?? '',
        amount: _num(j['amount']) ?? 0,
        amountPaid: _num(j['amountPaid']) ?? 0,
        currency: _str(j['currency']) ?? 'ETB',
        status: _str(j['status']) ?? 'REQUESTED',
        boothCodes: j['boothCodes'] is List ? (j['boothCodes'] as List).map((e) => e.toString()).toList() : const [],
        boothsIncluded: _int(j['boothsIncluded']) ?? 0,
        email: _str(j['email']) ?? '',
        complimentary: j['complimentary'] == true,
      );

  bool get cancelled => status == 'CANCELLED';
  bool get paid => status == 'PAID';

  String get statusLabel => const {
        'REQUESTED': 'Requested',
        'AGREEMENT_SENT': 'Agreement sent',
        'SIGNED': 'Signed',
        'DEPOSIT_PAID': 'Deposit paid',
        'PAID': 'Paid',
        'CANCELLED': 'Cancelled',
      }[status] ??
      status.replaceAll('_', ' ').toLowerCase();
}

/// A sponsorship the platform team granted the company (`/sponsorships/applications/my-organization`).
class CompanySponsorship {
  final String id;
  final String? name;
  final String status; // PENDING | APPROVED | REJECTED | CANCELLED
  final DateTime? startDate;
  final DateTime? endDate;
  const CompanySponsorship({required this.id, this.name, this.status = 'PENDING', this.startDate, this.endDate});

  factory CompanySponsorship.fromJson(Map<String, dynamic> j) => CompanySponsorship(
        id: j['id']?.toString() ?? '',
        name: _str(j['sponsorshipName']),
        status: _str(j['status']) ?? 'PENDING',
        startDate: _date(j['startDate']),
        endDate: _date(j['endDate']),
      );

  /// Only these are shown: a cancelled or rejected application is history, not status.
  bool get current => status == 'APPROVED' || status == 'PENDING';
  String get statusLabel => status == 'APPROVED' ? 'Active' : 'Awaiting approval';
}
