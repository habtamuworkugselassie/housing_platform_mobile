import 'package:housing_platform_mobile/core/models/compare_model.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/models/organization_model.dart';
import 'package:housing_platform_mobile/core/models/page_model.dart';
import 'package:housing_platform_mobile/core/models/sponsored_organization_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/services/compare_service.dart';
import 'package:housing_platform_mobile/core/services/market_service.dart';
import 'package:housing_platform_mobile/core/services/organization_service.dart';
import 'package:housing_platform_mobile/core/services/sponsorship_service.dart';

const seller = SellerSummary(id: 'org-1', name: 'Abay Cement PLC', type: 'SUPPLIER', city: 'Addis Ababa', verified: true);

MarketListing aListing(String slug, String title, {String kind = 'PRODUCT', double? price, bool verified = true}) => MarketListing(
      id: 'id-$slug',
      slug: slug,
      kind: kind,
      categoryName: 'Cement',
      title: title,
      priceModel: price == null ? 'ON_REQUEST' : 'PER_UNIT',
      unitPrice: price,
      unit: 'bag',
      seller: verified ? seller : const SellerSummary(id: 'org-2', name: 'New Trader'),
    );

Tender aTender(String reference, String title, {String status = 'OPEN'}) => Tender(
      id: 'id-$reference',
      reference: reference,
      developer: const SellerSummary(id: 'org-9', name: 'Sunrise Homes', verified: true),
      categoryName: 'Finishing works',
      title: title,
      status: status,
      region: 'Addis Ababa',
      acceptingBids: status == 'OPEN',
    );

PagedResponse<T> pageOf<T>(List<T> items, {bool last = true}) =>
    PagedResponse<T>(content: items, totalElements: items.length, totalPages: last ? 1 : 2, number: 0, size: 20, last: last);

/// Answers from memory and records what was asked.
class FakeMarketService extends MarketService {
  FakeMarketService() : super(ApiClient());

  List<MarketListing> products = [aListing('cement-a', 'OPC cement 42.5N', price: 1200), aListing('rebar-b', 'Rebar 12mm')];
  List<MarketListing> services = [aListing('tiling', 'Floor tiling', kind: 'SERVICE')];
  List<Tender> allTenders = [aTender('TND-1', 'Finishing works, Block A'), aTender('TND-2', 'Lift supply', status: 'AWARDED')];
  bool fail = false;
  Object? enquiryFailure;
  final List<Map<String, dynamic>> listingCalls = [];
  final List<Map<String, dynamic>> tenderCalls = [];
  final List<Map<String, dynamic>> enquiries = [];

  @override
  Future<List<MarketCategory>> categories() async => const [
        MarketCategory(id: 'g1', slug: 'materials', name: 'Construction materials', kind: 'PRODUCT', children: [
          MarketCategory(id: 'c1', slug: 'materials-cement', name: 'Cement', kind: 'PRODUCT', publishedCount: 3),
          MarketCategory(id: 'c2', slug: 'materials-steel', name: 'Steel', kind: 'PRODUCT', publishedCount: 1),
          MarketCategory(id: 'c3', slug: 'materials-glass', name: 'Glass', kind: 'PRODUCT'),
        ]),
        MarketCategory(id: 'g2', slug: 'construction-services', name: 'Construction services', kind: 'SERVICE', children: [
          MarketCategory(id: 'c4', slug: 'services-finishing', name: 'Finishing works', kind: 'SERVICE', publishedCount: 2),
        ]),
      ];

  @override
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
    listingCalls.add({'kind': kind, 'category': category, 'q': query, 'verified': verifiedOnly, 'sort': sort, 'page': page});
    if (fail) throw Exception('offline');
    var items = kind == 'PRODUCT' ? products : services;
    if (verifiedOnly) items = items.where((l) => l.seller.verified).toList();
    return pageOf(items);
  }

  @override
  Future<MarketListing> listing(String slug) async => [...products, ...services].firstWhere((l) => l.slug == slug);

  @override
  Future<List<MarketListing>> listingsOf(String organizationId) async => [...products, ...services];

  @override
  Future<PagedResponse<Tender>> tenders({String? query, String? status, String? organizationId, int page = 0, int size = 18}) async {
    tenderCalls.add({'q': query, 'status': status, 'page': page});
    if (fail) throw Exception('offline');
    return pageOf(allTenders.where((t) => status == null || t.status == status).toList());
  }

  @override
  Future<Tender> tender(String reference) async => allTenders.firstWhere((t) => t.reference == reference);

  @override
  Future<MarketSummary> summary() async => const MarketSummary(products: 16, services: 9, openTenders: 3);

  @override
  Future<void> sendEnquiry({
    String? listingId,
    String? propertyId,
    String? organizationId,
    required String name,
    required String email,
    String? phoneNumber,
    required String message,
  }) async {
    if (enquiryFailure != null) throw enquiryFailure!;
    enquiries.add({'listingId': listingId, 'propertyId': propertyId, 'organizationId': organizationId, 'name': name, 'email': email, 'message': message});
  }
}

class FakeOrganizationService extends OrganizationService {
  FakeOrganizationService() : super(ApiClient());
  final List<String> askedTypes = [];

  @override
  Future<List<SupplierSubcategoryRef>> getSupplierSubcategoriesPublic() async => const [];

  @override
  Future<List<OrganizationModel>> getMarketplaceOrganizations(String type, {String? subcategoryId}) async {
    askedTypes.add(type);
    return [
      OrganizationModel.fromJson({'id': 'o1', 'name': 'Awash Bank', 'type': type, 'city': 'Addis Ababa', 'verified': true}),
      OrganizationModel.fromJson({'id': 'o2', 'name': 'Dashen Bank', 'type': type, 'city': 'Bahir Dar'}),
    ];
  }
}

class FakeSponsorshipService extends SponsorshipService {
  FakeSponsorshipService() : super(ApiClient());

  @override
  Future<List<SponsoredOrganizationModel>> getSponsoredOrganizations() async => List.generate(
      10, (i) => SponsoredOrganizationModel(id: 's$i', name: 'Sponsor $i', sponsorshipType: i == 0 ? 'EXCLUSIVE' : 'GOLD'));

  @override
  Future<List<SponsoredOrganizationModel>> getExclusiveOrganizations() async => const [];

  @override
  Future<List<SponsoredOrganizationModel>> getSplashOrganizations() async => const [];
}

/// Compares from memory and records what was asked.
class FakeCompareService extends CompareService {
  FakeCompareService() : super(ApiClient());

  CompareResult? result;
  Object? failure;
  List<PricePoint> prices = const [];
  final List<List<String>> compared = [];
  final List<String> priceCalls = [];

  @override
  Future<CompareResult> compare(List<String> ids) async {
    compared.add([...ids]);
    if (failure != null) throw failure!;
    final r = result!;
    return CompareResult(
      categoryName: r.categoryName,
      kind: r.kind,
      attributes: r.attributes,
      listings: r.listings.where((l) => ids.contains(l.id)).toList(),
      normalisedPrice: r.normalisedPrice,
      best: r.best,
    );
  }

  @override
  Future<List<PricePoint>> priceHistory(String listingId) async {
    priceCalls.add(listingId);
    if (failure != null) throw failure!;
    return prices;
  }
}
