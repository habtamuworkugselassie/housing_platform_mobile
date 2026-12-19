import '../models/market_model.dart';
import '../models/page_model.dart';
import '../network/api_client.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);

/// The public marketplace: products, services and tenders (`/market/*`), and the enquiry form
/// every public page shares (`/enquiries`).
class MarketService {
  final ApiClient _api;
  MarketService(this._api);

  Future<List<MarketCategory>> categories() async {
    final data = (await _api.getContent('/market/categories')).data;
    return data is List ? data.map((e) => MarketCategory.fromJson(_json(e))).toList() : const [];
  }

  /// [kind] is PRODUCT or SERVICE; [sort] is relevance, priceAsc, priceDesc, rating or newest.
  Future<PagedResponse<MarketListing>> listings({
    required String kind,
    String? category,
    String? query,
    bool verifiedOnly = false,
    bool inStockOnly = false,
    String sort = 'relevance',
    int page = 0,
    int size = 20,
  }) async {
    final response = await _api.getContent('/market/listings', queryParameters: {
      'kind': kind,
      if (category != null && category.isNotEmpty) 'category': category,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (verifiedOnly) 'verified': true,
      if (inStockOnly) 'inStock': true,
      'sort': sort,
      'page': page,
      'size': size,
    });
    return _page(response.data, MarketListing.fromJson, page);
  }

  Future<MarketListing> listing(String slug) async =>
      MarketListing.fromJson(_json((await _api.getContent('/market/listings/${Uri.encodeComponent(slug)}')).data));

  Future<List<MarketListing>> listingsOf(String organizationId) async {
    final data = (await _api.getContent('/market/organizations/$organizationId/listings')).data;
    return data is List ? data.map((e) => MarketListing.fromJson(_json(e))).toList() : const [];
  }

  /// [status] is OPEN, UNDER_EVALUATION or AWARDED; null lists every public tender.
  Future<PagedResponse<Tender>> tenders({String? query, String? status, String? organizationId, int page = 0, int size = 18}) async {
    final response = await _api.getContent('/market/tenders', queryParameters: {
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (status != null) 'status': status,
      if (organizationId != null) 'organizationId': organizationId,
      'page': page,
      'size': size,
    });
    return _page(response.data, Tender.fromJson, page);
  }

  Future<Tender> tender(String reference) async =>
      Tender.fromJson(_json((await _api.getContent('/market/tenders/${Uri.encodeComponent(reference)}')).data));

  /// The counts on the Marketplace tiles. A count that cannot be read is left at zero.
  Future<MarketSummary> summary() async {
    var products = 0, services = 0, open = 0;
    try {
      final m = _json((await _api.getContent('/market/summary')).data);
      products = (m['products'] as num?)?.toInt() ?? 0;
      services = (m['services'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    try {
      open = (_json((await _api.getContent('/market/tenders/summary')).data)['open'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    return MarketSummary(products: products, services: services, openTenders: open);
  }

  /// A visitor's question about a listing, a property or a company. No account is needed.
  Future<void> sendEnquiry({
    String? listingId,
    String? propertyId,
    String? organizationId,
    required String name,
    required String email,
    String? phoneNumber,
    required String message,
  }) async {
    await _api.post('/enquiries', data: {
      if (listingId != null) 'listingId': listingId,
      if (propertyId != null) 'propertyId': propertyId,
      if (organizationId != null) 'organizationId': organizationId,
      'name': name,
      'email': email,
      if (phoneNumber != null && phoneNumber.isNotEmpty) 'phoneNumber': phoneNumber,
      'message': message,
      'locale': 'en',
    });
  }

  /// The API answers with a Spring page; `last` is derived so a missing field never ends paging early.
  PagedResponse<T> _page<T>(dynamic data, T Function(Map<String, dynamic>) fromItem, int page) {
    final json = _json(data);
    final parsed = PagedResponse<T>.fromJson(json, fromItem);
    final last = json['last'] is bool ? json['last'] as bool : page + 1 >= parsed.totalPages;
    return PagedResponse<T>(
      content: parsed.content,
      totalElements: parsed.totalElements,
      totalPages: parsed.totalPages,
      number: parsed.number,
      size: parsed.size,
      last: last,
    );
  }
}
