import '../network/api_client.dart';
import '../models/building_model.dart';
import '../models/property_model.dart';
import '../models/page_model.dart';
import '../models/review_model.dart';

class PropertyService {
  final ApiClient _apiClient;

  PropertyService(this._apiClient);

  Future<PagedResponse<PropertyModel>> getProperties({
    int page = 0,
    int size = 20,
    String? status,
    String? city,
    String? type,
    double? minPrice,
    double? maxPrice,
    int? bedrooms,
    int? bathrooms,
  }) async {
    final Map<String, dynamic> queryParams = {
      'page': page,
      'size': size,
    };
    if (status != null && status.isNotEmpty) queryParams['status'] = status;
    if (city != null && city.isNotEmpty) queryParams['city'] = city;
    if (type != null && type.isNotEmpty) queryParams['type'] = type;
    if (minPrice != null) queryParams['minPrice'] = minPrice;
    if (maxPrice != null) queryParams['maxPrice'] = maxPrice;
    if (bedrooms != null) queryParams['bedrooms'] = bedrooms;
    if (bathrooms != null) queryParams['bathrooms'] = bathrooms;

    final response = await _apiClient.get(
      '/properties',
      queryParameters: queryParams,
    );

    return PagedResponse<PropertyModel>.fromJson(
      response.data,
      (json) => PropertyModel.fromJson(json),
    );
  }

  Future<PropertyModel> getPropertyById(String id) async {
    final response = await _apiClient.get('/properties/$id');
    return PropertyModel.fromJson(response.data);
  }

  /// Public: list available properties for an organization (marketplace).
  Future<List<PropertyModel>> getPropertiesByOrganization(
      String organizationId) async {
    final response =
        await _apiClient.get('/properties/organization/$organizationId/list');
    final list = response.data;
    if (list is! List) return [];
    return list
        .map((e) => PropertyModel.fromJson(e is Map<String, dynamic>
            ? e
            : Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<PropertyModel>> searchProperties({
    String? companyName,
    String? city,
    String? state,
    String? country,
    String? title,
    int limit = 50,
    double? minPrice,
    double? maxPrice,
    int? bedrooms,
    int? bathrooms,
  }) async {
    final Map<String, dynamic> queryParams = {'limit': limit};
    if (companyName != null && companyName.isNotEmpty) {
      queryParams['companyName'] = companyName;
    }
    if (city != null && city.isNotEmpty) queryParams['city'] = city;
    if (state != null && state.isNotEmpty) queryParams['state'] = state;
    if (country != null && country.isNotEmpty) queryParams['country'] = country;
    if (title != null && title.isNotEmpty) queryParams['title'] = title;
    if (minPrice != null) queryParams['minPrice'] = minPrice;
    if (maxPrice != null) queryParams['maxPrice'] = maxPrice;
    if (bedrooms != null) queryParams['bedrooms'] = bedrooms;
    if (bathrooms != null) queryParams['bathrooms'] = bathrooms;

    final response = await _apiClient.get(
      '/properties/search',
      queryParameters: queryParams,
    );

    final rawList = response.data as List<dynamic>? ?? [];
    return rawList.map((e) => PropertyModel.fromJson(e)).toList();
  }

  Future<List<ReviewModel>> getReviews(String propertyId) async {
    final response = await _apiClient.get('/properties/$propertyId/reviews');
    final list = response.data;
    if (list is! List) return [];
    return list
        .map((e) => ReviewModel.fromJson(e is Map<String, dynamic>
            ? e
            : Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> submitReview(
    String propertyId,
    int rating,
    String comment, {
    String? userId,
  }) async {
    final data = <String, dynamic>{
      'rating': rating,
      'comment': comment,
    };
    if (userId != null && userId.trim().isNotEmpty) {
      data['userId'] = userId.trim();
    }

    await _apiClient.post(
      '/properties/$propertyId/reviews',
      data: data,
    );
  }

  static Map<String, dynamic> _json(dynamic e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map);

  static List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) from) =>
      data is List ? data.map((e) => from(_json(e))).toList() : <T>[];

  /// Banks' loans offered on this property. Public.
  Future<List<FinancingOffer>> getFinancingOffers(String propertyId) async =>
      _list((await _apiClient.get('/properties/$propertyId/financing-offers')).data, FinancingOffer.fromJson);

  /// Public: a company's buildings.
  Future<List<BuildingModel>> getBuildingsByOrganization(String organizationId) async =>
      _list((await _apiClient.get('/buildings/organization/$organizationId/list')).data, BuildingModel.fromJson);

  Future<BuildingModel> getBuilding(String id) async =>
      BuildingModel.fromJson(_json((await _apiClient.get('/buildings/$id')).data));

  Future<List<PropertyModel>> getBuildingUnits(String buildingId) async =>
      _list((await _apiClient.get('/buildings/$buildingId/units')).data, PropertyModel.fromJson);

  Future<List<FinancingOffer>> getBuildingFinancingOffers(String buildingId) async =>
      _list((await _apiClient.get('/buildings/$buildingId/financing-offers')).data, FinancingOffer.fromJson);
}
