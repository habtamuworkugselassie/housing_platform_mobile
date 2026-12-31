import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/building_model.dart' show enumLabel;
import '../../../core/models/property_model.dart';
import '../../../core/models/property_workspace_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../widgets/workspace_widgets.dart';
import 'property_form_screen.dart';
import '../../../core/widgets/sized_image.dart';

/// Every property of the agent's company, whoever listed it. The counts at the top filter the
/// list (all, available, reserved, sold) and the search narrows it by title, city or type, as
/// on the website. A property opens in the edit form; the bin deletes it.
///
/// Agents, sponsorship applications, credit offers and property documents are managed on the
/// website.
class MyPropertiesScreen extends ConsumerStatefulWidget {
  const MyPropertiesScreen({super.key});

  @override
  ConsumerState<MyPropertiesScreen> createState() => _MyPropertiesScreenState();
}

class _MyPropertiesScreenState extends ConsumerState<MyPropertiesScreen> {
  List<PropertyModel>? _rows;
  String? _error;
  String? _notice;
  String _filter = 'ALL';
  final _search = TextEditingController();

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await ref.read(propertyWorkspaceServiceProvider).myProperties();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load your properties.'));
    }
  }

  Future<void> _delete(PropertyModel p) async {
    final ok = await showActionSheet<bool>(
      context,
      key: const Key('property-delete-sheet'),
      title: 'Delete the property "${p.title}"?',
      help: 'Its pictures, documents, 360° tour and reviews are deleted with it. This cannot be undone.',
      submitLabel: 'Delete property',
      danger: true,
      submit: (_) async {
        await ref.read(propertyWorkspaceServiceProvider).deleteProperty(p.id);
        return true;
      },
      fallbackError: 'Failed to delete property',
    );
    if (ok == true && mounted) {
      setState(() => _notice = 'Property deleted.');
      _load();
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My properties'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: rows == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(rows)),
      bottomNavigationBar: rows == null || _readOnly
          ? null
          : BottomActionBar(children: [
              PrimaryAction(
                key: const Key('properties-submit'),
                label: 'Submit a property',
                icon: LucideIcons.plus,
                onPressed: () => _open(const PropertyFormScreen()),
              ),
            ]),
    );
  }

  Widget _body(List<PropertyModel> rows) {
    final q = _search.text.trim().toLowerCase();
    final visible = rows
        .where((p) => (_filter == 'ALL' || p.status == _filter) && (q.isEmpty || '${p.title} ${p.city} ${p.type}'.toLowerCase().contains(q)))
        .toList();
    int count(String s) => rows.where((p) => p.status == s).length;
    Widget stat(String key, String label, int value) => KpiTile(
          key: Key('prop-stat-$key'),
          label: label,
          value: '$value',
          selected: _filter == key,
          onTap: () => setState(() => _filter = key),
        );
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
        if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
        TileGrid(children: [
          stat('ALL', 'Company properties', rows.length),
          stat('AVAILABLE', 'Available', count('AVAILABLE')),
          stat('RESERVED', 'Reserved', count('RESERVED')),
          stat('SOLD', 'Sold', count('SOLD')),
        ]),
        BrowseSearchField(controller: _search, hint: 'Search', onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: EmptyView(icon: LucideIcons.house, message: 'No properties yet. Submit your first property.'),
          )
        else if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: EmptyView(icon: LucideIcons.searchX, message: 'No properties match.'),
          )
        else
          for (final p in visible) _row(p),
      ],
    );
  }

  Widget _row(PropertyModel p) {
    final first = p.images.isEmpty ? null : (p.images.where((i) => i.isPrimary).firstOrNull ?? p.images.first);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('property-${p.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () => _open(PropertyFormScreen(existing: p)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 64,
                  height: 64,
                  color: AppTheme.violet50,
                  child: first == null
                      ? const Icon(LucideIcons.house, color: AppTheme.textMuted)
                      : netImage('${ApiConfig.baseOrigin}/api/v1/properties/${p.id}/images/${first.id}/file',
                          fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(LucideIcons.image, color: AppTheme.textMuted)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  Text([p.city, propertyTypeLabels[p.type] ?? enumLabel(p.type), if (p.unitNumber != null) p.unitNumber!].where((s) => s.isNotEmpty).join(' · '),
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Expanded(
                      child: Text(p.price > 0 ? p.priceLabel : 'No price',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
                    ),
                    PropertyStatusChip(p.status),
                  ]),
                ]),
              ),
              if (!_readOnly)
                IconButton(
                  key: Key('property-delete-${p.id}'),
                  tooltip: trn('Delete'),
                  onPressed: () => _delete(p),
                  icon: const Icon(LucideIcons.trash2, color: AppTheme.error),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
