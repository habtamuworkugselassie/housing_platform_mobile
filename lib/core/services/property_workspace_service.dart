import 'package:dio/dio.dart';

import '../models/building_model.dart';
import '../models/property_model.dart';
import '../models/property_tour_model.dart';
import '../models/property_workspace_model.dart';
import '../network/api_client.dart';
import '../network/api_exceptions.dart';
import 'seller_service.dart' show UploadFile;
import '../network/upload_part.dart';

Map<String, dynamic> _json(dynamic v) => v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);
List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) =>
    data is List ? data.map((e) => parse(_json(e))).toList() : <T>[];

/// A property company's own listings, buildings and buyer conversations, through the endpoints
/// the website's workspace uses.
class PropertyWorkspaceService {
  final ApiClient _api;
  PropertyWorkspaceService(this._api);

  PropertyModel _property(Response r) => PropertyModel.fromJson(_json(r.data));

  /// The company this agent works for: the agent profile's organization, or (for a company
  /// account with no agent profile) `GET /organizations/my-company`. Null when there is none.
  Future<String?> companyId() async {
    try {
      final agent = _json((await _api.get('/real-estate-agents/me', absentOk: true)).data);
      final id = agent['organizationId'] ?? (agent['organization'] is Map ? agent['organization']['id'] : null);
      if (id != null) return id.toString();
    } on NotFoundException {
      // No agent profile: fall through to the company account.
    }
    try {
      final org = (await _api.get('/organizations/my-company', absentOk: true)).data;
      return org is Map && org['id'] != null ? org['id'].toString() : null;
    } on NotFoundException {
      return null;
    }
  }

  // ---------------------------------------------------------------- properties

  /// Every listing of the agent's company, whoever created it.
  Future<List<PropertyModel>> myProperties() async => _list((await _api.get('/properties/my-organization')).data, PropertyModel.fromJson);

  Future<PropertyModel> createProperty(PropertyRequest body) async => _property(await _api.post('/properties', data: body.toCreateJson()));

  Future<PropertyModel> updateProperty(String id, PropertyRequest body) async =>
      _property(await _api.put('/properties/$id', data: body.toUpdateJson()));

  Future<PropertyModel> addImages(String id, List<UploadFile> files) async {
    final form = FormData();
    for (final f in files) {
      form.files.add(MapEntry('files', uploadPart(f.bytes, f.name)));
    }
    return _property(await _api.postForm('/properties/$id/images', data: form));
  }

  Future<PropertyModel> removeImage(String id, String imageId) async => _property(await _api.delete('/properties/$id/images/$imageId'));

  // ---------------------------------------------------------------- 360° tour

  PropertyTour _tour(Response r) => PropertyTour.fromJson(_json(r.data));

  /// The tour as it stands (the same public read the website uses). [kind] is 'properties'
  /// (default) or 'buildings': a building's tour is the same, at /buildings/{id}/tour.
  Future<PropertyTour> tour(String id, {String kind = 'properties'}) async => _tour(await _api.get('/$kind/$id/tour'));

  /// Uploads one 360° photo (twice as wide as it is high) as a new scene. Returns the whole tour.
  Future<PropertyTour> addTourScene(String id, UploadFile file, String title, {String kind = 'properties'}) async {
    final form = FormData.fromMap({
      'title': title.trim(),
      'file': uploadPart(file.bytes, file.name),
    });
    return _tour(await _api.postForm('/$kind/$id/tour/scenes', data: form));
  }

  /// Renames a scene or moves it ([sortOrder]); only what is given changes.
  Future<PropertyTour> updateTourScene(String id, String sceneId, {String? title, int? sortOrder, String kind = 'properties'}) async =>
      _tour(await _api.patch(
        '/$kind/$id/tour/scenes/$sceneId',
        data: {if (title != null) 'title': title.trim(), if (sortOrder != null) 'sortOrder': sortOrder},
      ));

  Future<PropertyTour> deleteTourScene(String id, String sceneId, {String kind = 'properties'}) async =>
      _tour(await _api.delete('/$kind/$id/tour/scenes/$sceneId'));

  /// Sets the external tour link (Kuula, Matterport, …); null or blank clears it.
  Future<PropertyTour> setTourLink(String id, String? url, {String kind = 'properties'}) async {
    final link = url?.trim();
    return _tour(await _api.put('/$kind/$id/tour', data: {'externalUrl': link == null || link.isEmpty ? null : link}));
  }

  // ---------------------------------------------------------------- buildings

  Future<List<BuildingModel>> buildings(String companyId) async =>
      _list((await _api.get('/buildings/companies/$companyId')).data, BuildingModel.fromJson);

  Future<BuildingModel> createBuilding(String companyId, BuildingRequest body) async =>
      BuildingModel.fromJson(_json((await _api.post('/buildings/companies/$companyId', data: body.toJson())).data));

  Future<BuildingModel> updateBuilding(String id, String companyId, BuildingRequest body) async =>
      BuildingModel.fromJson(_json((await _api.put('/buildings/$id/companies/$companyId', data: body.toJson())).data));

  /// Adds photos to a building (its own, not its units'). Returns the building as it now is.
  Future<BuildingModel> addBuildingImages(String id, List<UploadFile> files) async {
    final form = FormData();
    for (final f in files) {
      form.files.add(MapEntry('files', uploadPart(f.bytes, f.name)));
    }
    return BuildingModel.fromJson(_json((await _api.postForm('/buildings/$id/images', data: form)).data));
  }

  /// Removes one photo of a building. Returns the building as it now is.
  Future<BuildingModel> removeBuildingImage(String id, String imageId) async =>
      BuildingModel.fromJson(_json((await _api.delete('/buildings/$id/images/$imageId')).data));

  /// Deletes a building and all its properties.
  Future<void> deleteBuilding(String id, String companyId) async => _api.delete('/buildings/$id/companies/$companyId');

  /// Deletes a property with its pictures, documents, tour and reviews. Refused when it has purchase orders.
  Future<void> deleteProperty(String id) async => _api.delete('/properties/$id');

  // ---------------------------------------------------------------- buyer conversations

  Future<List<PropertyConversation>> conversations() async =>
      _list((await _api.get('/property-conversations')).data, PropertyConversation.fromJson);

  Future<List<ConversationMessage>> messages(String conversationId) async =>
      _list((await _api.get('/property-conversations/$conversationId/messages')).data, ConversationMessage.fromJson);

  Future<ConversationMessage> send(String conversationId, String message) async => ConversationMessage.fromJson(
      _json((await _api.post('/property-conversations/$conversationId/messages', data: {'message': message.trim()})).data));
}
