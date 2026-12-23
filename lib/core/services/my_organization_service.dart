import '../models/seller_model.dart';
import '../network/api_client.dart';
import '../network/api_exceptions.dart';

/// The signed-in person's own organization (`GET /organizations/mine`).
class MyOrganizationService {
  final ApiClient _api;
  MyOrganizationService(this._api);

  /// Null when the person manages no organization (the server answers 404).
  Future<MyOrganization?> mine() async {
    try {
      return MyOrganization.fromJson(_asMap((await _api.get('/organizations/mine', absentOk: true)).data));
    } on NotFoundException {
      return null;
    }
  }
}


Map<String, dynamic> _asMap(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
