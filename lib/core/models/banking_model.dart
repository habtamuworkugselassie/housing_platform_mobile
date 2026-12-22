
/// A bank's use of the platform: its profile, credit products, financing offers and the loan
/// applications it receives. Field names are those the website's banking views read and send.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';

String? _s(dynamic v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

double? _d(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _i(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
DateTime? _t(dynamic v) => serverTime(v);

/// The bank the signed-in banker manages (`GET /organizations/my-bank`).
class BankProfile {
  final String id;
  final String name;
  final String? status;
  final String? email;
  final String? phone;
  final String? city;
  final String? logoUrl;

  const BankProfile({required this.id, required this.name, this.status, this.email, this.phone, this.city, this.logoUrl});

  factory BankProfile.fromJson(Map<String, dynamic> j) {
    final phones = j['phoneNumbers'];
    String? phone = _s(j['phoneNumber']);
    if (phone == null && phones is List && phones.isNotEmpty && phones.first is Map) {
      final p = phones.first as Map;
      final n = _s(p['number']);
      if (n != null) phone = [_s(p['countryCode']), n].whereType<String>().join(' ');
    }
    return BankProfile(
      id: j['id'].toString(),
      name: _s(j['name']) ?? 'Your bank',
      status: _s(j['status']),
      email: _s(j['email']),
      phone: phone,
      city: _s(j['city']),
      logoUrl: _s(j['logoUrl']),
    );
  }
}

/// A loan application as the bank sees it (`/loan-applications/my-bank-applications`).
class LoanApplication {
  final String id;
  final String? buyerId;
  final String? creditProductId;
  final String? propertyId;
  final double requestedAmount;
  final String currency;
  final int? requestedTenureMonths;
  final String status; // DRAFT SUBMITTED UNDER_REVIEW APPROVED REJECTED DISBURSED CLOSED
  final String? purpose;
  final double? approvedAmount;
  final double? approvedInterestRate;
  final int? approvedTenureMonths;
  final String? rejectionReason;
  final String? approvalNotes;
  final DateTime? createdAt;

  const LoanApplication({
    required this.id,
    this.buyerId,
    this.creditProductId,
    this.propertyId,
    required this.requestedAmount,
    this.currency = 'ETB',
    this.requestedTenureMonths,
    required this.status,
    this.purpose,
    this.approvedAmount,
    this.approvedInterestRate,
    this.approvedTenureMonths,
    this.rejectionReason,
    this.approvalNotes,
    this.createdAt,
  });

  /// "Application #1a2b3c4d", as the website names it.
  String get reference => 'Application #${id.length > 8 ? id.substring(0, 8) : id}';

  factory LoanApplication.fromJson(Map<String, dynamic> j) => LoanApplication(
        id: j['id'].toString(),
        buyerId: _s(j['buyerId']),
        creditProductId: _s(j['creditProductId']),
        propertyId: _s(j['propertyId']),
        requestedAmount: _d(j['requestedAmount']) ?? 0,
        currency: _s(j['currency']) ?? 'ETB',
        requestedTenureMonths: _i(j['requestedTenureMonths']),
        status: _s(j['status']) ?? 'SUBMITTED',
        purpose: _s(j['purpose']),
        approvedAmount: _d(j['approvedAmount']),
        approvedInterestRate: _d(j['approvedInterestRate']),
        approvedTenureMonths: _i(j['approvedTenureMonths']),
        rejectionReason: _s(j['rejectionReason']),
        approvalNotes: _s(j['approvalNotes']),
        createdAt: _t(j['createdAt'] ?? j['appliedDate']),
      );
}

/// What the bank approves (`PUT /loan-applications/{id}/approve`).
class LoanApproval {
  final double approvedAmount;
  final double approvedInterestRate;
  final int approvedTenureMonths;
  final String? approvalNotes;
  const LoanApproval({required this.approvedAmount, required this.approvedInterestRate, required this.approvedTenureMonths, this.approvalNotes});

  Map<String, dynamic> toJson() => {
        'approvedAmount': approvedAmount,
        'approvedInterestRate': approvedInterestRate,
        'approvedTenureMonths': approvedTenureMonths,
        'approvalNotes': approvalNotes ?? '',
      };
}

const creditProductTypes = ['HOME_PURCHASE', 'CONSTRUCTION_LOAN', 'MATERIAL_FINANCING', 'REFINANCING'];

String creditProductTypeLabel(String? t) =>
    const {
      'HOME_PURCHASE': 'Home purchase',
      'CONSTRUCTION_LOAN': 'Construction loan',
      'MATERIAL_FINANCING': 'Material financing',
      'REFINANCING': 'Refinancing',
    }[t] ??
    (t ?? '—');

class CreditProduct {
  final String id;
  final String name;
  final String? description;
  final String productType;
  final double interestRate;
  final int minTenureMonths;
  final int maxTenureMonths;
  final double maxLoanToValueRatio;
  final double minLoanAmount;
  final double maxLoanAmount;
  final String currency;
  final double? processingFee;
  final double? prepaymentPenalty;
  final String? eligibilityCriteria;
  final String? status;

  const CreditProduct({
    required this.id,
    required this.name,
    this.description,
    required this.productType,
    required this.interestRate,
    required this.minTenureMonths,
    required this.maxTenureMonths,
    required this.maxLoanToValueRatio,
    required this.minLoanAmount,
    required this.maxLoanAmount,
    this.currency = 'ETB',
    this.processingFee,
    this.prepaymentPenalty,
    this.eligibilityCriteria,
    this.status,
  });

  factory CreditProduct.fromJson(Map<String, dynamic> j) => CreditProduct(
        id: j['id'].toString(),
        name: _s(j['name']) ?? 'Credit product',
        description: _s(j['description']),
        productType: _s(j['productType']) ?? 'HOME_PURCHASE',
        interestRate: _d(j['interestRate']) ?? 0,
        minTenureMonths: _i(j['minTenureMonths']) ?? 0,
        maxTenureMonths: _i(j['maxTenureMonths']) ?? 0,
        maxLoanToValueRatio: _d(j['maxLoanToValueRatio']) ?? 0,
        minLoanAmount: _d(j['minLoanAmount']) ?? 0,
        maxLoanAmount: _d(j['maxLoanAmount']) ?? 0,
        currency: _s(j['currency']) ?? 'ETB',
        processingFee: _d(j['processingFee']),
        prepaymentPenalty: _d(j['prepaymentPenalty']),
        eligibilityCriteria: _s(j['eligibilityCriteria']),
        status: _s(j['status']),
      );
}

/// The body the website sends to create or update a credit product.
class CreditProductRequest {
  final String name;
  final String description;
  final String productType;
  final double interestRate;
  final int minTenureMonths;
  final int maxTenureMonths;
  final double maxLoanToValueRatio;
  final double minLoanAmount;
  final double maxLoanAmount;
  final String currency;
  final double processingFee;
  final double prepaymentPenalty;
  final String eligibilityCriteria;

  const CreditProductRequest({
    required this.name,
    this.description = '',
    required this.productType,
    required this.interestRate,
    required this.minTenureMonths,
    required this.maxTenureMonths,
    required this.maxLoanToValueRatio,
    required this.minLoanAmount,
    required this.maxLoanAmount,
    this.currency = 'ETB',
    this.processingFee = 0,
    this.prepaymentPenalty = 0,
    this.eligibilityCriteria = '',
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'productType': productType,
        'interestRate': interestRate,
        'minTenureMonths': minTenureMonths,
        'maxTenureMonths': maxTenureMonths,
        'maxLoanToValueRatio': maxLoanToValueRatio,
        'minLoanAmount': minLoanAmount,
        'maxLoanAmount': maxLoanAmount,
        'currency': currency,
        'processingFee': processingFee,
        'prepaymentPenalty': prepaymentPenalty,
        'eligibilityCriteria': eligibilityCriteria,
      };
}

class FinancingOffer {
  final String id;
  final String? creditProductId;
  final String? creditProductName;
  final String? propertyId;
  final String? buildingId;
  final String? projectId;
  final double? specialInterestRate;
  final double? specialLTVRatio;
  final String? specialTerms;
  final String status; // ACTIVE INACTIVE EXPIRED PENDING_APPROVAL ...

  const FinancingOffer({
    required this.id,
    this.creditProductId,
    this.creditProductName,
    this.propertyId,
    this.buildingId,
    this.projectId,
    this.specialInterestRate,
    this.specialLTVRatio,
    this.specialTerms,
    required this.status,
  });

  String get reference => 'Offer #${id.length > 8 ? id.substring(0, 8) : id}';

  factory FinancingOffer.fromJson(Map<String, dynamic> j) => FinancingOffer(
        id: j['id'].toString(),
        creditProductId: _s(j['creditProductId']),
        creditProductName: _s(j['creditProductName']),
        propertyId: _s(j['propertyId']),
        buildingId: _s(j['buildingId']),
        projectId: _s(j['projectId']),
        specialInterestRate: _d(j['specialInterestRate']),
        specialLTVRatio: _d(j['specialLTVRatio']),
        specialTerms: _s(j['specialTerms']),
        status: _s(j['status']) ?? 'ACTIVE',
      );
}

/// The body of `POST/PUT /banks/{bankId}/financing-offers`. An offer is general, or for one
/// property, or for one building.
class FinancingOfferRequest {
  final String creditProductId;
  final String? propertyId;
  final String? buildingId;
  final String? projectId;
  final double? specialInterestRate;
  final double? specialLTVRatio;
  final String? specialTerms;

  const FinancingOfferRequest({
    required this.creditProductId,
    this.propertyId,
    this.buildingId,
    this.projectId,
    this.specialInterestRate,
    this.specialLTVRatio,
    this.specialTerms,
  });

  FinancingOfferRequest forProperty(String id) => FinancingOfferRequest(
      creditProductId: creditProductId, propertyId: id, specialInterestRate: specialInterestRate, specialLTVRatio: specialLTVRatio, specialTerms: specialTerms);

  FinancingOfferRequest forBuilding(String id) => FinancingOfferRequest(
      creditProductId: creditProductId, buildingId: id, specialInterestRate: specialInterestRate, specialLTVRatio: specialLTVRatio, specialTerms: specialTerms);

  Map<String, dynamic> toJson() => {
        'creditProductId': creditProductId,
        'propertyId': propertyId,
        'buildingId': buildingId,
        'projectId': _s(projectId),
        'specialInterestRate': specialInterestRate,
        'specialLTVRatio': specialLTVRatio,
        'specialTerms': _s(specialTerms),
      };
}

/// A property or building found by the offer form's search.
class OfferTarget {
  final String id;
  final String name;
  final String? place;
  final String? company;

  const OfferTarget({required this.id, required this.name, this.place, this.company});

  factory OfferTarget.property(Map<String, dynamic> j) => OfferTarget(
        id: j['id'].toString(),
        name: _s(j['title']) ?? 'Property',
        place: [_s(j['city']), _s(j['country'])].whereType<String>().join(', '),
        company: _s(j['realEstateCompanyName']),
      );

  factory OfferTarget.building(Map<String, dynamic> j) => OfferTarget(
        id: j['id'].toString(),
        name: _s(j['name']) ?? 'Building',
        place: [_s(j['city']), _s(j['country'])].whereType<String>().join(', '),
        company: _s(j['realEstateCompanyName']),
      );

  String get subtitle => [if (place != null && place!.isNotEmpty) place!, if (company != null) company!].join(' · ');
}
