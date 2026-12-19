import '../models/compare_model.dart';
import '../network/api_client.dart';

/// Comparing listings and reading a listing's price history. Both are public.
class CompareService {
  final ApiClient _api;
  CompareService(this._api);

  /// Two to four listings of one category, side by side.
  Future<CompareResult> compare(List<String> ids) async {
    final data = (await _api.getContent('/market/listings/compare', queryParameters: {'ids': ids.join(',')})).data;
    return CompareResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// A listing's recorded prices, oldest first. Records without a price are left out.
  Future<List<PricePoint>> priceHistory(String listingId) async =>
      priceSeries((await _api.getContent('/market/listings/$listingId/price-history')).data);
}
