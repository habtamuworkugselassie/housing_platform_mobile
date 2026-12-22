/// Tender bidding, as `/bids/*` and the signed-in part of `/market/tenders/{reference}` return it.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';
import 'market_model.dart';
import 'order_model.dart' show orderMoney;

double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _int(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _date(dynamic v) => serverTime(v);
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};

/// Whether the person reading a tender may bid on it, and the server's reason when not.
class BidEligibility {
  final bool signedIn;
  final bool hasOrganization;
  final bool typeEligible;
  final bool verificationEligible;
  final bool invited;
  final bool owner;
  final bool canBid;
  final String? reason;

  const BidEligibility({
    this.signedIn = false,
    this.hasOrganization = false,
    this.typeEligible = false,
    this.verificationEligible = false,
    this.invited = false,
    this.owner = false,
    this.canBid = false,
    this.reason,
  });

  factory BidEligibility.fromJson(Map<String, dynamic> json) => BidEligibility(
        signedIn: json['signedIn'] == true,
        hasOrganization: json['hasOrganization'] == true,
        typeEligible: json['typeEligible'] == true,
        verificationEligible: json['verificationEligible'] == true,
        invited: json['invited'] == true,
        owner: json['owner'] == true,
        canBid: json['canBid'] == true,
        reason: _str(json['reason']),
      );
}

/// One priced line of a bid's breakdown.
class BidItem {
  final String description;
  final String? unit;
  final double? quantity;
  final double? unitPrice;
  final double? lineTotal;
  const BidItem({required this.description, this.unit, this.quantity, this.unitPrice, this.lineTotal});

  factory BidItem.fromJson(Map<String, dynamic> json) => BidItem(
        description: json['description']?.toString() ?? '',
        unit: _str(json['unit']),
        quantity: _num(json['quantity']),
        unitPrice: _num(json['unitPrice']),
        lineTotal: _num(json['lineTotal']),
      );

  Map<String, dynamic> toJson() => {'description': description, 'unit': unit, 'quantity': quantity, 'unitPrice': unitPrice};
}

class Bid {
  final String id;
  final String tenderId;
  final String tenderReference;
  final String tenderTitle;
  final String status; // DRAFT | SUBMITTED | WITHDRAWN | SHORTLISTED | REJECTED | AWARDED
  final int versionNo;
  final DateTime? submittedAt;

  /// False while the tender is sealed and the reader is not the bidder: the details are withheld.
  final bool unsealed;
  final double? totalAmount;
  final String currency;
  final bool vatInclusive;
  final int? durationDays;
  final DateTime? startAvailableFrom;
  final int? validityDays;
  final String? methodology;
  final String? team;
  final String? referencesText;
  final List<BidItem> items;
  final double? scoreTotal;
  final DateTime? updatedAt;

  const Bid({
    required this.id,
    required this.tenderId,
    this.tenderReference = '',
    this.tenderTitle = '',
    this.status = 'DRAFT',
    this.versionNo = 0,
    this.submittedAt,
    this.unsealed = true,
    this.totalAmount,
    this.currency = 'ETB',
    this.vatInclusive = true,
    this.durationDays,
    this.startAvailableFrom,
    this.validityDays,
    this.methodology,
    this.team,
    this.referencesText,
    this.items = const [],
    this.scoreTotal,
    this.updatedAt,
  });

  factory Bid.fromJson(Map<String, dynamic> json) => Bid(
        id: json['id']?.toString() ?? '',
        tenderId: json['tenderId']?.toString() ?? '',
        tenderReference: json['tenderReference']?.toString() ?? '',
        tenderTitle: json['tenderTitle']?.toString() ?? '',
        status: _str(json['status']) ?? 'DRAFT',
        versionNo: _int(json['versionNo']) ?? 0,
        submittedAt: _date(json['submittedAt']),
        unsealed: json['unsealed'] == true,
        totalAmount: _num(json['totalAmount']),
        currency: _str(json['currency']) ?? 'ETB',
        vatInclusive: json['vatInclusive'] != false,
        durationDays: _int(json['durationDays']),
        startAvailableFrom: _date(json['startAvailableFrom']),
        validityDays: _int(json['validityDays']),
        methodology: _str(json['methodology']),
        team: _str(json['team']),
        referencesText: _str(json['referencesText']),
        items: (json['items'] as List? ?? const []).map((e) => BidItem.fromJson(_map(e))).toList(),
        scoreTotal: _num(json['scoreTotal']),
        updatedAt: _date(json['updatedAt']),
      );

  String get statusLabel => bidStatusLabel(status);

  /// A submitted bid that still counts.
  bool get live => status == 'SUBMITTED' || status == 'SHORTLISTED';

  /// The bidder may still change it (while the tender takes bids).
  bool get open => status == 'DRAFT' || status == 'SUBMITTED' || status == 'SHORTLISTED' || status == 'WITHDRAWN';

  String get amountLabel => totalAmount == null ? 'No amount yet' : orderMoney(totalAmount!, currency);
}

String bidStatusLabel(String status) {
  switch (status) {
    case 'DRAFT':
      return 'Draft';
    case 'SUBMITTED':
      return 'Submitted';
    case 'WITHDRAWN':
      return 'Withdrawn';
    case 'SHORTLISTED':
      return 'Shortlisted';
    case 'REJECTED':
      return 'Not selected';
    case 'AWARDED':
      return 'Awarded';
    default:
      return status;
  }
}

/// What a bidder sends. Every field replaces what the server holds, so a form sends all of them.
class BidDraft {
  final double? totalAmount;
  final bool vatInclusive;
  final int? durationDays;
  final DateTime? startAvailableFrom;
  final int? validityDays;
  final String? methodology;
  final String? team;
  final String? referencesText;
  final List<BidItem> items;

  const BidDraft({
    this.totalAmount,
    this.vatInclusive = true,
    this.durationDays,
    this.startAvailableFrom,
    this.validityDays,
    this.methodology,
    this.team,
    this.referencesText,
    this.items = const [],
  });

  static String? _text(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

  Map<String, dynamic> toJson() => {
        'totalAmount': totalAmount,
        'vatInclusive': vatInclusive,
        'durationDays': durationDays,
        'startAvailableFrom': startAvailableFrom == null ? null : isoDay(startAvailableFrom!),
        'validityDays': validityDays,
        'methodology': _text(methodology),
        'team': _text(team),
        'referencesText': _text(referencesText),
        'items': [
          for (final i in items)
            if (i.description.trim().isNotEmpty) i.toJson(),
        ],
      };
}

/// 2026-12-14, as the API's dates without a time.
String isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The rows of the tender page's "Can you bid?" list, as the web shows them.
List<(String, bool)> bidChecklist(Tender tender, BidEligibility e) => [
      ('Signed in', e.signedIn),
      ('Company account', e.hasOrganization),
      ('Eligible company type', e.typeEligible || e.invited),
      ('Verification level met', e.verificationEligible || e.invited),
      ('Submissions open', tender.acceptingBids),
    ];
