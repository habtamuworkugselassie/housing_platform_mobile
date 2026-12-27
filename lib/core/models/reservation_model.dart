/// Sponsorship package reservations: the packages, the hall's booths, a reservation's
/// confirmation and its status with payments. Mirrors the website's reservation.api.ts.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';
import '../network/api_config.dart';
import 'market_model.dart' show marketMoney;

String? _s(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;
List<String> _strings(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : const [];

/// "1,700,000 ETB".
String reservationMoney(double value, [String currency = 'ETB']) => '${marketMoney(value.roundToDouble())} $currency';

const reservationStatusLabels = {
  'REQUESTED': 'Requested',
  'AGREEMENT_SENT': 'Agreement sent',
  'SIGNED': 'Signed',
  'DEPOSIT_PAID': 'Deposit paid',
  'PAID': 'Paid',
  'CANCELLED': 'Cancelled',
};

String reservationStatusLabel(String status) => reservationStatusLabels[status] ?? status;

/// The online payment methods, in the website's order.
const reservationPaymentMethods = {
  'TELEBIRR': 'telebirr',
  'CBE_BIRR': 'CBE Birr',
  'MPESA': 'M-Pesa',
  'AWASH_BIRR': 'Awash Birr',
  'CARD': 'Card',
};

const boothTypeLabels = {
  'STANDARD': 'Standard',
  'CORNER': 'Corner',
  'PREMIUM': 'Premium (front row)',
};

const boothStatusLabels = {
  'AVAILABLE': 'Available',
  'HELD': 'Held',
  'SOLD': 'Sold',
  'BLOCKED': 'Not for sale',
};

/// Booths a package carries (mirrors the backend).
int boothsForPackage(String? type) => switch ((type ?? '').toUpperCase()) {
      'EXCLUSIVE' => 6,
      'PLATINUM' || 'PREMIUM' => 3,
      'GOLD' => 2,
      'SILVER' => 1,
      'SPECIAL' => 0,
      _ => 1,
    };

/// Booth types a package may take (mirrors the backend).
List<String> boothTypesForPackage(String? type) => switch ((type ?? '').toUpperCase()) {
      'EXCLUSIVE' || 'PLATINUM' || 'PREMIUM' => const ['PREMIUM', 'CORNER', 'STANDARD'],
      _ => const ['CORNER', 'STANDARD'],
    };

/// Sum of the booths' prices: what the picker checks against the package price.
double boothsWorth(List<Booth> booths, Iterable<String> codes) {
  final set = codes.toSet();
  return booths.where((b) => set.contains(b.code)).fold(0, (sum, b) => sum + b.priceEtb);
}

/// A package from GET /sponsorships/active.
class SponsorshipPackage {
  final String id;
  final String name;
  final String? type;
  final double basePrice;

  const SponsorshipPackage({required this.id, required this.name, this.type, this.basePrice = 0});

  factory SponsorshipPackage.fromJson(Map<String, dynamic> j) => SponsorshipPackage(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        type: _s(j['type']),
        basePrice: _d(j['basePrice']),
      );

  int get boothsIncluded => boothsForPackage(type);
  List<String> get boothTypes => boothTypesForPackage(type);

  /// "1,700,000 ETB · 3 booths".
  String get summary {
    final n = boothsIncluded;
    return [reservationMoney(basePrice), if (n > 0) '$n ${n == 1 ? 'booth' : 'booths'}'].join(' · ');
  }
}

class Booth {
  final String code;
  final String block;
  final int col;
  final int row;
  final String boothType; // STANDARD | CORNER | PREMIUM
  final int sizeSqm;
  final double priceEtb;
  final String status; // AVAILABLE | HELD | SOLD | BLOCKED

  /// The confirmed exhibitor holding this booth on the public plan, so a visitor can find a
  /// company. Null for an available booth; slug/logo may be null for a contact-only reservation.
  final String? exhibitorId;
  final String? exhibitorName;
  final String? exhibitorSlug;
  final String? exhibitorLogoUrl;

  const Booth({
    required this.code,
    this.block = '',
    this.col = 0,
    this.row = 0,
    this.boothType = 'STANDARD',
    this.sizeSqm = 0,
    this.priceEtb = 0,
    this.status = 'AVAILABLE',
    this.exhibitorId,
    this.exhibitorName,
    this.exhibitorSlug,
    this.exhibitorLogoUrl,
  });

  factory Booth.fromJson(Map<String, dynamic> j) => Booth(
        code: j['code']?.toString() ?? '',
        block: j['block']?.toString() ?? '',
        col: _d(j['col']).toInt(),
        row: _d(j['row']).toInt(),
        boothType: _s(j['boothType']) ?? 'STANDARD',
        sizeSqm: _d(j['sizeSqm']).toInt(),
        priceEtb: _d(j['priceEtb']),
        status: _s(j['status']) ?? 'AVAILABLE',
        exhibitorId: _s(j['exhibitorId']),
        exhibitorName: _s(j['exhibitorName']),
        exhibitorSlug: _s(j['exhibitorSlug']),
        exhibitorLogoUrl: _s(j['exhibitorLogoUrl']),
      );

  bool get available => status == 'AVAILABLE';
}

class BoothMapData {
  final List<Booth> booths;
  final Map<String, int> counts;
  final int holdBusinessDays;

  const BoothMapData({this.booths = const [], this.counts = const {}, this.holdBusinessDays = 10});

  factory BoothMapData.fromJson(Map<String, dynamic> j) => BoothMapData(
        booths: j['booths'] is List
            ? (j['booths'] as List).whereType<Map>().map((e) => Booth.fromJson(Map<String, dynamic>.from(e))).toList()
            : const [],
        counts: j['counts'] is Map ? (j['counts'] as Map).map((k, v) => MapEntry(k.toString(), _d(v).toInt())) : const {},
        holdBusinessDays: j['holdBusinessDays'] == null ? 10 : _d(j['holdBusinessDays']).toInt(),
      );

  int get availableCount => counts['AVAILABLE'] ?? booths.where((b) => b.available).length;
  int get totalCount => counts['TOTAL'] ?? booths.length;
}

/// The open reservation behind a contact email; the form loads it to update.
class OpenReservation {
  final String reference;
  final String email;
  final String? sponsorshipId;
  final String? packageName;
  final String status;
  final bool editable;
  final List<String> boothCodes;
  final String? organizationId;
  final String? company;
  final String? contactName;
  final String? phone;
  final String? tin;
  final String? boothPreference;
  final String? message;

  const OpenReservation({
    required this.reference,
    required this.email,
    this.sponsorshipId,
    this.packageName,
    this.status = 'REQUESTED',
    this.editable = true,
    this.boothCodes = const [],
    this.organizationId,
    this.company,
    this.contactName,
    this.phone,
    this.tin,
    this.boothPreference,
    this.message,
  });

  factory OpenReservation.fromJson(Map<String, dynamic> j) => OpenReservation(
        reference: j['reference']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        sponsorshipId: _s(j['sponsorshipId']),
        packageName: _s(j['packageName']),
        status: _s(j['status']) ?? 'REQUESTED',
        editable: j['editable'] != false,
        boothCodes: _strings(j['boothCodes']),
        organizationId: _s(j['organizationId']),
        company: _s(j['company']),
        contactName: _s(j['contactName']),
        phone: _s(j['phone']),
        tin: _s(j['tin']),
        boothPreference: _s(j['boothPreference']),
        message: _s(j['message']),
      );
}

/// The 409 payload when the organization already holds an open reservation.
class ExistingReservation {
  final String reference;
  final String? email;
  final String? packageName;
  final String? status;
  final List<String> boothCodes;

  const ExistingReservation({required this.reference, this.email, this.packageName, this.status, this.boothCodes = const []});

  /// Null when the conflict is not about a reservation on file.
  static ExistingReservation? fromDetails(Map<String, dynamic>? d) {
    final reference = _s(d?['existingReference']);
    if (d == null || reference == null) return null;
    return ExistingReservation(
      reference: reference,
      email: _s(d['existingEmail']),
      packageName: _s(d['existingPackageName']),
      status: _s(d['existingStatus']),
      boothCodes: _strings(d['existingBoothCodes']),
    );
  }
}

/// What the reservation form sends (POST to reserve, PUT to update the one on file).
class ReserveRequest {
  final String sponsorshipId;
  final String? organizationId;
  final String company;
  final String contactName;
  final String email;
  final String? phone;
  final String? tin;
  final String? boothPreference;
  final String? message;
  final List<String> boothCodes;

  const ReserveRequest({
    required this.sponsorshipId,
    this.organizationId,
    required this.company,
    required this.contactName,
    required this.email,
    this.phone,
    this.tin,
    this.boothPreference,
    this.message,
    this.boothCodes = const [],
  });

  Map<String, dynamic> toJson() {
    String? opt(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    return {
      'sponsorshipId': sponsorshipId,
      if (opt(organizationId) != null) 'organizationId': opt(organizationId),
      'company': company.trim(),
      'contactName': contactName.trim(),
      'email': email.trim(),
      if (opt(phone) != null) 'phone': opt(phone),
      if (opt(tin) != null) 'tin': opt(tin),
      if (opt(boothPreference) != null) 'boothPreference': opt(boothPreference),
      if (boothCodes.isNotEmpty) 'boothCodes': boothCodes,
      if (opt(message) != null) 'message': opt(message),
      'locale': 'en',
      'source': 'app',
    };
  }
}

class BankAccount {
  final String bank;
  final String number;
  const BankAccount({required this.bank, required this.number});

  static List<BankAccount> listFrom(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => BankAccount(bank: e['bank']?.toString() ?? '', number: e['number']?.toString() ?? '')).toList()
      : const [];
}

class ReservationConfirmation {
  final String reference;
  final String packageName;
  final double amount;
  final String currency;
  final String status;
  final String email;
  final List<BankAccount> bankAccounts;
  final String payee;
  final List<String> boothCodes;
  final double? depositAmount;
  final bool checkoutAvailable;

  const ReservationConfirmation({
    required this.reference,
    this.packageName = '',
    this.amount = 0,
    this.currency = 'ETB',
    this.status = 'REQUESTED',
    this.email = '',
    this.bankAccounts = const [],
    this.payee = '',
    this.boothCodes = const [],
    this.depositAmount,
    this.checkoutAvailable = false,
  });

  factory ReservationConfirmation.fromJson(Map<String, dynamic> j) => ReservationConfirmation(
        reference: j['reference']?.toString() ?? '',
        packageName: j['packageName']?.toString() ?? '',
        amount: _d(j['amount']),
        currency: _s(j['currency']) ?? 'ETB',
        status: _s(j['status']) ?? 'REQUESTED',
        email: j['email']?.toString() ?? '',
        bankAccounts: BankAccount.listFrom(j['bankAccounts']),
        payee: j['payee']?.toString() ?? '',
        boothCodes: _strings(j['boothCodes']),
        depositAmount: j['depositAmount'] == null ? null : _d(j['depositAmount']),
        checkoutAvailable: j['checkoutAvailable'] == true,
      );
}

class ReservationPayment {
  final String txRef;
  final String purpose; // DEPOSIT | BALANCE
  final double amount;
  final String currency;
  final String status; // PENDING | PAID | FAILED
  final String? checkoutUrl;
  final DateTime? paidAt;

  const ReservationPayment({
    required this.txRef,
    this.purpose = 'DEPOSIT',
    this.amount = 0,
    this.currency = 'ETB',
    this.status = 'PENDING',
    this.checkoutUrl,
    this.paidAt,
  });

  factory ReservationPayment.fromJson(Map<String, dynamic> j) => ReservationPayment(
        txRef: j['txRef']?.toString() ?? '',
        purpose: _s(j['purpose']) ?? 'DEPOSIT',
        amount: _d(j['amount']),
        currency: _s(j['currency']) ?? 'ETB',
        status: _s(j['status']) ?? 'PENDING',
        checkoutUrl: _s(j['checkoutUrl']),
        paidAt: serverTime(j['paidAt']),
      );

  String get purposeLabel => purpose == 'BALANCE' ? 'Balance' : 'Deposit';
  String get statusLabel => const {'PENDING': 'Pending', 'PAID': 'Paid', 'FAILED': 'Failed'}[status] ?? status;
  bool get resumable => status == 'PENDING' && checkoutUrl != null;
}

/// A reservation's status page: what was reserved, the amounts and the online payments.
class ReservationStatus {
  final String reference;
  final String packageName;
  final String company;
  final String contactName;
  final double amount;
  final double amountPaid;
  final double outstanding;
  final double depositAmount;
  final double onlineMax;
  final double nextOnlineAmount;
  final bool depositPaid;
  final String currency;
  final String status;
  final List<String> boothCodes;
  final bool checkoutAvailable;
  final List<ReservationPayment> payments;
  final List<BankAccount> bankAccounts;
  final String payee;
  final DateTime? paymentDueAt;
  final bool overdue;

  const ReservationStatus({
    required this.reference,
    this.packageName = '',
    this.company = '',
    this.contactName = '',
    this.amount = 0,
    this.amountPaid = 0,
    this.outstanding = 0,
    this.depositAmount = 0,
    this.onlineMax = 0,
    this.nextOnlineAmount = 0,
    this.depositPaid = false,
    this.currency = 'ETB',
    this.status = 'REQUESTED',
    this.boothCodes = const [],
    this.checkoutAvailable = false,
    this.payments = const [],
    this.bankAccounts = const [],
    this.payee = '',
    this.paymentDueAt,
    this.overdue = false,
  });

  factory ReservationStatus.fromJson(Map<String, dynamic> j) => ReservationStatus(
        reference: j['reference']?.toString() ?? '',
        packageName: j['packageName']?.toString() ?? '',
        company: j['company']?.toString() ?? '',
        contactName: j['contactName']?.toString() ?? '',
        amount: _d(j['amount']),
        amountPaid: _d(j['amountPaid']),
        outstanding: _d(j['outstanding']),
        depositAmount: _d(j['depositAmount']),
        onlineMax: _d(j['onlineMax']),
        nextOnlineAmount: _d(j['nextOnlineAmount']),
        depositPaid: j['depositPaid'] == true,
        currency: _s(j['currency']) ?? 'ETB',
        status: _s(j['status']) ?? 'REQUESTED',
        boothCodes: _strings(j['boothCodes']),
        checkoutAvailable: j['checkoutAvailable'] == true,
        payments: j['payments'] is List
            ? (j['payments'] as List).whereType<Map>().map((e) => ReservationPayment.fromJson(Map<String, dynamic>.from(e))).toList()
            : const [],
        bankAccounts: BankAccount.listFrom(j['bankAccounts']),
        payee: j['payee']?.toString() ?? '',
        paymentDueAt: serverTime(j['paymentDueAt']),
        overdue: j['overdue'] == true,
      );

  String get statusLabel => reservationStatusLabel(status);
  bool get paidInFull => status == 'PAID';
}

/// The sponsor's filled agreement as a plain link; the reference and email identify them.
String reservationAgreementUrl(String reference, String email, {String lang = 'en'}) =>
    '${ApiConfig.baseUrl}/sponsorship-reservations/${Uri.encodeComponent(reference)}/agreement.pdf'
    '?email=${Uri.encodeQueryComponent(email)}&lang=$lang';
