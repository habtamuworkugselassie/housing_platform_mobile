import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/reservation_model.dart';
import '../network/api_client.dart';
import '../network/api_exceptions.dart';

/// Thrown by [ReservationService.reserve] when the organization already holds an open
/// reservation: the form offers to update that one instead of creating a second.
class ExistingReservationException extends ApiException {
  final ExistingReservation existing;
  const ExistingReservationException(this.existing, String message) : super(message, statusCode: 409);
}

/// Reserving a sponsorship package and its booths, the reservation's status, and paying for it.
/// All public: the reference together with the contact email identifies the sponsor.
class ReservationService {
  final ApiClient _api;
  ReservationService(this._api);

  static const _base = '/sponsorship-reservations';
  static Map<String, dynamic> _json(dynamic data) => Map<String, dynamic>.from(data as Map);

  /// Active packages, dearest first as on the website.
  Future<List<SponsorshipPackage>> packages() async {
    final data = (await _api.get('/sponsorships/active')).data;
    if (data is! List) return [];
    return data.whereType<Map>().map((e) => SponsorshipPackage.fromJson(Map<String, dynamic>.from(e))).toList()
      ..sort((a, b) => b.basePrice.compareTo(a.basePrice));
  }

  /// The hall plan: every booth with its status.
  Future<BoothMapData> boothMap() async => BoothMapData.fromJson(_json((await _api.get('$_base/booths')).data));

  /// The open reservation behind a contact email, or null (the server answers 204).
  Future<OpenReservation?> openReservation(String email) async {
    final data = (await _api.get('$_base/open', queryParameters: {'email': email.trim()})).data;
    return data is Map && data['reference'] != null ? OpenReservation.fromJson(Map<String, dynamic>.from(data)) : null;
  }

  Future<ReservationConfirmation> reserve(ReserveRequest request) async {
    try {
      return ReservationConfirmation.fromJson(_json((await _api.post(_base, data: request.toJson())).data));
    } on ConflictException catch (e) {
      final existing = ExistingReservation.fromDetails(e.details);
      if (existing == null) rethrow;
      throw ExistingReservationException(existing, e.message);
    }
  }

  /// The sponsor changes their own open reservation instead of creating a second one.
  Future<ReservationConfirmation> updateOwn(String reference, String email, ReserveRequest request) async {
    final res = await _api.put(
      '$_base/${Uri.encodeComponent(reference)}?email=${Uri.encodeQueryComponent(email.trim())}',
      data: request.toJson(),
    );
    return ReservationConfirmation.fromJson(_json(res.data));
  }

  /// [refresh] asks the payment provider about pending payments first (after a checkout).
  Future<ReservationStatus> status(String reference, String email, {bool refresh = false}) async {
    final res = await _api.get(
      '$_base/${Uri.encodeComponent(reference.trim())}',
      queryParameters: {'email': email.trim(), 'refresh': refresh},
    );
    return ReservationStatus.fromJson(_json(res.data));
  }

  /// Starts an online checkout for the DEPOSIT or the BALANCE; returns the page to open.
  Future<String?> checkout(String reference, String email, {required String purpose, String? method}) async {
    final res = await _api.post('$_base/${Uri.encodeComponent(reference)}/checkout', data: {
      'email': email.trim(),
      'purpose': purpose,
      if (method != null) 'method': method,
    });
    final url = res.data is Map ? res.data['checkoutUrl']?.toString() : null;
    return url == null || url.isEmpty ? null : url;
  }
}

/// A reservation's reference with the email it was made with.
typedef SavedReservation = ({String reference, String email});

/// Remembers this phone's last reservation, so its status opens again without typing. Kept in
/// secure storage because the reference and the email together open the reservation.
class ReservationStore {
  static const _key = 'sponsorship_reservation';
  final FlutterSecureStorage _storage;
  ReservationStore(this._storage);

  Future<SavedReservation?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return null;
      final j = jsonDecode(raw) as Map;
      final reference = j['reference']?.toString() ?? '';
      final email = j['email']?.toString() ?? '';
      return reference.isEmpty || email.isEmpty ? null : (reference: reference, email: email);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String reference, String email) async {
    try {
      await _storage.write(key: _key, value: jsonEncode({'reference': reference, 'email': email}));
    } catch (_) {
      // The reservation is still shown now; it just will not be remembered.
    }
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {
      // Nothing to forget.
    }
  }
}
