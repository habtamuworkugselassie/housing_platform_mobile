import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/building_model.dart';
import '../../../core/models/property_workspace_model.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'property_form_screen.dart';

/// The company's buildings: add one, edit it, delete it, or add a property in it.
class CompanyBuildingsScreen extends ConsumerStatefulWidget {
  const CompanyBuildingsScreen({super.key});

  @override
  ConsumerState<CompanyBuildingsScreen> createState() => _CompanyBuildingsScreenState();
}

class _CompanyBuildingsScreenState extends ConsumerState<CompanyBuildingsScreen> {
  String? _companyId;
  List<BuildingModel>? _rows;
  String? _loadError;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final s = ref.read(propertyWorkspaceServiceProvider);
    try {
      final id = _companyId ?? await s.companyId();
      if (id == null) {
        if (mounted) setState(() => _loadError = 'No organization found. Please register as an agent or create a company.');
        return;
      }
      final rows = await s.buildings(id);
      if (mounted) {
        setState(() {
          _companyId = id;
          _rows = rows;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Failed to load buildings'));
    }
  }

  Future<void> _form([BuildingModel? b]) async {
    final saved = await Navigator.push<BuildingModel>(
      context,
      MaterialPageRoute(builder: (_) => BuildingFormScreen(companyId: _companyId!, existing: b)),
    );
    if (saved != null && mounted) {
      setState(() {
        _notice = b == null ? 'Building added.' : 'Building updated.';
        _error = null;
      });
      _load();
    }
  }

  Future<void> _delete(BuildingModel b) async {
    final ok = await showActionSheet<bool>(
      context,
      key: const Key('building-delete-sheet'),
      title: 'Delete the building "${b.name}"?',
      help: 'All its properties are deleted with it. This cannot be undone.',
      submitLabel: 'Delete building',
      danger: true,
      submit: (_) async {
        await ref.read(propertyWorkspaceServiceProvider).deleteBuilding(b.id, _companyId!);
        return true;
      },
      fallbackError: 'Failed to delete building',
    );
    if (ok == true && mounted) {
      setState(() {
        _notice = 'Building deleted.';
        _error = null;
      });
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Buildings'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: rows == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
                  if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                  if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 10)],
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: EmptyView(icon: LucideIcons.building2, message: 'No buildings yet. Add your first building.'),
                    )
                  else
                    for (final b in rows) _row(b),
                ],
              ),
            ),
      bottomNavigationBar: rows == null
          ? null
          : BottomActionBar(children: [
              PrimaryAction(key: const Key('building-add'), label: 'Add a building', icon: LucideIcons.plus, onPressed: () => _form()),
            ]),
    );
  }

  Widget _row(BuildingModel b) {
    return Container(
      key: Key('building-${b.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.textPrimary))),
          if (b.status != null) TagChip(buildingStatusLabels[b.status] ?? enumLabel(b.status)),
        ]),
        if (b.location.isNotEmpty) Text(b.location, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 4),
        Text(
          [
            if (b.buildingType != null) buildingTypeLabels[b.buildingType] ?? enumLabel(b.buildingType),
            if (categoryLabel(b.category) != null) categoryLabel(b.category)!,
            if (b.totalFloors != null) '${b.totalFloors} floors',
            if (b.totalUnits != null) '${b.availableUnits ?? 0} of ${b.totalUnits} units available',
          ].join(' · '),
          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: SecondaryAction(key: Key('building-edit-${b.id}'), label: 'Edit', icon: LucideIcons.pencil, onPressed: () => _form(b)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SecondaryAction(
              key: Key('building-add-unit-${b.id}'),
              label: 'Add unit',
              icon: LucideIcons.plus,
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyFormScreen(buildingId: b.id))),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: Key('building-delete-${b.id}'),
            tooltip: trn('Delete'),
            onPressed: () => _delete(b),
            icon: const Icon(LucideIcons.trash2, color: AppTheme.error),
          ),
        ]),
      ]),
    );
  }
}

/// Adds or edits a building with the website's fields. A failure is shown in the form and what
/// was typed stays. Returns the saved building.
class BuildingFormScreen extends ConsumerStatefulWidget {
  final String companyId;
  final BuildingModel? existing;
  const BuildingFormScreen({super.key, required this.companyId, this.existing});

  @override
  ConsumerState<BuildingFormScreen> createState() => _BuildingFormScreenState();
}

class _BuildingFormScreenState extends ConsumerState<BuildingFormScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _country = TextEditingController(text: 'Ethiopia');
  final _zip = TextEditingController();
  final _floors = TextEditingController(text: '1');
  final _units = TextEditingController(text: '1');
  final _percentage = TextEditingController();
  final _year = TextEditingController();
  final _amenities = TextEditingController();
  final _facilities = TextEditingController();
  String? _type;
  String? _category;
  String _status = 'PLANNED';
  bool _furnished = false;
  bool _saving = false;
  String? _error;
  final Map<String, String> _fieldErrors = {};

  List<TextEditingController> get _controllers =>
      [_name, _description, _address, _city, _state, _country, _zip, _floors, _units, _percentage, _year, _amenities, _facilities];

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    if (b != null) {
      _name.text = b.name;
      _description.text = b.description ?? '';
      _address.text = b.address ?? '';
      _city.text = b.city ?? '';
      _state.text = b.state ?? '';
      _country.text = b.country ?? '';
      _zip.text = b.zipCode ?? '';
      _floors.text = b.totalFloors?.toString() ?? '';
      _units.text = b.totalUnits?.toString() ?? '';
      _percentage.text = b.constructionPercentage?.toString() ?? '';
      _year.text = b.yearBuilt?.toString() ?? '';
      _amenities.text = b.amenities ?? '';
      _facilities.text = b.facilities ?? '';
      _type = buildingTypeLabels.containsKey(b.buildingType) ? b.buildingType : null;
      _category = propertyCategoryLabels.containsKey(b.category) ? b.category : null;
      _status = buildingStatusLabels.containsKey(b.status) ? b.status! : 'PLANNED';
      _furnished = b.fullyFurnished;
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  bool _validate() {
    _fieldErrors.clear();
    if (_name.text.trim().isEmpty) _fieldErrors['name'] = 'Building name is required.';
    if (_address.text.trim().isEmpty) _fieldErrors['address'] = 'Address is required.';
    if (_city.text.trim().isEmpty) _fieldErrors['city'] = 'City is required.';
    if (_country.text.trim().isEmpty) _fieldErrors['country'] = 'Country is required.';
    if ((parseWhole(_floors.text) ?? 0) < 1) _fieldErrors['floors'] = 'At least 1.';
    if ((parseWhole(_units.text) ?? 0) < 1) _fieldErrors['units'] = 'At least 1.';
    if (_type == null) _fieldErrors['type'] = 'Choose a type.';
    if (_category == null) _fieldErrors['category'] = 'Choose for sale or for rent.';
    final pct = parseWhole(_percentage.text);
    if (_percentage.text.trim().isNotEmpty && (pct == null || pct < 0 || pct > 100)) _fieldErrors['percentage'] = 'Enter a number from 0 to 100.';
    if (_year.text.trim().isNotEmpty && parseWhole(_year.text) == null) _fieldErrors['year'] = 'Enter a year.';
    return _fieldErrors.isEmpty;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_validate()) {
      setState(() => _error = 'Some fields need your attention.');
      return;
    }
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final b = widget.existing;
    final body = BuildingRequest(
      name: _name.text.trim(),
      description: t(_description),
      address: _address.text.trim(),
      city: _city.text.trim(),
      state: t(_state),
      country: _country.text.trim(),
      zipCode: t(_zip),
      latitude: b?.latitude,
      longitude: b?.longitude,
      totalFloors: parseWhole(_floors.text)!,
      totalUnits: parseWhole(_units.text)!,
      buildingType: _type!,
      category: _category!,
      status: _status,
      constructionPercentage: parseWhole(_percentage.text),
      isFullyFurnished: _furnished,
      yearBuilt: parseWhole(_year.text),
      amenities: t(_amenities),
      facilities: t(_facilities),
    );
    setState(() => _saving = true);
    final s = ref.read(propertyWorkspaceServiceProvider);
    try {
      final saved = b == null ? await s.createBuilding(widget.companyId, body) : await s.updateBuilding(b.id, widget.companyId, body);
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Failed to save building'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(widget.existing == null ? 'Add a building' : 'Edit building'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const SectionTitle('Basics'),
          _text(_name, 'Building name', 'name', required: true),
          _text(_description, 'Description', 'description', lines: 3),
          _choice('type', 'Building type', buildingTypeLabels, _type, (v) => _type = v, required: true),
          _choice('category', 'For sale or for rent', propertyCategoryLabels, _category, (v) => _category = v, required: true),
          _choice('status', 'Status', buildingStatusLabels, _status, (v) => _status = v ?? 'PLANNED'),
          _text(_floors, 'Total floors', 'floors', required: true, number: true),
          _text(_units, 'Total units', 'units', required: true, number: true),
          _text(_percentage, 'Construction progress (%)', 'percentage', number: true),
          _text(_year, 'Year built', 'year', number: true),
          SwitchListTile(
            key: const Key('building-furnished'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Fully furnished'),
            value: _furnished,
            onChanged: (v) => setState(() => _furnished = v),
          ),
          const SectionTitle('Location'),
          _text(_address, 'Address', 'address', required: true),
          _text(_city, 'City', 'city', required: true),
          _text(_state, 'Region', 'state'),
          _text(_country, 'Country', 'country', required: true),
          _text(_zip, 'Postal code', 'zip'),
          const SectionTitle('Amenities and facilities'),
          _text(_amenities, 'Amenities', 'amenities', lines: 2),
          _text(_facilities, 'Facilities', 'facilities', lines: 2),
          const Text('The map location is set on the website.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
          BottomActionBar(children: [
            PrimaryAction(
              key: const Key('building-save'),
              label: widget.existing == null ? 'Add building' : 'Save changes',
              loading: _saving,
              onPressed: _save,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _choice(String key, String label, Map<String, String> options, String? value, void Function(String?) set, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: Key('building-$key'),
        initialValue: options.containsKey(value) ? value : null,
        isExpanded: true,
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]),
        items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
        onChanged: (v) => setState(() => set(v)),
      ),
    );
  }

  Widget _text(TextEditingController c, String label, String key, {bool required = false, int lines = 1, bool number = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('building-$key'),
        controller: c,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 3,
        keyboardType: number ? TextInputType.number : null,
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]),
      ),
    );
  }
}
