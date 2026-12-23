import 'package:dio/dio.dart';

import '../models/developer_tender_model.dart';
import '../models/market_model.dart';
import '../models/organization_model.dart';
import '../network/api_client.dart';
import 'seller_service.dart' show UploadFile;
import '../network/upload_part.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) =>
    data is List ? data.map((e) => parse(_json(e))).toList() : <T>[];

/// A developer's tenders: post, publish, invite, answer questions, evaluate bids and award.
/// The same endpoints the website's developer console uses (`/developer/tenders/*`).
class DeveloperTenderService {
  final ApiClient _api;
  DeveloperTenderService(this._api);

  static const _base = '/developer/tenders';
  DeveloperTender _tender(Response r) => DeveloperTender.fromJson(_json(r.data));
  TenderBid _bid(Response r) => TenderBid.fromJson(_json(r.data));

  Future<List<DeveloperTender>> mine() async => _list((await _api.get(_base)).data, DeveloperTender.fromJson);

  Future<DeveloperTender> one(String id) async => _tender(await _api.get('$_base/$id'));

  /// The category groups, each with only the categories tenders may be posted in.
  Future<List<MarketCategory>> tenderCategories() async {
    final tree = _list((await _api.get('/market/categories')).data, MarketCategory.fromJson);
    return [
      for (final g in tree)
        if (g.children.any((c) => c.tenderable))
          MarketCategory(id: g.id, slug: g.slug, name: g.name, kind: g.kind, children: g.children.where((c) => c.tenderable).toList()),
    ];
  }

  Future<DeveloperTender> create(TenderRequest body) async => _tender(await _api.post(_base, data: body.toJson()));

  Future<DeveloperTender> update(String id, TenderRequest body) async => _tender(await _api.put('$_base/$id', data: body.toJson()));

  /// Opens the tender for bids; eligible organizations are invited automatically.
  Future<DeveloperTender> publish(String id) async => _tender(await _api.post('$_base/$id/publish'));

  Future<DeveloperTender> close(String id) async => _tender(await _api.post('$_base/$id/close'));

  Future<DeveloperTender> cancel(String id, {String? reason}) async =>
      _tender(await _api.post('$_base/$id/cancel', data: {'reason': _blankToNull(reason)}));

  /// Pictures attached as tender documents (drawings photographed, scanned terms).
  Future<DeveloperTender> addDocuments(String id, List<UploadFile> files) async {
    final form = FormData();
    for (final f in files) {
      form.files.add(MapEntry('files', uploadPart(f.bytes, f.name)));
    }
    return _tender(await _api.postForm('$_base/$id/documents', data: form));
  }

  Future<DeveloperTender> removeDocument(String id, String documentId) async => _tender(await _api.delete('$_base/$id/documents/$documentId'));

  Future<List<TenderBid>> bids(String id) async => _list((await _api.get('$_base/$id/bids')).data, TenderBid.fromJson);

  Future<TenderBid> score(String id, String bidId, {double? experience, double? duration, double? quality, String? notes}) async =>
      _bid(await _api.post('$_base/$id/bids/$bidId/score', data: {
        'experience': experience,
        'duration': duration,
        'quality': quality,
        if (_blankToNull(notes) != null) 'notes': notes!.trim(),
      }));

  Future<TenderBid> shortlist(String id, String bidId, {bool value = true}) async =>
      _bid(await _api.post('$_base/$id/bids/$bidId/shortlist', queryParameters: {'value': value}));

  Future<TenderBid> rejectBid(String id, String bidId, {String? reason}) async =>
      _bid(await _api.post('$_base/$id/bids/$bidId/reject', data: {'reason': _blankToNull(reason)}));

  Future<DeveloperTender> award(String id, String bidId, {String? reason, String? messageToOthers}) async =>
      _tender(await _api.post('$_base/$id/award', data: {
        'bidId': bidId,
        'reason': _blankToNull(reason),
        'messageToOthers': _blankToNull(messageToOthers),
      }));

  Future<List<TenderInvitation>> invitations(String id) async =>
      _list((await _api.get('$_base/$id/invitations')).data, TenderInvitation.fromJson);

  Future<DeveloperTender> invite(String id, List<String> organizationIds) async =>
      _tender(await _api.post('$_base/$id/invite', data: {'organizationIds': organizationIds}));

  /// Approved companies of [types] whose name contains [query].
  ///
  /// The server's marketplace list needs the types and does not search by name, so the name is
  /// matched here.
  Future<List<OrganizationModel>> searchOrganizations(String query, {List<String> types = tenderOrgTypes}) async {
    final data = (await _api.get('/organizations/marketplace', queryParameters: {
      'type': (types.isEmpty ? tenderOrgTypes : types).join(','),
      'search': query.trim(),
      'size': 10,
    }))
        .data;
    final rows = data is List ? data : (data is Map && data['content'] is List ? data['content'] as List : const []);
    final q = query.trim().toLowerCase();
    return rows
        .map((e) => OrganizationModel.fromJson(_json(e)))
        .where((o) => q.isEmpty || o.name.toLowerCase().contains(q))
        .take(10)
        .toList();
  }

  /// Answers a bidder's question; the answer is published to every bidder.
  Future<DeveloperTender> answer(String id, String questionId, String answer) async =>
      _tender(await _api.post('$_base/$id/questions/$questionId/answer', data: {'answer': answer.trim(), 'publish': true}));

  static String? _blankToNull(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
}

/// A bidder's tender alerts (`/bids/settings`).
class BidSettingsService {
  final ApiClient _api;
  BidSettingsService(this._api);

  Future<BidPrefs> load() async => BidPrefs.fromJson(_json((await _api.get('/bids/settings')).data));

  Future<BidPrefs> save(BidPrefs prefs) async => BidPrefs.fromJson(_json((await _api.put('/bids/settings', data: prefs.toJson())).data));

  /// Every category tenders may be posted in.
  Future<List<MarketCategory>> tenderableCategories() async {
    final tree = _list((await _api.get('/market/categories')).data, MarketCategory.fromJson);
    return [for (final g in tree) ...g.children.where((c) => c.tenderable)];
  }
}
