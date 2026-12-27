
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

/// One of a company's registration documents with where the team's review of it stands.
class CompanyDocument {
  final String type; // BUSINESS_REGISTRATION | LICENSE | VAT_REGISTRATION | TIN_REGISTRATION
  final String label;
  final String? url;
  final String? number;
  final String? reviewStatus; // PENDING | APPROVED | REJECTED | NEEDS_REVISION
  final String? reviewComment;
  const CompanyDocument({required this.type, required this.label, this.url, this.number, this.reviewStatus, this.reviewComment});

  /// The upload type, its words, and the names the server's answer gives its file, number and review.
  static const kinds = [
    ('BUSINESS_REGISTRATION', 'Business registration', 'businessRegistration', 'businessRegistrationNumber', 'businessRegistrationReview'),
    ('LICENSE', 'Business licence', 'license', 'licenseNumber', 'licenseReview'),
    ('VAT_REGISTRATION', 'VAT registration', 'vatRegistration', 'vatNumber', 'vatRegistrationReview'),
    ('TIN_REGISTRATION', 'TIN certificate', 'tinRegistration', 'tinNumber', 'tinRegistrationReview'),
  ];

  factory CompanyDocument.fromOrganization(Map<String, dynamic> j, (String, String, String, String, String) k) => CompanyDocument(
        type: k.$1,
        label: k.$2,
        url: _str(j[k.$3]),
        number: _str(j[k.$4]),
        reviewStatus: _str(j['${k.$5}Status'])?.toUpperCase(),
        reviewComment: _str(j['${k.$5}Comment']),
      );

  /// "Not uploaded" with no file; a file with no review yet waits for one.
  String get reviewLabel => url == null
      ? 'Not uploaded'
      : const {'APPROVED': 'Approved', 'REJECTED': 'Rejected', 'NEEDS_REVISION': 'Needs revision'}[reviewStatus] ?? 'Pending';
}

/// A request to change a verified company's TIN, and what eTrade said about the new one.
class TinChange {
  final String id;
  final String? currentTin;
  final String requestedTin;
  final String status; // PENDING | APPROVED | REJECTED | CANCELLED
  final String etradeOutcome; // FOUND | NOT_FOUND | UNAVAILABLE
  final String? etradeBusinessName;
  final bool? etradeNameMatches;
  final String? reviewNote;
  final DateTime? createdAt;
  const TinChange({
    required this.id,
    this.currentTin,
    required this.requestedTin,
    this.status = 'PENDING',
    this.etradeOutcome = 'UNAVAILABLE',
    this.etradeBusinessName,
    this.etradeNameMatches,
    this.reviewNote,
    this.createdAt,
  });

  factory TinChange.fromJson(Map<String, dynamic> j) => TinChange(
        id: j['id']?.toString() ?? '',
        currentTin: _str(j['currentTin']),
        requestedTin: j['requestedTin']?.toString() ?? '',
        status: _str(j['status'])?.toUpperCase() ?? 'PENDING',
        etradeOutcome: _str(j['etradeOutcome'])?.toUpperCase() ?? 'UNAVAILABLE',
        etradeBusinessName: _str(j['etradeBusinessName']),
        etradeNameMatches: j['etradeNameMatches'] is bool ? j['etradeNameMatches'] as bool : null,
        reviewNote: _str(j['reviewNote']),
        createdAt: _date(j['createdAt']),
      );

  String get statusLabel => const {'PENDING': 'Pending', 'APPROVED': 'Approved', 'REJECTED': 'Rejected', 'CANCELLED': 'Cancelled'}[status] ?? status;

  /// The website's words for what eTrade said.
  String get etradeLabel => switch (etradeOutcome) {
        'NOT_FOUND' => 'eTrade has no record of this TIN',
        'FOUND' => etradeNameMatches == false ? 'On eTrade under another name' : 'On eTrade',
        _ => 'eTrade could not be asked',
      };
}

/// Where a company's TIN stands (`GET /organizations/{id}/tin`). The server says whether it is
/// [locked]: a TIN others rely on changes with a request, not by typing over it.
class TinStatus {
  final String? tin;
  final bool locked;
  final TinChange? pending;
  final List<TinChange> history;
  const TinStatus({this.tin, this.locked = false, this.pending, this.history = const []});

  factory TinStatus.fromJson(Map<String, dynamic> j) => TinStatus(
        tin: _str(j['tin']),
        locked: j['locked'] == true,
        pending: j['pending'] is Map ? TinChange.fromJson(_map(j['pending'])) : null,
        history: _list(j['history'], TinChange.fromJson),
      );
}

/// A company's record at the Ministry of Trade, read by its TIN (`GET /etrade/businesses/{tin}`).
/// It helps fill in and check; it is not proof of who owns the company or that its taxes are paid.
String? _addressLine(Map<String, dynamic> a) {
  final zone = _str(a['zone']);
  final parts = [_str(a['region']), if (zone != _str(a['region'])) zone, _str(a['woreda']), _str(a['kebele']), _str(a['houseNumber'])].whereType<String>();
  return parts.isEmpty ? null : parts.join(', ');
}

class EtradeRecord {
  final String? businessName;
  final String? businessNameAmharic;
  final String? legalForm;
  final String? registrationNumber;
  final bool hasActiveLicense;

  /// Region, woreda, kebele and house number as eTrade holds them, on one line.
  final String? address;

  /// `status` is eTrade's own sentence for the licence ("Is active, needs to be renewed") when it
  /// gave one; `validUntil` is the day with the Ethiopian date beside it, as eTrade's page shows.
  final List<({String? tradeName, String? licenseNumber, String? status, String? validUntil})> licences;
  const EtradeRecord({this.businessName, this.businessNameAmharic, this.legalForm, this.registrationNumber, this.hasActiveLicense = false, this.address, this.licences = const []});

  factory EtradeRecord.fromJson(Map<String, dynamic> j) => EtradeRecord(
        businessName: _str(j['businessName']),
        businessNameAmharic: _str(j['businessNameAmharic']),
        legalForm: _str(_map(j['legalCondition'])['name']),
        registrationNumber: _str(j['registrationNumber']),
        hasActiveLicense: j['hasActiveLicense'] == true,
        address: _addressLine(_map(j['address'])),
        licences: _list(
          j['businesses'],
          (b) => (
            tradeName: _str(b['tradeName']),
            licenseNumber: _str(b['licenseNumber']),
            status: _str(b['statusDescription']) ?? _str(b['licenseStatus']),
            validUntil: [_str(b['renewedTo']), _str(b['renewedToEthiopian'])].whereType<String>().join(' · '),
          ),
        ),
      );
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
  final String? twitterUrl;
  final String? telegramUrl;
  final String? country;
  final double? latitude;
  final double? longitude;
  final String? registrationNumber;
  final String? businessRegistrationNumber;
  final String? licenseNumber;
  final String? vatNumber;
  final String? tinNumber;

  /// The four registration documents, as the server names them in its answer.
  final List<CompanyDocument> documents;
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
    this.twitterUrl,
    this.telegramUrl,
    this.country,
    this.latitude,
    this.longitude,
    this.registrationNumber,
    this.businessRegistrationNumber,
    this.licenseNumber,
    this.vatNumber,
    this.tinNumber,
    this.documents = const [],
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
        twitterUrl: _str(j['twitterUrl']),
        telegramUrl: _str(j['telegramUrl']),
        country: _str(j['country']),
        latitude: _num(j['latitude']),
        longitude: _num(j['longitude']),
        registrationNumber: _str(j['registrationNumber']),
        businessRegistrationNumber: _str(j['businessRegistrationNumber']),
        licenseNumber: _str(j['licenseNumber']),
        vatNumber: _str(j['vatNumber']),
        tinNumber: _str(j['tinNumber']),
        documents: [for (final k in CompanyDocument.kinds) CompanyDocument.fromOrganization(j, k)],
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
  final String twitterUrl;
  final String telegramUrl;
  final String country;
  final String registrationNumber;
  final String businessRegistrationNumber;
  final String licenseNumber;
  final String vatNumber;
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
    this.twitterUrl = '',
    this.telegramUrl = '',
    this.country = '',
    this.registrationNumber = '',
    this.businessRegistrationNumber = '',
    this.licenseNumber = '',
    this.vatNumber = '',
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
        'twitterUrl': twitterUrl.trim(),
        'telegramUrl': telegramUrl.trim(),
        'country': country.trim(),
        // Never an empty one: the server keeps registration numbers unique.
        if (registrationNumber.trim().isNotEmpty) 'registrationNumber': registrationNumber.trim(),
        'businessRegistrationNumber': businessRegistrationNumber.trim(),
        'licenseNumber': licenseNumber.trim(),
        'vatNumber': vatNumber.trim(),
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
