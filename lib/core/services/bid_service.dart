import '../models/bid_model.dart';
import '../models/market_model.dart';
import '../network/api_client.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);

/// A company's tender bids (`/bids/*`). Every call needs a signed-in account linked to a company.
class BidService {
  final ApiClient _api;
  BidService(this._api);

  /// Tenders the company was invited to, and those it has a bid on.
  Future<List<Tender>> invitations() async {
    final data = (await _api.get('/bids/invitations')).data;
    return data is List ? data.map((e) => Tender.fromJson(_json(e))).toList() : const [];
  }

  Future<List<Bid>> mine() async {
    final data = (await _api.get('/bids/mine')).data;
    return data is List ? data.map((e) => Bid.fromJson(_json(e))).toList() : const [];
  }

  /// Keeps the bid without submitting it.
  Future<Bid> saveDraft(String tenderId, BidDraft draft) async =>
      Bid.fromJson(_json((await _api.put('/bids/tenders/$tenderId/draft', data: draft.toJson())).data));

  /// Submits the bid; submitting again before the deadline replaces it and keeps the earlier version.
  Future<Bid> submit(String tenderId, BidDraft draft) async =>
      Bid.fromJson(_json((await _api.post('/bids/tenders/$tenderId/submit', data: draft.toJson())).data));

  /// Says no to an invitation; the developer sees the invitation as declined.
  Future<void> decline(String tenderId) async {
    await _api.post('/bids/tenders/$tenderId/decline');
  }

  Future<Bid> withdraw(String tenderId) async => Bid.fromJson(_json((await _api.post('/bids/tenders/$tenderId/withdraw')).data));

  /// Asks the developer a question; the tender comes back with it in its questions.
  Future<Tender> ask(String tenderId, String question) async =>
      Tender.fromJson(_json((await _api.post('/bids/tenders/$tenderId/questions', data: {'question': question.trim()})).data));
}
