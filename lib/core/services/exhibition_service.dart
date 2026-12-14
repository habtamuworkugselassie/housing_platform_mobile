import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/expo_model.dart';
import '../network/api_client.dart';

class ExhibitionService {
  final ApiClient _apiClient;

  ExhibitionService(this._apiClient);

  /// GET /sponsorships/active — active tiers for exhibitor package selection.
  Future<List<Map<String, dynamic>>> getActiveSponsorshipPackages() async {
    final res = await _apiClient.get('/sponsorships/active');
    final data = res.data;
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// POST /api/v1/exhibition/interest - register exhibition interest (exhibitor or visitor).
  Future<void> registerInterest({
    required String email,
    String? phoneNumber,
    required String organizationType,
    required String interestType,
    String? sponsorshipId,
    String? company,
    String? message,
  }) async {
    await _apiClient.post(
      '/exhibition/interest',
      data: {
        'email': email,
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty) 'phoneNumber': phoneNumber.trim(),
        'organizationType': organizationType,
        'interestType': interestType,
        if (interestType == 'exhibitor' &&
            sponsorshipId != null &&
            sponsorshipId.trim().isNotEmpty)
          'sponsorshipId': sponsorshipId.trim(),
        if (company != null && company.trim().isNotEmpty) 'company': company.trim(),
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      },
    );
  }

  /// Confirmed exhibitors and sponsors with their booths. Public.
  Future<List<ExhibitorCard>> getExhibitors() async {
    final data = (await _apiClient.get('/sponsorship-reservations/exhibitors')).data;
    if (data is! List) return [];
    return data.whereType<Map>().map((e) => ExhibitorCard.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Free visitor registration. An email that is already registered gets its existing badge back.
  Future<VisitorBadge> registerVisitor({
    required String fullName,
    required String email,
    String? phone,
    String? organization,
    required String visitorType,
    String? interests,
  }) async {
    final res = await _apiClient.post('/visitors/register', data: {
      'fullName': fullName.trim(),
      'email': email.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (organization != null && organization.trim().isNotEmpty) 'organization': organization.trim(),
      'visitorType': visitorType,
      if (interests != null && interests.trim().isNotEmpty) 'interests': interests.trim(),
      'locale': 'en',
      'source': 'app',
    });
    return VisitorBadge.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<VisitorBadge> getBadge(String code) async {
    final res = await _apiClient.get('/visitors/${Uri.encodeComponent(code)}');
    return VisitorBadge.fromJson(Map<String, dynamic>.from(res.data as Map));
  }
}

/// Remembers this phone's visitor badge code, so the badge opens again without registering.
class VisitorBadgeStore {
  static const _key = 'visitor_badge_code';
  final FlutterSecureStorage _storage;
  VisitorBadgeStore(this._storage);

  Future<String?> read() async {
    try {
      final code = await _storage.read(key: _key);
      return code == null || code.isEmpty ? null : code;
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String code) async {
    try {
      await _storage.write(key: _key, value: code);
    } catch (_) {
      // The badge is still shown now; it just will not be remembered.
    }
  }
}
