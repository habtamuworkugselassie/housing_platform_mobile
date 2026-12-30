import 'package:housing_platform_mobile/core/utils/server_time.dart';
import '../network/api_client.dart';

/// A request to join an existing company, and a company admin's decision on it. Someone who joined
/// an existing approved company is read-only until their request is approved; the company's own
/// admin approves or declines, and the applicant can withdraw their own request. Mirrors the
/// website's `joinRequests.api.ts`.
class JoinRequest {
  final String id;
  final String organizationId;
  final String? organizationName;
  final String? applicantName;
  final String? applicantEmail;
  final String? requestedRole;

  /// PENDING, APPROVED, REJECTED or WITHDRAWN.
  final String status;
  final DateTime? createdAt;

  const JoinRequest({
    required this.id,
    required this.organizationId,
    required this.status,
    this.organizationName,
    this.applicantName,
    this.applicantEmail,
    this.requestedRole,
    this.createdAt,
  });

  factory JoinRequest.fromJson(Map<String, dynamic> j) => JoinRequest(
        id: j['id']?.toString() ?? '',
        organizationId: (j['organizationId'] ?? '').toString(),
        organizationName: (j['organizationName'] as String?)?.trim().isEmpty ?? true ? null : j['organizationName'] as String,
        applicantName: (j['applicantName'] as String?)?.trim().isEmpty ?? true ? null : j['applicantName'] as String,
        applicantEmail: (j['applicantEmail'] as String?)?.trim().isEmpty ?? true ? null : j['applicantEmail'] as String,
        requestedRole: (j['requestedRole'] as String?)?.trim().isEmpty ?? true ? null : j['requestedRole'] as String,
        status: (j['status'] ?? 'PENDING').toString(),
        createdAt: serverTime(j['createdAt']),
      );
}

class JoinRequestService {
  final ApiClient _api;
  JoinRequestService(this._api);

  /// The signed-in user's own pending request, or null when there is none (204).
  Future<JoinRequest?> mine() async {
    final res = await _api.get('/join-requests/mine', absentOk: true);
    final data = res.data;
    if (res.statusCode == 204 || data == null || (data is String && data.isEmpty)) return null;
    return JoinRequest.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> withdraw(String requestId) => _api.post('/join-requests/$requestId/withdraw');

  /// The company's join requests, for its own admin (pending by default).
  Future<List<JoinRequest>> listForCompany(String organizationId, {bool pendingOnly = true}) async => [
        for (final r in ((await _api.get('/organizations/$organizationId/join-requests', queryParameters: {'pendingOnly': pendingOnly})).data as List? ?? const []))
          JoinRequest.fromJson(Map<String, dynamic>.from(r as Map)),
      ];

  Future<void> approve(String organizationId, String requestId) => _api.post('/organizations/$organizationId/join-requests/$requestId/approve');

  Future<void> reject(String organizationId, String requestId, {String? note}) =>
      _api.post('/organizations/$organizationId/join-requests/$requestId/reject', data: {'note': note});
}
