import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/company_profile_model.dart';
import 'package:housing_platform_mobile/core/models/developer_tender_model.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/models/organization_model.dart';
import 'package:housing_platform_mobile/core/models/reservation_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/company_profile_provider.dart';
import 'package:housing_platform_mobile/core/providers/developer_tender_provider.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/core/providers/reservation_provider.dart';
import 'package:housing_platform_mobile/core/services/company_profile_service.dart';
import 'package:housing_platform_mobile/core/services/developer_tender_service.dart';
import 'package:housing_platform_mobile/core/services/reservation_service.dart';
import 'package:housing_platform_mobile/core/services/seller_service.dart' show UploadFile;

import 'seller_fakes.dart';

/// A tender as `/developer/tenders/{id}` returns it, in JSON so the parsing is exercised too.
DeveloperTender devTender({
  String id = 't1',
  String status = 'OPEN',
  String method = 'WEIGHTED',
  String? openedAt = '2026-12-20T10:00:00',
  Map<String, dynamic> extra = const {},
}) =>
    DeveloperTender.fromJson({
      'id': id,
      'reference': 'TND-2026-00$id',
      'developer': {'id': 'dev-org', 'name': 'Sunrise Homes'},
      'categoryId': 'cat-civil',
      'categoryNameEn': 'Civil works',
      'title': 'Block B structural works',
      'scopeEn': 'Frame and slabs for 12 floors',
      'siteLocation': 'Bole, Addis Ababa',
      'region': 'Addis Ababa',
      'budgetMin': 10000000,
      'budgetMax': 15000000,
      'currency': 'ETB',
      'budgetVisible': true,
      'eligibleOrgTypes': ['CONTRACTOR'],
      'minVerification': 'HALF',
      'requiredDocuments': ['Licence', 'Tax clearance'],
      'visibility': 'PUBLIC',
      'evaluationMethod': method,
      'weightPrice': method == 'WEIGHTED' ? 60 : 100,
      'weightExperience': method == 'WEIGHTED' ? 20 : 0,
      'weightDuration': method == 'WEIGHTED' ? 10 : 0,
      'weightQuality': method == 'WEIGHTED' ? 10 : 0,
      'status': status,
      'submissionDeadline': '2026-12-19T17:00:00',
      'openingAt': '2026-12-20T10:00:00',
      'openedAt': openedAt,
      'bidCount': 2,
      'invitationCount': 3,
      'documents': [
        {'id': 'd1', 'fileName': 'drawings.jpg', 'url': '/api/v1/market/tenders/t1/documents/d1'}
      ],
      'questions': [
        {'id': 'qa', 'organizationName': 'Selam Builders', 'question': 'Is the crane provided?', 'askedAt': '2026-12-15T09:00:00', 'published': false},
        {'id': 'qb', 'organizationName': 'Abay Construction', 'question': 'Site visit date?', 'answer': 'Monday at 10', 'askedAt': '2026-12-14T09:00:00', 'published': true},
      ],
      ...extra,
    });

TenderBid devBid({String id = 'b1', String name = 'Selam Builders', String status = 'SUBMITTED', double? amount = 12000000}) => TenderBid.fromJson({
      'id': id,
      'tenderId': 't1',
      'bidder': {'id': 'org-$id', 'name': name},
      'status': status,
      'versionNo': 2,
      'submittedAt': '2026-12-18T12:00:00',
      'unsealed': true,
      'totalAmount': amount,
      'currency': 'ETB',
      'vatInclusive': true,
      'durationDays': 240,
      'methodology': 'Two crews, climbing formwork.',
      'items': [
        {'description': 'Concrete C30', 'unit': 'm³', 'quantity': 900, 'unitPrice': 9000, 'lineTotal': 8100000}
      ],
      'versions': [
        {'versionNo': 1, 'totalAmount': 12500000}
      ],
      'scorePrice': 100,
      'scoreExperience': 70,
      'scoreTotal': 74,
    });

const tenderCategoryTree = [
  MarketCategory(id: 'g-works', slug: 'works', name: 'Construction works', kind: 'SERVICE', children: [
    MarketCategory(id: 'cat-civil', slug: 'civil', name: 'Civil works', kind: 'SERVICE', tenderable: true),
    MarketCategory(id: 'cat-finish', slug: 'finishing', name: 'Finishing works', kind: 'SERVICE', tenderable: true),
  ]),
];

/// Answers from memory and records every call; set [failure] to make the next writes fail.
class FakeDeveloperTenderService extends DeveloperTenderService {
  FakeDeveloperTenderService() : super(ApiClient());

  Object? failure;
  Object? loadFailure;

  /// Set to make reading one tender again fail.
  Object? reloadFailure;
  List<DeveloperTender> rows = [devTender()];
  List<TenderBid> bidRows = [devBid(), devBid(id: 'b2', name: 'Abay Construction', amount: 13000000)];
  List<TenderInvitation> invitationRows = [
    TenderInvitation.fromJson(const {
      'id': 'i1',
      'organizationId': 'org-b1',
      'organizationName': 'Selam Builders',
      'organizationType': 'CONTRACTOR',
      'verificationLevel': 'HALF',
      'source': 'AUTO_MATCH',
      'viewedAt': '2026-12-15T08:00:00',
      'bidSubmitted': true,
    })
  ];
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  DeveloperTender _find(String id) => rows.firstWhere((t) => t.id == id, orElse: () => devTender(id: id));

  @override
  Future<List<DeveloperTender>> mine() async {
    if (loadFailure != null) throw loadFailure!;
    return [...rows];
  }

  @override
  Future<DeveloperTender> one(String id) async {
    if (reloadFailure != null) throw reloadFailure!;
    return _find(id);
  }
  @override
  Future<List<MarketCategory>> tenderCategories() async => tenderCategoryTree;

  @override
  Future<DeveloperTender> create(TenderRequest body) async {
    _guard();
    calls.add('create');
    bodies.add(body.toJson());
    final t = devTender(id: 'new1', status: body.publish ? 'OPEN' : 'DRAFT', openedAt: null, extra: {'title': body.title});
    rows = [...rows, t];
    return t;
  }

  @override
  Future<DeveloperTender> update(String id, TenderRequest body) async {
    _guard();
    calls.add('update:$id');
    bodies.add(body.toJson());
    return devTender(id: id, status: _find(id).status, extra: {'title': body.title});
  }

  DeveloperTender _set(String id, String status, [Map<String, dynamic> extra = const {}]) {
    final t = devTender(id: id, status: status, extra: extra);
    rows = [for (final r in rows) r.id == id ? t : r];
    return t;
  }

  @override
  Future<DeveloperTender> publish(String id) async {
    _guard();
    calls.add('publish:$id');
    return _set(id, 'OPEN');
  }

  @override
  Future<DeveloperTender> close(String id) async {
    _guard();
    calls.add('close:$id');
    return _set(id, 'CLOSED');
  }

  @override
  Future<DeveloperTender> cancel(String id, {String? reason}) async {
    _guard();
    calls.add('cancel:$id:$reason');
    return _set(id, 'CANCELLED', {'cancelReason': reason});
  }

  @override
  Future<DeveloperTender> addDocuments(String id, List<UploadFile> files) async {
    _guard();
    calls.add('docs:$id:${files.map((f) => f.name).join(',')}');
    return _find(id);
  }

  @override
  Future<DeveloperTender> removeDocument(String id, String documentId) async {
    _guard();
    calls.add('removeDoc:$id:$documentId');
    return _set(id, _find(id).status, {'documents': []});
  }

  @override
  Future<List<TenderBid>> bids(String id) async => [...bidRows];

  @override
  Future<TenderBid> score(String id, String bidId, {double? experience, double? duration, double? quality, String? notes}) async {
    _guard();
    calls.add('score:$bidId:$experience:$duration:$quality:$notes');
    return bidRows.first;
  }

  @override
  Future<TenderBid> shortlist(String id, String bidId, {bool value = true}) async {
    _guard();
    calls.add('shortlist:$bidId:$value');
    bidRows = [for (final b in bidRows) b.id == bidId ? devBid(id: b.id, name: b.bidderName, status: value ? 'SHORTLISTED' : 'SUBMITTED') : b];
    return bidRows.first;
  }

  @override
  Future<TenderBid> rejectBid(String id, String bidId, {String? reason}) async {
    _guard();
    calls.add('reject:$bidId:$reason');
    bidRows = [for (final b in bidRows) b.id == bidId ? devBid(id: b.id, name: b.bidderName, status: 'REJECTED') : b];
    return bidRows.first;
  }

  @override
  Future<DeveloperTender> award(String id, String bidId, {String? reason, String? messageToOthers}) async {
    _guard();
    calls.add('award:$bidId:$reason:$messageToOthers');
    bidRows = [for (final b in bidRows) b.id == bidId ? devBid(id: b.id, name: b.bidderName, status: 'AWARDED') : b];
    return _set(id, 'AWARDED', {'awardedTo': 'Selam Builders', 'awardReason': reason});
  }

  @override
  Future<List<TenderInvitation>> invitations(String id) async => [...invitationRows];

  @override
  Future<DeveloperTender> invite(String id, List<String> organizationIds) async {
    _guard();
    calls.add('invite:$id:${organizationIds.join(',')}');
    return _find(id);
  }

  @override
  Future<List<OrganizationModel>> searchOrganizations(String query, {List<String> types = tenderOrgTypes}) async {
    calls.add('search:$query:${types.join(',')}');
    return const [
      OrganizationModel(id: 'org-new', name: 'Tana Engineering', type: 'CONTRACTOR'),
      OrganizationModel(id: 'dev-org', name: 'Sunrise Homes', type: 'REAL_ESTATE_COMPANY'),
    ];
  }

  @override
  Future<DeveloperTender> answer(String id, String questionId, String answer) async {
    _guard();
    calls.add('answer:$questionId:$answer');
    return devTender(id: id, extra: {
      'questions': [
        {'id': questionId, 'question': 'Is the crane provided?', 'answer': answer, 'published': true},
      ]
    });
  }
}

class FakeBidSettingsService extends BidSettingsService {
  FakeBidSettingsService() : super(ApiClient());
  Object? failure;
  BidPrefs prefs = const BidPrefs(autoInvite: true, categoryIds: ['cat-civil']);
  final List<Map<String, dynamic>> saved = [];

  @override
  Future<BidPrefs> load() async => prefs;
  @override
  Future<BidPrefs> save(BidPrefs p) async {
    if (failure != null) throw failure!;
    saved.add(p.toJson());
    return prefs = p;
  }

  @override
  Future<List<MarketCategory>> tenderableCategories() async => tenderCategoryTree.first.children;
}

CompanyProfile companyProfile({List<Map<String, dynamic>> media = const [], String status = 'PENDING', Map<String, dynamic> more = const {}}) => CompanyProfile.fromJson({
      ...more,
      'id': 'org-1',
      'name': 'Abay Cement PLC',
      'type': 'SUPPLIER',
      'status': status,
      'description': 'Cement for every site.',
      'email': 'sales@abay.et',
      'city': 'Addis Ababa',
      'phoneNumbers': [
        {'countryCode': '+251', 'number': '0911000000'}
      ],
      'sponsorshipType': 'Gold',
      'media': media,
    });

class FakeCompanyProfileService extends CompanyProfileService {
  FakeCompanyProfileService() : super(ApiClient());
  Object? failure;
  CompanyProfile? org = companyProfile(media: const [
    {'id': 'm-logo', 'url': '/api/v1/uploads/organizations/org-1/logo.png', 'mediaKind': 'LOGO', 'reviewStatus': 'APPROVED'},
    {'id': 'm-photo', 'url': '/api/v1/uploads/organizations/org-1/a.jpg', 'mediaKind': 'IMAGE', 'reviewStatus': 'REJECTED', 'reviewNote': 'Blurry picture'},
    {'id': 'm-new', 'url': '/api/v1/uploads/organizations/org-1/b.jpg', 'mediaKind': 'IMAGE', 'reviewStatus': 'PENDING'},
  ]);
  List<ExhibitorReservation> reservationRows = [
    ExhibitorReservation.fromJson(const {
      'reference': 'EBC-7KQ2',
      'packageName': 'Gold package',
      'amount': 500000,
      'amountPaid': 200000,
      'currency': 'ETB',
      'status': 'DEPOSIT_PAID',
      'boothCodes': ['A104'],
      'boothsIncluded': 1,
      'email': 'owner@abay.et',
    }),
    ExhibitorReservation.fromJson(const {'reference': 'EBC-OLD1', 'packageName': 'Silver', 'status': 'CANCELLED', 'email': 'owner@abay.et'}),
  ];
  List<CompanySponsorship> sponsorshipRows = [
    CompanySponsorship.fromJson(const {'id': 's1', 'sponsorshipName': 'Gold sponsor', 'status': 'APPROVED', 'startDate': '2026-12-01', 'endDate': '2027-02-28'}),
    CompanySponsorship.fromJson(const {'id': 's2', 'sponsorshipName': 'Old one', 'status': 'CANCELLED'}),
  ];
  final List<String> calls = [];
  final List<Map<String, dynamic>> bodies = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<CompanyProfile?> mine() async => org;
  @override
  Future<List<ExhibitorReservation>> reservations() async => reservationRows;
  @override
  Future<List<CompanySponsorship>> sponsorships() async => sponsorshipRows;

  @override
  Future<CompanyProfile> update(String id, CompanyProfileUpdate body) async {
    _guard();
    calls.add('update:$id');
    bodies.add(body.toJson());
    return org = companyProfile(media: const []);
  }

  @override
  Future<CompanyProfile> upload(String id, List<UploadFile> files, {required String mediaKind}) async {
    _guard();
    calls.add('upload:$mediaKind:${files.map((f) => f.name).join(',')}');
    return org = companyProfile(media: [
      {'id': 'm-up', 'url': '/u/x.png', 'mediaKind': mediaKind, 'reviewStatus': 'PENDING'}
    ]);
  }

  TinStatus tin = const TinStatus();
  EtradeRecord? etrade;
  List<String> etradeDocuments = const [];

  @override
  Future<CompanyProfile> uploadDocument(String id, String documentType, UploadFile file) async {
    _guard();
    calls.add('document:$documentType:${file.name}');
    return org = companyProfile(more: {'vatRegistration': '/api/v1/uploads/organizations/org-1/documents/v.jpg', 'vatRegistrationReviewStatus': 'PENDING'});
  }

  @override
  Future<TinStatus> tinStatus(String id) async => tin;

  @override
  Future<TinStatus> setTin(String id, String tin) async {
    _guard();
    calls.add('tin:$tin');
    return this.tin = TinStatus(tin: tin);
  }

  @override
  Future<TinChange> requestTinChange(String id, String tin, String reason) async {
    _guard();
    calls.add('tin-request:$tin:$reason');
    final change = TinChange(id: 'c1', currentTin: this.tin.tin, requestedTin: tin, createdAt: DateTime(2026, 12, 20));
    this.tin = TinStatus(tin: this.tin.tin, locked: true, pending: change, history: [change]);
    return change;
  }

  @override
  Future<TinChange> cancelTinChange(String id, String changeId) async {
    _guard();
    calls.add('tin-cancel:$changeId');
    final change = TinChange(id: changeId, currentTin: tin.tin, requestedTin: tin.pending!.requestedTin, status: 'CANCELLED');
    tin = TinStatus(tin: tin.tin, locked: true, history: [change]);
    return change;
  }

  @override
  Future<List<String>> documentsFromEtrade(String id) async {
    _guard();
    calls.add('etrade-documents');
    return etradeDocuments;
  }

  @override
  Future<EtradeRecord?> etradeRecord(String tin) async {
    _guard();
    calls.add('etrade:$tin');
    return etrade;
  }

  @override
  Future<CompanyProfile> remove(String id, String attachmentId) async {
    _guard();
    calls.add('remove:$attachmentId');
    return org = companyProfile(media: const []);
  }
}

/// Records lookups and finds nothing, so the reservation screen never reaches the network.
class NoReservations extends ReservationService {
  NoReservations() : super(ApiClient());
  final List<String> lookups = [];
  @override
  Future<ReservationStatus> status(String reference, String email, {bool refresh = false}) async {
    lookups.add('$reference:$email');
    throw const NotFoundException();
  }
}

Future<void> pumpWorkspaceScreen(
  WidgetTester tester,
  Widget screen, {
  FakeDeveloperTenderService? tenders,
  FakeBidSettingsService? alerts,
  FakeCompanyProfileService? company,
  NoReservations? reservations,
  List<String> roles = const ['REALTOR'],
  JoinRequest? pendingJoin,
}) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...sellerOverrides(FakeSellerService(), roles: roles),
      developerTenderServiceProvider.overrideWithValue(tenders ?? FakeDeveloperTenderService()),
      bidSettingsServiceProvider.overrideWithValue(alerts ?? FakeBidSettingsService()),
      companyProfileServiceProvider.overrideWithValue(company ?? FakeCompanyProfileService()),
      reservationServiceProvider.overrideWithValue(reservations ?? NoReservations()),
      myJoinRequestProvider.overrideWith((ref) async => pendingJoin),
    ],
    child: MaterialApp(home: screen),
  ));
  await settle(tester);
}
