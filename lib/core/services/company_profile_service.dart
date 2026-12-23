import 'package:dio/dio.dart';

import '../models/company_profile_model.dart';
import '../network/api_client.dart';
import '../network/api_exceptions.dart';
import 'seller_service.dart' show UploadFile;
import '../network/upload_part.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) =>
    data is List ? data.map((e) => parse(_json(e))).toList() : <T>[];

/// The company's own profile, media, expo reservations and sponsorships: what the website's
/// company profile page (`/exhibitor`) reads and writes.
class CompanyProfileService {
  final ApiClient _api;
  CompanyProfileService(this._api);

  /// Null when the person manages no organization (the server answers 404).
  Future<CompanyProfile?> mine() async {
    try {
      return CompanyProfile.fromJson(_json((await _api.get('/organizations/mine', absentOk: true)).data));
    } on NotFoundException {
      return null;
    }
  }

  Future<List<ExhibitorReservation>> reservations() async =>
      _list((await _api.get('/sponsorship-reservations/mine')).data, ExhibitorReservation.fromJson);

  Future<List<CompanySponsorship>> sponsorships() async =>
      _list((await _api.get('/sponsorships/applications/my-organization')).data, CompanySponsorship.fromJson);

  Future<CompanyProfile> update(String id, CompanyProfileUpdate body) async =>
      CompanyProfile.fromJson(_json((await _api.put('/organizations/$id', data: body.toJson())).data));

  /// Uploads pictures as the logo (LOGO) or for the gallery (IMAGE); each waits for review.
  Future<CompanyProfile> upload(String id, List<UploadFile> files, {required String mediaKind}) async {
    final form = FormData();
    for (final f in files) {
      form.files.add(MapEntry('files', uploadPart(f.bytes, f.name)));
    }
    form.fields.add(MapEntry('mediaKind', mediaKind));
    return CompanyProfile.fromJson(_json((await _api.postForm('/organizations/$id/media', data: form)).data));
  }

  Future<CompanyProfile> remove(String id, String attachmentId) async =>
      CompanyProfile.fromJson(_json((await _api.delete('/organizations/$id/media/$attachmentId')).data));
}
