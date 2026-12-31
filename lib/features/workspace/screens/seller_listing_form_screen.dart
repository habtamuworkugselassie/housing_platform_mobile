import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/market_model.dart';
import '../../../core/models/seller_model.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/services/seller_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import '../../../core/widgets/sized_image.dart';

const _priceModels = {'PER_UNIT': 'Per unit', 'FIXED': 'Fixed price', 'RANGE': 'Price range', 'ON_REQUEST': 'On request'};

/// Creates or edits a product or service, as the website's listing form does: the category
/// decides the specifications asked for and whether stock and delivery (products) or scope
/// (services) apply. Pictures are added once the listing has been saved.
class SellerListingFormScreen extends ConsumerStatefulWidget {
  /// Null for a new listing.
  final String? listingId;

  /// Picks pictures from the gallery; replaced in tests.
  final Future<List<XFile>> Function()? pickImages;
  const SellerListingFormScreen({super.key, this.listingId, this.pickImages});

  @override
  ConsumerState<SellerListingFormScreen> createState() => _SellerListingFormScreenState();
}

class _SellerListingFormScreenState extends ConsumerState<SellerListingFormScreen> {
  List<MarketCategory>? _groups;
  MarketListing? _existing;
  String? _loadError;
  bool _loading = true;

  String? _groupId;
  String? _categoryId;
  String _priceModel = 'PER_UNIT';
  bool _vat = true;
  final Map<String, String> _attributes = {};
  final _attributeControllers = <String, TextEditingController>{};

  final _title = TextEditingController();
  final _descriptionEn = TextEditingController();
  final _descriptionAm = TextEditingController();
  final _brand = TextEditingController();
  final _unitPrice = TextEditingController();
  final _priceFrom = TextEditingController();
  final _priceTo = TextEditingController();
  final _unit = TextEditingController();
  final _stock = TextEditingController();
  final _minOrder = TextEditingController();
  final _leadTime = TextEditingController();
  final _deliveryFee = TextEditingController();
  final _deliveryDays = TextEditingController();
  final _deliveryAreas = TextEditingController();
  final _serviceArea = TextEditingController();
  final _scope = TextEditingController();
  final _deliverables = TextEditingController();
  final _licence = TextEditingController();
  final _years = TextEditingController();
  final _portfolio = TextEditingController();

  bool _saving = false;
  bool _uploading = false;
  String? _error;
  String? _notice;
  final Map<String, String> _fieldErrors = {};

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  List<TextEditingController> get _controllers => [
        _title, _descriptionEn, _descriptionAm, _brand, _unitPrice, _priceFrom, _priceTo, _unit, _stock, _minOrder, _leadTime,
        _deliveryFee, _deliveryDays, _deliveryAreas, _serviceArea, _scope, _deliverables, _licence, _years, _portfolio,
      ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [..._controllers, ..._attributeControllers.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final service = ref.read(sellerServiceProvider);
    try {
      final groups = await service.categories();
      MarketListing? existing;
      if (widget.listingId != null) existing = await service.listing(widget.listingId!);
      if (!mounted) return;
      setState(() {
        _groups = groups;
        if (existing != null) _fill(existing);
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the listing form.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fill(MarketListing l) {
    _existing = l;
    _categoryId = l.categoryId;
    _groupId = _groups?.where((g) => g.children.any((c) => c.id == l.categoryId)).firstOrNull?.id;
    String n(double? v) => v == null ? '' : marketMoneyQty(v);
    String i(int? v) => v?.toString() ?? '';
    _title.text = l.title;
    _descriptionEn.text = l.description ?? '';
    _descriptionAm.text = l.descriptionAm ?? '';
    _brand.text = l.brand ?? '';
    _priceModel = _priceModels.containsKey(l.priceModel) ? l.priceModel : 'ON_REQUEST';
    _unitPrice.text = n(l.unitPrice);
    _priceFrom.text = n(l.priceFrom);
    _priceTo.text = n(l.priceTo);
    _unit.text = l.unit ?? '';
    _vat = l.vatInclusive;
    _stock.text = n(l.stockQty);
    _minOrder.text = n(l.minOrderQty);
    _leadTime.text = i(l.leadTimeDays);
    _deliveryFee.text = n(l.deliveryFee);
    _deliveryDays.text = i(l.deliveryDays);
    _deliveryAreas.text = l.deliveryAreas.join(', ');
    _serviceArea.text = l.serviceArea ?? '';
    _scope.text = l.scopeOfWork ?? '';
    _deliverables.text = l.deliverables ?? '';
    _licence.text = l.professionalLicence ?? '';
    _years.text = i(l.yearsExperience);
    _portfolio.text = l.portfolioUrl ?? '';
    _attributes
      ..clear()
      ..addAll({for (final e in l.attributes.entries) if (e.value != null) e.key: e.value.toString()});
    for (final e in _attributes.entries) {
      _attributeController(e.key).text = e.value;
    }
  }

  MarketCategory? get _group => _groups?.where((g) => g.id == _groupId).firstOrNull;
  MarketCategory? get _category => _groups?.expand((g) => g.children).where((c) => c.id == _categoryId).firstOrNull;
  bool get _isService => _category?.kind == 'SERVICE';

  TextEditingController _attributeController(String key) => _attributeControllers.putIfAbsent(key, TextEditingController.new);

  /// Checks what the website's form requires; marks the fields and says what is missing.
  bool _validate() {
    _fieldErrors.clear();
    if (_categoryId == null || _title.text.trim().isEmpty) {
      _error = 'Choose a category and give the listing a title.';
      if (_title.text.trim().isEmpty) _fieldErrors['title'] = 'A title is required.';
      return false;
    }
    if (_priceModel == 'PER_UNIT' || _priceModel == 'FIXED') {
      final p = parseAmount(_unitPrice.text);
      if (p == null || p < 1) _fieldErrors['unitPrice'] = 'Enter a price of at least 1.';
    }
    if (_priceModel == 'RANGE') {
      final from = parseAmount(_priceFrom.text), to = parseAmount(_priceTo.text);
      if (from == null || from < 1) _fieldErrors['priceFrom'] = 'Enter a price of at least 1.';
      if (to == null || to < 1) _fieldErrors['priceTo'] = 'Enter a price of at least 1.';
    }
    for (final d in _category?.attributes ?? const <CategoryAttribute>[]) {
      final v = d.type == 'ENUM' || d.type == 'BOOLEAN' ? _attributes[d.key] : _attributeController(d.key).text.trim();
      if (d.required && (v == null || v.isEmpty)) _fieldErrors['attr.${d.key}'] = 'Required.';
      if (d.type == 'NUMBER' && v != null && v.isNotEmpty && parseAmount(v) == null) _fieldErrors['attr.${d.key}'] = 'Enter a number.';
    }
    if (_fieldErrors.isNotEmpty) {
      _error = 'Some fields need your attention.';
      return false;
    }
    return true;
  }

  ListingRequest _request(bool publish) {
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final attrs = <String, dynamic>{};
    for (final d in _category?.attributes ?? const <CategoryAttribute>[]) {
      final v = d.type == 'ENUM' || d.type == 'BOOLEAN' ? (_attributes[d.key] ?? '') : _attributeController(d.key).text.trim();
      attrs[d.key] = v.isEmpty ? null : v;
    }
    return ListingRequest(
      categoryId: _categoryId!,
      title: _title.text.trim(),
      isService: _isService,
      descriptionEn: t(_descriptionEn),
      descriptionAm: t(_descriptionAm),
      brand: t(_brand),
      priceModel: _priceModel,
      unitPrice: parseAmount(_unitPrice.text),
      priceFrom: parseAmount(_priceFrom.text),
      priceTo: parseAmount(_priceTo.text),
      unit: t(_unit) ?? _category?.baseUnit,
      vatInclusive: _vat,
      stockQty: parseAmount(_stock.text),
      minOrderQty: parseAmount(_minOrder.text),
      leadTimeDays: parseWhole(_leadTime.text),
      deliveryFee: parseAmount(_deliveryFee.text),
      deliveryDays: parseWhole(_deliveryDays.text),
      deliveryAreas: _deliveryAreas.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      serviceArea: t(_serviceArea),
      scopeOfWork: t(_scope),
      deliverables: t(_deliverables),
      professionalLicence: t(_licence),
      yearsExperience: parseWhole(_years.text),
      portfolioUrl: t(_portfolio),
      attributes: attrs,
      publish: publish,
    );
  }

  Future<void> _save(bool publish) async {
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
    final service = ref.read(sellerServiceProvider);
    try {
      final body = _request(publish);
      final saved = _existing == null ? await service.createListing(body) : await service.updateListing(_existing!.id, body);
      if (!mounted) return;
      setState(() {
        _existing = saved;
        _notice = switch (saved.status) {
          'PUBLISHED' => 'Published. Your listing is live.',
          'PENDING_REVIEW' => 'Sent for review. It goes live once an admin approves it.',
          _ => 'Saved as draft.',
        };
      });
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the listing. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addImages() async {
    final picked = await (widget.pickImages ?? () => ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400))();
    if (picked.isEmpty || _existing == null) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final files = <UploadFile>[for (final f in picked) (bytes: await f.readAsBytes(), name: f.name.isEmpty ? 'photo.jpg' : f.name)];
      final updated = await ref.read(sellerServiceProvider).addImages(_existing!.id, files);
      if (mounted) setState(() => _existing = updated);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not add the pictures.'));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeImage(ListingImage image) async {
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final updated = await ref.read(sellerServiceProvider).removeImage(_existing!.id, image.id);
      if (mounted) setState(() => _existing = updated);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not remove the picture.'));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && _groups != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_existing == null && widget.listingId == null ? 'New listing' : 'Edit listing'),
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
                  SecondaryAction(key: const Key('listing-save-draft'), label: 'Save draft', onPressed: _saving || _readOnly ? null : () => _save(false)),
                  PrimaryAction(key: const Key('listing-save-publish'), label: 'Save and publish', loading: _saving, onPressed: _readOnly ? null : () => _save(true)),
                ]),
              ],
            )
          : null,
    );
  }

  Widget _form() {
    final groups = _groups!;
    final category = _category;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (_existing?.status != null) Align(alignment: Alignment.centerLeft, child: ListingStatusChip(_existing!.status!)),
        const SectionTitle('Category'),
        const Text('The category decides which specifications buyers can filter and compare.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: const Key('listing-group'),
          initialValue: _groupId,
          isExpanded: true,
          decoration: orderField('Group'),
          items: [for (final g in groups) DropdownMenuItem(value: g.id, child: Text(g.name, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() {
            _groupId = v;
            _categoryId = null;
          }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: Key('listing-category-$_groupId'),
          initialValue: _categoryId,
          isExpanded: true,
          decoration: orderField('Category'),
          items: [
            for (final c in _group?.children ?? const <MarketCategory>[])
              DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _group == null ? null : (v) => setState(() => _categoryId = v),
        ),
        if (category != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${category.kind == 'SERVICE' ? 'Service listing' : 'Product listing'}${category.baseUnit == null ? '' : ' · compared per ${category.baseUnit}'}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ),
        const SectionTitle('Basics'),
        _text(_title, 'Title', key: 'title', required: true),
        _text(_descriptionEn, 'Description (English)', lines: 4),
        _text(_descriptionAm, 'Description (Amharic)', lines: 4),
        _text(_brand, 'Brand'),
        if ((category?.attributes ?? const []).isNotEmpty) ...[
          const SectionTitle('Specifications'),
          const Text('Fill in what you know; buyers filter and compare on these.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 10),
          for (final d in category!.attributes) _attribute(d),
        ],
        const SectionTitle('Price'),
        DropdownButtonFormField<String>(
          key: const Key('listing-price-model'),
          initialValue: _priceModel,
          decoration: orderField('Pricing'),
          items: [for (final e in _priceModels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => _priceModel = v ?? 'PER_UNIT'),
        ),
        const SizedBox(height: 12),
        if (_priceModel == 'PER_UNIT' || _priceModel == 'FIXED') _number(_unitPrice, 'Price (ETB)', key: 'unitPrice', required: true),
        if (_priceModel == 'RANGE') ...[
          _number(_priceFrom, 'From (ETB)', key: 'priceFrom', required: true),
          _number(_priceTo, 'To (ETB)', key: 'priceTo', required: true),
        ],
        if (_priceModel != 'ON_REQUEST' && _priceModel != 'FIXED') _text(_unit, 'Unit', key: 'unit', hint: category?.baseUnit),
        SwitchListTile(
          key: const Key('listing-vat'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Price includes VAT'),
          value: _vat,
          onChanged: (v) => setState(() => _vat = v),
        ),
        SectionTitle(_isService ? 'Coverage' : 'Availability and delivery'),
        if (!_isService) ...[
          _number(_stock, 'Stock quantity', key: 'stock'),
          _number(_minOrder, 'Minimum order', key: 'minOrder'),
        ],
        _number(_leadTime, 'Lead time (days)', key: 'leadTime', whole: true),
        if (!_isService) ...[
          _number(_deliveryFee, 'Delivery fee (per order)', key: 'deliveryFee',
              helper: 'Enter 0 for free delivery. Leave empty if you quote delivery per order.'),
          _number(_deliveryDays, 'Delivery time (days)', key: 'deliveryDays', whole: true,
              helper: 'Days in transit after the order leaves your store. Leave empty if it varies.'),
          _text(_deliveryAreas, 'Delivery areas', key: 'deliveryAreas', hint: 'Comma separated, e.g. Addis Ababa, Oromia, Amhara'),
        ] else
          _text(_serviceArea, 'Service area', key: 'serviceArea', hint: 'e.g. Addis Ababa and surroundings'),
        if (_isService) ...[
          const SectionTitle('Professional details'),
          const Text('Tell clients what the engagement covers and what they get back.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 10),
          _text(_scope, 'Scope of work', key: 'scope', lines: 3),
          _text(_deliverables, 'Deliverables', key: 'deliverables', lines: 3),
          _text(_licence, 'Professional licence / registration no.', key: 'licence'),
          _number(_years, 'Years of experience', key: 'years', whole: true),
          _text(_portfolio, 'Portfolio website', key: 'portfolio', hint: 'https://', keyboard: TextInputType.url),
        ],
        const SectionTitle('Pictures'),
        if (_existing == null)
          const Text('Save the listing first, then add pictures.', key: Key('listing-images-after-save'), style: TextStyle(color: AppTheme.textSecondary))
        else
          _images(_existing!),
        const SizedBox(height: 8),
        const Text('Brochures, datasheets and drawings are added on the website.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      ],
    );
  }

  Widget _images(MarketListing l) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (l.images.isEmpty)
          const Text('No pictures yet. Listings with photos get far more enquiries.', style: TextStyle(color: AppTheme.textSecondary))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final img in l.images)
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 96,
                      height: 96,
                      color: AppTheme.violet50,
                      child: netImage(mediaUrl(img.url) ?? img.url,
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
                          key: Key('listing-image-remove-${img.id}'),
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
            key: const Key('listing-add-images'),
            label: _uploading ? 'Uploading…' : 'Add pictures',
            icon: LucideIcons.imagePlus,
            onPressed: _uploading ? null : _addImages,
          ),
        ],
      ],
    );
  }

  Widget _attribute(CategoryAttribute d) {
    final label = '${d.label}${d.unit == null ? '' : ' (${d.unit})'}${d.required ? ' *' : ''}';
    final error = _fieldErrors['attr.${d.key}'];
    Widget field;
    if (d.type == 'ENUM' || d.type == 'BOOLEAN') {
      final options = d.type == 'BOOLEAN' ? const {'true': 'Yes', 'false': 'No'} : {for (final o in d.options) o: o};
      final current = _attributes[d.key];
      field = DropdownButtonFormField<String>(
        key: Key('listing-attr-${d.key}'),
        initialValue: current != null && options.containsKey(current) ? current : '',
        isExpanded: true,
        decoration: orderField(label, error: error),
        items: [
          const DropdownMenuItem(value: '', child: Text('—')),
          for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _attributes[d.key] = v ?? ''),
      );
    } else {
      field = TextField(
        key: Key('listing-attr-${d.key}'),
        controller: _attributeController(d.key),
        keyboardType: d.type == 'NUMBER' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        decoration: orderField(label, error: error),
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: field);
  }

  Widget _text(TextEditingController c, String label,
      {String? key, bool required = false, int lines = 1, String? hint, TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: key == null ? null : Key('listing-$key'),
        controller: c,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 3,
        keyboardType: keyboard,
        decoration: orderField(required ? '$label *' : label, error: key == null ? null : _fieldErrors[key]).copyWith(hintText: trn(hint)),
      ),
    );
  }

  Widget _number(TextEditingController c, String label, {required String key, bool required = false, bool whole = false, String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('listing-$key'),
        controller: c,
        keyboardType: whole ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]).copyWith(helperText: trn(helper), helperMaxLines: 2),
      ),
    );
  }
}
