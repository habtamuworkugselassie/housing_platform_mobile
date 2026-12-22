/// Product orders and quote requests, as `/market/orders` and `/market/quotes` return them.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';
import 'market_model.dart';

double _d(dynamic v) => v is num ? v.toDouble() : 0;
double? _dn(dynamic v) => v is num ? v.toDouble() : null;
String? _s(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

DateTime? _t(dynamic v) => serverTime(v);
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

  /// The seller's own account, for a transfer sent straight to them.
  final SellerBankAccount? sellerBankAccount;

  /// For a transfer already reported: whose account it was sent to ('SELLER' or 'PLATFORM').
  final String? paidTo;
  final String? transferReference;
  final bool hasSlip;
  final List<OrderItem> items;
  final List<OrderHistoryEntry> history;

  /// What the signed-in buyer may do now, as the server says: cancel, pay, uploadSlip,
  /// confirmDelivery, requestReturn, openDispute, setRefundAccount.
  final List<String> actions;
  final String? cancelledBy; // BUYER SELLER ADMIN SYSTEM
  final String? refundStatus; // NONE PENDING REFUNDED
  final double? refundAmount;
  final double? retainedAmount;
  final String? refundReference;
  final String? refundAccount;

  /// The seller's return policy as it applies to this order.
  final bool? returnPermitted;
  final int? returnWindowDays;
  final DateTime? returnWindowEndsAt;
  final String? returnStatus; // REQUESTED APPROVED DECLINED RECEIVED
  final String? returnReason;
  final String? returnDecisionNote;
  final String? disputeStatus; // OPEN RESOLVED
  final String? disputeReason;
  final String? disputeOpenedBy; // BUYER SELLER ADMIN
  final String? disputeResolution;
  final DateTime? createdAt;

  // What the seller's side reads (`/seller/orders`); absent on the buyer's own orders.
  final BuyerSummary? buyer;
  final String? slipFileName;
  final String? paymentReference;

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
    this.sellerBankAccount,
    this.paidTo,
    this.transferReference,
    this.hasSlip = false,
    this.items = const [],
    this.history = const [],
    this.actions = const [],
    this.cancelledBy,
    this.refundStatus,
    this.refundAmount,
    this.retainedAmount,
    this.refundReference,
    this.refundAccount,
    this.returnPermitted,
    this.returnWindowDays,
    this.returnWindowEndsAt,
    this.returnStatus,
    this.returnReason,
    this.returnDecisionNote,
    this.disputeStatus,
    this.disputeReason,
    this.disputeOpenedBy,
    this.disputeResolution,
    this.createdAt,
    this.buyer,
    this.slipFileName,
    this.paymentReference,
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
        sellerBankAccount: j['sellerBankAccount'] is Map ? SellerBankAccount.fromJson(_m(j['sellerBankAccount'])) : null,
        paidTo: _s(j['paidTo']),
        transferReference: _s(j['transferReference']),
        hasSlip: j['hasSlip'] == true,
        items: _l(j['items']).map(OrderItem.fromJson).toList(),
        history: _l(j['history']).map(OrderHistoryEntry.fromJson).toList(),
        actions: j['actions'] is List ? (j['actions'] as List).map((e) => e.toString()).toList() : const [],
        cancelledBy: _s(j['cancelledBy']),
        refundStatus: _s(j['refundStatus']),
        refundAmount: _dn(j['refundAmount']),
        retainedAmount: _dn(j['retainedAmount']),
        refundReference: _s(j['refundReference']),
        refundAccount: _s(j['refundAccount']),
        returnPermitted: j['returnPermitted'] is bool ? j['returnPermitted'] as bool : null,
        returnWindowDays: (j['returnWindowDays'] as num?)?.toInt(),
        returnWindowEndsAt: _t(j['returnWindowEndsAt']),
        returnStatus: _s(j['returnStatus']),
        returnReason: _s(j['returnReason']),
        returnDecisionNote: _s(j['returnDecisionNote']),
        disputeStatus: _s(j['disputeStatus']),
        disputeReason: _s(j['disputeReason']),
        disputeOpenedBy: _s(j['disputeOpenedBy']),
        disputeResolution: _s(j['disputeResolution']),
        createdAt: _t(j['createdAt']),
        buyer: j['buyer'] is Map ? BuyerSummary.fromJson(_m(j['buyer'])) : null,
        slipFileName: _s(j['slipFileName']),
        paymentReference: _s(j['paymentReference']),
      );

  bool can(String action) => actions.contains(action);
  bool get delivered => status == 'DELIVERED' || status == 'COMPLETED';

  /// PENDING (owed), REFUNDED (sent) or FORFEITED (paid and, under the terms, not returned);
  /// null when no money is involved.
  String? get refundState {
    if (refundStatus == 'PENDING' || refundStatus == 'REFUNDED') return refundStatus;
    if (status == 'CANCELLED' && (retainedAmount ?? 0) > 0) return 'FORFEITED';
    return null;
  }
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

/// What cancelling an order now would refund, as `/market/orders/{id}/cancellation-preview`
/// works it out. Asking changes nothing.
class CancellationOutcome {
  final double paid;
  final double refundAmount;
  final double retainedAmount;
  final double refundPercent;
  final String basis; // NOTHING_PAID BEFORE_ACCEPTANCE COOLING_OFF AFTER_COOLING_OFF SELLER_CANCELLED
  final DateTime? coolingOffEndsAt;
  const CancellationOutcome({
    this.paid = 0,
    this.refundAmount = 0,
    this.retainedAmount = 0,
    this.refundPercent = 100,
    this.basis = 'NOTHING_PAID',
    this.coolingOffEndsAt,
  });

  factory CancellationOutcome.fromJson(Map<String, dynamic> j) => CancellationOutcome(
        paid: _d(j['paid']),
        refundAmount: _d(j['refundAmount']),
        retainedAmount: _d(j['retainedAmount']),
        refundPercent: _dn(j['refundPercent']) ?? 100,
        basis: _s(j['basis']) ?? 'NOTHING_PAID',
        coolingOffEndsAt: _t(j['coolingOffEndsAt']),
      );

  bool get keepsSomething => retainedAmount > 0;

  /// Why this much comes back, in the words the web uses.
  String get explanation {
    switch (basis) {
      case 'BEFORE_ACCEPTANCE':
        return 'The seller has not accepted yet, so everything you paid is refunded.';
      case 'COOLING_OFF':
        return 'You are within the cooling-off period${coolingOffEndsAt == null ? '' : ' (until ${orderDay(coolingOffEndsAt!)})'}, so everything you paid is refunded.';
      case 'AFTER_COOLING_OFF':
        final percent = refundPercent == refundPercent.roundToDouble() ? refundPercent.toStringAsFixed(0) : refundPercent.toString();
        return "The seller has accepted and the cooling-off period is over. Under this order's terms $percent% of what you paid is refunded.";
      case 'SELLER_CANCELLED':
        return 'Everything you paid is refunded.';
      default:
        return 'You have not paid anything on this order, so there is nothing to refund.';
    }
  }
}

/// "14 Dec 2026".
String orderDay(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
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
