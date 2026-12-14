import '../models/page_model.dart';
import '../models/property_workspace_model.dart';
import '../models/purchase_model.dart';
import '../network/api_client.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);

/// The seller's side of property purchase orders: the orders received on the company's listings,
/// the decisions on them and the balance the buyer pays. The same endpoints the website's
/// "Purchase orders received" uses. The order and balance models are the buyer's
/// (`purchase_model.dart`).
class SellerPurchaseService {
  final ApiClient _api;
  SellerPurchaseService(this._api);

  ReceivedPurchaseOrder _order(dynamic data) => ReceivedPurchaseOrder.fromJson(_json(data));
  PurchaseBalance _balance(dynamic data) => PurchaseBalance.fromJson(_json(data));

  /// One page of the orders received; [status] null for every status.
  Future<PagedResponse<ReceivedPurchaseOrder>> received({String? status, int page = 0, int size = 50}) async {
    final r = await _api.get('/purchase-orders/received', queryParameters: {
      if (status != null) 'status': status,
      'page': page,
      'size': size,
    });
    return PagedResponse.fromJson(_json(r.data), ReceivedPurchaseOrder.fromJson);
  }

  /// How many orders wait for the seller's review.
  Future<int> pendingReviewCount() async => (await received(status: 'PENDING_SELLER_REVIEW', size: 1)).totalElements;

  Future<ReceivedPurchaseOrder> order(String id) async => _order((await _api.get('/purchase-orders/$id')).data);

  /// Reserves the property for this buyer.
  Future<ReceivedPurchaseOrder> accept(String id, {String? notes}) async =>
      _order((await _api.post('/purchase-orders/$id/accept', data: {'notes': _blankToNull(notes)})).data);

  Future<ReceivedPurchaseOrder> reject(String id, {required String reason}) async =>
      _order((await _api.post('/purchase-orders/$id/reject', data: {'reason': reason.trim()})).data);

  /// Confirms the payment and closes the sale: the property is marked sold.
  Future<ReceivedPurchaseOrder> complete(String id, {String? paymentReference}) async =>
      _order((await _api.post('/purchase-orders/$id/complete', data: {'paymentReference': _blankToNull(paymentReference)})).data);

  /// Pulls out of an accepted sale; everything the buyer paid is refunded.
  Future<ReceivedPurchaseOrder> withdraw(String id, {required String reason}) async =>
      _order((await _api.post('/purchase-orders/$id/withdraw', data: {'reason': reason.trim()})).data);

  // ---------------------------------------------------------------- balance

  Future<PurchaseBalance> balance(String orderId) async => _balance((await _api.get('/purchase-orders/$orderId/balance')).data);

  /// Confirms ([approve]) or rejects a bank transfer the buyer reported.
  Future<PurchaseBalance> reviewTransfer(String orderId, String paymentId, {required bool approve, String? note}) async =>
      _balance((await _api.post('/purchase-orders/$orderId/balance/payments/$paymentId/review',
              data: {'approve': approve, 'note': _blankToNull(note)}))
          .data);

  /// Records money received outside the platform. [purpose] 'BALANCE' or 'FEES'; [paidOn] yyyy-mm-dd.
  Future<PurchaseBalance> recordPayment(
    String orderId, {
    required double amount,
    required String reference,
    String? paidOn,
    String? note,
    String purpose = 'BALANCE',
  }) async =>
      _balance((await _api.post('/purchase-orders/$orderId/balance/payments', data: {
        'amount': amount,
        'reference': reference.trim(),
        'paidOn': _blankToNull(paidOn),
        'note': _blankToNull(note),
        'purpose': purpose,
      }))
          .data);

  /// The buyer's transfer receipt.
  Future<List<int>> slip(String orderId, String paymentId) => _api.getBytes('/purchase-orders/$orderId/balance/payments/$paymentId/slip');

  static String? _blankToNull(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
}
