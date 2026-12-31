import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/building_model.dart';
import '../../../core/models/property_model.dart';
import '../../../core/models/property_workspace_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/services/seller_service.dart' show UploadFile;
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'property_tour_editor.dart';
import '../../../core/widgets/sized_image.dart';

/// Submits a new property, or edits one of the company's, with the fields the website's forms
/// have. A new property may be placed in one of the company's buildings (its address is copied
/// from the building). Pictures and the 360° tour are added once the property has been saved.
///
/// Credit offers, property documents and the map pin are managed on the website.
class PropertyFormScreen extends ConsumerStatefulWidget {
  /// Null for a new property.
  final PropertyModel? existing;

  /// A new property in this building (the website's `?buildingId=`).
  final String? buildingId;

  /// Picks pictures from the gallery; replaced in tests.
  final Future<List<XFile>> Function()? pickImages;

  /// Picks one 360° photo for the tour; replaced in tests.
  final Future<XFile?> Function()? pickTourImage;
  const PropertyFormScreen({super.key, this.existing, this.buildingId, this.pickImages, this.pickTourImage});

  @override
  ConsumerState<PropertyFormScreen> createState() => _PropertyFormScreenState();
}

class _PropertyFormScreenState extends ConsumerState<PropertyFormScreen> {
  PropertyModel? _saved;
  String? _companyId;
  List<BuildingModel> _buildings = const [];
  bool _loading = true;
  String? _loadError;

  String? _type;

  /// A shop or land has no bedrooms, bathrooms or furnishing: those fields are hidden and not sent.
  bool get _hasRooms => !const {'SHOP', 'LAND'}.contains(_type);
  String? _category;
  String? _constructionStatus;
  bool _furnished = false;
  String? _buildingId;
  double? _latitude;
  double? _longitude;

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _priceEtb = TextEditingController();
  final _priceUsd = TextEditingController();
  final _percentage = TextEditingController();
  final _area = TextEditingController();
  final _bedrooms = TextEditingController();
  final _bathrooms = TextEditingController();
  final _floor = TextEditingController();
  final _totalFloors = TextEditingController();
  final _unit = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _country = TextEditingController(text: 'Ethiopia');
  final _zip = TextEditingController();

  bool _saving = false;
  bool _uploading = false;
  String? _error;
  String? _notice;
  final Map<String, String> _fieldErrors = {};

  bool get _isNew => widget.existing == null;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  List<TextEditingController> get _controllers => [
        _title, _description, _priceEtb, _priceUsd, _percentage, _area, _bedrooms, _bathrooms, _floor, _totalFloors, _unit,
        _address, _city, _state, _country, _zip,
      ];

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    if (p != null) _fill(p);
    _buildingId = widget.buildingId;
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(PropertyModel p) {
    _saved = p;
    String n(num? v) => v == null || v == 0 ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());
    _title.text = p.title;
    _description.text = p.description;
    _type = propertyTypeLabels.containsKey(p.type) ? p.type : null;
    _category = propertyCategoryLabels.containsKey(p.category) ? p.category : null;
    _constructionStatus = constructionStatusLabels.containsKey(p.constructionStatus) ? p.constructionStatus : null;
    _furnished = p.fullyFurnished;
    _priceEtb.text = n(p.priceETB);
    _priceUsd.text = n(p.priceUSD);
    _percentage.text = p.constructionPercentage?.toString() ?? '';
    _area.text = n(p.area);
    _bedrooms.text = n(p.bedrooms);
    _bathrooms.text = n(p.bathrooms);
    _floor.text = n(p.floorNumber);
    _totalFloors.text = n(p.totalFloors);
    _address.text = p.address;
    _city.text = p.city;
    _country.text = p.country;
  }

  /// The company (and, for a new property, its buildings).
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final s = ref.read(propertyWorkspaceServiceProvider);
    try {
      final id = widget.existing?.realEstateCompanyId ?? await s.companyId();
      if (id == null) {
        if (mounted) setState(() => _loadError = 'No company found. Register as an agent or create a company on the website first.');
        return;
      }
      var buildings = const <BuildingModel>[];
      if (_isNew) {
        try {
          buildings = await s.buildings(id);
        } catch (_) {
          // Without buildings the property is simply standalone, as on the website.
        }
      }
      if (!mounted) return;
      setState(() {
        _companyId = id;
        _buildings = buildings;
        if (_buildingId != null && !buildings.any((b) => b.id == _buildingId)) _buildingId = null;
        if (_buildingId != null) _copyBuilding(_buildingId);
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your company.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Picking a building copies its address, as on the website.
  void _copyBuilding(String? id) {
    _buildingId = id;
    final b = _buildings.where((b) => b.id == id).firstOrNull;
    if (b == null) return;
    _address.text = b.address ?? '';
    _city.text = b.city ?? '';
    _state.text = b.state ?? '';
    _country.text = b.country ?? '';
    _zip.text = b.zipCode ?? '';
    _latitude = b.latitude;
    _longitude = b.longitude;
  }

  bool _validate() {
    _fieldErrors.clear();
    void need(String key, bool ok, String message) {
      if (!ok) _fieldErrors[key] = message;
    }

    need('title', _title.text.trim().isNotEmpty, 'A title is required.');
    need('type', _type != null, 'Choose a type.');
    if (_isNew) {
      need('category', _category != null, 'Choose for sale or for rent.');
      need('constructionStatus', _constructionStatus != null, 'Choose a status.');
      need('area', (parseAmount(_area.text) ?? 0) > 0, 'Enter the area.');
    }
    need('address', _address.text.trim().isNotEmpty, 'An address is required.');
    need('city', _city.text.trim().isNotEmpty, 'A city is required.');
    need('country', _country.text.trim().isNotEmpty, 'A country is required.');
    final pct = parseWhole(_percentage.text);
    if (_percentage.text.trim().isNotEmpty && (pct == null || pct < 0 || pct > 100)) {
      _fieldErrors['percentage'] = 'Enter a number from 0 to 100.';
    }
    for (final (key, c) in [('bedrooms', _bedrooms), ('bathrooms', _bathrooms), ('floor', _floor), ('totalFloors', _totalFloors)]) {
      if (c.text.trim().isNotEmpty && parseWhole(c.text) == null) _fieldErrors[key] = 'Enter a whole number.';
    }
    for (final (key, c) in [('priceEtb', _priceEtb), ('priceUsd', _priceUsd), ('area', _area)]) {
      if (c.text.trim().isNotEmpty && parseAmount(c.text) == null) _fieldErrors[key] = 'Enter a number.';
    }
    if (_fieldErrors.isNotEmpty) {
      _error = 'Some fields need your attention.';
      return false;
    }
    if ((parseAmount(_priceEtb.text) ?? 0) <= 0 && (parseAmount(_priceUsd.text) ?? 0) <= 0) {
      _error = 'Please provide at least one price (ETB or USD).';
      return false;
    }
    return true;
  }

  PropertyRequest _request() {
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return PropertyRequest(
      title: _title.text.trim(),
      description: t(_description),
      type: _type!,
      category: _category,
      constructionStatus: _constructionStatus,
      constructionPercentage: parseWhole(_percentage.text),
      isFullyFurnished: _hasRooms && _furnished,
      priceETB: parseAmount(_priceEtb.text),
      priceUSD: parseAmount(_priceUsd.text),
      area: parseAmount(_area.text),
      bedrooms: _hasRooms ? parseWhole(_bedrooms.text) : null,
      bathrooms: _hasRooms ? parseWhole(_bathrooms.text) : null,
      floorNumber: parseWhole(_floor.text),
      totalFloors: parseWhole(_totalFloors.text),
      address: _address.text.trim(),
      city: _city.text.trim(),
      state: t(_state),
      country: _country.text.trim(),
      zipCode: t(_zip),
      latitude: _latitude,
      longitude: _longitude,
      realEstateCompanyId: _companyId,
      buildingId: _buildingId,
      unitNumber: t(_unit),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _notice = null;
    });
    if (!_validate()) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    final s = ref.read(propertyWorkspaceServiceProvider);
    try {
      final body = _request();
      final saved = _saved == null ? await s.createProperty(body) : await s.updateProperty(_saved!.id, body);
      if (!mounted) return;
      setState(() {
        final created = _saved == null;
        _saved = saved;
        _notice = created ? 'Property submitted. Add pictures and a 360° tour below.' : 'Property updated.';
      });
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, _saved == null ? 'Could not submit the property.' : 'Failed to update property.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addImages() async {
    final picked = await (widget.pickImages ?? () => ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400))();
    if (picked.isEmpty || _saved == null) return;
    setState(() {
      _uploading = true;
      _error = null;
      _notice = null;
    });
    try {
      final files = <UploadFile>[for (final f in picked) (bytes: await f.readAsBytes(), name: f.name.isEmpty ? 'photo.jpg' : f.name)];
      final updated = await ref.read(propertyWorkspaceServiceProvider).addImages(_saved!.id, files);
      if (mounted) setState(() => _saved = updated);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not add the pictures.'));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeImage(PropertyMediaModel image) async {
    final ok = await showActionSheet<bool>(
      context,
      key: const Key('property-image-remove-sheet'),
      title: 'Delete this picture?',
      help: 'It is removed from the listing.',
      submitLabel: 'Delete picture',
      danger: true,
      submit: (_) async {
        final updated = await ref.read(propertyWorkspaceServiceProvider).removeImage(_saved!.id, image.id);
        if (mounted) setState(() => _saved = updated);
        return true;
      },
      fallbackError: 'Failed to delete image.',
    );
    if (ok == true && mounted) setState(() => _notice = 'Picture deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && _loadError == null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_isNew && _saved == null ? 'Submit a property' : 'Edit property'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? LoadErrorView(message: _loadError, onRetry: _load)
              : _form(),
      bottomNavigationBar: ready
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
                if (_notice != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineNotice(_notice!)),
                BottomActionBar(children: [
                  PrimaryAction(
                    key: const Key('property-save'),
                    label: _saved == null ? 'Submit property' : 'Save changes',
                    loading: _saving,
                    onPressed: _readOnly ? null : _save,
                  ),
                ]),
              ],
            )
          : null,
    );
  }

  Widget _form() {
    final types = {
      for (final e in propertyTypeLabels.entries)
        if (e.key != 'COMMERCIAL' || !_isNew || _type == 'COMMERCIAL') e.key: e.value,
    };
    final isNewRecord = _isNew;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (_saved != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PropertyStatusChip(_saved!.status),
            ),
          ),
        const SectionTitle('Basics'),
        _text(_title, 'Title', key: 'title', required: true),
        _choice('type', 'Type', types, _type, (v) => _type = v, required: true),
        _choice('category', 'For sale or for rent', propertyCategoryLabels, _category, (v) => _category = v, required: isNewRecord),
        _choice('constructionStatus', 'Construction status', constructionStatusLabels, _constructionStatus, (v) => _constructionStatus = v,
            required: isNewRecord),
        _number(_percentage, 'Construction progress (%)', key: 'percentage', whole: true),
        if (_hasRooms)
          SwitchListTile(
            key: const Key('property-furnished'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Fully furnished'),
            value: _furnished,
            onChanged: (v) => setState(() => _furnished = v),
          ),
        const SectionTitle('Price'),
        const Text('Give at least one price.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        _number(_priceEtb, 'Price (ETB)', key: 'priceEtb'),
        _number(_priceUsd, 'Price (USD)', key: 'priceUsd'),
        const SectionTitle('Size and layout'),
        _number(_area, 'Area (m²)', key: 'area', required: isNewRecord),
        if (_hasRooms) ...[
          _number(_bedrooms, 'Bedrooms', key: 'bedrooms', whole: true),
          _number(_bathrooms, 'Bathrooms', key: 'bathrooms', whole: true),
        ],
        _number(_floor, 'Floor', key: 'floor', whole: true),
        _number(_totalFloors, 'Total floors', key: 'totalFloors', whole: true),
        if (isNewRecord) ...[
          const SectionTitle('Building'),
          DropdownButtonFormField<String>(
            key: const Key('property-building'),
            initialValue: _buildingId ?? '',
            isExpanded: true,
            decoration: orderField('Building'),
            items: [
              const DropdownMenuItem(value: '', child: Text('None (standalone property)')),
              for (final b in _buildings) DropdownMenuItem(value: b.id, child: Text(b.name, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _copyBuilding(v == null || v.isEmpty ? null : v)),
          ),
          const SizedBox(height: 12),
          _text(_unit, 'Unit number', key: 'unit', hint: 'e.g. A-101'),
        ],
        const SectionTitle('Location'),
        _text(_address, 'Address', key: 'address', required: true),
        _text(_city, 'City', key: 'city', required: true),
        if (isNewRecord) _text(_state, 'Region', key: 'state'),
        _text(_country, 'Country', key: 'country', required: true),
        if (isNewRecord) _text(_zip, 'Postal code', key: 'zip'),
        const SectionTitle('Description'),
        _text(_description, 'Description', key: 'description', lines: 4),
        const SectionTitle('Pictures'),
        if (_saved == null)
          const Text('Submit the property first, then add pictures.', key: Key('property-images-after-save'), style: TextStyle(color: AppTheme.textSecondary))
        else
          _images(_saved!),
        const SectionTitle('360° tour'),
        if (_saved == null)
          const Text('Submit the property first, then add a 360° tour.',
              key: Key('property-tour-after-save'), style: TextStyle(color: AppTheme.textSecondary))
        else
          PropertyTourEditor(key: ValueKey('tour-${_saved!.id}'), propertyId: _saved!.id, pickImage: widget.pickTourImage),
        const SizedBox(height: 8),
        const Text('Credit offers, documents and the map location are managed on the website.',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      ],
    );
  }

  Widget _images(PropertyModel p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (p.images.isEmpty)
          const Text('No pictures yet. Listings with photos get far more enquiries.', style: TextStyle(color: AppTheme.textSecondary))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final img in p.images)
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 96,
                      height: 96,
                      color: AppTheme.violet50,
                      child: netImage('${ApiConfig.baseOrigin}/api/v1/properties/${p.id}/images/${img.id}/file',
                          fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(LucideIcons.image, color: AppTheme.textMuted)),
                    ),
                  ),
                  if (!_readOnly)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: Key('property-image-remove-${img.id}'),
                          customBorder: const CircleBorder(),
                          onTap: _uploading ? null : () => _removeImage(img),
                          child: const Padding(padding: EdgeInsets.all(4), child: Icon(LucideIcons.x, size: 14, color: AppTheme.error)),
                        ),
                      ),
                    ),
                ]),
            ],
          ),
        if (!_readOnly) ...[
          const SizedBox(height: 10),
          SecondaryAction(
            key: const Key('property-add-images'),
            label: _uploading ? 'Uploading…' : 'Add pictures',
            icon: LucideIcons.imagePlus,
            onPressed: _uploading ? null : _addImages,
          ),
        ],
      ],
    );
  }

  Widget _choice(String key, String label, Map<String, String> options, String? value, void Function(String?) set, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: Key('property-$key'),
        initialValue: options.containsKey(value) ? value : null,
        isExpanded: true,
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]),
        items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
        onChanged: (v) => setState(() => set(v)),
      ),
    );
  }

  Widget _text(TextEditingController c, String label, {required String key, bool required = false, int lines = 1, String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('property-$key'),
        controller: c,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 3,
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]).copyWith(hintText: trn(hint)),
      ),
    );
  }

  Widget _number(TextEditingController c, String label, {required String key, bool required = false, bool whole = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('property-$key'),
        controller: c,
        keyboardType: whole ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]),
      ),
    );
  }
}

/// A property's sale status in the colours the website uses.
class PropertyStatusChip extends StatelessWidget {
  final String status;
  const PropertyStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'AVAILABLE' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'RESERVED' => (const Color(0xFFFEF3C7), AppTheme.goldText),
      _ => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
    };
    return TagChip(propertyStatusLabels[status] ?? enumLabel(status), background: bg, foreground: fg);
  }
}
