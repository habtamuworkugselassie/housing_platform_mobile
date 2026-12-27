import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/property_model.dart';
import '../services/property_service.dart';
import 'auth_provider.dart';

final propertyServiceProvider = Provider<PropertyService>((ref) {
  return PropertyService(ref.read(apiClientProvider));
});

/// What a visitor narrowed the property list by. Null means "any".
///
/// The kinds of property a person can browse by, in the order the chips are shown: one list for
/// the Home screen and the Marketplace, so a kind is never on one and missing on the other (Shop
/// was). The server's names for them are in `backendType` below.
const propertyTypeChoices = ['All', 'House', 'Apartment', 'Villa', 'Condo', 'Townhouse', 'Land', 'Shop'];

/// The server does all of this narrowing in the database, so the whole catalogue is considered,
/// not only the rows one page happened to load. [matches] repeats it for the search endpoint,
/// which does not take these filters.
class PropertyFilters {
  final String? search;

  /// The type as the chips name it: House, Apartment, Villa, Condo, Land.
  final String? type;

  /// FOR_SALE or FOR_RENTAL.
  final String? offer;
  final String? city;
  final double? minPrice;
  final double? maxPrice;
  final int? bedrooms;
  final int? bathrooms;

  /// The living area in square metres, as a lower and an upper bound.
  final double? minArea;
  final double? maxArea;

  const PropertyFilters(
      {this.search,
      this.type,
      this.offer,
      this.city,
      this.minPrice,
      this.maxPrice,
      this.bedrooms,
      this.bathrooms,
      this.minArea,
      this.maxArea});

  PropertyFilters withSearch(String? value) => PropertyFilters(
      search: value,
      type: type,
      offer: offer,
      city: city,
      minPrice: minPrice,
      maxPrice: maxPrice,
      bedrooms: bedrooms,
      bathrooms: bathrooms,
      minArea: minArea,
      maxArea: maxArea);

  PropertyFilters withType(String? value) => PropertyFilters(
      search: search,
      type: value,
      offer: offer,
      city: city,
      minPrice: minPrice,
      maxPrice: maxPrice,
      bedrooms: bedrooms,
      bathrooms: bathrooms,
      minArea: minArea,
      maxArea: maxArea);

  /// Replaces everything the filter sheet sets; search and type are kept.
  PropertyFilters withSheet(
          {String? offer,
          String? city,
          double? minPrice,
          double? maxPrice,
          int? bedrooms,
          int? bathrooms,
          double? minArea,
          double? maxArea}) =>
      PropertyFilters(
          search: search,
          type: type,
          offer: offer,
          city: city,
          minPrice: minPrice,
          maxPrice: maxPrice,
          bedrooms: bedrooms,
          bathrooms: bathrooms,
          minArea: minArea,
          maxArea: maxArea);

  /// Map the chip label to the backend property type; null for "All".
  String? get backendType {
    switch (type) {
      case null:
      case '':
      case 'All':
        return null;
      case 'House':
        return 'HOUSE';
      case 'Apartment':
        return 'APARTMENT';
      case 'Villa':
        return 'VILLA';
      case 'Condo':
        return 'CONDOMINIUM';
      case 'Land':
        return 'LAND';
      case 'Townhouse':
        return 'TOWNHOUSE';
      case 'Shop':
        return 'SHOP';
      default:
        return type!.toUpperCase();
    }
  }

  bool get hasSearch => search != null && search!.trim().isNotEmpty;

  /// How many of the filter sheet's choices are set (the type chips and search are not counted).
  int get sheetCount => [
        offer,
        (city ?? '').trim().isEmpty ? null : city,
        minPrice,
        maxPrice,
        bedrooms,
        bathrooms,
        minArea,
        maxArea
      ].where((v) => v != null).length;

  bool matches(PropertyModel p) {
    final t = backendType;
    if (t != null && p.type.toUpperCase() != t) return false;
    // A property with no category on record is treated as for sale, as on its own page.
    if (offer != null && (p.category ?? 'FOR_SALE').toUpperCase() != offer) return false;
    final c = (city ?? '').trim().toLowerCase();
    if (c.isNotEmpty && !p.city.toLowerCase().contains(c)) return false;
    if (minPrice != null && p.price < minPrice!) return false;
    if (maxPrice != null && p.price > maxPrice!) return false;
    if (bedrooms != null && p.bedrooms < bedrooms!) return false;
    if (bathrooms != null && p.bathrooms < bathrooms!) return false;
    if (minArea != null && p.area < minArea!) return false;
    if (maxArea != null && p.area > maxArea!) return false;
    return true;
  }
}

class PropertyState {
  final bool isLoading;
  final bool isFetchingMore;
  final List<PropertyModel> properties;
  final String? error;
  final bool hasMore;
  final PropertyFilters filters;

  const PropertyState({
    this.isLoading = false,
    this.isFetchingMore = false,
    this.properties = const [],
    this.error,
    this.hasMore = true,
    this.filters = const PropertyFilters(),
  });

  PropertyState copyWith({
    bool? isLoading,
    bool? isFetchingMore,
    List<PropertyModel>? properties,
    String? error,
    bool? hasMore,
    bool clearError = false,
    PropertyFilters? filters,
  }) {
    return PropertyState(
      isLoading: isLoading ?? this.isLoading,
      isFetchingMore: isFetchingMore ?? this.isFetchingMore,
      properties: properties ?? this.properties,
      error: clearError ? null : (error ?? this.error),
      hasMore: hasMore ?? this.hasMore,
      filters: filters ?? this.filters,
    );
  }
}

/// Sort so sponsored and verified properties come first.
List<PropertyModel> _sortSponsoredAndVerifiedFirst(List<PropertyModel> list) {
  final sorted = List<PropertyModel>.from(list);
  int sortRank(PropertyModel p) {
    if (p.isSponsored && p.showVerificationBadge) return 0;
    if (p.isSponsored) return 1;
    if (p.showVerificationBadge) return 2;
    return 3;
  }

  sorted.sort((a, b) => sortRank(a).compareTo(sortRank(b)));
  return sorted;
}

class PropertyNotifier extends StateNotifier<PropertyState> {
  final PropertyService _propertyService;
  static const int pageSize = 10;

  /// A narrow filter can leave a server page almost empty, so pages are read until a screenful
  /// matches, up to this many requests at a time.
  static const int _maxPagesPerLoad = 8;

  int _nextPage = 0;
  int _request = 0;

  PropertyNotifier(this._propertyService) : super(const PropertyState());

  /// Starts the list again with exactly these filters; anything left out is cleared.
  Future<void> loadInitial({
    String? city,
    String? searchTerm,
    String? category,
    String? offer,
    double? minPrice,
    double? maxPrice,
    int? bedrooms,
    int? bathrooms,
    double? minArea,
    double? maxArea,
  }) =>
      applyFilters(PropertyFilters(
        search: searchTerm,
        type: category,
        offer: offer,
        city: city,
        minPrice: minPrice,
        maxPrice: maxPrice,
        bedrooms: bedrooms,
        bathrooms: bathrooms,
        minArea: minArea,
        maxArea: maxArea,
      ));

  Future<void> applyFilters(PropertyFilters filters) async {
    final request = ++_request;
    _nextPage = 0;
    state = PropertyState(isLoading: true, filters: filters);
    try {
      if (filters.hasSearch) {
        // The search endpoint answers with its best 50 and does not page.
        final results = await _propertyService.searchProperties(title: filters.search!.trim());
        if (request != _request) return;
        state = state.copyWith(
          isLoading: false,
          properties: _sortSponsoredAndVerifiedFirst(results.where(filters.matches).toList()),
          hasMore: false,
        );
        return;
      }
      final (matched, hasMore) = await _readPages(filters);
      if (request != _request) return;
      state = state.copyWith(isLoading: false, properties: _sortSponsoredAndVerifiedFirst(matched), hasMore: hasMore);
    } catch (e) {
      if (request != _request) return;
      state = state.copyWith(isLoading: false, error: e.toString(), hasMore: false);
    }
  }

  /// Reads server pages from [_nextPage] until a screenful matches the filters or the list ends.
  Future<(List<PropertyModel>, bool)> _readPages(PropertyFilters filters) async {
    final matched = <PropertyModel>[];
    var hasMore = true;
    for (var i = 0; i < _maxPagesPerLoad && hasMore && matched.length < pageSize; i++) {
      final page = await _propertyService.getProperties(
        page: _nextPage,
        size: pageSize,
        city: (filters.city ?? '').trim().isEmpty ? null : filters.city!.trim(),
        type: filters.backendType,
        category: filters.offer,
        minPrice: filters.minPrice,
        maxPrice: filters.maxPrice,
        bedrooms: filters.bedrooms,
        bathrooms: filters.bathrooms,
        minArea: filters.minArea,
        maxArea: filters.maxArea,
      );
      _nextPage++;
      hasMore = page.hasMore;
      matched.addAll(page.content.where(filters.matches));
    }
    return (matched, hasMore);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isFetchingMore || !state.hasMore || state.filters.hasSearch) return;
    final request = _request;
    state = state.copyWith(isFetchingMore: true);
    try {
      final (matched, hasMore) = await _readPages(state.filters);
      if (request != _request) return;
      final known = {for (final p in state.properties) p.id};
      state = state.copyWith(
        isFetchingMore: false,
        properties: _sortSponsoredAndVerifiedFirst([...state.properties, ...matched.where((p) => !known.contains(p.id))]),
        hasMore: hasMore,
      );
    } catch (e) {
      if (request != _request) return;
      // What is already listed stays; the next scroll tries again.
      state = state.copyWith(isFetchingMore: false);
    }
  }
}

final propertyProvider = StateNotifierProvider<PropertyNotifier, PropertyState>((ref) {
  // Read again when the language changes: the server sends this content in that language.
  ref.watch(languageProvider);
  return PropertyNotifier(ref.read(propertyServiceProvider));
});

// Separate Provider for Explore Screen to maintain independent state/pagination
final explorePropertyProvider = StateNotifierProvider<PropertyNotifier, PropertyState>((ref) {
  // Read again when the language changes: the server sends this content in that language.
  ref.watch(languageProvider);
  return PropertyNotifier(ref.read(propertyServiceProvider));
});
