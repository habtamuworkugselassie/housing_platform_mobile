/// Side-by-side comparison and price history of marketplace listings, as
/// `/market/listings/compare` and `/market/listings/{id}/price-history` return them.
library;

import 'package:housing_platform_mobile/core/utils/server_time.dart';
import '../i18n/i18n.dart';
import 'market_model.dart';

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
double? _num(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// How many listings can be compared at once, as on the web.
const compareLimit = 4;

/// One specification of a category, e.g. "Bag weight" in kg.
class CompareAttribute {
  final String key;
  final String label;
  final String type; // NUMBER TEXT ENUM BOOLEAN
  final String? unit;
  final bool comparable;
  const CompareAttribute({required this.key, required this.label, this.type = 'TEXT', this.unit, this.comparable = true});

  factory CompareAttribute.fromJson(Map<String, dynamic> j) => CompareAttribute(
        key: j['key']?.toString() ?? '',
        label: _str(j['labelEn']) ?? j['key']?.toString() ?? '',
        type: _str(j['type']) ?? 'TEXT',
        unit: _str(j['unit']),
        comparable: j['comparable'] == true,
      );

  /// A listing's value for this specification; "—" when it has none.
  String valueOf(MarketListing listing) {
    final v = listing.attributes[key];
    if (v == null || v.toString().isEmpty) return '—';
    if (type == 'BOOLEAN') return v.toString() == 'true' ? 'Yes' : 'No';
    final text = v is num && v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
    return unit == null ? text : '$text $unit';
  }
}

class CompareResult {
  final String categoryName;
  final String kind; // PRODUCT | SERVICE
  final List<CompareAttribute> attributes;
  final List<MarketListing> listings;

  /// Price per base unit with VAT, by listing id; absent when the price is on request.
  final Map<String, double> normalisedPrice;

  /// The listing id with the best value for "price", "leadTime", "rating" and each numeric
  /// specification key.
  final Map<String, String> best;

  const CompareResult({
    required this.categoryName,
    this.kind = 'PRODUCT',
    this.attributes = const [],
    this.listings = const [],
    this.normalisedPrice = const {},
    this.best = const {},
  });

  factory CompareResult.fromJson(Map<String, dynamic> j) {
    final category = _map(j['category']);
    final prices = <String, double>{};
    _map(j['normalisedPrice']).forEach((id, value) {
      final price = _num(value);
      if (price != null) prices[id] = price;
    });
    learnAmharic(_str(category['nameEn']), _str(category['nameAm']));
    return CompareResult(
      categoryName: _str(category['nameEn']) ?? '',
      kind: _str(category['kind']) ?? 'PRODUCT',
      attributes: (category['attributes'] as List? ?? const []).map((e) => CompareAttribute.fromJson(_map(e))).toList(),
      listings: (j['listings'] as List? ?? const []).map((e) => MarketListing.fromJson(_map(e))).toList(),
      normalisedPrice: prices,
      best: {
        for (final e in _map(j['best']).entries)
          if (e.value != null) e.key: e.value.toString(),
      },
    );
  }

  bool get isProduct => kind == 'PRODUCT';
  List<CompareAttribute> get comparable => attributes.where((a) => a.comparable).toList();
  bool isBest(String key, MarketListing listing) => best[key] == listing.id;

  /// "ETB 1,380", or "Price on request".
  String priceOf(MarketListing listing) {
    final price = normalisedPrice[listing.id];
    return price == null ? 'Price on request' : '${listing.currency} ${marketMoney(price.roundToDouble())}';
  }
}

/// A listing's price at one moment.
class PricePoint {
  final DateTime recordedAt;
  final double value;
  final String currency;
  const PricePoint({required this.recordedAt, required this.value, this.currency = 'ETB'});

  /// Null when the record has no date or no price (a price on request).
  static PricePoint? fromJson(Map<String, dynamic> j) {
    final at = serverTime(j['recordedAt']);
    final value = _num(j['unitPrice']) ?? _num(j['priceFrom']);
    if (at == null || value == null) return null;
    return PricePoint(recordedAt: at, value: value, currency: _str(j['currency']) ?? 'ETB');
  }
}

/// The points that can be drawn, oldest first.
List<PricePoint> priceSeries(dynamic data) {
  final points = <PricePoint>[
    if (data is List)
      for (final e in data)
        if (PricePoint.fromJson(_map(e)) case final p?) p,
  ];
  points.sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
  return points;
}
