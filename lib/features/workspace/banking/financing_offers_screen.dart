import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/banking_model.dart';
import '../../../core/providers/banking_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'banking_widgets.dart';

String _short(String id) => '#${id.length > 8 ? id.substring(0, 8) : id}';

/// The bank's financing offers: general ones, and ones on particular properties or buildings.
class FinancingOffersScreen extends ConsumerStatefulWidget {
  final String bankId;
  const FinancingOffersScreen({super.key, required this.bankId});

  @override
  ConsumerState<FinancingOffersScreen> createState() => _FinancingOffersScreenState();
}

class _FinancingOffersScreenState extends ConsumerState<FinancingOffersScreen> {
  List<FinancingOffer>? _rows;
  List<CreditProduct> _products = const [];
  String? _loadError;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final service = ref.read(bankingServiceProvider);
    try {
      final results = await Future.wait([
        service.financingOffers(widget.bankId),
        service.creditProducts(widget.bankId).catchError((_) => <CreditProduct>[]),
      ]);
      if (mounted) {
        setState(() {
          _rows = results[0] as List<FinancingOffer>;
          _products = results[1] as List<CreditProduct>;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the financing offers.'));
    }
  }

  String _productName(FinancingOffer o) =>
      o.creditProductName ?? _products.where((p) => p.id == o.creditProductId).map((p) => p.name).firstOrNull ?? 'Unknown product';

  Future<void> _open([FinancingOffer? offer]) async {
    final notice = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => FinancingOfferFormScreen(bankId: widget.bankId, products: _products, offer: offer)),
    );
    if (notice != null && mounted) {
      setState(() => _notice = notice);
      _load();
    }
  }

  Future<void> _delete(FinancingOffer o) async {
    final done = await showActionSheet<bool>(
      context,
      title: 'Delete ${o.reference}?',
      help: 'Buyers no longer see this offer. This cannot be undone.',
      submitLabel: 'Delete the offer',
      danger: true,
      fallbackError: 'Could not delete the financing offer.',
      submit: (_) async {
        await ref.read(bankingServiceProvider).deleteFinancingOffer(widget.bankId, o.id);
        return true;
      },
    );
    if (done == true && mounted) {
      setState(() {
        _rows = [for (final r in _rows ?? const <FinancingOffer>[]) if (r.id != o.id) r];
        _notice = 'Financing offer deleted.';
      });
    }
  }

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Financing offers'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      floatingActionButton: rows == null || _readOnly
          ? null
          : FloatingActionButton.extended(
              key: const Key('offer-add'),
              onPressed: () => _open(),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Add an offer'),
            ),
      body: _loadError != null && rows == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 12)],
                      // The rows stay when they cannot be read again; the reader is told they may be out of date.
                      if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                      if (rows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 80),
                          child: EmptyView(icon: LucideIcons.percent, message: 'No financing offers yet.'),
                        )
                      else
                        for (final o in rows) _row(o),
                    ],
                  ),
                ),
    );
  }

  Widget _row(FinancingOffer o) {
    return Container(
      key: Key('offer-${o.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(o.reference, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            const SizedBox(width: 8),
            BankingStatusChip(o.status),
          ]),
          const SizedBox(height: 10),
          FactRows({
            'Credit product': _productName(o),
            'For': o.propertyId != null
                ? 'Property ${_short(o.propertyId!)}'
                : (o.buildingId != null ? 'Building ${_short(o.buildingId!)}' : 'Any property'),
            if (o.specialInterestRate != null) 'Special interest rate': '${marketMoneyQty(o.specialInterestRate!)}%',
            if (o.specialLTVRatio != null) 'Special loan-to-value': '${(o.specialLTVRatio! * 100).toStringAsFixed(0)}%',
            if (o.specialTerms != null) 'Special terms': o.specialTerms!,
          }),
          if (!_readOnly) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: SecondaryAction(key: Key('offer-edit-${o.id}'), label: 'Edit', icon: LucideIcons.pencil, onPressed: () => _open(o))),
              const SizedBox(width: 10),
              Expanded(
                  child: SecondaryAction(key: Key('offer-delete-${o.id}'), label: 'Delete', icon: LucideIcons.trash2, danger: true, onPressed: () => _delete(o))),
            ]),
          ],
        ],
      ),
    );
  }
}

enum OfferLink { general, properties, buildings }

/// Adds or edits a financing offer. A new offer can cover several properties or buildings at
/// once: one offer is created for each. Returns a line saying what was done.
class FinancingOfferFormScreen extends ConsumerStatefulWidget {
  final String bankId;
  final List<CreditProduct> products;
  final FinancingOffer? offer;
  const FinancingOfferFormScreen({super.key, required this.bankId, required this.products, this.offer});

  @override
  ConsumerState<FinancingOfferFormScreen> createState() => _FinancingOfferFormScreenState();
}

class _FinancingOfferFormScreenState extends ConsumerState<FinancingOfferFormScreen> {
  late final FinancingOffer? _o = widget.offer;
  late String? _productId = _o?.creditProductId ?? (widget.products.length == 1 ? widget.products.first.id : null);
  late OfferLink _link = _o?.buildingId != null ? OfferLink.buildings : (_o?.propertyId != null ? OfferLink.properties : OfferLink.general);
  late final _rate = TextEditingController(text: _o?.specialInterestRate == null ? '' : marketMoneyQty(_o!.specialInterestRate!));
  late final _ltv = TextEditingController(text: _o?.specialLTVRatio == null ? '' : marketMoneyQty(_o!.specialLTVRatio!));
  late final _terms = TextEditingController(text: _o?.specialTerms ?? '');
  late final _project = TextEditingController(text: _o?.projectId ?? '');
  final _search = TextEditingController();
  Timer? _debounce;
  List<OfferTarget>? _results;
  bool _searching = false;
  String? _searchError;

  /// Picked properties or buildings, by id, kept in the order they were picked.
  final Map<String, OfferTarget> _picked = {};

  /// Offers created by this form so far, across retries.
  int _created = 0;
  bool _saving = false;
  String? _error;
  String? _productError;
  String? _rateError;
  String? _ltvError;

  bool get _editing => _o != null;

  @override
  void initState() {
    super.initState();
    final linked = _o?.propertyId ?? _o?.buildingId;
    if (linked != null) {
      _picked[linked] = OfferTarget(id: linked, name: '${_o!.propertyId != null ? 'Property' : 'Building'} ${_short(linked)}');
      _loadLinked(linked);
    }
  }

  Future<void> _loadLinked(String id) async {
    try {
      final service = ref.read(bankingServiceProvider);
      final t = _o!.propertyId != null ? await service.property(id) : await service.building(id);
      if (mounted && _picked.containsKey(id)) setState(() => _picked[id] = t);
    } catch (_) {
      // The short reference stays; the offer can still be saved.
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_rate, _ltv, _terms, _project, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setLink(OfferLink l) {
    if (l == _link) return;
    setState(() {
      _link = l;
      _picked.clear();
      _results = null;
      _search.clear();
      _searchError = null;
    });
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _runSearch);
  }

  Future<void> _runSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) {
      setState(() => _results = null);
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final service = ref.read(bankingServiceProvider);
      final rows = _link == OfferLink.buildings ? await service.searchBuildings(q) : await service.searchProperties(q);
      if (mounted && _search.text.trim() == q) setState(() => _results = rows);
    } catch (e) {
      if (mounted) setState(() => _searchError = failureText(e, 'Could not search. Please try again.'));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _toggle(OfferTarget t) {
    setState(() {
      if (_picked.containsKey(t.id)) {
        _picked.remove(t.id);
      } else {
        if (_editing) _picked.clear();
        _picked[t.id] = t;
      }
    });
  }

  Future<void> _save() async {
    final rate = parseAmount(_rate.text);
    final ltv = parseAmount(_ltv.text);
    setState(() {
      _productError = _productId == null ? 'Choose a credit product.' : null;
      _rateError = _rate.text.trim().isNotEmpty && (rate == null || rate < 0 || rate > 100) ? 'Enter a rate from 0 to 100.' : null;
      _ltvError = _ltv.text.trim().isNotEmpty && (ltv == null || ltv < 0 || ltv > 1) ? 'Enter a ratio from 0 to 1, e.g. 0.9.' : null;
      _error = null;
      if (_link != OfferLink.general && _picked.isEmpty) {
        _error = _link == OfferLink.properties ? 'Please pick at least one property.' : 'Please pick at least one building.';
      } else if (_productError != null || _rateError != null || _ltvError != null) {
        _error = 'Please check the fields marked in red.';
      }
    });
    if (_error != null) return;
    final base = FinancingOfferRequest(
      creditProductId: _productId!,
      projectId: _link == OfferLink.general ? _project.text : null,
      specialInterestRate: rate == 0 ? null : rate,
      specialLTVRatio: ltv == 0 ? null : ltv,
      specialTerms: _terms.text,
    );
    final service = ref.read(bankingServiceProvider);
    final before = _created;
    final asked = _picked.length;
    setState(() => _saving = true);
    try {
      if (_editing) {
        final id = _picked.keys.firstOrNull;
        final body = _link == OfferLink.properties ? base.forProperty(id!) : (_link == OfferLink.buildings ? base.forBuilding(id!) : base);
        await service.updateFinancingOffer(widget.bankId, _o!.id, body);
        if (mounted) Navigator.pop(context, 'Financing offer saved.');
        return;
      }
      if (_link == OfferLink.general) {
        await service.createFinancingOffer(widget.bankId, base);
        if (mounted) Navigator.pop(context, 'Financing offer added.');
        return;
      }
      // One offer per picked property or building. What was created leaves the list, so a retry
      // after a failure only sends the rest.
      for (final t in [..._picked.values]) {
        await service.createFinancingOffer(widget.bankId, _link == OfferLink.properties ? base.forProperty(t.id) : base.forBuilding(t.id));
        _created++;
        if (mounted) setState(() => _picked.remove(t.id));
      }
      if (mounted) Navigator.pop(context, _created == 1 ? 'Financing offer added.' : '$_created financing offers added.');
    } catch (e) {
      final made = _created - before;
      final why = failureText(e, 'Could not save the financing offer. Please try again.');
      if (mounted) setState(() => _error = made > 0 ? 'Added $made of $asked offers. The rest are still picked: $why' : why);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final noun = _link == OfferLink.buildings ? 'building' : 'property';
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_editing ? 'Edit financing offer' : 'New financing offer'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (widget.products.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: InlineError('Add a credit product first: every offer is based on one.'),
            ),
          DropdownButtonFormField<String>(
            key: const Key('offer-product'),
            initialValue: widget.products.any((p) => p.id == _productId) ? _productId : null,
            isExpanded: true,
            decoration: orderField('Credit product *', error: _productError),
            items: [
              for (final p in widget.products)
                DropdownMenuItem(value: p.id, child: Text('${p.name} · ${marketMoneyQty(p.interestRate)}%', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _saving ? null : (v) => setState(() => _productId = v),
          ),
          const SectionTitle('Who the offer is for'),
          ChoiceCard(
            key: const Key('offer-link-general'),
            icon: LucideIcons.globe,
            title: 'Any property',
            subtitle: 'A general offer, not tied to a listing.',
            selected: _link == OfferLink.general,
            onTap: () => _setLink(OfferLink.general),
          ),
          const SizedBox(height: 8),
          ChoiceCard(
            key: const Key('offer-link-properties'),
            icon: LucideIcons.house,
            title: 'Particular properties',
            subtitle: _editing ? 'This offer covers one property.' : 'One offer is added for each property you pick.',
            selected: _link == OfferLink.properties,
            onTap: () => _setLink(OfferLink.properties),
          ),
          const SizedBox(height: 8),
          ChoiceCard(
            key: const Key('offer-link-buildings'),
            icon: LucideIcons.building2,
            title: 'Particular buildings',
            subtitle: _editing ? 'This offer covers one building.' : 'One offer is added for each building you pick.',
            selected: _link == OfferLink.buildings,
            onTap: () => _setLink(OfferLink.buildings),
          ),
          if (_link == OfferLink.general) ...[
            const SizedBox(height: 12),
            TextField(key: const Key('offer-project'), controller: _project, enabled: !_saving, decoration: orderField('Project ID (optional)')),
          ] else ...[
            const SizedBox(height: 14),
            if (_picked.isNotEmpty) ...[
              Text(_picked.length == 1 ? '1 $noun picked' : '${_picked.length} ${noun == 'property' ? 'properties' : 'buildings'} picked',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in _picked.values)
                  InputChip(
                    key: Key('offer-picked-${t.id}'),
                    label: Text(t.name, overflow: TextOverflow.ellipsis),
                    onDeleted: _saving ? null : () => setState(() => _picked.remove(t.id)),
                  ),
              ]),
              const SizedBox(height: 12),
            ],
            BrowseSearchField(
              controller: _search,
              hint: _link == OfferLink.buildings ? 'Search buildings by name' : 'Search properties by title',
              onChanged: _onSearchChanged,
              onSubmitted: (_) => _runSearch(),
            ),
            const SizedBox(height: 8),
            if (_searching) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
            if (_searchError != null) InlineError(_searchError!),
            if (!_searching && _results != null && _results!.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text('No ${noun == 'property' ? 'properties' : 'buildings'} found.', style: const TextStyle(color: AppTheme.textSecondary)),
              ),
            for (final t in _results ?? const <OfferTarget>[])
              CheckboxListTile(
                key: Key('offer-result-${t.id}'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _picked.containsKey(t.id),
                onChanged: _saving ? null : (_) => _toggle(t),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: t.subtitle.isEmpty ? null : Text(t.subtitle, style: const TextStyle(fontSize: 12)),
              ),
          ],
          const SectionTitle('Special terms (optional)'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                key: const Key('offer-rate'),
                controller: _rate,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: orderField('Interest rate', error: _rateError, suffix: '%'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('offer-ltv'),
                controller: _ltv,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: orderField('Loan-to-value (0 to 1)', error: _ltvError),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('offer-terms'),
            controller: _terms,
            enabled: !_saving,
            minLines: 2,
            maxLines: 5,
            decoration: orderField('Terms buyers should know'),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
          BottomActionBar(children: [
            PrimaryAction(
              key: const Key('offer-save'),
              label: _editing
                  ? 'Save'
                  : (_link != OfferLink.general && _picked.length > 1 ? 'Add ${_picked.length} offers' : 'Add the offer'),
              loading: _saving,
              onPressed: widget.products.isEmpty || readOnly ? null : _save,
            ),
          ]),
        ],
      ),
    );
  }
}
