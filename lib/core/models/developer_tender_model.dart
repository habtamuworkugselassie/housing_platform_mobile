/// A developer's own tenders, as the website's developer console reads and writes them
/// (`/developer/tenders/*`), and a bidder's tender alert settings (`/bids/settings`).
library;

import 'bid_model.dart' show BidItem;
import 'order_model.dart' show orderMoney;

double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? _int(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
List<String> _strings(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : const [];
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) parse) => v is List ? v.map((e) => parse(_map(e))).toList() : <T>[];

/// The organization types a tender can be open to, in the website's order.
const tenderOrgTypes = ['CONTRACTOR', 'FINISHING_CONTRACTOR', 'CONSULTANT_ARCHITECT', 'SUPPLIER'];

/// The website's words for a tender status, a draft included.
String tenderStatusLabel(String status) => const {
      'DRAFT': 'Draft',
      'OPEN': 'Open',
      'CLOSED': 'Closed',
      'UNDER_EVALUATION': 'Under evaluation',
      'AWARDED': 'Awarded',
      'CANCELLED': 'Cancelled',
    }[status] ??
    status;

String verificationLevelLabel(String level) =>
    const {'HALF': 'Documents or numbers reviewed', 'FULL': 'Fully verified', 'NONE': 'None'}[level] ?? level;

/// Who a tender is open to, in the website's words (plural).
String tenderOrgTypeLabel(String type) => const {
      'CONTRACTOR': 'Contractors',
      'FINISHING_CONTRACTOR': 'Finishing contractors',
      'CONSULTANT_ARCHITECT': 'Consultants and architects',
      'SUPPLIER': 'Suppliers',
    }[type] ??
    type;

String evaluationMethodLabel(String method) => method == 'WEIGHTED' ? 'Weighted scoring' : 'Lowest price';

class TenderDocument {
  final String id;
  final String? fileName;
  final String? contentType;
  final String? caption;
  final String url;
  const TenderDocument({required this.id, this.fileName, this.contentType, this.caption, required this.url});

  factory TenderDocument.fromJson(Map<String, dynamic> j) => TenderDocument(
        id: j['id']?.toString() ?? '',
        fileName: _str(j['fileName']),
        contentType: _str(j['contentType']),
        caption: _str(j['caption']),
        url: j['url']?.toString() ?? '',
      );

  String get label => caption ?? fileName ?? 'Document';
}

/// A bidder's question, as the developer sees it: who asked, and whether the answer is public.
class DeveloperTenderQuestion {
  final String id;
  final String? organizationName;
  final String question;
  final String? answer;
  final DateTime? askedAt;
  final bool published;
  const DeveloperTenderQuestion({required this.id, this.organizationName, required this.question, this.answer, this.askedAt, this.published = false});

  factory DeveloperTenderQuestion.fromJson(Map<String, dynamic> j) => DeveloperTenderQuestion(
        id: j['id']?.toString() ?? '',
        organizationName: _str(j['organizationName']),
        question: j['question']?.toString() ?? '',
        answer: _str(j['answer']),
        askedAt: _date(j['askedAt']),
        published: j['published'] == true,
      );
}

/// A tender the signed-in developer posted, with everything the console shows and the form edits.
class DeveloperTender {
  final String id;
  final String reference;
  final String? developerId;
  final String? categoryId;
  final String categoryName;
  final String title;
  final String? scopeEn;
  final String? scopeAm;
  final String? siteLocation;
  final String? region;
  final double? budgetMin;
  final double? budgetMax;
  final String currency;
  final bool budgetVisible;
  final List<String> eligibleOrgTypes;
  final String minVerification;
  final List<String> requiredDocuments;
  final String visibility; // PUBLIC | INVITED
  final String evaluationMethod; // LOWEST_PRICE | WEIGHTED
  final int weightPrice;
  final int weightExperience;
  final int weightDuration;
  final int weightQuality;
  final String status; // DRAFT | OPEN | CLOSED | UNDER_EVALUATION | AWARDED | CANCELLED
  final DateTime? questionsDeadline;
  final DateTime? submissionDeadline;
  final DateTime? openingAt;
  final DateTime? expectedAwardAt;
  final DateTime? openedAt;
  final String? awardedTo;
  final String? awardReason;
  final String? cancelReason;
  final int bidCount;
  final int invitationCount;
  final List<TenderDocument> documents;
  final List<DeveloperTenderQuestion> questions;

  const DeveloperTender({
    required this.id,
    required this.reference,
    this.developerId,
    this.categoryId,
    this.categoryName = '',
    required this.title,
    this.scopeEn,
    this.scopeAm,
    this.siteLocation,
    this.region,
    this.budgetMin,
    this.budgetMax,
    this.currency = 'ETB',
    this.budgetVisible = false,
    this.eligibleOrgTypes = const [],
    this.minVerification = 'HALF',
    this.requiredDocuments = const [],
    this.visibility = 'PUBLIC',
    this.evaluationMethod = 'LOWEST_PRICE',
    this.weightPrice = 100,
    this.weightExperience = 0,
    this.weightDuration = 0,
    this.weightQuality = 0,
    this.status = 'DRAFT',
    this.questionsDeadline,
    this.submissionDeadline,
    this.openingAt,
    this.expectedAwardAt,
    this.openedAt,
    this.awardedTo,
    this.awardReason,
    this.cancelReason,
    this.bidCount = 0,
    this.invitationCount = 0,
    this.documents = const [],
    this.questions = const [],
  });

  factory DeveloperTender.fromJson(Map<String, dynamic> j) => DeveloperTender(
        id: j['id']?.toString() ?? '',
        reference: j['reference']?.toString() ?? '',
        developerId: _str(_map(j['developer'])['id']),
        categoryId: _str(j['categoryId']),
        categoryName: _str(j['categoryNameEn']) ?? '',
        title: j['title']?.toString() ?? '',
        scopeEn: _str(j['scopeEn']),
        scopeAm: _str(j['scopeAm']),
        siteLocation: _str(j['siteLocation']),
        region: _str(j['region']),
        budgetMin: _num(j['budgetMin']),
        budgetMax: _num(j['budgetMax']),
        currency: _str(j['currency']) ?? 'ETB',
        budgetVisible: j['budgetVisible'] == true,
        eligibleOrgTypes: _strings(j['eligibleOrgTypes']),
        minVerification: _str(j['minVerification']) ?? 'HALF',
        requiredDocuments: _strings(j['requiredDocuments']),
        visibility: _str(j['visibility']) ?? 'PUBLIC',
        evaluationMethod: _str(j['evaluationMethod']) ?? 'LOWEST_PRICE',
        weightPrice: _int(j['weightPrice']) ?? 100,
        weightExperience: _int(j['weightExperience']) ?? 0,
        weightDuration: _int(j['weightDuration']) ?? 0,
        weightQuality: _int(j['weightQuality']) ?? 0,
        status: _str(j['status']) ?? 'DRAFT',
        questionsDeadline: _date(j['questionsDeadline']),
        submissionDeadline: _date(j['submissionDeadline']),
        openingAt: _date(j['openingAt']),
        expectedAwardAt: _date(j['expectedAwardAt']),
        openedAt: _date(j['openedAt']),
        awardedTo: _str(j['awardedTo']),
        awardReason: _str(j['awardReason']),
        cancelReason: _str(j['cancelReason']),
        bidCount: _int(j['bidCount']) ?? 0,
        invitationCount: _int(j['invitationCount']) ?? 0,
        documents: _list(j['documents'], TenderDocument.fromJson),
        questions: _list(j['questions'], DeveloperTenderQuestion.fromJson),
      );

  String get statusLabel => tenderStatusLabel(status);
  bool get isDraft => status == 'DRAFT';
  bool get isOpen => status == 'OPEN';

  /// Edited while a draft or open, as on the website; an open tender keeps its category,
  /// visibility, eligibility and evaluation method.
  bool get editable => isDraft || isOpen;

  /// Awarded or cancelled: no more decisions on bids.
  bool get finished => status == 'AWARDED' || status == 'CANCELLED';

  /// Bid amounts and details are withheld until the opening time.
  bool get sealed => openedAt == null;
  bool get weighted => evaluationMethod == 'WEIGHTED';
}

class TenderBidVersion {
  final int versionNo;
  final double? totalAmount;
  const TenderBidVersion({required this.versionNo, this.totalAmount});
  factory TenderBidVersion.fromJson(Map<String, dynamic> j) => TenderBidVersion(versionNo: _int(j['versionNo']) ?? 0, totalAmount: _num(j['totalAmount']));
}

/// A bid on one of the developer's tenders, with its scores.
class TenderBid {
  final String id;
  final String bidderId;
  final String bidderName;
  final String status; // SUBMITTED | SHORTLISTED | REJECTED | AWARDED | ...
  final int versionNo;
  final DateTime? submittedAt;
  final double? totalAmount;
  final String currency;
  final bool vatInclusive;
  final int? durationDays;
  final String? methodology;
  final String? team;
  final String? referencesText;
  final List<BidItem> items;
  final List<TenderBidVersion> versions;
  final double? scorePrice;
  final double? scoreExperience;
  final double? scoreDuration;
  final double? scoreQuality;
  final double? scoreTotal;
  final String? evaluatorNotes;

  const TenderBid({
    required this.id,
    this.bidderId = '',
    required this.bidderName,
    this.status = 'SUBMITTED',
    this.versionNo = 1,
    this.submittedAt,
    this.totalAmount,
    this.currency = 'ETB',
    this.vatInclusive = true,
    this.durationDays,
    this.methodology,
    this.team,
    this.referencesText,
    this.items = const [],
    this.versions = const [],
    this.scorePrice,
    this.scoreExperience,
    this.scoreDuration,
    this.scoreQuality,
    this.scoreTotal,
    this.evaluatorNotes,
  });

  factory TenderBid.fromJson(Map<String, dynamic> j) {
    final bidder = _map(j['bidder']);
    return TenderBid(
      id: j['id']?.toString() ?? '',
      bidderId: bidder['id']?.toString() ?? '',
      bidderName: _str(bidder['name']) ?? 'Bidder',
      status: _str(j['status']) ?? 'SUBMITTED',
      versionNo: _int(j['versionNo']) ?? 1,
      submittedAt: _date(j['submittedAt']),
      totalAmount: _num(j['totalAmount']),
      currency: _str(j['currency']) ?? 'ETB',
      vatInclusive: j['vatInclusive'] != false,
      durationDays: _int(j['durationDays']),
      methodology: _str(j['methodology']),
      team: _str(j['team']),
      referencesText: _str(j['referencesText']),
      items: _list(j['items'], BidItem.fromJson),
      versions: _list(j['versions'], TenderBidVersion.fromJson),
      scorePrice: _num(j['scorePrice']),
      scoreExperience: _num(j['scoreExperience']),
      scoreDuration: _num(j['scoreDuration']),
      scoreQuality: _num(j['scoreQuality']),
      scoreTotal: _num(j['scoreTotal']),
      evaluatorNotes: _str(j['evaluatorNotes']),
    );
  }

  String money(double? v) => v == null ? '—' : orderMoney(v, currency);
  String get amountLabel => money(totalAmount);

  /// "70 / 80 / —": experience, duration and quality, as the website shows them.
  String get scoreLine => [scoreExperience, scoreDuration, scoreQuality].map(scoreText).join(' / ');
}

String scoreText(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

/// An organization invited to a tender, and what it did with the invitation.
class TenderInvitation {
  final String id;
  final String organizationId;
  final String organizationName;
  final String? organizationType;
  final String? verificationLevel;
  final String source; // AUTO_MATCH | MANUAL
  final DateTime? viewedAt;
  final DateTime? declinedAt;
  final bool bidSubmitted;
  const TenderInvitation({
    required this.id,
    this.organizationId = '',
    required this.organizationName,
    this.organizationType,
    this.verificationLevel,
    this.source = 'MANUAL',
    this.viewedAt,
    this.declinedAt,
    this.bidSubmitted = false,
  });

  factory TenderInvitation.fromJson(Map<String, dynamic> j) => TenderInvitation(
        id: j['id']?.toString() ?? '',
        organizationId: j['organizationId']?.toString() ?? '',
        organizationName: _str(j['organizationName']) ?? '',
        organizationType: _str(j['organizationType']),
        verificationLevel: _str(j['verificationLevel']),
        source: _str(j['source']) ?? 'MANUAL',
        viewedAt: _date(j['viewedAt']),
        declinedAt: _date(j['declinedAt']),
        bidSubmitted: j['bidSubmitted'] == true,
      );

  String get sourceLabel => source == 'AUTO_MATCH' ? 'Auto-matched' : 'Invited by you';
  String get bidLabel => declinedAt != null ? 'Declined' : (bidSubmitted ? 'Bid submitted' : 'No bid yet');
}

/// "2026-12-20T10:00", the local date and time the API's tender times are written in.
String isoMinute(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}T${two(d.hour)}:${two(d.minute)}';
}

String _isoDay(DateTime d) => isoMinute(d).substring(0, 10);

/// The body of `POST /developer/tenders` and `PUT /developer/tenders/{id}`, as the website's
/// form sends it.
class TenderRequest {
  final String categoryId;
  final String title;
  final String scopeEn;
  final String? scopeAm;
  final String? siteLocation;
  final String? region;
  final double? budgetMin;
  final double? budgetMax;
  final bool budgetVisible;
  final List<String> eligibleOrgTypes;
  final String minVerification;
  final List<String> requiredDocuments;
  final String visibility;
  final String evaluationMethod;
  final int weightPrice;
  final int weightExperience;
  final int weightDuration;
  final int weightQuality;
  final DateTime? questionsDeadline;
  final DateTime? submissionDeadline;
  final DateTime? openingAt;
  final DateTime? expectedAwardAt;
  final bool publish;

  const TenderRequest({
    required this.categoryId,
    required this.title,
    this.scopeEn = '',
    this.scopeAm,
    this.siteLocation,
    this.region,
    this.budgetMin,
    this.budgetMax,
    this.budgetVisible = false,
    this.eligibleOrgTypes = const ['CONTRACTOR'],
    this.minVerification = 'HALF',
    this.requiredDocuments = const [],
    this.visibility = 'PUBLIC',
    this.evaluationMethod = 'LOWEST_PRICE',
    this.weightPrice = 60,
    this.weightExperience = 20,
    this.weightDuration = 10,
    this.weightQuality = 10,
    this.questionsDeadline,
    this.submissionDeadline,
    this.openingAt,
    this.expectedAwardAt,
    this.publish = false,
  });

  Map<String, dynamic> toJson() => {
        'categoryId': categoryId,
        'title': title,
        'scopeEn': scopeEn,
        if (scopeAm != null && scopeAm!.trim().isNotEmpty) 'scopeAm': scopeAm,
        if (siteLocation != null && siteLocation!.trim().isNotEmpty) 'siteLocation': siteLocation,
        if (region != null && region!.trim().isNotEmpty) 'region': region,
        'budgetMin': budgetMin == 0 ? null : budgetMin,
        'budgetMax': budgetMax == 0 ? null : budgetMax,
        'budgetVisible': budgetVisible,
        'eligibleOrgTypes': eligibleOrgTypes,
        'minVerification': minVerification,
        'requiredDocuments': requiredDocuments,
        'visibility': visibility,
        'evaluationMethod': evaluationMethod,
        'weightPrice': weightPrice,
        'weightExperience': weightExperience,
        'weightDuration': weightDuration,
        'weightQuality': weightQuality,
        'questionsDeadline': questionsDeadline == null ? null : isoMinute(questionsDeadline!),
        'submissionDeadline': submissionDeadline == null ? null : isoMinute(submissionDeadline!),
        'openingAt': openingAt == null ? null : isoMinute(openingAt!),
        'expectedAwardAt': expectedAwardAt == null ? null : _isoDay(expectedAwardAt!),
        'publish': publish,
      };
}

/// A bidder's tender alerts: be invited automatically to matching tenders, in these categories.
class BidPrefs {
  final bool autoInvite;
  final List<String> categoryIds;
  const BidPrefs({this.autoInvite = true, this.categoryIds = const []});

  factory BidPrefs.fromJson(Map<String, dynamic> j) => BidPrefs(autoInvite: j['autoInvite'] != false, categoryIds: _strings(j['categoryIds']));

  Map<String, dynamic> toJson() => {'autoInvite': autoInvite, 'categoryIds': categoryIds};
}
