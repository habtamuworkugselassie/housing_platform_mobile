import '../models/banking_model.dart';
import '../network/api_client.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) {
  final rows = data is Map && data['content'] is List ? data['content'] : data;
  return rows is List ? rows.map((e) => parse(_json(e))).toList() : <T>[];
}

/// A bank's workspace: the same endpoints the website's banking views call.
class BankingService {
  final ApiClient _api;
  BankingService(this._api);

  Future<BankProfile> myBank() async => BankProfile.fromJson(_json((await _api.get('/organizations/my-bank')).data));

  // ---------------------------------------------------------------- loan applications

  Future<List<LoanApplication>> loanApplications() async =>
      _list((await _api.get('/loan-applications/my-bank-applications')).data, LoanApplication.fromJson);

  LoanApplication? _loan(dynamic data) => data is Map ? LoanApplication.fromJson(_json(data)) : null;

  /// Moves a submitted application to "under review". Returns the updated application when the
  /// server sends it back.
  Future<LoanApplication?> startReview(String id) async => _loan((await _api.put('/loan-applications/$id/review')).data);

  Future<LoanApplication?> approve(String id, LoanApproval body) async =>
      _loan((await _api.put('/loan-applications/$id/approve', data: body.toJson())).data);

  Future<LoanApplication?> reject(String id, String reason) async =>
      _loan((await _api.put('/loan-applications/$id/reject', data: {'rejectionReason': reason.trim()})).data);

  // ---------------------------------------------------------------- credit products

  Future<List<CreditProduct>> creditProducts(String bankId) async =>
      _list((await _api.get('/banks/$bankId/credit-products')).data, CreditProduct.fromJson);

  Future<void> createCreditProduct(String bankId, CreditProductRequest body) async =>
      _api.post('/banks/$bankId/credit-products', data: body.toJson());

  Future<void> updateCreditProduct(String bankId, String id, CreditProductRequest body) async =>
      _api.put('/banks/$bankId/credit-products/$id', data: body.toJson());

  Future<void> deleteCreditProduct(String bankId, String id) async => _api.delete('/banks/$bankId/credit-products/$id');

  // ---------------------------------------------------------------- financing offers

  Future<List<FinancingOffer>> financingOffers(String bankId) async =>
      _list((await _api.get('/banks/$bankId/financing-offers')).data, FinancingOffer.fromJson);

  Future<void> createFinancingOffer(String bankId, FinancingOfferRequest body) async =>
      _api.post('/banks/$bankId/financing-offers', data: body.toJson());

  Future<void> updateFinancingOffer(String bankId, String id, FinancingOfferRequest body) async =>
      _api.put('/banks/$bankId/financing-offers/$id', data: body.toJson());

  Future<void> deleteFinancingOffer(String bankId, String id) async => _api.delete('/banks/$bankId/financing-offers/$id');

  /// Properties whose title matches [title], at most 20, as the offer form searches them.
  Future<List<OfferTarget>> searchProperties(String title) async =>
      _list((await _api.get('/properties/search', queryParameters: {'title': title.trim(), 'limit': 20})).data, OfferTarget.property);

  /// Buildings whose name matches [name], at most 20.
  Future<List<OfferTarget>> searchBuildings(String name) async =>
      _list((await _api.get('/buildings/search', queryParameters: {'name': name.trim(), 'limit': 20})).data, OfferTarget.building);

  Future<OfferTarget> property(String id) async => OfferTarget.property(_json((await _api.get('/properties/$id')).data));

  Future<OfferTarget> building(String id) async => OfferTarget.building(_json((await _api.get('/buildings/$id')).data));
}
