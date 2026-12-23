import '../network/api_client.dart';
import '../models/sponsored_organization_model.dart';

class SponsorshipService {
  final ApiClient _apiClient;

  SponsorshipService(this._apiClient);

  /// Exclusive sponsors only (for splash and hero). Public endpoint.
  Future<List<SponsoredOrganizationModel>> getExclusiveOrganizations() async {
    final response = await _apiClient.getContent('/sponsorships/exclusive-organizations');
    final list = response.data;
    if (list is! List) return [];
    return list
        .map((e) => SponsoredOrganizationModel.fromJson(
            e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// The sponsors whose logo is on the opening screen. The server chooses the levels (Exclusive
  /// and Platinum/Premium), the highest first; a server that does not have the address yet is
  /// asked for the Exclusive sponsors, as the screen showed before.
  Future<List<SponsoredOrganizationModel>> getSplashOrganizations() async {
    try {
      final list = (await _apiClient.getContent('/sponsorships/splash-organizations')).data;
      if (list is! List) return [];
      return list.map((e) => SponsoredOrganizationModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return getExclusiveOrganizations();
    }
  }

  /// All sponsored organizations (for partners list). Public endpoint.
  Future<List<SponsoredOrganizationModel>> getSponsoredOrganizations() async {
    final response = await _apiClient.getContent('/sponsorships/sponsored-organizations');
    final list = response.data;
    if (list is! List) return [];
    return list
        .map((e) => SponsoredOrganizationModel.fromJson(
            e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
