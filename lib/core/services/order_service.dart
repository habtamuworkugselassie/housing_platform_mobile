import 'package:dio/dio.dart';

import '../models/order_model.dart';
import '../network/api_client.dart';
import '../network/upload_part.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);

/// A signed-in buyer's product orders and quote requests.
class OrderService {
  final ApiClient _api;
  OrderService(this._api);

  ProductOrder _order(Response r) => ProductOrder.fromJson(_json(r.data));
  QuoteRequest _quote(Response r) => QuoteRequest.fromJson(_json(r.data));

  /// Orders [quantity] of a listing, or (with [quoteId] through [acceptQuote]) what a quote offered.
  Future<ProductOrder> place({
    required String listingId,
    required double quantity,
    required String paymentMethod,
    String? deliveryAddress,
    String? deliveryRegion,
    String? contactPhone,
    String? contactEmail,
    String? notes,
  }) async =>
      _order(await _api.post('/market/orders', data: {
        'listingId': listingId,
        'quantity': quantity,
        'paymentMethod': paymentMethod,
        ..._filled({
          'deliveryAddress': deliveryAddress,
          'deliveryRegion': deliveryRegion,
          'contactPhone': contactPhone,
          'contactEmail': contactEmail,
          'notes': notes,
        }),
      }));

  Future<List<ProductOrder>> mine() async {
    final data = (await _api.get('/market/orders')).data;
    return data is List ? data.map((e) => ProductOrder.fromJson(_json(e))).toList() : const [];
  }

  Future<ProductOrder> one(String id) async => _order(await _api.get('/market/orders/$id'));

  Future<ProductOrder> cancel(String id, {String? reason}) async =>
      _order(await _api.post('/market/orders/$id/cancel', data: {'reason': reason}));

  /// What the buyer would get back by cancelling now; nothing is changed.
  Future<CancellationOutcome> cancellationPreview(String id) async =>
      CancellationOutcome.fromJson(_json((await _api.get('/market/orders/$id/cancellation-preview')).data));

  /// Asks to send delivered goods back, within the seller's return window.
  Future<ProductOrder> requestReturn(String id, String reason) async =>
      _order(await _api.post('/market/orders/$id/return', data: {'reason': reason}));

  /// Asks the platform to review a delivered order.
  Future<ProductOrder> openDispute(String id, String reason) async =>
      _order(await _api.post('/market/orders/$id/dispute', data: {'reason': reason}));

  /// Where a refund should be sent. The API reads the account from `reason`, as for the web.
  Future<ProductOrder> setRefundAccount(String id, String account) async =>
      _order(await _api.post('/market/orders/$id/refund-account', data: {'reason': account}));

  /// Starts the provider's checkout; the address to open is null when online payment is off.
  Future<String?> checkout(String id) async {
    final url = _json((await _api.post('/market/orders/$id/checkout')).data)['checkoutUrl']?.toString();
    return url == null || url.isEmpty ? null : url;
  }

  /// Asks the server what the provider says about the payment just made.
  Future<ProductOrder> confirmPayment(String id) async => _order(await _api.post('/market/orders/$id/confirm-payment'));

  /// [paidTo]: whose account the money was sent to, 'SELLER' or 'PLATFORM'. The seller when not said.
  Future<ProductOrder> uploadSlip(String id, List<int> bytes, String fileName, {String? reference, String? paidTo}) async {
    final form = FormData.fromMap({
      'file': uploadPart(bytes, fileName),
      if (reference != null && reference.isNotEmpty) 'reference': reference,
      if (paidTo != null) 'paidTo': paidTo,
    });
    return _order(await _api.postForm('/market/orders/$id/slip', data: form));
  }

  Future<ProductOrder> confirmDelivery(String id) async =>
      _order(await _api.post('/market/orders/$id/confirm-delivery', data: {'note': null}));

  Future<QuoteRequest> requestQuote({
    required String listingId,
    double? quantity,
    String? unit,
    String? message,
    String? deliveryRegion,
  }) async =>
      _quote(await _api.post('/market/quotes', data: {
        'listingId': listingId,
        if (quantity != null) 'quantity': quantity,
        ..._filled({'unit': unit, 'message': message, 'deliveryRegion': deliveryRegion}),
      }));

  Future<List<QuoteRequest>> myQuotes() async {
    final data = (await _api.get('/market/quotes')).data;
    return data is List ? data.map((e) => QuoteRequest.fromJson(_json(e))).toList() : const [];
  }

  Future<QuoteRequest> cancelQuote(String id) async => _quote(await _api.post('/market/quotes/$id/cancel'));

  /// Accepting a quote places the order it offered.
  Future<ProductOrder> acceptQuote(
    String requestId,
    String quoteId, {
    required String paymentMethod,
    String? deliveryAddress,
    String? deliveryRegion,
    String? contactPhone,
  }) async =>
      _order(await _api.post('/market/quotes/$requestId/accept/$quoteId', data: {
        'paymentMethod': paymentMethod,
        ..._filled({'deliveryAddress': deliveryAddress, 'deliveryRegion': deliveryRegion, 'contactPhone': contactPhone}),
      }));

  static Map<String, dynamic> _filled(Map<String, String?> values) =>
      {for (final e in values.entries) if (e.value != null && e.value!.trim().isNotEmpty) e.key: e.value!.trim()};
}
