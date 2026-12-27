import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';

import '../../../core/providers/property_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';

/// Opens the property filters and returns the choice, or null when the sheet was dismissed.
/// Search and the type chips stay as they are; this sets offer, city, price and rooms.
Future<PropertyFilters?> showPropertyFilters(BuildContext context, PropertyFilters current) {
  return showModalBottomSheet<PropertyFilters>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: (_) => FilterBottomSheet(current: current),
  );
}

class FilterBottomSheet extends StatefulWidget {
  final PropertyFilters current;
  const FilterBottomSheet({super.key, required this.current});

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  late final _city = TextEditingController(text: widget.current.city ?? '');
  late final _min = TextEditingController(text: widget.current.minPrice?.toStringAsFixed(0) ?? '');
  late final _max = TextEditingController(text: widget.current.maxPrice?.toStringAsFixed(0) ?? '');
  late final _minArea = TextEditingController(text: widget.current.minArea?.toStringAsFixed(0) ?? '');
  late final _maxArea = TextEditingController(text: widget.current.maxArea?.toStringAsFixed(0) ?? '');
  late String? _offer = widget.current.offer;
  late int? _bedrooms = widget.current.bedrooms;
  late int? _bathrooms = widget.current.bathrooms;
  String? _error;

  @override
  void dispose() {
    _city.dispose();
    _min.dispose();
    _max.dispose();
    _minArea.dispose();
    _maxArea.dispose();
    super.dispose();
  }

  void _apply() {
    final min = double.tryParse(_min.text.replaceAll(',', '').trim());
    final max = double.tryParse(_max.text.replaceAll(',', '').trim());
    if (min != null && max != null && min > max) {
      setState(() => _error = 'The lowest price is above the highest price.');
      return;
    }
    final minArea = double.tryParse(_minArea.text.replaceAll(',', '').trim());
    final maxArea = double.tryParse(_maxArea.text.replaceAll(',', '').trim());
    if (minArea != null && maxArea != null && minArea > maxArea) {
      setState(() => _error = 'The smallest area is above the largest area.');
      return;
    }
    Navigator.pop(
      context,
      widget.current.withSheet(
        offer: _offer,
        city: _city.text.trim().isEmpty ? null : _city.text.trim(),
        minPrice: min,
        maxPrice: max,
        bedrooms: _bedrooms,
        bathrooms: _bathrooms,
        minArea: minArea,
        maxArea: maxArea,
      ),
    );
  }

  void _reset() => setState(() {
        _city.clear();
        _min.clear();
        _max.clear();
        _minArea.clear();
        _maxArea.clear();
        _offer = null;
        _bedrooms = null;
        _bathrooms = null;
        _error = null;
      });

  InputDecoration _field(String label, {String? suffix}) => InputDecoration(
        labelText: trn(label),
        suffixText: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Filters', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                ),
                TextButton(key: const Key('filter-reset'), onPressed: _reset, child: const Text('Reset')),
              ],
            ),
            _label('Looking to'),
            PillChoices<String?>(
              key: const Key('filter-offer'),
              padding: EdgeInsets.zero,
              values: const [null, 'FOR_SALE', 'FOR_RENTAL'],
              selected: _offer,
              label: (o) => switch (o) { 'FOR_SALE' => 'Buy', 'FOR_RENTAL' => 'Rent', _ => 'Buy or rent' },
              onSelected: (o) => setState(() => _offer = o),
            ),
            _label('City'),
            TextField(key: const Key('filter-city'), controller: _city, decoration: _field('e.g. Addis Ababa')),
            _label('Price'),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('filter-min'),
                    controller: _min,
                    keyboardType: TextInputType.number,
                    decoration: _field('From', suffix: 'ETB'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('filter-max'),
                    controller: _max,
                    keyboardType: TextInputType.number,
                    decoration: _field('To', suffix: 'ETB'),
                  ),
                ),
              ],
            ),
            _label('Area'),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('filter-min-area'),
                    controller: _minArea,
                    keyboardType: TextInputType.number,
                    decoration: _field('From', suffix: 'm²'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('filter-max-area'),
                    controller: _maxArea,
                    keyboardType: TextInputType.number,
                    decoration: _field('To', suffix: 'm²'),
                  ),
                ),
              ],
            ),
            _label('Bedrooms'),
            PillChoices<int?>(
              key: const Key('filter-beds'),
              padding: EdgeInsets.zero,
              values: const [null, 1, 2, 3, 4, 5],
              selected: _bedrooms,
              label: (n) => n == null ? 'Any' : '$n+',
              onSelected: (n) => setState(() => _bedrooms = n),
            ),
            _label('Bathrooms'),
            PillChoices<int?>(
              key: const Key('filter-baths'),
              padding: EdgeInsets.zero,
              values: const [null, 1, 2, 3, 4],
              selected: _bathrooms,
              label: (n) => n == null ? 'Any' : '$n+',
              onSelected: (n) => setState(() => _bathrooms = n),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, key: const Key('filter-error'), style: const TextStyle(color: AppTheme.error, fontSize: 13)),
              ),
            const SizedBox(height: 22),
            PrimaryAction(key: const Key('filter-apply'), label: 'Show properties', onPressed: _apply),
          ],
        ),
      ),
    );
  }
}
