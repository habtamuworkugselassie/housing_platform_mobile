import '../network/media_helper.dart';

/// One 360° panorama of a property's tour: a room, with its title and place in the order.
class TourScene {
  final String id;
  final String title;

  /// As the server gives it: `/api/v1/uploads/properties/{propertyId}/{uuid}.jpg`.
  final String imageUrl;
  final int sortOrder;
  final double? initialYaw;

  const TourScene({required this.id, required this.title, required this.imageUrl, this.sortOrder = 0, this.initialYaw});

  factory TourScene.fromJson(Map<String, dynamic> json) => TourScene(
        id: json['id']?.toString() ?? '',
        title: (json['title'] as String?)?.trim() ?? '',
        imageUrl: json['imageUrl'] as String? ?? '',
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
        initialYaw: (json['initialYaw'] as num?)?.toDouble(),
      );

  /// The picture's full address, on the same server as the API.
  String? get fullImageUrl => mediaUrl(imageUrl);
}

/// A property's 360° virtual tour (`GET /properties/{id}/tour`): uploaded scenes, an external
/// tour link (Kuula, Matterport and the like), or both.
class PropertyTour {
  final String? externalUrl;
  final List<TourScene> scenes;

  const PropertyTour({this.externalUrl, this.scenes = const []});

  static const empty = PropertyTour();

  factory PropertyTour.fromJson(Map<String, dynamic> json) {
    final url = (json['externalUrl'] as String?)?.trim();
    final raw = json['scenes'];
    final scenes = raw is List
        ? [for (final s in raw) if (s is Map) TourScene.fromJson(Map<String, dynamic>.from(s))]
        : <TourScene>[];
    scenes.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return PropertyTour(externalUrl: url == null || url.isEmpty ? null : url, scenes: scenes);
  }

  bool get hasExternalUrl => externalUrl != null;
  bool get isEmpty => scenes.isEmpty && externalUrl == null;
}
