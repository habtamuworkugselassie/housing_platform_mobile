import 'package:housing_platform_mobile/core/utils/server_time.dart';
import '../network/api_client.dart';

/// A question someone sent a company from one of its pages. It is private: the company it was
/// sent to reads it in its workspace, and a signed-in sender finds theirs again.
class Enquiry {
  final String id;
  final String subject;
  final String companyName;
  final String name;
  final String email;
  final String? phone;
  final String message;

  /// NEW, CONTACTED or CLOSED.
  final String status;
  final DateTime? createdAt;

  const Enquiry({
    required this.id,
    required this.subject,
    required this.companyName,
    required this.name,
    required this.email,
    required this.message,
    required this.status,
    this.phone,
    this.createdAt,
  });

  factory Enquiry.fromJson(Map<String, dynamic> j) => Enquiry(
        id: j['id']?.toString() ?? '',
        subject: (j['subjectTitle'] ?? j['organizationName'] ?? '').toString(),
        companyName: (j['organizationName'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        phone: (j['phoneNumber'] as String?)?.trim().isEmpty ?? true ? null : j['phoneNumber'] as String,
        message: (j['message'] ?? '').toString(),
        status: (j['status'] ?? 'NEW').toString(),
        createdAt: serverTime(j['createdAt']),
      );
}

/// A review a company received, of itself or of one of its properties.
class ReceivedReview {
  final String id;
  final String userName;
  final int rating;
  final String comment;
  final String? propertyTitle;
  final DateTime? createdAt;

  const ReceivedReview({
    required this.id,
    required this.userName,
    required this.rating,
    required this.comment,
    this.propertyTitle,
    this.createdAt,
  });

  factory ReceivedReview.fromJson(Map<String, dynamic> j) => ReceivedReview(
        id: j['id']?.toString() ?? '',
        userName: (j['userName'] ?? '').toString(),
        rating: (j['rating'] as num?)?.toInt() ?? 0,
        comment: (j['comment'] ?? '').toString(),
        propertyTitle: (j['propertyTitle'] as String?)?.trim().isEmpty ?? true ? null : j['propertyTitle'] as String,
        createdAt: serverTime(j['createdAt']),
      );
}

/// The workspace's enquiries and reviews. Read as they are stored: never translated.
class EnquiryService {
  final ApiClient _api;
  EnquiryService(this._api);

  List<Enquiry> _page(dynamic data) {
    final content = data is Map ? data['content'] : data;
    return [
      for (final e in (content as List? ?? const [])) Enquiry.fromJson(Map<String, dynamic>.from(e as Map)),
    ];
  }

  /// The enquiries sent to the signed-in user's company, newest first.
  Future<List<Enquiry>> received({String? status}) async => _page((await _api.get(
        '/enquiries/received',
        queryParameters: {'size': 100, if (status != null && status.isNotEmpty) 'status': status},
      ))
          .data);

  /// The company marks an enquiry as contacted or closed (or NEW again).
  Future<Enquiry> setStatus(String id, String status) async => Enquiry.fromJson(
      Map<String, dynamic>.from((await _api.put('/enquiries/received/$id/status', data: {'status': status})).data as Map));

  /// The enquiries the signed-in user sent.
  Future<List<Enquiry>> mine() async => _page((await _api.get('/enquiries/mine', queryParameters: {'size': 100})).data);

  /// Reviews of the signed-in user's company and of its properties, newest first.
  Future<List<ReceivedReview>> reviews() async => [
        for (final r in ((await _api.get('/reviews/mine')).data as List? ?? const []))
          ReceivedReview.fromJson(Map<String, dynamic>.from(r as Map)),
      ];
}
