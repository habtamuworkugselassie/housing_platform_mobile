import 'package:dio/dio.dart';

import '../models/market_model.dart';
import '../models/order_model.dart';
import '../models/seller_model.dart';
import '../network/api_client.dart';
import '../network/upload_part.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) =>
    data is List ? data.map((e) => parse(_json(e))).toList() : <T>[];

/// A picture chosen on the phone, ready to upload.
typedef UploadFile = ({List<int> bytes, String name});

/// A company's selling: its listings, the quote requests it receives and the orders it fills.
/// The same endpoints the website's seller console uses (`/seller/*`).
class SellerService {
  final ApiClient _api;
  SellerService(this._api);

  MarketListing _listing(Response r) => MarketListing.fromJson(_json(r.data));
  ProductOrder _order(Response r) => ProductOrder.fromJson(_json(r.data));
  QuoteRequest _quote(Response r) => QuoteRequest.fromJson(_json(r.data));

  // ---------------------------------------------------------------- listings

  Future<List<MarketListing>> listings() async => _list((await _api.get('/seller/listings')).data, MarketListing.fromJson);

  Future<MarketListing> listing(String id) async => _listing(await _api.get('/seller/listings/$id'));

  /// The categories this company may list in, each with the specifications it asks for.
  Future<List<MarketCategory>> categories() async =>
      _list((await _api.get('/seller/categories')).data, MarketCategory.fromJson);

  Future<MarketListing> createListing(ListingRequest body) async => _listing(await _api.post('/seller/listings', data: body.toJson()));

  Future<MarketListing> updateListing(String id, ListingRequest body) async =>
      _listing(await _api.put('/seller/listings/$id', data: body.toJson()));

  Future<MarketListing> publish(String id) async => _listing(await _api.post('/seller/listings/$id/publish'));

  Future<MarketListing> pause(String id) async => _listing(await _api.post('/seller/listings/$id/pause'));

  Future<void> archive(String id) async => _api.delete('/seller/listings/$id');

  Future<MarketListing> addImages(String id, List<UploadFile> files) async {
    final form = FormData();
    for (final f in files) {
      form.files.add(MapEntry('files', uploadPart(f.bytes, f.name)));
    }
    return _listing(await _api.postForm('/seller/listings/$id/images', data: form));
  }

  Future<MarketListing> removeImage(String id, String imageId) async => _listing(await _api.delete('/seller/listings/$id/images/$imageId'));

  Future<ReturnPolicy> returnPolicy() async => ReturnPolicy.fromJson(_json((await _api.get('/seller/return-policy')).data));

  Future<ReturnPolicy> saveReturnPolicy(ReturnPolicy policy) async =>
      ReturnPolicy.fromJson(_json((await _api.put('/seller/return-policy', data: policy.toJson())).data));

  // ---------------------------------------------------------------- quotes

  Future<List<QuoteRequest>> quotes() async => _list((await _api.get('/seller/quotes')).data, QuoteRequest.fromJson);

  /// Sends a quote, or a new one replacing the last.
  Future<QuoteRequest> sendQuote(String id, QuoteCreate body) async => _quote(await _api.post('/seller/quotes/$id/quote', data: body.toJson()));

  Future<QuoteRequest> declineQuote(String id, {String? reason}) async =>
      _quote(await _api.post('/seller/quotes/$id/decline', data: {'reason': _blankToNull(reason)}));

  // ---------------------------------------------------------------- orders

  Future<List<ProductOrder>> orders({String? status}) async =>
      _list((await _api.get('/seller/orders', queryParameters: status == null ? null : {'status': status})).data, ProductOrder.fromJson);

  Future<SellerOrderStats> stats() async => SellerOrderStats.fromJson(_json((await _api.get('/seller/orders/stats')).data));

  Future<ProductOrder> order(String id) async => _order(await _api.get('/seller/orders/$id'));

  Future<ProductOrder> accept(String id, {String? note}) async =>
      _order(await _api.post('/seller/orders/$id/accept', data: {'note': _blankToNull(note)}));

  /// Declines a new order, or (with a reason) withdraws from one already paid: the buyer is refunded.
  Future<ProductOrder> reject(String id, {String? reason}) async =>
      _order(await _api.post('/seller/orders/$id/reject', data: {'reason': _blankToNull(reason)}));

  Future<ProductOrder> confirmPayment(String id, {String? reference}) async =>
      _order(await _api.post('/seller/orders/$id/confirm-payment', data: {'reference': _blankToNull(reference)}));

  Future<ProductOrder> dispatch(String id, {String? note}) async =>
      _order(await _api.post('/seller/orders/$id/dispatch', data: {'note': _blankToNull(note)}));

  Future<ProductOrder> approveReturn(String id, {String? note}) async =>
      _order(await _api.post('/seller/orders/$id/return/approve', data: {'reason': _blankToNull(note)}));

  Future<ProductOrder> declineReturn(String id, {required String reason}) async =>
      _order(await _api.post('/seller/orders/$id/return/decline', data: {'reason': reason.trim()}));

  /// The returned goods are back; the buyer's full refund becomes due.
  Future<ProductOrder> returnReceived(String id) async => _order(await _api.post('/seller/orders/$id/return/received'));

  /// Asks the platform team to review a delivered order.
  Future<ProductOrder> openDispute(String id, {required String reason}) async =>
      _order(await _api.post('/market/orders/$id/dispute', data: {'reason': reason.trim()}));

  /// The buyer's bank-transfer receipt.
  Future<List<int>> slip(String id) => _api.getBytes('/seller/orders/$id/slip');

  static String? _blankToNull(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
}
