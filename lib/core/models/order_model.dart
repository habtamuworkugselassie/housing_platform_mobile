/// Product orders and quote requests, as `/market/orders` and `/market/quotes` return them.
library;

import 'market_model.dart';

double _d(dynamic v) => v is num ? v.toDouble() : 0;
double? _dn(dynamic v) => v is num ? v.toDouble() : null;
String? _s(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _t(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<Map<String, dynamic>> _l(dynamic v) => v is List ? v.map(_m).toList() : const [];

/// "ETB 1,200" or "ETB 1,200.50".
String orderMoney(double amount, String currency) => '$currency ${marketMoney(amount)}';

/// The three ways an order is paid, in the words the web uses.
const paymentMethodLabels = <String, String>{
  'ONLINE': 'Pay online',
  'BANK_TRANSFER': 'Bank transfer',
  'ON_DELIVERY': 'Pay on delivery',
};

/// Who placed an order or asked for a quote, as the seller sees them.
class BuyerSummary {
  final String? name;
  final String? email;
  final String? phone;
  final String? organizationName;
  const BuyerSummary({this.name, this.email, this.phone, this.organizationName});

  factory BuyerSummary.fromJson(Map<String, dynamic> j) =>
      BuyerSummary(name: _s(j['name']), email: _s(j['email']), phone: _s(j['phone']), organizationName: _s(j['organizationName']));

  /// The name, or the email when there is no name.
  String get display => name ?? email ?? 'Buyer';
}

class OrderItem {
  final String title;
  final String? unit;
  final double quantity;
  final double unitPrice;
  final double lineTotal;
  const OrderItem({required this.title, this.unit, required this.quantity, required this.unitPrice, required this.lineTotal});

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        title: j['title']?.toString() ?? '',
        unit: _s(j['unit']),
        quantity: _d(j['quantity']),
        unitPrice: _d(j['unitPrice']),
        lineTotal: _d(j['lineTotal']),
      );
}

class OrderHistoryEntry {
  final String status;
  final String? note;
  final DateTime? at;
  const OrderHistoryEntry({required this.status, this.note, this.at});

  factory OrderHistoryEntry.fromJson(Map<String, dynamic> j) =>
      OrderHistoryEntry(status: j['status']?.toString() ?? '', note: _s(j['note']), at: _t(j['at']));
}

class SellerBankAccount {
  final String bankName;
  final String? accountName;
  final String accountNumber;
  final String? branch;
  const SellerBankAccount({required this.bankName, this.accountName, required this.accountNumber, this.branch});

  factory SellerBankAccount.fromJson(Map<String, dynamic> j) => SellerBankAccount(
        bankName: j['bankName']?.toString() ?? '',
        accountName: _s(j['accountName']),
        accountNumber: j['accountNumber']?.toString() ?? '',
        branch: _s(j['branch']),
      );
}

class ProductOrder {
  final String id;
  final String orderNumber;
  final SellerSummary seller;
  final String status; // PLACED ACCEPTED PAID DISPATCHED DELIVERED COMPLETED REJECTED CANCELLED
  final String paymentMethod; // ONLINE BANK_TRANSFER ON_DELIVERY
  final String paymentStatus; // NONE PENDING SUBMITTED PAID FAILED
  final String currency;
  final double subtotal;
  final double vatAmount;
  final double feeTotal;
  final double total;
  final String? deliveryAddress;
  final String? deliveryRegion;
  final String? contactPhone;
  final String? notes;
  final String? sellerNote;
  final String? rejectReason;
  final String? cancelReason;
  final bool checkoutAvailable;
  final SellerBankAccount? bankAccount;
  final String? transferReference;
  final bool hasSlip;
  final List<OrderItem> items;
  final List<OrderHistoryEntry> history;

  /// What the signed-in buyer may do now, as the server says: cancel, pay, uploadSlip,
  /// confirmDelivery, requestReturn, openDispute, setRefundAccount.
  final List<String> actions;
  final String? refundStatus;
  final double? refundAmount;
  final DateTime? createdAt;

  // What the seller's side reads (`/seller/orders`); absent on the buyer's own orders.
  final BuyerSummary? buyer;
  final String? slipFileName;
  final String? paymentReference;
  final String? returnStatus; // REQUESTED APPROVED DECLINED RECEIVED
  final String? returnReason;
  final String? returnDecisionNote;
  final String? disputeStatus; // OPEN RESOLVED
  final String? disputeReason;
  final String? disputeResolution;

  const ProductOrder({
    required this.id,
    required this.orderNumber,
    required this.seller,
    this.status = 'PLACED',
    this.paymentMethod = 'ON_DELIVERY',
    this.paymentStatus = 'NONE',
    this.currency = 'ETB',
    this.subtotal = 0,
    this.vatAmount = 0,
    this.feeTotal = 0,
    this.total = 0,
    this.deliveryAddress,
    this.deliveryRegion,
    this.contactPhone,
    this.notes,
    this.sellerNote,
    this.rejectReason,
    this.cancelReason,
    this.checkoutAvailable = false,
    this.bankAccount,
    this.transferReference,
    this.hasSlip = false,
    this.items = const [],
    this.history = const [],
    this.actions = const [],
    this.refundStatus,
    this.refundAmount,
    this.createdAt,
    this.buyer,
    this.slipFileName,
    this.paymentReference,
    this.returnStatus,
    this.returnReason,
    this.returnDecisionNote,
    this.disputeStatus,
    this.disputeReason,
    this.disputeResolution,
  });

  factory ProductOrder.fromJson(Map<String, dynamic> j) => ProductOrder(
        id: j['id']?.toString() ?? '',
        orderNumber: j['orderNumber']?.toString() ?? '',
        seller: SellerSummary.fromJson(_m(j['seller'])),
        status: _s(j['status']) ?? 'PLACED',
        paymentMethod: _s(j['paymentMethod']) ?? 'ON_DELIVERY',
        paymentStatus: _s(j['paymentStatus']) ?? 'NONE',
        currency: _s(j['currency']) ?? 'ETB',
        subtotal: _d(j['subtotal']),
        vatAmount: _d(j['vatAmount']),
        feeTotal: _d(j['feeTotal']),
        total: _d(j['total']),
        deliveryAddress: _s(j['deliveryAddress']),
        deliveryRegion: _s(j['deliveryRegion']),
        contactPhone: _s(j['contactPhone']),
        notes: _s(j['notes']),
        sellerNote: _s(j['sellerNote']),
        rejectReason: _s(j['rejectReason']),
        cancelReason: _s(j['cancelReason']),
        checkoutAvailable: j['checkoutAvailable'] == true,
        bankAccount: j['bankAccount'] is Map ? SellerBankAccount.fromJson(_m(j['bankAccount'])) : null,
        transferReference: _s(j['transferReference']),
        hasSlip: j['hasSlip'] == true,
        items: _l(j['items']).map(OrderItem.fromJson).toList(),
        history: _l(j['history']).map(OrderHistoryEntry.fromJson).toList(),
        actions: j['actions'] is List ? (j['actions'] as List).map((e) => e.toString()).toList() : const [],
        refundStatus: _s(j['refundStatus']),
        refundAmount: _dn(j['refundAmount']),
        createdAt: _t(j['createdAt']),
        buyer: j['buyer'] is Map ? BuyerSummary.fromJson(_m(j['buyer'])) : null,
        slipFileName: _s(j['slipFileName']),
        paymentReference: _s(j['paymentReference']),
        returnStatus: _s(j['returnStatus']),
        returnReason: _s(j['returnReason']),
        returnDecisionNote: _s(j['returnDecisionNote']),
        disputeStatus: _s(j['disputeStatus']),
        disputeReason: _s(j['disputeReason']),
        disputeResolution: _s(j['disputeResolution']),
      );

  bool can(String action) => actions.contains(action);
  String get statusLabel => orderStatusLabel(status);
  String get title => items.isEmpty ? orderNumber : (items.length == 1 ? items.first.title : '${items.first.title} +${items.length - 1}');

  String get paymentStatusLabel {
    switch (paymentStatus) {
      case 'PAID':
        return 'Paid';
      case 'SUBMITTED':
        return 'Receipt sent, waiting for confirmation';
      case 'PENDING':
        return 'Waiting for payment';
      case 'FAILED':
        return 'Payment failed';
      default:
        return paymentMethod == 'ON_DELIVERY' ? 'Paid on delivery' : 'Not paid yet';
    }
  }
}

String orderStatusLabel(String status) {
  const labels = {
    'PLACED': 'Placed',
    'ACCEPTED': 'Accepted',
    'PAID': 'Paid',
    'DISPATCHED': 'On the way',
    'DELIVERED': 'Delivered',
    'COMPLETED': 'Completed',
    'REJECTED': 'Rejected',
    'CANCELLED': 'Cancelled',
    'OPEN': 'Waiting for a quote',
    'QUOTED': 'Quote received',
    'DECLINED': 'Declined',
    'EXPIRED': 'Expired',
  };
  return labels[status] ?? status;
}

/// A seller's answer to a quote request.
class Quote {
  final String id;
  final double unitPrice;
  final double quantity;
  final double total;
  final String currency;
  final bool vatInclusive;
  final int? leadTimeDays;
  final String? validUntil;
  final String? notes;
  final String status; // SENT ACCEPTED REJECTED WITHDRAWN EXPIRED
  final bool expired;
  final String? orderId;

  const Quote({
    required this.id,
    required this.unitPrice,
    required this.quantity,
    required this.total,
    this.currency = 'ETB',
    this.vatInclusive = true,
    this.leadTimeDays,
    this.validUntil,
    this.notes,
    this.status = 'SENT',
    this.expired = false,
    this.orderId,
  });

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
        id: j['id']?.toString() ?? '',
        unitPrice: _d(j['unitPrice']),
        quantity: _d(j['quantity']),
        total: _d(j['total']),
        currency: _s(j['currency']) ?? 'ETB',
        vatInclusive: j['vatInclusive'] != false,
        leadTimeDays: (j['leadTimeDays'] as num?)?.toInt(),
        validUntil: _s(j['validUntil']),
        notes: _s(j['notes']),
        status: _s(j['status']) ?? 'SENT',
        expired: j['expired'] == true,
        orderId: _s(j['orderId']),
      );

  /// Only a quote that was sent and has not run out can be accepted.
  bool get canAccept => status == 'SENT' && !expired;
}

class QuoteRequest {
  final String id;
  final String listingTitle;
  final String? listingSlug;
  final SellerSummary seller;
  final double? quantity;
  final String? unit;
  final String? message;
  final String? deliveryRegion;
  final String status; // OPEN QUOTED ACCEPTED DECLINED CANCELLED EXPIRED
  final String? declineReason;
  final List<Quote> quotes;
  final DateTime? createdAt;

  // What the seller's inbox reads (`/seller/quotes`).
  final BuyerSummary? buyer;
  final String? neededBy;
  final String? listingId;
  final double? listingUnitPrice;
  final String listingCurrency;
  final bool listingVatInclusive;

  const QuoteRequest({
    required this.id,
    required this.listingTitle,
    required this.seller,
    this.listingSlug,
    this.quantity,
    this.unit,
    this.message,
    this.deliveryRegion,
    this.status = 'OPEN',
    this.declineReason,
    this.quotes = const [],
    this.createdAt,
    this.buyer,
    this.neededBy,
    this.listingId,
    this.listingUnitPrice,
    this.listingCurrency = 'ETB',
    this.listingVatInclusive = true,
  });

  factory QuoteRequest.fromJson(Map<String, dynamic> j) {
    final listing = _m(j['listing']);
    return QuoteRequest(
      id: j['id']?.toString() ?? '',
      listingTitle: listing['title']?.toString() ?? '',
      listingSlug: _s(listing['slug']),
      seller: SellerSummary.fromJson(_m(j['seller'])),
      quantity: _dn(j['quantity']),
      unit: _s(j['unit']) ?? _s(listing['unit']),
      message: _s(j['message']),
      deliveryRegion: _s(j['deliveryRegion']),
      status: _s(j['status']) ?? 'OPEN',
      declineReason: _s(j['declineReason']),
      quotes: _l(j['quotes']).map(Quote.fromJson).toList(),
      createdAt: _t(j['createdAt']),
      buyer: j['buyer'] is Map ? BuyerSummary.fromJson(_m(j['buyer'])) : null,
      neededBy: _s(j['neededBy']),
      listingId: _s(listing['id']),
      listingUnitPrice: _dn(listing['unitPrice']),
      listingCurrency: _s(listing['currency']) ?? 'ETB',
      listingVatInclusive: listing['vatInclusive'] != false,
    );
  }

  /// A request can be withdrawn while the seller has not been taken up on a quote.
  bool get canCancel => status == 'OPEN' || status == 'QUOTED';
}

/// Fixed-price products in stock can be ordered directly; everything else goes through a quote.
bool canOrderNow(MarketListing l) =>
    l.isProduct && (l.priceModel == 'FIXED' || l.priceModel == 'PER_UNIT') && l.unitPrice != null && (l.stockQty == null || l.stockQty! > 0);

/// What the order form shows before the server prices the order: goods, plus 15% VAT when the
/// listed price does not include it.
double orderEstimate(MarketListing l, double quantity) {
  final goods = (l.unitPrice ?? 0) * quantity;
  return l.vatInclusive ? goods : goods * 1.15;
}
